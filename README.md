# ERP Platform（Menthol）

这是一个可扩展的 ERP 平台雏形：以 **Elixir/Phoenix + PostgreSQL** 为核心，提供 **模块化加载、事件总线 Outbox、行级多租户、XML 描述 UI 与后端渲染** 的基础能力。

## 这是什么

一个 **可插拔模块平台**：模块放在 modules/ 目录，写好 module.toml 与 UI XML，安装后即可生效，不需要改底层代码。

## 做了什么

- **模块化运行时**：模块发现、安装、启用与自动加载。
- **事件总线**：Outbox 持久化、去重、退避重试、批量投递。
- **行级多租户**：统一查询入口强制注入策略。
- **后端渲染 UI**：XML 描述 + LiveView 组件渲染。
- **模块管理页**：在 /modules 页面一键安装模块。
- **统一配置**：TOML 配置文件集中管理（conf/app.toml）。

## 怎么做的（核心设计）

### 1) 架构分层

- **core**：元数据、事件总线、动作注册。
- **runtime**：模块加载与安装。
- **persistence**：Repo、Outbox、去重、审计、模块注册表。
- **presentation**：Phoenix LiveView、UI 渲染与模块管理页。

### 1.1) 关键流程（摘要）

- **模块加载**：发现 → 解析 module.toml → 注册 UI/权限 → 执行 bootstrap → 写入 module_registry。
- **请求处理**：租户注入 → 权限校验 → trace_id → 调用业务 → 审计记录。
- **热升级**：前向兼容期 → 指标门控 → 失败回滚 / 成功清理。

### 2) Outbox 事件机制

业务写入事件到 `event_outbox` 表，Dispatcher 轮询并投递：

- **可靠**：写入与投递解耦，支持重试与去重。
- **低压**：空队列使用 idle 间隔；满载时快速继续拉取。

配置示例（conf/app.toml）：

- `event_outbox_poll_interval_ms`：正常轮询间隔
- `event_outbox_idle_interval_ms`：空队列间隔
- `event_outbox_batch_size`：批量拉取数量

### 3) 模块标准（类似 Odoo）

模块只需放入 modules/，按标准组织：

```shell
modules/<module_name>/
 module.toml
 lib/
 priv/
  ui.xml
```

module.toml 核心字段：

- `name` / `version` / `summary`
- `web_prefix` / `ui_schema_path` / `ui_schema_version`
- `live_view_module`（可选）
- `bootstrap_module`（可选：安装时执行注册动作）

模块开发最小步骤：

1. 新建 modules/`<name>`/module.toml
2. 编写 priv/ui.xml
3. 需要动作/数据源时在 bootstrap 中注册
4. 在 /modules 页面安装

### 4) 后端渲染 UI

使用 XML 描述组件（menu/card/form/table/tabs），服务端解析并渲染：

- **table** 支持分页/排序/数据源 provider
- **form** 支持 action 绑定
- **tabs** 支持 URL 同步

### 5) 模块示例（内置演示）

- **erp_base**：公司/用户基础模型（tenant_only）。
- **erp_contacts**：联系人 Partner（订阅 :order_created，注册表单 action）。
- **erp_sales**：销售订单（发布事件、提供表格 data_source）。

依赖关系：core/runtime/persistence → erp_base → erp_contacts → erp_sales。

入口代码：

- [modules/erp_base/lib/erp_base.ex](modules/erp_base/lib/erp_base.ex)
- [modules/erp_contacts/lib/erp_contacts.ex](modules/erp_contacts/lib/erp_contacts.ex)
- [modules/erp_sales/lib/erp_sales.ex](modules/erp_sales/lib/erp_sales.ex)

## 使用方式

### 1) 配置

修改 conf/app.toml（端口、数据库等）：

```toml
[presentation]
host = "localhost"
port = 4000
```

### 2) 迁移数据库

```shell
mix ecto.create -r Persistence.Repo
mix ecto.migrate -r Persistence.Repo
```

### 3) 启动服务

```shell
mix phx.server
```

访问：

- 仪表板：`/`
- 模块管理：`/modules`

### 4) 安装模块

在 `/modules` 页面点击“安装”。安装后将：

- 注册 UI
- 注册 action/provider（若模块提供 bootstrap）
- 写入 module_registry

## 设计细节与约定

- **多租户**：QueryFacade/QueryExecutor 统一注入 row policy。
- **事件去重**：基于 `dedup_key + tenant_id`。
- **模块自动加载**：服务启动时加载已安装模块。
- **静态资源**：启用 Plug.Static，样式文件位于 apps/presentation/priv/static。
- **权限与行级**：未声明 row_level_policy 的模型禁止查询。
- **升级与回滚**：前向兼容期 + 回滚计划 + 清理阶段。

