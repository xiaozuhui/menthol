# Erlang Odoo-like ERP框架开发提示词

> **目标**：构建一个基于Erlang/OTP的企业级ERP框架，类似Odoo但更加轻量、高并发、高可用

## 一、项目概述与核心要求

### 1.1 项目定位

```
类型：企业资源规划(ERP)框架
语言：Erlang/OTP
架构：分布式、微服务化、元数据驱动
目标用户：中小型企业内部管理系统
核心特性：高并发、热升级、多租户、插件化
```

### 1.2 技术栈选型理由

- **Erlang/OTP**：轻量级进程(每个请求独立进程)、热代码升级、分布式原生支持
- **Mnesia**：分布式数据库、零延迟内存存储、ACID事务
- **Cowboy**：高性能HTTP服务器、支持WebSocket、HTTP/2
- **服务端渲染**：简化开发、统一业务逻辑、适合管理后台

### 1.3 核心设计原则

```erlang
1. 元数据驱动 - 通过配置而非编码定义业务对象
2. 监督树模式 - 错误隔离与自动恢复
3. 消息传递 - 无锁并发编程
4. 声明式UI - XML-like DSL描述界面
5. 插件化扩展 - 动态加载模块和功能
```

---

## 二、系统架构设计

### 2.1 OTP应用监督树结构

**请实现以下监督树架构：**

```erlang
menthol_app (应用根监督器)
├── menthol_sup (主监督器, one_for_one)
    ├── mnesia_manager (数据库管理服务, permanent)
    │   └── 职责：初始化Mnesia、表管理、备份恢复
    │
    ├── model_registry (模型注册中心, permanent)
    │   └── 职责：模型定义注册、CRUD统一接口、字段验证
    │
    ├── view_registry (视图注册中心, permanent)
    │   └── 职责：视图DSL解析、组件注册、缓存管理
    │
    ├── session_manager (会话管理器, permanent)
    │   └── 职责：用户会话、权限缓存、CSRF令牌
    │
    └── http_server (Web服务器, transient)
        └── 职责：HTTP请求处理、路由分发、静态文件服务
```

**重启策略说明：**

- `one_for_one`：某个子进程崩溃只重启该进程
- `permanent`：进程终止总是重启（核心服务）
- `transient`：异常终止才重启（可选服务）

---

## 三、数据层设计

### 3.1 Mnesia表结构定义

**请创建以下核心数据表：**

```erlang
%% 模型定义表
-record(model_definition, {
    name           :: atom(),          % 模型名称，如 'res.user'
    table_name     :: atom(),          % 对应的Mnesia表名
    description    :: binary(),        % 模型描述
    fields         :: [field_def()],   % 字段定义列表
    inherits       :: [atom()],        % 继承的父模型
    access_rights  :: map(),           % 权限配置
    constraints    :: [constraint()]   % 约束条件
}).

%% 字段定义
-record(field_def, {
    name          :: atom(),
    type          :: field_type(),     % char | integer | float | boolean | 
                                       % many2one | one2many | many2many
    label         :: binary(),         % 显示标签
    required      :: boolean(),
    readonly      :: boolean(),
    default       :: term(),
    compute       :: fun() | undefined,% 计算字段函数
    related       :: atom(),           % 关联模型名称
    constraint    :: fun() | undefined % 验证函数
}).

%% 视图定义表
-record(view_definition, {
    id            :: binary(),         % 视图唯一ID
    model         :: atom(),           % 所属模型
    type          :: form | tree | kanban | calendar,
    arch          :: binary(),         % XML-like DSL结构
    priority      :: integer(),        % 优先级（多个视图时选择）
    parsed_ast    :: term(),           % 预解析的抽象语法树（缓存）
    compiled_at   :: integer()         % 编译时间戳
}).

%% 会话表
-record(session, {
    sid           :: binary(),         % 会话ID
    user_id       :: integer(),
    created_at    :: integer(),
    last_access   :: integer(),
    csrf_token    :: binary(),
    context       :: map(),            % 用户上下文（语言、时区等）
    permissions   :: [atom()]          % 缓存的权限列表
}).
```

**表创建要求：**

- 使用`disc_copies`存储类型（内存+磁盘）
- 为常用查询字段创建索引
- 配置表的复制策略（多节点环境）

### 3.2 模型管理器实现

**gen_server行为实现：**

