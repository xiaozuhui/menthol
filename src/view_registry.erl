%%%-------------------------------------------------------------------
%%% @doc
%%% View Registry - 视图注册中心
%%% 负责视图定义的注册、DSL解析、缓存管理
%%% @end
%%%-------------------------------------------------------------------
-module(view_registry).
-behaviour(gen_server).

-include("menthol.hrl").

%% API
-export([
    start_link/0,
    register_view/2,
    get_view/2,
    get_view/3,
    list_views/1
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
-define(CACHE_TABLE, view_cache).

-record(state, {
    cache_table :: atom()
}).

%%%===================================================================
%%% API
%%%===================================================================

-spec start_link() -> {ok, pid()} | {error, term()}.
start_link() ->
    gen_server:start_link({local, ?SERVER}, ?MODULE, [], []).

%% @doc 注册视图
-spec register_view(atom(), map()) -> ok | {error, term()}.
register_view(ViewId, ViewSpec) ->
    gen_server:call(?SERVER, {register_view, ViewId, ViewSpec}).

%% @doc 获取视图（默认form类型）
-spec get_view(atom(), view_type()) -> {ok, view_definition()} | {error, not_found}.
get_view(Model, Type) ->
    get_view(Model, Type, #{}).

%% @doc 获取视图（带选项）
-spec get_view(atom(), view_type(), map()) -> {ok, view_definition()} | {error, not_found}.
get_view(Model, Type, _Opts) ->
    gen_server:call(?SERVER, {get_view, Model, Type}).

%% @doc 列出模型的所有视图
-spec list_views(atom()) -> [view_definition()].
list_views(Model) ->
    gen_server:call(?SERVER, {list_views, Model}).

%%%===================================================================
%%% gen_server callbacks
%%%===================================================================

init([]) ->
    ?LOG_INFO("Initializing View Registry...", []),
    
    CacheTable = ets:new(?CACHE_TABLE, [
        named_table,
        set,
        public,
        {read_concurrency, true}
    ]),
    
    ?LOG_INFO("View Registry initialized", []),
    {ok, #state{cache_table = CacheTable}}.

handle_call({register_view, ViewId, ViewSpec}, _From, State) ->
    Result = do_register_view(ViewId, ViewSpec),
    {reply, Result, State};

handle_call({get_view, Model, Type}, _From, State) ->
    Result = do_get_view(Model, Type),
    {reply, Result, State};

handle_call({list_views, Model}, _From, State) ->
    Views = do_list_views(Model),
    {reply, Views, State};

handle_call(_Request, _From, State) ->
    {reply, {error, unknown_request}, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================

do_register_view(ViewId, ViewSpec) ->
    ViewDef = #view_definition{
        id = atom_to_binary(ViewId, utf8),
        model = maps:get(model, ViewSpec),
        type = maps:get(type, ViewSpec),
        arch = maps:get(arch, ViewSpec, <<>>),
        priority = maps:get(priority, ViewSpec, 16)
    },
    
    CacheKey = {ViewDef#view_definition.model, ViewDef#view_definition.type},
    ets:insert(?CACHE_TABLE, {CacheKey, ViewDef}),
    
    case mnesia:transaction(fun() ->
        mnesia:write(ViewDef)
    end) of
        {atomic, ok} ->
            ok;
        {aborted, Reason} ->
            {error, Reason}
    end.

do_get_view(Model, Type) ->
    CacheKey = {Model, Type},
    case ets:lookup(?CACHE_TABLE, CacheKey) of
        [{CacheKey, ViewDef}] ->
            {ok, ViewDef};
        [] ->
            {error, not_found}
    end.

do_list_views(Model) ->
    Pattern = {{Model, '_'}, '$1'},
    case ets:match(?CACHE_TABLE, Pattern) of
        [] -> [];
        Matches -> [View || [View] <- Matches]
    end.
