# Menthol ERP Framework

一个基于Erlang/OTP的轻量级、高并发、高可用企业资源规划(ERP)框架。

## 特性

- **元数据驱动**: 通过配置而非编码定义业务对象
- **高并发**: 基于Erlang轻量级进程模型
- **热代码升级**: 支持无缝升级和扩展
- **监督树**: 自动错误恢复和隔离
- **分布式**: 原生支持分布式部署

## 快速开始

### 前置条件

- Erlang/OTP 25+
- Rebar3

### 安装依赖

```bash
rebar3 get-deps
```

### 编译

```bash
rebar3 compile
```

### 运行

```bash
rebar3 shell
```

### 初始化数据库

在Erlang shell中执行:

```erlang
%% 创建Mnesia表
mnesia_manager:create_tables().

%% 创建测试用户
model_registry:create('res.user', #{
    login => <<"admin">>,
    password_hash => <<"hashed_password">>,
    email => <<"admin@example.com">>,
    name => <<"Administrator">>
}).

%% 查询用户
{ok, Users} = model_registry:search('res.user', []).
```

## 项目结构

```
menthol/
├── config/                 # 配置文件
│   ├── sys.config         # 系统配置
│   └── vm.args            # VM参数
├── include/               # 头文件
│   └── menthol.hrl       # 核心数据结构定义
├── src/                   # 源代码
│   ├── menthol_app.erl   # 应用启动模块
│   ├── menthol_sup.erl   # 主监督器
│   ├── mnesia_manager.erl # 数据库管理
│   ├── model_registry.erl # 模型注册中心
│   ├── view_registry.erl  # 视图注册中心
│   └── session_manager.erl # 会话管理
├── priv/                  # 私有资源（后续添加）
│   └── static/           # 静态文件
└── test/                  # 测试文件（后续添加）
```

## 架构设计

### 监督树

```
menthol_sup (one_for_one)
├── mnesia_manager (permanent)
├── model_registry (permanent)
├── view_registry (permanent)
└── session_manager (permanent)
```

### 核心模块

1. **mnesia_manager**: Mnesia数据库管理，负责schema初始化、表创建、备份恢复
2. **model_registry**: 模型注册中心，提供统一的CRUD接口和字段验证
3. **view_registry**: 视图注册中心，管理UI视图定义
4. **session_manager**: 会话管理，处理用户认证和权限

## API示例

### 模型操作

```erlang
%% 注册自定义模型
model_registry:register_model('custom.product', #{
    description => <<"Product Model">>,
    fields => [
        #{name => id, type => integer, required => true},
        #{name => name, type => char, size => 100, required => true},
        #{name => price, type => float, default => 0.0},
        #{name => active, type => boolean, default => true}
    ]
}).

%% 创建记录
{ok, Id} = model_registry:create('custom.product', #{
    name => <<"Product 1">>,
    price => 99.99
}).

%% 读取记录
{ok, Product} = model_registry:read('custom.product', Id).

%% 更新记录
ok = model_registry:update('custom.product', Id, #{
    price => 89.99
}).

%% 搜索记录
{ok, Products} = model_registry:search('custom.product', []).

%% 删除记录
ok = model_registry:delete('custom.product', Id).
```

### 会话管理

```erlang
%% 创建会话
{ok, SessionId} = session_manager:create_session(UserId, #{
    lang => <<"zh_CN">>,
    timezone => <<"Asia/Shanghai">>
}).

%% 获取会话
{ok, Session} = session_manager:get_session(SessionId).

%% 验证CSRF令牌
ok = session_manager:validate_csrf(SessionId, CsrfToken).

%% 销毁会话
ok = session_manager:destroy_session(SessionId).
```

## 开发路线图

- [x] 第一阶段：基础框架
  - [x] OTP应用骨架
  - [x] 监督树结构
  - [x] Mnesia管理器
  - [x] 模型注册中心
  - [x] 基础数据表定义

- [ ] 第二阶段：视图系统
  - [ ] DSL解析器
  - [ ] HTML渲染引擎
  - [ ] 组件注册系统

- [ ] 第三阶段：Web层
  - [ ] Cowboy HTTP服务器集成
  - [ ] 路由系统
  - [ ] Web控制器
  - [ ] 认证授权

- [ ] 第四阶段：UI和样式
- [ ] 第五阶段：插件系统
- [ ] 第六阶段：测试和优化

## 测试

```bash
# 运行单元测试
rebar3 eunit

# 运行集成测试
rebar3 ct

# 代码覆盖率
rebar3 cover
```

## 文档

详细设计文档请参考 `AI_PROMPT_DESIGN.md`

## 许可证

Apache 2.0

## 贡献

欢迎提交Issue和Pull Request!