```erlang
%% API设计
-module(model_manager).
-behaviour(gen_server).

%% 公共API
-export([
    register_model/2,      % 注册新模型
    get_model/1,           % 获取模型定义
    create/2,              % 创建记录
    read/2,                % 读取记录
    update/3,              % 更新记录
    delete/2,              % 删除记录
    search/2,              % 搜索记录
    validate_fields/2      % 字段验证
]).

%% 关键实现要求：
1. 使用ETS表缓存模型定义，避免频繁读取Mnesia
2. 实现字段类型验证（类型检查、长度限制、格式验证）
3. 支持计算字段（compute函数在read时执行）
4. 实现关联字段的懒加载和预加载
5. 事务包装所有写操作
```

**示例使用场景：**

```erlang
%% 注册用户模型
model_manager:register_model('res.user', #{
    fields => [
        #{name => id, type => integer, required => true},
        #{name => login, type => char, size => 64, required => true},
        #{name => email, type => char, size => 255, constraint => fun is_email/1},
        #{name => active, type => boolean, default => true},
        #{name => partner_id, type => many2one, related => 'res.partner'}
    ]
}).

%% 创建用户
{ok, UserId} = model_manager:create('res.user', #{
    login => <<"admin">>,
    email => <<"admin@example.com">>
}).

%% 搜索用户
{ok, Users} = model_manager:search('res.user', [
    {active, '=', true},
    {login, 'like', <<"%admin%">>}
]).
```

---

## 四、视图系统设计

### 4.1 DSL语法定义

**XML-like声明式语法：**

```xml
<!-- 表单视图示例 -->
<form string="用户表单">
    <sheet>
        <group>
            <field name="login" placeholder="登录名" required="1"/>
            <field name="email" widget="email"/>
            <field name="active" widget="boolean_toggle"/>
        </group>
        
        <notebook>
            <page string="权限">
                <field name="groups_id" widget="many2many_tags"/>
            </page>
            <page string="个人信息">
                <field name="partner_id" context="{'show_address': True}"/>
            </page>
        </notebook>
    </sheet>
</form>

<!-- 列表视图示例 -->
<tree string="用户列表" editable="bottom">
    <field name="login"/>
    <field name="email"/>
    <field name="active"/>
    <button name="action_reset_password" type="object" icon="fa-key"/>
</tree>
```

**DSL支持的元素：**

- `<form>`、`<tree>`、`<kanban>`、`<calendar>` - 视图类型
- `<field>` - 字段显示
- `<group>`、`<notebook>`、`<page>` - 布局容器
- `<button>` - 动作按钮
- `<label>`、`<separator>` - 辅助元素

### 4.2 视图解析器实现

**请实现DSL解析流程：**

```erlang
-module(view_parser).

%% 解析流程
parse_view(XmlBinary) ->
    %% 1. XML解析为Erlang Term
    {ok, XmlDoc} = parse_xml(XmlBinary),
    
    %% 2. 转换为抽象语法树(AST)
    AST = build_ast(XmlDoc),
    
    %% 3. 验证AST合法性
    {ok, ValidatedAST} = validate_ast(AST),
    
    %% 4. 返回可缓存的AST
    {ok, ValidatedAST}.

%% AST结构示例
-type ast_node() :: #{
    type => form | tree | field | group | notebook | page | button,
    attrs => map(),
    children => [ast_node()]
}.

%% 示例输出
#{
    type => form,
    attrs => #{string => <<"用户表单">>},
    children => [
        #{
            type => group,
            children => [
                #{type => field, attrs => #{name => login, required => true}},
                #{type => field, attrs => #{name => email, widget => email}}
            ]
        }
    ]
}
```

### 4.3 HTML渲染引擎

**请实现渲染器：**

```erlang
-module(html_renderer).

%% 渲染入口
render(AST, ModelName, RecordData, Context) ->
    %% 1. 获取模型定义
    Model = model_manager:get_model(ModelName),
    
    %% 2. 遍历AST生成HTML
    Html = render_node(AST, RecordData, Model, Context),
    
    %% 3. 包装完整页面布局
    layout_manager:wrap_page(Html, Context).

%% 组件渲染示例
render_node(#{type := field, attrs := #{name := FieldName} = Attrs}, Data, Model, Context) ->
    FieldDef = maps:get(FieldName, Model#model_definition.fields),
    Widget = maps:get(widget, Attrs, default_widget(FieldDef#field_def.type)),
    Value = maps:get(FieldName, Data, FieldDef#field_def.default),
    
    %% 调用组件渲染器
    component_registry:render(Widget, #{
        field => FieldDef,
        value => Value,
        attrs => Attrs,
        context => Context
    }).
```

### 4.4 组件注册系统

**内置组件清单：**

