%%%-------------------------------------------------------------------
%%% @doc
%%% Session Manager - 会话管理器
%%% 负责用户会话的创建、验证、更新和清理
%%% @end
%%%-------------------------------------------------------------------
-module(session_manager).
-behaviour(gen_server).

-include("menthol.hrl").

%% API
-export([
    start_link/0,
    create_session/1,
    create_session/2,
    get_session/1,
    update_session/2,
    destroy_session/1,
    validate_csrf/2,
    cleanup_expired/0
]).

%% gen_server callbacks
-export([
    init/1,
    handle_call/3,
    handle_cast/2,
    handle_info/2,
    terminate/2,
    code_change/3
]).

-define(SERVER, ?MODULE).
-define(CLEANUP_INTERVAL, 300000).  % 5分钟清理一次

-record(state, {
    cleanup_timer :: reference() | undefined
}).

%%%===================================================================
%%% API
%%%===================================================================

-spec start_link() -> {ok, pid()} | {error, term()}.
start_link() ->
    gen_server:start_link({local, ?SERVER}, ?MODULE, [], []).

%% @doc 创建会话
-spec create_session(integer()) -> {ok, binary()} | {error, term()}.
create_session(UserId) ->
    create_session(UserId, #{}).

%% @doc 创建会话（带上下文）
-spec create_session(integer(), map()) -> {ok, binary()} | {error, term()}.
create_session(UserId, Context) ->
    gen_server:call(?SERVER, {create_session, UserId, Context}).

%% @doc 获取会话
-spec get_session(binary()) -> {ok, session()} | {error, term()}.
get_session(SessionId) ->
    gen_server:call(?SERVER, {get_session, SessionId}).

%% @doc 更新会话
-spec update_session(binary(), map()) -> ok | {error, term()}.
update_session(SessionId, Updates) ->
    gen_server:call(?SERVER, {update_session, SessionId, Updates}).

%% @doc 销毁会话
-spec destroy_session(binary()) -> ok.
destroy_session(SessionId) ->
    gen_server:call(?SERVER, {destroy_session, SessionId}).

%% @doc 验证CSRF令牌
-spec validate_csrf(binary(), binary()) -> ok | {error, invalid_csrf}.
validate_csrf(SessionId, CsrfToken) ->
    gen_server:call(?SERVER, {validate_csrf, SessionId, CsrfToken}).

%% @doc 清理过期会话
-spec cleanup_expired() -> ok.
cleanup_expired() ->
    gen_server:cast(?SERVER, cleanup_expired).

%%%===================================================================
%%% gen_server callbacks
%%%===================================================================

init([]) ->
    ?LOG_INFO("Initializing Session Manager...", []),
    
    %% 启动定时清理
    Timer = erlang:send_after(?CLEANUP_INTERVAL, self(), cleanup_expired),
    
    ?LOG_INFO("Session Manager initialized", []),
    {ok, #state{cleanup_timer = Timer}}.

handle_call({create_session, UserId, Context}, _From, State) ->
    Result = do_create_session(UserId, Context),
    {reply, Result, State};

handle_call({get_session, SessionId}, _From, State) ->
    Result = do_get_session(SessionId),
    {reply, Result, State};

handle_call({update_session, SessionId, Updates}, _From, State) ->
    Result = do_update_session(SessionId, Updates),
    {reply, Result, State};

handle_call({destroy_session, SessionId}, _From, State) ->
    do_destroy_session(SessionId),
    {reply, ok, State};

handle_call({validate_csrf, SessionId, CsrfToken}, _From, State) ->
    Result = do_validate_csrf(SessionId, CsrfToken),
    {reply, Result, State};

handle_call(_Request, _From, State) ->
    {reply, {error, unknown_request}, State}.

handle_cast(cleanup_expired, State) ->
    do_cleanup_expired(),
    {noreply, State};

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(cleanup_expired, State) ->
    do_cleanup_expired(),
    Timer = erlang:send_after(?CLEANUP_INTERVAL, self(), cleanup_expired),
    {noreply, State#state{cleanup_timer = Timer}};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, State) ->
    case State#state.cleanup_timer of
        undefined -> ok;
        Timer -> erlang:cancel_timer(Timer)
    end,
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================

do_create_session(UserId, Context) ->
    SessionId = generate_session_id(),
    CsrfToken = generate_csrf_token(),
    Now = erlang:system_time(second),
    
    Session = #session{
        sid = SessionId,
        user_id = UserId,
        created_at = Now,
        last_access = Now,
        csrf_token = CsrfToken,
        context = Context,
        permissions = []  % TODO: 加载用户权限
    },
    
    case mnesia:transaction(fun() ->
        mnesia:write(Session)
    end) of
        {atomic, ok} ->
            ?LOG_INFO("Session created for user ~p: ~s", [UserId, SessionId]),
            {ok, SessionId};
        {aborted, Reason} ->
            {error, Reason}
    end.

do_get_session(SessionId) ->
    case mnesia:transaction(fun() ->
        mnesia:read(session, SessionId)
    end) of
        {atomic, [Session]} ->
            %% 更新最后访问时间
            do_update_last_access(Session),
            {ok, Session};
        {atomic, []} ->
            {error, not_found};
        {aborted, Reason} ->
            {error, Reason}
    end.

do_update_session(SessionId, Updates) ->
    case mnesia:transaction(fun() ->
        case mnesia:read(session, SessionId) of
            [Session] ->
                UpdatedSession = apply_session_updates(Session, Updates),
                mnesia:write(UpdatedSession);
            [] ->
                mnesia:abort(not_found)
        end
    end) of
        {atomic, ok} ->
            ok;
        {aborted, Reason} ->
            {error, Reason}
    end.

do_destroy_session(SessionId) ->
    mnesia:transaction(fun() ->
        mnesia:delete(session, SessionId, write)
    end),
    ?LOG_INFO("Session destroyed: ~s", [SessionId]),
    ok.

do_validate_csrf(SessionId, CsrfToken) ->
    case do_get_session(SessionId) of
        {ok, Session} ->
            case Session#session.csrf_token of
                CsrfToken -> ok;
                _ -> {error, invalid_csrf}
            end;
        {error, _} ->
            {error, invalid_csrf}
    end.

do_update_last_access(Session) ->
    Now = erlang:system_time(second),
    UpdatedSession = Session#session{last_access = Now},
    mnesia:transaction(fun() ->
        mnesia:write(UpdatedSession)
    end).

do_cleanup_expired() ->
    Now = erlang:system_time(second),
    Timeout = application:get_env(menthol, session_timeout, ?SESSION_TIMEOUT),
    
    {atomic, Expired} = mnesia:transaction(fun() ->
        AllSessions = mnesia:match_object(#session{_ = '_'}),
        [S || S <- AllSessions, Now - S#session.last_access > Timeout]
    end),
    
    case length(Expired) of
        0 -> ok;
        N ->
            lists:foreach(fun(S) ->
                mnesia:transaction(fun() ->
                    mnesia:delete_object(S)
                end)
            end, Expired),
            ?LOG_INFO("Cleaned up ~p expired sessions", [N])
    end.

apply_session_updates(Session, Updates) ->
    Session#session{
        context = maps:get(context, Updates, Session#session.context),
        permissions = maps:get(permissions, Updates, Session#session.permissions)
    }.

generate_session_id() ->
    base64:encode(crypto:strong_rand_bytes(32)).

generate_csrf_token() ->
    base64:encode(crypto:strong_rand_bytes(32)).
