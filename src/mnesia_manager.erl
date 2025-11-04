%%%-------------------------------------------------------------------
%%% @doc
%%% Mnesia Database Manager
%%% 负责Mnesia数据库的初始化、表管理、备份恢复
%%% 
%%% 职责：
%%% - 初始化Mnesia schema
%%% - 创建和管理核心表
%%% - 提供备份和恢复功能
%%% - 监控数据库状态
%%% @end
%%%-------------------------------------------------------------------
-module(mnesia_manager).
-behaviour(gen_server).

-include("menthol.hrl").

%% API
-export([
    start_link/0,
    create_tables/0,
    reset_schema/0,
    backup_database/1,
    restore_database/1,
    table_info/1,
    clear_table/1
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

-record(state, {
    tables = [] :: [atom()],
    initialized = false :: boolean()
}).

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 启动Mnesia管理器
-spec start_link() -> {ok, pid()} | {error, term()}.
start_link() ->
    gen_server:start_link({local, ?SERVER}, ?MODULE, [], []).

%% @doc 创建所有核心表
-spec create_tables() -> ok | {error, term()}.
create_tables() ->
    gen_server:call(?SERVER, create_tables).

%% @doc 重置Mnesia schema（危险操作！会删除所有数据）
-spec reset_schema() -> ok | {error, term()}.
reset_schema() ->
    gen_server:call(?SERVER, reset_schema).

%% @doc 备份数据库到指定文件
-spec backup_database(file:filename()) -> ok | {error, term()}.
backup_database(BackupFile) ->
    gen_server:call(?SERVER, {backup, BackupFile}).

%% @doc 从备份文件恢复数据库
-spec restore_database(file:filename()) -> ok | {error, term()}.
restore_database(BackupFile) ->
    gen_server:call(?SERVER, {restore, BackupFile}).

%% @doc 获取表信息
-spec table_info(atom()) -> term() | {error, term()}.
table_info(TableName) ->
    gen_server:call(?SERVER, {table_info, TableName}).

%% @doc 清空表数据（开发用）
-spec clear_table(atom()) -> ok | {error, term()}.
clear_table(TableName) ->
    gen_server:call(?SERVER, {clear_table, TableName}).

%%%===================================================================
%%% gen_server callbacks
%%%===================================================================

-spec init([]) -> {ok, #state{}}.
init([]) ->
    ?LOG_INFO("Initializing Mnesia Manager...", []),
    
    %% 确保Mnesia目录存在
    DataDir = application:get_env(mnesia, dir, "data/mnesia"),
    filelib:ensure_dir(filename:join(DataDir, "dummy")),
    
    %% 初始化Mnesia
    case init_mnesia() of
        ok ->
            ?LOG_INFO("Mnesia initialized successfully", []),
            {ok, #state{initialized = true}};
        {error, Reason} ->
            ?LOG_ERROR("Failed to initialize Mnesia: ~p", [Reason]),
            {stop, Reason}
    end.

handle_call(create_tables, _From, State) ->
    Result = do_create_tables(),
    {reply, Result, State};

handle_call(reset_schema, _From, State) ->
    Result = do_reset_schema(),
    {reply, Result, State};

handle_call({backup, BackupFile}, _From, State) ->
    Result = mnesia:backup(BackupFile),
    {reply, Result, State};

handle_call({restore, BackupFile}, _From, State) ->
    Result = mnesia:restore(BackupFile, [{default_op, recreate_tables}]),
    {reply, Result, State};

handle_call({table_info, TableName}, _From, State) ->
    try
        Info = #{
            size => mnesia:table_info(TableName, size),
            type => mnesia:table_info(TableName, type),
            storage_type => mnesia:table_info(TableName, storage_type),
            memory => mnesia:table_info(TableName, memory)
        },
        {reply, Info, State}
    catch
        _:Error ->
            {reply, {error, Error}, State}
    end;

handle_call({clear_table, TableName}, _From, State) ->
    Result = mnesia:clear_table(TableName),
    {reply, Result, State};

handle_call(_Request, _From, State) ->
    {reply, {error, unknown_request}, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?LOG_INFO("Mnesia Manager terminating...", []),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @private 初始化Mnesia
init_mnesia() ->
    Node = node(),
    
    %% 先停止Mnesia（如果已启动）
    case mnesia:system_info(is_running) of
        yes -> mnesia:stop();
        no -> ok;
        _ -> ok
    end,
    
    %% 检查schema是否存在
    SchemaResult = case mnesia:system_info(use_dir) of
        true ->
            ?LOG_INFO("Mnesia schema exists", []),
            ok;
        false ->
            ?LOG_INFO("Creating new Mnesia schema for node ~p", [Node]),
            case mnesia:create_schema([Node]) of
                ok -> ok;
                {error, {_, {already_exists, _}}} -> ok;
                {error, SchemaReason} -> {error, SchemaReason}
            end
    end,
    
    case SchemaResult of
        ok ->
            %% 启动Mnesia
            case mnesia:start() of
                ok -> 
                    ?LOG_INFO("Mnesia started successfully", []),
                    ok;
                {error, {already_started, mnesia}} -> 
                    ?LOG_INFO("Mnesia already started", []),
                    ok;
                {error, StartReason} -> 
                    ?LOG_ERROR("Failed to start Mnesia: ~p", [StartReason]),
                    {error, StartReason}
            end;
        {error, InitReason} ->
            {error, InitReason}
    end.

%% @private 创建所有核心表
do_create_tables() ->
    Tables = [
        {model_definition, record_info(fields, model_definition), disc_copies},
        {view_definition, record_info(fields, view_definition), disc_copies},
        {session, record_info(fields, session), ram_copies},  % 会话表使用内存
        {res_user, record_info(fields, res_user), disc_copies},
        {res_partner, record_info(fields, res_partner), disc_copies},
        {access_rule, record_info(fields, access_rule), disc_copies}
    ],
    
    Results = lists:map(fun({TableName, Attributes, StorageType}) ->
        create_table(TableName, Attributes, StorageType)
    end, Tables),
    
    %% 检查是否所有表都创建成功
    case lists:all(fun(R) -> R =:= ok end, Results) of
        true -> 
            create_indexes(),
            ok;
        false -> 
            Errors = [R || R <- Results, R =/= ok],
            {error, Errors}
    end.

%% @private 创建单个表
create_table(TableName, Attributes, StorageType) ->
    %% 检查节点名称，如果是nonode@nohost则使用ram_copies
    Node = node(),
    ActualStorageType = case Node of
        nonode@nohost -> 
            ?LOG_WARNING("Running on nonode@nohost, using ram_copies for table ~p", [TableName]),
            ram_copies;
        _ -> 
            StorageType
    end,
    
    case mnesia:create_table(TableName, [
        {attributes, Attributes},
        {ActualStorageType, [Node]},
        {type, set}
    ]) of
        {atomic, ok} ->
            ?LOG_INFO("Table ~p created successfully with ~p", [TableName, ActualStorageType]),
            ok;
        {aborted, {already_exists, TableName}} ->
            ?LOG_INFO("Table ~p already exists", [TableName]),
            ok;
        {aborted, Reason} ->
            ?LOG_ERROR("Failed to create table ~p: ~p", [TableName, Reason]),
            {error, Reason}
    end.

%% @private 创建索引
create_indexes() ->
    Indexes = [
        {res_user, login},
        {res_user, email},
        {res_partner, email},
        {session, user_id},
        {model_definition, name},
        {view_definition, model},
        {access_rule, model}
    ],
    
    lists:foreach(fun({Table, Field}) ->
        case mnesia:add_table_index(Table, Field) of
            {atomic, ok} ->
                ?LOG_INFO("Index created on ~p.~p", [Table, Field]);
            {aborted, {already_exists, Table, _}} ->
                ok;
            {aborted, Reason} ->
                ?LOG_WARNING("Failed to create index on ~p.~p: ~p", 
                           [Table, Field, Reason])
        end
    end, Indexes).

%% @private 重置schema
do_reset_schema() ->
    Node = node(),
    
    ?LOG_WARNING("Resetting Mnesia schema - ALL DATA WILL BE LOST!", []),
    
    %% 停止Mnesia
    mnesia:stop(),
    
    %% 删除schema
    case mnesia:delete_schema([Node]) of
        ok ->
            ?LOG_INFO("Schema deleted successfully", []),
            %% 重新初始化
            init_mnesia();
        {error, Reason} ->
            ?LOG_ERROR("Failed to delete schema: ~p", [Reason]),
            %% 尝试重新启动
            mnesia:start(),
            {error, Reason}
    end.