```erlang
%% 基础字段组件
component_registry:register(char, fun render_text_input/1).
component_registry:register(text, fun render_textarea/1).
component_registry:register(integer, fun render_number_input/1).
component_registry:register(float, fun render_number_input/1).
component_registry:register(boolean, fun render_checkbox/1).
component_registry:register(date, fun render_date_picker/1).
component_registry:register(datetime, fun render_datetime_picker/1).

%% 高级组件
component_registry:register(email, fun render_email_input/1).
component_registry:register(url, fun render_url_input/1).
component_registry:register(html, fun render_html_editor/1).
component_registry:register(image, fun render_image_uploader/1).

%% 关系字段组件
component_registry:register(many2one, fun render_select2/1).
component_registry:register(one2many, fun render_subform/1).
component_registry:register(many2many, fun render_tags_input/1).
```

**组件渲染函数签名：**

```erlang
-type component_props() :: #{
    field := field_def(),
    value := term(),
    attrs := map(),
    context := map()
}.

-spec render_component(component_props()) -> iolist().
```

---

## 五、Web层实现

### 5.1 Cowboy路由配置

**请配置以下路由规则：**

```erlang
-module(menthol_router).

routes() -> [
    %% 静态资源
    {"/static/[...]", cowboy_static, {priv_dir, menthol, "static"}},
    
    %% Web界面路由（元数据驱动）
    {"/web", web_controller, index},
    {"/web/:model", web_controller, list},
    {"/web/:model/create", web_controller, create},
    {"/web/:model/:id", web_controller, form},
    {"/web/:model/:id/:action", web_controller, action},
    
    %% JSON API路由
    {"/api/:model", api_controller, list},
    {"/api/:model/:id", api_controller, get},
    
    %% 认证路由
    {"/login", auth_controller, login},
    {"/logout", auth_controller, logout},
    
    %% 健康检查
    {"/health", health_controller, check}
].
```

### 5.2 Web控制器实现

**请实现统一的Web控制器：**

```erlang
-module(web_controller).

%% 列表页处理
list(Req, #{model := ModelBin} = State) ->
    Model = binary_to_atom(ModelBin),
    
    %% 1. 认证和授权
    {ok, Session} = session_manager:get_session(Req),
    ok = check_permission(Session, Model, read),
    
    %% 2. 获取查询参数
    QS = cowboy_req:parse_qs(Req),
    Domain = parse_search_domain(QS),
    Limit = parse_integer(QS, <<"limit">>, 80),
    Offset = parse_integer(QS, <<"offset">>, 0),
    
    %% 3. 查询数据
    {ok, Records} = model_manager:search(Model, Domain, #{
        limit => Limit,
        offset => Offset,
        order => parse_order(QS)
    }),
    
    %% 4. 获取列表视图
    {ok, View} = view_registry:get_view(Model, tree),
    
    %% 5. 渲染HTML
    Html = html_renderer:render(View, Model, Records, #{session => Session}),
    FullPage = layout_manager:render_full_page(Html, #{
        title => get_model_label(Model),
        session => Session
    }),
    
    %% 6. 返回响应
    cowboy_req:reply(200, #{<<"content-type">> => <<"text/html">>}, FullPage, Req).

%% 表单页处理
form(Req, #{model := ModelBin, id := IdBin} = State) ->
    Model = binary_to_atom(ModelBin),
    Id = binary_to_integer(IdBin),
    
    %% 处理POST请求（表单提交）
    case cowboy_req:method(Req) of
        <<"GET">> ->
            render_form(Req, Model, Id);
        <<"POST">> ->
            handle_form_submit(Req, Model, Id)
    end.

%% 表单提交处理
handle_form_submit(Req, Model, Id) ->
    %% 1. 验证CSRF令牌
    {ok, PostData} = cowboy_req:read_urlencoded_body(Req),
    ok = validate_csrf_token(Req, PostData),
    
    %% 2. 解析表单数据
    FormData = parse_form_data(PostData),
    
    %% 3. 字段验证
    case model_manager:validate_fields(Model, FormData) of
        {ok, ValidatedData} ->
            %% 4. 更新记录
            {ok, _} = model_manager:update(Model, Id, ValidatedData),
            
            %% 5. 重定向到列表页
            Location = <<"/web/", (atom_to_binary(Model))/binary>>,
            cowboy_req:reply(303, #{<<"location">> => Location}, Req);
            
        {error, Errors} ->
            %% 显示错误信息
            render_form_with_errors(Req, Model, Id, FormData, Errors)
    end.
```

### 5.3 会话管理实现

**请实现会话管理器：**

