%%%-------------------------------------------------------------------
%%% @doc
%%% Menthol ERP Framework - Core Header File
%%% 定义所有核心数据结构和类型
%%% @end
%%%-------------------------------------------------------------------

-ifndef(MENTHOL_HRL).
-define(MENTHOL_HRL, true).

%%%===================================================================
%%% Type Definitions
%%%===================================================================

-type field_type() :: char | text | integer | float | boolean | 
                      date | datetime | binary | 
                      many2one | one2many | many2many.

-type view_type() :: form | tree | kanban | calendar | search.

-type operation() :: create | read | write | unlink.

%%%===================================================================
%%% Record Definitions
%%%===================================================================

%% 模型定义表
-record(model_definition, {
    name           :: atom(),              % 模型名称，如 'res.user'
    table_name     :: atom(),              % 对应的Mnesia表名
    description    :: binary(),            % 模型描述
    fields = []    :: [field_def()],       % 字段定义列表
    inherits = []  :: [atom()],            % 继承的父模型
    access_rights = #{} :: map(),          % 权限配置
    constraints = [] :: [constraint()],    % 约束条件
    indexes = []   :: [atom()]             % 索引字段
}).

-type model_definition() :: #model_definition{}.

%% 字段定义
-record(field_def, {
    name          :: atom(),               % 字段名称
    type          :: field_type(),         % 字段类型
    label         :: binary(),             % 显示标签
    required = false :: boolean(),         % 是否必填
    readonly = false :: boolean(),         % 是否只读
    default = undefined :: term(),         % 默认值
    size = undefined :: integer() | undefined, % 字符串长度限制
    compute = undefined :: fun() | undefined,  % 计算字段函数
    related = undefined :: atom() | undefined, % 关联模型名称
    constraint = undefined :: fun() | undefined, % 验证函数
    help = <<>> :: binary()                % 帮助文本
}).

-type field_def() :: #field_def{}.

%% 约束定义
-record(constraint, {
    name          :: atom(),               % 约束名称
    type          :: unique | check | foreign_key,
    fields        :: [atom()],             % 相关字段
    check_fun     :: fun() | undefined,    % 检查函数
    message       :: binary()              % 错误消息
}).

-type constraint() :: #constraint{}.

%% 视图定义表
-record(view_definition, {
    id            :: binary(),             % 视图唯一ID
    model         :: atom(),               % 所属模型
    type          :: view_type(),          % 视图类型
    arch          :: binary(),             % XML-like DSL结构
    priority = 16 :: integer(),            % 优先级（多个视图时选择）
    parsed_ast = undefined :: term(),      % 预解析的抽象语法树（缓存）
    compiled_at = 0 :: integer()           % 编译时间戳
}).

-type view_definition() :: #view_definition{}.

%% 会话表
-record(session, {
    sid           :: binary(),             % 会话ID
    user_id       :: integer(),            % 用户ID
    created_at    :: integer(),            % 创建时间
    last_access   :: integer(),            % 最后访问时间
    csrf_token    :: binary(),             % CSRF令牌
    context = #{} :: map(),                % 用户上下文（语言、时区等）
    permissions = [] :: [atom()]           % 缓存的权限列表
}).

-type session() :: #session{}.

%% 用户表（基础模型）
-record(res_user, {
    id            :: integer(),            % 主键
    login         :: binary(),             % 登录名
    password_hash :: binary(),             % 密码哈希
    email         :: binary(),             % 邮箱
    name          :: binary(),             % 显示名称
    active = true :: boolean(),            % 是否激活
    partner_id    :: integer() | undefined,% 关联的partner
    created_at    :: integer(),            % 创建时间
    updated_at    :: integer()             % 更新时间
}).

-type res_user() :: #res_user{}.

%% Partner表（基础模型）
-record(res_partner, {
    id            :: integer(),            % 主键
    name          :: binary(),             % 名称
    email         :: binary(),             % 邮箱
    phone         :: binary(),             % 电话
    address       :: binary(),             % 地址
    company       :: boolean(),            % 是否公司
    created_at    :: integer(),            % 创建时间
    updated_at    :: integer()             % 更新时间
}).

-type res_partner() :: #res_partner{}.

%% 权限规则
-record(access_rule, {
    id            :: integer(),            % 主键
    model         :: atom(),               % 模型名称
    group_id      :: integer(),            % 组ID
    perm_read = false :: boolean(),        % 读权限
    perm_write = false :: boolean(),       % 写权限
    perm_create = false :: boolean(),      % 创建权限
    perm_unlink = false :: boolean()       % 删除权限
}).

-type access_rule() :: #access_rule{}.

%%%===================================================================
%%% Macros
%%%===================================================================

%% 日志宏
-define(LOG_DEBUG(Fmt, Args), lager:debug(Fmt, Args)).
-define(LOG_INFO(Fmt, Args), lager:info(Fmt, Args)).
-define(LOG_WARNING(Fmt, Args), lager:warning(Fmt, Args)).
-define(LOG_ERROR(Fmt, Args), lager:error(Fmt, Args)).

%% 常用常量
-define(DEFAULT_LIMIT, 80).
-define(MAX_LIMIT, 1000).
-define(SESSION_TIMEOUT, 1800).  % 30分钟

-endif. %% MENTHOL_HRL
