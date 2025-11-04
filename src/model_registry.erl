%%%-------------------------------------------------------------------
%%% @doc
%%% Model Registry - 模型注册中心
%%% 负责模型定义的注册、管理和提供统一的CRUD接口
%%% 
%%% 功能：
%%% - 模型定义注册和查询
%%% - 统一的CRUD操作接口
%%% - 字段验证
%%% - 关联字段处理
%%% - ETS缓存优化
%%% @end
%%%-------------------------------------------------------------------
-module(model_registry).
-behaviour(gen_server).

-include("menthol.hrl").

%% API
-export([
    start_link/0,
    register_model/2,
    get_model/1,
    list_models/0,
    create/2,
    read/2,
    read/3,
    update/3,
    delete/2,
    search/2,
    search/3,
    validate_fields/2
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
-define(CACHE_TABLE, model_cache).

-record(state, {
    cache_table :: atom()
}).

%%%===================================================================
%%% API
%%%===================================================================

-spec start_link() -> {ok, pid()} | {error, term()}.
start_link() ->
    gen_server:start_link({local, ?SERVER}, ?MODULE, [], []).

%% @doc 注册新模型
-spec register_model(atom(), map()) -> ok | {error, term()}.
register_model(ModelName, ModelSpec) ->
    gen_server:call(?SERVER, {register_model, ModelName, ModelSpec}).

%% @doc 获取模型定义
-spec get_model(atom()) -> {ok, model_definition()} | {error, not_found}.
get_model(ModelName) ->
    gen_server:call(?SERVER, {get_model, ModelName}).

%% @doc 列出所有模型
-spec list_models() -> [atom()].
list_models() ->
    gen_server:call(?SERVER, list_models).

%% @doc 创建记录
-spec create(atom(), map()) -> {ok, integer()} | {error, term()}.
create(ModelName, Data) ->
    gen_server:call(?SERVER, {create, ModelName, Data}).

%% @doc 读取单条记录
-spec read(atom(), integer()) -> {ok, map()} | {error, term()}.
read(ModelName, Id) ->
    read(ModelName, Id, []).

%% @doc 读取单条记录（带选项）
-spec read(atom(), integer(), [term()]) -> {ok, map()} | {error, term()}.
read(ModelName, Id, Opts) ->
    gen_server:call(?SERVER, {read, ModelName, Id, Opts}).

%% @doc 更新记录
-spec update(atom(), integer(), map()) -> ok | {error, term()}.
update(ModelName, Id, Data) ->
    gen_server:call(?SERVER, {update, ModelName, Id, Data}).

%% @doc 删除记录
-spec delete(atom(), integer()) -> ok | {error, term()}.
delete(ModelName, Id) ->
    gen_server:call(?SERVER, {delete, ModelName, Id}).

%% @doc 搜索记录
-spec search(atom(), list()) -> {ok, [map()]} | {error, term()}.
search(ModelName, Domain) ->
    search(ModelName, Domain, #{}).

%% @doc 搜索记录（带选项）
-spec search(atom(), list(), map()) -> {ok, [map()]} | {error, term()}.
search(ModelName, Domain, Opts) ->
    gen_server:call(?SERVER, {search, ModelName, Domain, Opts}).

%% @doc 验证字段
-spec validate_fields(atom(), map()) -> {ok, map()} | {error, term()}.
validate_fields(ModelName, Data) ->
    gen_server:call(?SERVER, {validate_fields, ModelName, Data}).

%%%===================================================================
%%% gen_server callbacks
%%%===================================================================

init([]) ->
    ?LOG_INFO("Initializing Model Registry...", []),
    
    %% 创建ETS缓存表
    CacheTable = ets:new(?CACHE_TABLE, [
        named_table, 
        set, 
        public, 
        {read_concurrency, true}
    ]),
    
    %% 注册基础模型
    register_base_models(),
    
    ?LOG_INFO("Model Registry initialized", []),
    {ok, #state{cache_table = CacheTable}}.

handle_call({register_model, ModelName, ModelSpec}, _From, State) ->
    Result = do_register_model(ModelName, ModelSpec),
    {reply, Result, State};

handle_call({get_model, ModelName}, _From, State) ->
    Result = do_get_model(ModelName),
    {reply, Result, State};

handle_call(list_models, _From, State) ->
    Models = ets:match(?CACHE_TABLE, {'$1', '_'}),
    ModelNames = [Name || [Name] <- Models],
    {reply, ModelNames, State};

handle_call({create, ModelName, Data}, _From, State) ->
    Result = do_create(ModelName, Data),
    {reply, Result, State};

handle_call({read, ModelName, Id, Opts}, _From, State) ->
    Result = do_read(ModelName, Id, Opts),
    {reply, Result, State};

handle_call({update, ModelName, Id, Data}, _From, State) ->
    Result = do_update(ModelName, Id, Data),
    {reply, Result, State};

handle_call({delete, ModelName, Id}, _From, State) ->
    Result = do_delete(ModelName, Id),
    {reply, Result, State};

handle_call({search, ModelName, Domain, Opts}, _From, State) ->
    Result = do_search(ModelName, Domain, Opts),
    {reply, Result, State};

handle_call({validate_fields, ModelName, Data}, _From, State) ->
    Result = do_validate_fields(ModelName, Data),
    {reply, Result, State};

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

%% @private 注册基础模型
register_base_models() ->
    %% 用户模型
    do_register_model('res.user', #{
        description => <<"System User">>,
        fields => [
            #{name => id, type => integer, label => <<"ID">>, required => true},
            #{name => login, type => char, label => <<"Login">>, size => 64, required => true},
            #{name => password_hash, type => char, label => <<"Password">>, size => 255, required => true},
            #{name => email, type => char, label => <<"Email">>, size => 255},
            #{name => name, type => char, label => <<"Name">>, size => 128},
            #{name => active, type => boolean, label => <<"Active">>, default => true},
            #{name => partner_id, type => many2one, label => <<"Related Partner">>, related => 'res.partner'},
            #{name => created_at, type => integer, label => <<"Created At">>},
            #{name => updated_at, type => integer, label => <<"Updated At">>}
        ]
    }),
    
    %% Partner模型
    do_register_model('res.partner', #{
        description => <<"Partner (Contact/Company)">>,
        fields => [
            #{name => id, type => integer, label => <<"ID">>, required => true},
            #{name => name, type => char, label => <<"Name">>, size => 128, required => true},
            #{name => email, type => char, label => <<"Email">>, size => 255},
            #{name => phone, type => char, label => <<"Phone">>, size => 32},
            #{name => address, type => text, label => <<"Address">>},
            #{name => company, type => boolean, label => <<"Is Company">>, default => false},
            #{name => created_at, type => integer, label => <<"Created At">>},
            #{name => updated_at, type => integer, label => <<"Updated At">>}
        ]
    }).

%% @private 执行模型注册
do_register_model(ModelName, ModelSpec) ->
    Fields = maps:get(fields, ModelSpec, []),
    FieldDefs = [parse_field_spec(F) || F <- Fields],
    
    ModelDef = #model_definition{
        name = ModelName,
        table_name = model_name_to_table(ModelName),
        description = maps:get(description, ModelSpec, <<>>),
        fields = FieldDefs,
        inherits = maps:get(inherits, ModelSpec, []),
        access_rights = maps:get(access_rights, ModelSpec, #{}),
        constraints = maps:get(constraints, ModelSpec, [])
    },
    
    %% 保存到ETS缓存
    ets:insert(?CACHE_TABLE, {ModelName, ModelDef}),
    
    %% 保存到Mnesia
    case mnesia:transaction(fun() ->
        mnesia:write(ModelDef)
    end) of
        {atomic, ok} ->
            ?LOG_INFO("Model ~p registered successfully", [ModelName]),
            ok;
        {aborted, Reason} ->
            ?LOG_ERROR("Failed to register model ~p: ~p", [ModelName, Reason]),
            {error, Reason}
    end.

%% @private 解析字段规格
parse_field_spec(FieldSpec) when is_map(FieldSpec) ->
    #field_def{
        name = maps:get(name, FieldSpec),
        type = maps:get(type, FieldSpec),
        label = maps:get(label, FieldSpec, <<>>),
        required = maps:get(required, FieldSpec, false),
        readonly = maps:get(readonly, FieldSpec, false),
        default = maps:get(default, FieldSpec, undefined),
        size = maps:get(size, FieldSpec, undefined),
        compute = maps:get(compute, FieldSpec, undefined),
        related = maps:get(related, FieldSpec, undefined),
        constraint = maps:get(constraint, FieldSpec, undefined),
        help = maps:get(help, FieldSpec, <<>>)
    }.

%% @private 获取模型定义
do_get_model(ModelName) ->
    case ets:lookup(?CACHE_TABLE, ModelName) of
        [{ModelName, ModelDef}] ->
            {ok, ModelDef};
        [] ->
            %% 尝试从Mnesia读取
            case mnesia:transaction(fun() ->
                mnesia:read(model_definition, ModelName)
            end) of
                {atomic, [ModelDef]} ->
                    ets:insert(?CACHE_TABLE, {ModelName, ModelDef}),
                    {ok, ModelDef};
                _ ->
                    {error, not_found}
            end
    end.

%% @private 创建记录
do_create(ModelName, Data) ->
    case do_get_model(ModelName) of
        {ok, ModelDef} ->
            %% 验证字段
            case do_validate_fields(ModelName, Data) of
                {ok, ValidData} ->
                    TableName = ModelDef#model_definition.table_name,
                    Id = generate_id(),
                    Timestamp = erlang:system_time(second),
                    
                    %% 构建记录
                    Record = build_record(TableName, Id, ValidData, Timestamp),
                    
                    %% 写入Mnesia
                    case mnesia:transaction(fun() ->
                        mnesia:write(TableName, Record, write)
                    end) of
                        {atomic, ok} ->
                            {ok, Id};
                        {aborted, Reason} ->
                            {error, Reason}
                    end;
                {error, Reason} ->
                    {error, Reason}
            end;
        {error, Reason} ->
            {error, Reason}
    end.

%% @private 读取记录
do_read(ModelName, Id, _Opts) ->
    case do_get_model(ModelName) of
        {ok, ModelDef} ->
            TableName = ModelDef#model_definition.table_name,
            case mnesia:transaction(fun() ->
                mnesia:read(TableName, Id)
            end) of
                {atomic, [Record]} ->
                    Data = record_to_map(Record, ModelDef),
                    {ok, Data};
                {atomic, []} ->
                    {error, not_found};
                {aborted, Reason} ->
                    {error, Reason}
            end;
        {error, Reason} ->
            {error, Reason}
    end.

%% @private 更新记录
do_update(ModelName, Id, Data) ->
    case do_get_model(ModelName) of
        {ok, ModelDef} ->
            case do_validate_fields(ModelName, Data) of
                {ok, ValidData} ->
                    TableName = ModelDef#model_definition.table_name,
                    Timestamp = erlang:system_time(second),
                    
                    case mnesia:transaction(fun() ->
                        case mnesia:read(TableName, Id) of
                            [OldRecord] ->
                                NewRecord = update_record(OldRecord, ValidData, Timestamp),
                                mnesia:write(TableName, NewRecord, write);
                            [] ->
                                mnesia:abort(not_found)
                        end
                    end) of
                        {atomic, ok} ->
                            ok;
                        {aborted, Reason} ->
                            {error, Reason}
                    end;
                {error, Reason} ->
                    {error, Reason}
            end;
        {error, Reason} ->
            {error, Reason}
    end.

%% @private 删除记录
do_delete(ModelName, Id) ->
    case do_get_model(ModelName) of
        {ok, ModelDef} ->
            TableName = ModelDef#model_definition.table_name,
            case mnesia:transaction(fun() ->
                mnesia:delete(TableName, Id, write)
            end) of
                {atomic, ok} ->
                    ok;
                {aborted, Reason} ->
                    {error, Reason}
            end;
        {error, Reason} ->
            {error, Reason}
    end.

%% @private 搜索记录
do_search(ModelName, _Domain, Opts) ->
    case do_get_model(ModelName) of
        {ok, ModelDef} ->
            TableName = ModelDef#model_definition.table_name,
            Limit = maps:get(limit, Opts, ?DEFAULT_LIMIT),
            
            case mnesia:transaction(fun() ->
                Records = mnesia:match_object(TableName, '_', read),
                lists:sublist(Records, Limit)
            end) of
                {atomic, Records} ->
                    Data = [record_to_map(R, ModelDef) || R <- Records],
                    {ok, Data};
                {aborted, Reason} ->
                    {error, Reason}
            end;
        {error, Reason} ->
            {error, Reason}
    end.

%% @private 验证字段
do_validate_fields(ModelName, Data) ->
    case do_get_model(ModelName) of
        {ok, ModelDef} ->
            Fields = ModelDef#model_definition.fields,
            validate_data(Fields, Data);
        {error, Reason} ->
            {error, Reason}
    end.

%% @private 验证数据
validate_data(Fields, Data) ->
    try
        ValidData = maps:fold(fun(Key, Value, Acc) ->
            case lists:keyfind(Key, #field_def.name, Fields) of
                #field_def{} = FieldDef ->
                    case validate_field(FieldDef, Value) of
                        ok -> Acc#{Key => Value};
                        {error, Reason} -> throw({validation_error, Key, Reason})
                    end;
                false ->
                    Acc
            end
        end, #{}, Data),
        {ok, ValidData}
    catch
        throw:{validation_error, Field, Reason} ->
            {error, {validation_error, Field, Reason}}
    end.

%% @private 验证单个字段
validate_field(#field_def{required = true}, undefined) ->
    {error, required_field};
validate_field(#field_def{type = Type}, Value) ->
    validate_type(Type, Value).

%% @private 类型验证
validate_type(integer, V) when is_integer(V) -> ok;
validate_type(float, V) when is_float(V) -> ok;
validate_type(boolean, V) when is_boolean(V) -> ok;
validate_type(char, V) when is_binary(V) -> ok;
validate_type(text, V) when is_binary(V) -> ok;
validate_type(_Type, _Value) -> ok.  % 简化处理

%% @private 辅助函数
model_name_to_table(ModelName) ->
    binary_to_atom(
        binary:replace(atom_to_binary(ModelName, utf8), <<".">>, <<"_">>, [global]),
        utf8
    ).

generate_id() ->
    erlang:unique_integer([positive, monotonic]).

build_record(res_user, Id, Data, Timestamp) ->
    #res_user{
        id = Id,
        login = maps:get(login, Data, <<>>),
        password_hash = maps:get(password_hash, Data, <<>>),
        email = maps:get(email, Data, <<>>),
        name = maps:get(name, Data, <<>>),
        active = maps:get(active, Data, true),
        partner_id = maps:get(partner_id, Data, undefined),
        created_at = Timestamp,
        updated_at = Timestamp
    };
build_record(res_partner, Id, Data, Timestamp) ->
    #res_partner{
        id = Id,
        name = maps:get(name, Data, <<>>),
        email = maps:get(email, Data, <<>>),
        phone = maps:get(phone, Data, <<>>),
        address = maps:get(address, Data, <<>>),
        company = maps:get(company, Data, false),
        created_at = Timestamp,
        updated_at = Timestamp
    }.

update_record(Record, Data, Timestamp) when is_tuple(Record) ->
    RecordName = element(1, Record),
    update_record(RecordName, Record, Data, Timestamp).

update_record(res_user, Record, Data, Timestamp) ->
    Record#res_user{
        login = maps:get(login, Data, Record#res_user.login),
        email = maps:get(email, Data, Record#res_user.email),
        name = maps:get(name, Data, Record#res_user.name),
        active = maps:get(active, Data, Record#res_user.active),
        updated_at = Timestamp
    };
update_record(res_partner, Record, Data, Timestamp) ->
    Record#res_partner{
        name = maps:get(name, Data, Record#res_partner.name),
        email = maps:get(email, Data, Record#res_partner.email),
        phone = maps:get(phone, Data, Record#res_partner.phone),
        address = maps:get(address, Data, Record#res_partner.address),
        company = maps:get(company, Data, Record#res_partner.company),
        updated_at = Timestamp
    }.

record_to_map(#res_user{} = R, _ModelDef) ->
    #{
        id => R#res_user.id,
        login => R#res_user.login,
        email => R#res_user.email,
        name => R#res_user.name,
        active => R#res_user.active,
        partner_id => R#res_user.partner_id,
        created_at => R#res_user.created_at,
        updated_at => R#res_user.updated_at
    };
record_to_map(#res_partner{} = R, _ModelDef) ->
    #{
        id => R#res_partner.id,
        name => R#res_partner.name,
        email => R#res_partner.email,
        phone => R#res_partner.phone,
        address => R#res_partner.address,
        company => R#res_partner.company,
        created_at => R#res_partner.created_at,
        updated_at => R#res_partner.updated_at
    }.