```erlang
-module(session_manager).
-behaviour(gen_server).

%% API
-export([
    create_session/1,
    get_session/1,
    update_session/2,
    destroy_session/1,
    cleanup_expired/0
]).

%% 会话创建
create_session(UserId) ->
    SessionId = generate_session_id(),
    CsrfToken = generate_csrf_token(),
    
    Session = #session{
        sid = SessionId,
        user_id = UserId,
        created_at = erlang:system_time(second),
        last_access = erlang:system_time(second),
        csrf_token = CsrfToken,
        context = #{},
        permissions = load_user_permissions(UserId)
    },
    
    %% 存储到Mnesia
    mnesia:transaction(fun() ->
        mnesia:write(Session)
    end),
    
    {ok, SessionId}.

%% 从请求中获取会话
get_session(Req) ->
    case cowboy_req:parse_cookies(Req) of
        #{<<"session_id">> := SessionId} ->
            case mnesia:transaction(fun() ->
                mnesia:read(session, SessionId)
            end) of
                {atomic, [Session]} ->
                    %% 更新最后访问时间
                    update_last_access(Session),
                    {ok, Session};
                _ ->
                    {error, invalid_session}
            end;
        _ ->
            {error, no_session}
    end.

%% 定期清理过期会话（30分钟）
cleanup_expired() ->
    Now = erlang:system_time(second),
    Timeout = 30 * 60,
    
    mnesia:transaction(fun() ->
        AllSessions = mnesia:match_object(#session{_ = '_'}),
        [mnesia:delete_object(S) || S <- AllSessions, 
         Now - S#session.last_access > Timeout]
    end).
```

---

## 六、页面布局与样式

### 6.1 布局管理器实现

**请实现页面布局系统：**

```erlang
-module(layout_manager).

%% 完整页面布局
render_full_page(BodyContent, #{session := Session, title := Title}) ->
    [
        render_doctype(),
        render_html_head(Title, Session),
        render_body([
            render_header(Session),
            render_main_container(BodyContent),
            render_footer()
        ])
    ].

%% HTML头部
render_html_head(Title, Session) ->
    Theme = get_user_theme(Session),
    [
        <<"<!DOCTYPE html>\n">>,
        <<"<html lang=\"zh-CN\">\n">>,
        <<"<head>\n">>,
        <<"  <meta charset=\"UTF-8\">\n">>,
        <<"  <meta name=\"viewport\" content=\"width=device-width, initial-scale=1.0\">\n">>,
        <<"  <title>">>, html_escape(Title), <<" - Menthol ERP</title>\n">>,
        <<"  <link rel=\"stylesheet\" href=\"/static/css/menthol.css\">\n">>,
        <<"  <link rel=\"stylesheet\" href=\"/static/css/themes/">>, Theme, <<".css\">\n">>,
        <<"</head>\n">>
    ].

%% 顶部导航栏
render_header(Session) ->
    User = get_current_user(Session),
    [
        <<"<header class=\"erp-header\">\n">>,
        <<"  <div class=\"erp-navbar\">\n">>,
        <<"    <div class=\"erp-logo\">Menthol ERP</div>\n">>,
        <<"    <nav class=\"erp-nav-menu\">\n">>,
        render_menu_items(Session),
        <<"    </nav>\n">>,
        <<"    <div class=\"erp-user-menu\">\n">>,
        <<"      <span>">>, User#user.name, <<"</span>\n">>,
        <<"      <a href=\"/logout\">退出</a>\n">>,
        <<"    </div>\n">>,
        <<"  </div>\n">>,
        <<"</header>\n">>
    ].

%% 主内容区
render_main_container(Content) ->
    [
        <<"<main class=\"erp-main-container\">\n">>,
        <<"  <div class=\"erp-content\">\n">>,
        Content,
        <<"  </div>\n">>,
        <<"</main>\n">>
    ].
```

### 6.2 CSS样式系统

**请创建以下CSS文件结构：**

```
priv/static/css/
├── menthol.css           # 主样式文件
├── components/
│   ├── form.css          # 表单组件
│   ├── table.css         # 表格组件
│   ├── button.css        # 按钮组件
│   └── modal.css         # 模态框组件
└── themes/
    ├── default.css       # 默认主题
    ├── dark.css          # 深色主题
    └── compact.css       # 紧凑主题
```

**核心CSS类命名规范：**