## 目录速览

- core/runtime/persistence/presentation：底层能力与表现层
- modules/：业务模块（可热插拔）
- conf/app.toml：唯一配置入口

## 备注

### 计划与动机

#### **模块依赖 DAG + 拓扑排序安装**

- 要做什么：在 Runtime 层维护模块依赖图，安装/加载时自动按依赖顺序执行，并检测环。
- 为什么要做：目前 `Runtime.ModuleInstaller.install/1` 只安装单模块，依赖顺序需要人工保证。
- 解决什么问题：避免“依赖未装导致模块功能不完整/报错”，提升一键安装体验。

#### **模块卸载与禁用**

- 要做什么：增加卸载流程（下线路由、撤销 UI、取消订阅事件、清理缓存）。
- 为什么要做：只有安装没有卸载会导致运维不可控。
- 解决什么问题：支持回滚模块与临时禁用。

#### **模块升级流程（版本迁移 + 回滚）**

- 要做什么：实现升级计划、前向兼容期与 rollback_plan。
- 为什么要做：生产环境需要安全升级。
- 解决什么问题：避免升级失败导致停机或数据不一致。

#### **Module Registry 详细状态与审计**

- 要做什么：记录安装时间、操作者、失败原因、重试次数。
- 为什么要做：可观测性与问题追踪。
- 解决什么问题：快速定位模块安装失败原因。

#### **权限管理与 UI 授权配置页**

- 要做什么：为权限点提供后台配置与角色绑定。
- 为什么要做：目前权限只通过配置与代码固定。
- 解决什么问题：让业务管理员在 UI 中配置权限。

#### **模块 API 与 OpenAPI 输出**

- 要做什么：按模块导出 API 文档与权限说明。
- 为什么要做：便于外部系统集成。
- 解决什么问题：减少对接成本与文档维护成本。

#### **UI 主题与组件设计系统**

- 要做什么：抽象统一组件库与主题（颜色、间距、排版）。
- 为什么要做：页面目前为基础样式。
- 解决什么问题：统一品牌视觉与交互体验。

#### **Redis/队列集成（可选）**

- 要做什么：Postgres outbox 仍为真相源，Redis 做低延迟推送。
- 为什么要做：降低轮询压力与延迟。
- 解决什么问题：事件分发的实时性与可扩展性。

### TODO

- [ ] 模块依赖 DAG + 拓扑排序安装
  - 实施：在 Runtime 增加依赖图构建与拓扑排序；安装时按序执行；检测环并报错。
  - 目的：避免依赖未装导致模块不可用；提升“一键安装”可靠性。
  - 结果：安装任意模块时自动安装其依赖，成环时提示具体链路。

- [ ] 模块卸载与禁用
  - 实施：增加禁用/卸载接口；撤销路由与 UI 注册；取消事件订阅；清理缓存。
  - 目的：可控运维与快速回滚。
  - 结果：禁用/卸载后模块不再出现在路由与菜单。

- [ ] 模块升级流程（版本迁移 + 回滚）
  - 实施：升级计划 + 回滚计划；兼容期双读双写；指标门控。
  - 目的：生产环境安全升级。
  - 结果：失败自动回滚，成功进入清理阶段。

- [ ] Module Registry 详细状态与审计
  - 实施：记录安装时间、操作者、失败原因、重试次数与最后成功时间。
  - 目的：可观测与可追踪。
  - 结果：安装失败可定位原因，支持重试与审计。

- [ ] 权限管理与 UI 授权配置页
  - 实施：权限点列表页 + 角色绑定；动态生效。
  - 目的：权限可配置化，避免硬编码。
  - 结果：管理员可在 UI 中配置权限。

- [ ] 模块 API 与 OpenAPI 输出
  - 实施：按模块导出 OpenAPI JSON/YAML；标注权限与参数。
  - 目的：降低对接成本。
  - 结果：/api/docs/`<module>` 可访问文档。

- [ ] UI 主题与组件设计系统
  - 实施：统一设计 Token（颜色/间距/排版）与组件规范。
  - 目的：统一品牌视觉与交互体验。
  - 结果：所有页面风格一致、可主题化。

- [ ] Redis/队列集成（可选）
  - 实施：Postgres 仍为真相源，Redis 用于实时推送。
  - 目的：降低轮询压力与延迟。
  - 结果：事件分发实时性提升，DB 压力下降。
