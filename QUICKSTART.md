# 快速开始指南

## 问题：`nonode@nohost` 错误

如果您看到类似这样的错误：

```
{error,[{error,{bad_type,model_definition,disc_copies,nonode@nohost}},...]}
```

这是因为Mnesia的 `disc_copies` 需要有名字的节点。

## 解决方案

### 方法1：使用带节点名的Shell（推荐）⭐

```bash
# 退出当前shell（如果已在shell中）
q().

# 使用带节点名启动
rebar3 shell --sname menthol

# 或使用Makefile
make shell
```

然后执行：

```erlang
%% 1. 重置schema（如果之前创建失败）
mnesia_manager:reset_schema().

%% 2. 创建表
mnesia_manager:create_tables().

%% 3. 现在可以正常使用了！
{ok, Id} = model_registry:create('res.user', #{
    login => <<"admin">>,
    password_hash => <<"pass123">>,
    email => <<"admin@example.com">>,
    name => <<"Administrator">>
}).
```

### 方法2：清理并重新开始

如果遇到问题，完全重置：

```bash
# 1. 停止所有Erlang进程
pkill beam

# 2. 删除Mnesia数据目录
rm -rf data/

# 3. 重新启动
make shell

# 4. 在shell中创建表
mnesia_manager:create_tables().
```

## 完整测试流程

```erlang
%% 在 rebar3 shell --sname menthol 中执行：

%% 1. 创建表（首次运行）
mnesia_manager:create_tables().

%% 2. 创建用户
{ok, UserId} = model_registry:create('res.user', #{
    login => <<"test_user">>,
    password_hash => <<"hashed_password">>,
    email => <<"test@example.com">>,
    name => <<"Test User">>
}).

%% 3. 读取用户
{ok, User} = model_registry:read('res.user', UserId).
io:format("User: ~p~n", [User]).

%% 4. 更新用户
ok = model_registry:update('res.user', UserId, #{
    name => <<"Updated Name">>
}).

%% 5. 验证更新
{ok, UpdatedUser} = model_registry:read('res.user', UserId).
io:format("Updated: ~p~n", [maps:get(name, UpdatedUser)]).

%% 6. 搜索所有用户
{ok, AllUsers} = model_registry:search('res.user', []).
io:format("Total users: ~p~n", [length(AllUsers)]).

%% 7. 测试会话
{ok, SessionId} = session_manager:create_session(UserId).
io:format("Session created: ~s~n", [SessionId]).

{ok, Session} = session_manager:get_session(SessionId).
io:format("Session user: ~p~n", [Session#session.user_id]).

%% 8. 清理
ok = session_manager:destroy_session(SessionId).
ok = model_registry:delete('res.user', UserId).

io:format("~n✓ All tests passed!~n").
```

## 常用命令

```bash
# 编译
make compile
# 或
rebar3 compile

# 启动Shell（带节点名）
make shell
# 或
rebar3 shell --sname menthol

# 查看数据库信息
make db-info

# 备份数据库
make db-backup
```

## 故障排除

### 问题：表已存在但无法访问

```erlang
%% 重置schema并重新创建
mnesia_manager:reset_schema().
mnesia_manager:create_tables().
```

### 问题：Mnesia启动失败

```bash
# 删除旧数据
rm -rf data/
# 重新启动应用
```

### 问题：权限错误

```bash
# 确保数据目录可写
chmod -R 755 data/
```

## 下一步

成功创建表后，您可以：

1. 探索其他模型操作
2. 创建自定义模型
3. 测试视图系统（第二阶段开发中）
4. 开发插件扩展

祝开发顺利！🚀