```css
/* 命名空间: erp- */
.erp-header { }           /* 页面头部 */
.erp-navbar { }           /* 导航栏 */
.erp-main-container { }   /* 主容器 */
.erp-content { }          /* 内容区 */

/* 组件类 */
.erp-form { }             /* 表单容器 */
.erp-form-group { }       /* 表单组 */
.erp-field { }            /* 字段容器 */
.erp-field-label { }      /* 字段标签 */
.erp-field-input { }      /* 字段输入框 */

.erp-table { }            /* 表格 */
.erp-table-header { }     /* 表头 */
.erp-table-row { }        /* 表格行 */
.erp-table-cell { }       /* 表格单元格 */

.erp-btn { }              /* 按钮基类 */
.erp-btn-primary { }      /* 主要按钮 */
.erp-btn-secondary { }    /* 次要按钮 */
.erp-btn-danger { }       /* 危险按钮 */

/* 状态类 */
.erp-field--required { }  /* 必填字段 */
.erp-field--readonly { }  /* 只读字段 */
.erp-field--error { }     /* 错误状态 */
```

---

## 七、安全性实现

### 7.1 输入验证

**请实现多层验证系统：**

```erlang
-module(validator).

%% 字段验证
validate_field(FieldDef, Value) ->
    Validators = [
        fun validate_type/2,
        fun validate_required/2,
        fun validate_length/2,
        fun validate_format/2,
        fun validate_constraint/2
    ],
    
    run_validators(Validators, FieldDef, Value).

%% 类型验证
validate_type(#field_def{type = integer}, Value) when is_integer(Value) -> ok;
validate_type(#field_def{type = float}, Value) when is_float(Value) -> ok;
validate_type(#field_def{type = boolean}, Value) when is_boolean(Value) -> ok;
validate_type(#field_def{type = char}, Value) when is_binary(Value) -> ok;
validate_type(FieldDef, _Value) -> 
    {error, {type_mismatch, FieldDef#field_def.name}}.

%% 必填验证
validate_required(#field_def{required = true}, undefined) ->
    {error, required_field};
validate_required(#field_def{required = true}, <<>>) ->
    {error, required_field};
validate_required(_, _) -> ok.

%% XSS防护
html_escape(Binary) when is_binary(Binary) ->
    Replacements = [
        {<<"&">>, <<"&amp;">>},
        {<<"<">>, <<"&lt;">>},
        {<<">">>, <<"&gt;">>},
        {<<"\"">>, <<"&quot;">>},
        {<<"'">>, <<"&#x27;">>},
        {<<"/">>, <<"&#x2F;">>}
    ],
    lists:foldl(fun({Pattern, Replacement}, Acc) ->
        binary:replace(Acc, Pattern, Replacement, [global])
    end, Binary, Replacements).

%% SQL注入防护（Mnesia不需要，但API层需要）
sanitize_sql_input(Input) ->
    %% 使用参数化查询，禁止字符串拼接SQL
    ok.
```

### 7.2 权限系统

**请实现RBAC权限模型：**

```erlang
-module(access_control).

%% 权限检查
check_permission(Session, Model, Operation) ->
    UserId = Session#session.user_id,
    UserGroups = get_user_groups(UserId),
    ModelAccess = get_model_access_rules(Model),
    
    HasPermission = lists:any(fun(Group) ->
        has_group_permission(Group, ModelAccess, Operation)
    end, UserGroups),
    
    case HasPermission of
        true -> ok;
        false -> {error, access_denied}
    end.

%% 记录级权限（行级安全）
filter_by_record_rules(Records, UserId, Model) ->
    RecordRules = get_record_rules(Model),
    lists:filter(fun(Record) ->
        check_record_access(Record, UserId, RecordRules)
    end, Records).

%% 权限定义示例
-record(access_rule, {
    model :: atom(),
    group :: atom(),
    perm_read :: boolean(),
    perm_write :: boolean(),
    perm_create :: boolean(),
    perm_unlink :: boolean()
}).
```

---

## 八、性能优化

### 8.1 缓存策略

**请实现多级缓存：**

```erlang
-module(cache_manager).

%% ETS缓存（视图AST）
init_view_cache() ->
    ets:new(view_cache, [named_table, set, public, {read_concurrency, true}]).

get_cached_view(ViewId) ->
    case ets:lookup(view_cache, ViewId) of
        [{ViewId, AST, Timestamp}] ->
            %% 检查是否过期（5分钟）
            case erlang:system_time(second) - Timestamp < 300 of
                true -> {ok, AST};
                false -> {error, expired}
            end;
        [] ->
            {error, not_found}
    end.

cache_view(ViewId, AST) ->
    Timestamp = erlang:system_time(second),
    ets:insert(view_cache, {ViewId, AST, Timestamp}).

%% 模型定义缓存
get_cached_model(ModelName) ->
    case ets:lookup(model_cache, ModelName) of
        [{ModelName, ModelDef}] -> {ok, ModelDef};
        [] -> {error, not_found}
    end.
```

### 8.2 数据库查询优化

**请实现查询优化：**

```erlang
%% 批量查询避免N+1问题
batch_load_relations(Records, FieldName, RelatedModel) ->
    RelatedIds = [maps:get(FieldName, R) || R <- Records],
    UniqueIds = lists:usort(RelatedIds),
    
    {ok, RelatedRecords} = model_manager:read(RelatedModel, UniqueIds),
    RelatedMap = maps:from_list([{R#record.id, R} || R <- RelatedRecords]),
    
    %% 填充关联数据
    [R#{FieldName => maps:get(maps:get(FieldName, R), RelatedMap)} || R <- Records].

%% 索引创建
create_indexes() ->
    mnesia:add_table_index(user, login),
    mnesia:add_table_index(session, user_id),
    mnesia:add_table_index(model_definition, name).
```

---

## 九、插件系统

### 9.1 插件架构

**请实现插件加载机制：**

```erlang
-module(plugin_manager).

%% 插件目录结构
% plugins/
% └── crm/
%     ├── plugin.config         # 插件配置
%     ├── models/
%     │   └── crm_lead.erl     # 模型定义
%     ├── views/
%     │   └── crm_lead_form.xml # 视图定义
%     └── controllers/
%         └── crm_controller.erl # 控制器

%% 插件配置格式
-record(plugin_config, {
    name :: binary(),
    version :: binary(),
    description :: binary(),
    depends :: [binary()],
    models :: [atom()],
    views :: [binary()],
    routes :: [route_def()]
}).

%% 插件加载流程
load_plugin(PluginPath) ->
    %% 1. 读取配置
    {ok, Config} = read_plugin_config(PluginPath),
    
    %% 2. 检查依赖
    ok = check_dependencies(Config#plugin_config.depends),
    
    %% 3. 编译模块
    ok = compile_plugin_modules(PluginPath),
    
    %% 4. 注册模型
    [model_manager:register_model(M) || M <- Config#plugin_config.models],
    
    %% 5. 加载视图
    [view_registry:register_view(V) || V <- Config#plugin_config.views],
    
    %% 6. 添加路由
    [router:add_route(R) || R <- Config#plugin_config.routes],
    
    {ok, Config#plugin_config.name}.

%% 热升级插件
upgrade_plugin(PluginName, NewVersion) ->
    %% 1. 备份当前版本
    backup_plugin(PluginName),
    
    %% 2. 加载新版本代码
    load_new_version(PluginName, NewVersion),
    
    %% 3. 执行迁移脚本
    run_migrations(PluginName, NewVersion),
    
    %% 4. 热更新模块
    code:purge(PluginModule),
    code:load_file(PluginModule),
    
    ok.
```

---

## 十、运维和监控

### 10.1 健康检查

**请实现健康检查端点：**

```erlang
-module(health_controller).

check(Req, State) ->
    HealthStatus = #{
        status => check_overall_status(),
        timestamp => erlang:system_time(millisecond),
        checks => #{
            database => check_database(),
            memory => check_memory(),
            processes => check_processes(),
            disk => check_disk_space()
        }
    },
    
    StatusCode = case maps:get(status, HealthStatus) of
        ok -> 200;
        degraded -> 200;
        down -> 503
    end,
    
    Json = jiffy:encode(HealthStatus),
    cowboy_req:reply(StatusCode, #{
        <<"content-type">> => <<"application/json">>
    }, Json, Req).

%% 数据库健康检查
check_database() ->
    try
        mnesia:table_info(schema, size),
        #{status => ok, latency => 0}
    catch
        _:_ -> #{status => down, error => <<"Database unreachable">>}
    end.

%% 内存检查
check_memory() ->
    MemInfo = erlang:memory(),
    Total = proplists:get_value(total, MemInfo),
    MaxMemory = 1024 * 1024 * 1024 * 2,  % 2GB limit
    
    case Total < MaxMemory of
        true -> #{status => ok, used_mb => Total div (1024*1024)};
        false -> #{status => warning, used_mb => Total div (1024*1024)}
    end.
```

### 10.2 日志系统

**请配置结构化日志：**

```erlang
-module(logger_config).

init() ->
    logger:set_primary_config(level, info),
    logger:add_handler(file_handler, logger_std_h, #{
        config => #{
            file => "/var/log/menthol/app.log",
            max_no_bytes => 10485760,  % 10MB
            max_no_files => 5
        },
        formatter => {logger_formatter, #{
            single_line => false,
            template => [time, " [", level, "] ", msg, "\n"]
        }}
    }).

%% 日志记录示例
log_request(Req, Duration) ->
    logger:info(#{
        event => request_completed,
        method => cowboy_req:method(Req),
        path => cowboy_req:path(Req),
        duration_ms => Duration,
        status => get_response_status(Req)
    }).

log_error(Error, Context) ->
    logger:error(#{
        event => error_occurred,
        error => Error,
        context => Context,
        stacktrace => erlang:get_stacktrace()
    }).
```

---

## 十一、测试策略

### 11.1 单元测试

**请使用EUnit编写测试：**

```erlang
-module(model_manager_tests).
-include_lib("eunit/include/eunit.hrl").

%% 测试模型注册
register_model_test() ->
    ok = model_manager:register_model('test.model', #{
        fields => [
            #{name => id, type => integer, required => true},
            #{name => name, type => char, size => 64}
        ]
    }),
    
    {ok, Model} = model_manager:get_model('test.model'),
    ?assertEqual('test.model', Model#model_definition.name).

%% 测试CRUD操作
crud_test() ->
    %% Create
    {ok, Id} = model_manager:create('test.model', #{name => <<"Test">>}),
    ?assert(is_integer(Id)),
    
    %% Read
    {ok, Record} = model_manager:read('test.model', Id),
    ?assertEqual(<<"Test">>, maps:get(name, Record)),
    
    %% Update
    {ok, _} = model_manager:update('test.model', Id, #{name => <<"Updated">>}),
    {ok, Updated} = model_manager:read('test.model', Id),
    ?assertEqual(<<"Updated">>, maps:get(name, Updated)),
    
    %% Delete
    ok = model_manager:delete('test.model', Id),
    {error, not_found} = model_manager:read('test.model', Id).
```

### 11.2 集成测试

**请使用Common Test：**

```erlang
-module(web_SUITE).
-include_lib("common_test/include/ct.hrl").

all() -> [
    test_login,
    test_list_view,
    test_form_view,
    test_create_record
].

init_per_suite(Config) ->
    application:ensure_all_started(menthol),
    Config.

test_login(_Config) ->
    %% 测试登录流程
    {ok, Response} = http_client:post("http://localhost:8080/login", #{
        login => <<"admin">>,
        password => <<"admin">>
    }),
    
    ?assertMatch(#{status := 200}, Response),
    ?assertMatch(#{cookies := #{<<"session_id">> := _}}, Response).

test_list_view(_Config) ->
    %% 测试列表视图
    SessionId = get_test_session(),
    {ok, Response} = http_client:get("http://localhost:8080/web/res.user", #{
        cookies => #{<<"session_id">> => SessionId}
    }),
    
    ?assertMatch(#{status := 200}, Response),
    ?assertMatch(#{body := Body} when is_binary(Body), Response).
```

---

## 十二、部署指南

### 12.1 生产环境配置

**请创建release配置：**

```erlang
%% rebar.config
{relx, [
    {release, {menthol, "1.0.0"}, [
        menthol,
        sasl,
        mnesia,
        cowboy
    ]},
    
    {dev_mode, false},
    {include_erts, true},
    
    {extended_start_script, true},
    
    {vm_args, "config/vm.args"},
    {sys_config, "config/sys.config"}
]}.

%% config/vm.args
-name menthol@127.0.0.1
-setcookie menthol_secret_cookie
-kernel inet_dist_listen_min 9100
-kernel inet_dist_listen_max 9155
+K true
+A 128
-env ERL_MAX_PORTS 65536

%% config/sys.config
[
    {menthol, [
        {http_port, 8080},
        {http_acceptors, 100},
        {max_connections, 10000},
        {session_timeout, 1800}
    ]},
    {mnesia, [
        {dir, "/var/lib/menthol/mnesia"},
        {dump_log_write_threshold, 50000}
    ]},
    {logger, [
        {handler, default, logger_std_h, #{
            config => #{file => "/var/log/menthol/console.log"}
        }}
    ]}
].
```

### 12.2 Docker部署

**请创建Dockerfile：**

```dockerfile
FROM erlang:26-alpine

WORKDIR /app

# 复制源代码
COPY . /app

# 安装依赖
RUN rebar3 get-deps

# 编译项目
RUN rebar3 compile

# 创建release
RUN rebar3 release

# 暴露端口
EXPOSE 8080

# 启动命令
CMD ["/app/_build/default/rel/menthol/bin/menthol", "foreground"]
```

---

## 十三、开发任务清单

### 第一阶段：基础框架（Week 1-2）✅ 已完成

- [x] 创建OTP应用骨架
- [x] 实现监督树结构
- [x] 配置Mnesia数据库
- [x] 实现模型管理器
- [x] 创建基础数据表

### 第二阶段：视图系统（Week 3-4）

- [ ] 实现DSL解析器
- [ ] 构建AST结构
- [ ] 开发HTML渲染引擎
- [ ] 实现组件注册系统
- [ ] 创建基础组件库

### 第三阶段：Web层（Week 5-6）

- [ ] 集成Cowboy HTTP服务器
- [ ] 实现路由系统
- [ ] 开发Web控制器
- [ ] 实现会话管理
- [ ] 添加认证授权

### 第四阶段：UI和样式（Week 7）

- [ ] 设计页面布局
- [ ] 编写CSS样式
- [ ] 实现主题系统
- [ ] 创建响应式设计

### 第五阶段：插件系统（Week 8）

- [ ] 设计插件架构
- [ ] 实现插件加载器
- [ ] 开发示例插件
- [ ] 测试热升级

### 第六阶段：测试和优化（Week 9-10）

- [ ] 编写单元测试
- [ ] 编写集成测试
- [ ] 性能测试和优化
- [ ] 文档编写

---

## 十四、常见问题和最佳实践

### Q1: 如何处理大数据量？

**A:**

- 使用Mnesia的分片功能（Fragmentation）
- 对历史数据使用外部数据库（PostgreSQL）
- 实现数据归档策略
- 使用懒加载和分页

### Q2: 如何确保系统安全？

**A:**

- 所有输入都要验证和转义
- 使用CSRF令牌防护
- 实现严格的权限检查
- 记录敏感操作日志
- 定期安全审计

### Q3: 如何处理并发写入冲突？

**A:**

- 使用Mnesia事务
- 实现乐观锁（版本号）
- 对热点数据使用队列串行化
- 合理设计数据模型避免冲突

### Q4: 如何实现多语言支持？

**A:**

```erlang
%% 翻译系统
-module(i18n).

translate(Key, Lang) ->
    case ets:lookup(translations, {Key, Lang}) of
        [{_, Translation}] -> Translation;
        [] -> Key  % 降级到原始Key
    end.

%% 使用示例
Label = i18n:translate(<<"Create User">>, <<"zh_CN">>).
```

### Q5: 如何监控系统性能？

**A:**

- 使用Observer工具查看进程和内存
- 集成Prometheus导出指标
- 记录慢查询日志
- 使用fprof/eprof进行性能分析

---

## 十五、扩展建议和优化点

### 优化建议1：GraphQL API支持

在REST API基础上添加GraphQL，提供更灵活的数据查询。

### 优化建议2：WebSocket实时通知

实现基于WebSocket的实时消息推送，用于工作流通知、聊天等功能。

### 优化建议3：全文搜索

集成Elasticsearch实现强大的全文搜索功能。

### 优化建议4：报表引擎

开发可视化报表生成器，支持图表、透视表等。

### 优化建议5：移动端适配

使用响应式设计或开发独立的移动端API。

### 优化建议6：自动化测试

实现基于Property-Based Testing的自动化测试（PropEr）。

### 优化建议7：性能监控

集成APM工具（如Telemetry）进行应用性能监控。

### 优化建议8：CI/CD流程

建立自动化构建、测试、部署流程。

---

## 十六、参考资源

### 官方文档

- [Erlang/OTP官方文档](https://www.erlang.org/docs)
- [Mnesia用户指南](https://www.erlang.org/doc/apps/mnesia)
- [Cowboy文档](https://ninenines.eu/docs/)

### 相关项目

- [Zotonic](https://github.com/zotonic/zotonic) - Erlang CMS
- [ChicagoBoss](https://github.com/ChicagoBoss/ChicagoBoss) - Erlang Web框架
- [Odoo](https://github.com/odoo/odoo) - 原版Python ERP

### 书籍推荐

- *Programming Erlang* by Joe Armstrong
- *Learn You Some Erlang for Great Good!*
- *Designing for Scalability with Erlang/OTP*

---

## 结束语

这是一个完整的Erlang Odoo-like框架设计提示词文档。请按照以下步骤开始开发：

1. **初始化项目**：使用rebar3创建新项目
2. **搭建监督树**：先实现核心的监督结构
3. **数据层优先**：完成Mnesia和模型管理器
4. **迭代开发**：按照任务清单逐步实现功能
5. **持续测试**：每个模块完成后编写测试
6. **文档同步**：代码和文档同步更新

**记住**：Erlang的哲学是"让它崩溃"（Let it crash），通过监督树实现系统的高可用。专注于构建小而美的独立模块，通过消息传递组合功能。
