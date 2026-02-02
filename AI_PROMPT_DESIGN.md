# 📘 ERP 平台框架完整设计文档（面向 AI 实现）

> **目标系统**：一个基于 Erlang/Elixir BEAM 虚拟机的、支持动态模块加载与热升级的企业级 ERP 平台。  
> **核心原则**：模块即 OTP 应用、热插拔原生支持、元数据驱动、权限沙箱、多租户就绪。

---

## 一、整体分层架构（Layered Architecture）

系统划分为 **5 个逻辑层**，自上而下严格依赖，禁止跨层调用。

### L1. 用户交互层（Presentation Layer）

- **职责**：提供 Web、API、移动端统一入口；动态聚合各模块 UI。
- **关键组件**：
  - `WebRouter`：动态路由注册器，监听模块启动事件，自动挂载 `/module_name/*` 路径。
  - `UIViewRegistry`：维护所有模块注册的菜单项、表单布局、仪表板卡片。
  - `LiveViewEngine`：基于 Phoenix LiveView 的实时 UI 渲染引擎。

> ✅ **AI 提示词友好描述**：  
> “当新模块启动时，其声明的 UI 组件应自动出现在主菜单中，无需重启服务。”

---

### L2. 应用网关层（Application Gateway Layer）

- **职责**：请求预处理、上下文注入、安全拦截、流量调度。
- **关键组件**：
  - `TenantContextExtractor`：从 JWT Token 或 HTTP Header 中解析 `tenant_id`，注入请求上下文。
  - `PermissionInterceptor`：在调用业务逻辑前，校验当前用户是否拥有该操作所需的权限点。
  - `TraceIDInjector`：为每个请求生成唯一 `trace_id`，用于全链路日志追踪。
  - `RowLevelScopeInjector`：解析用户数据范围并注入行级过滤条件（Row Scope）。

> 🔒 **安全契约（伪代码）**：
>
> ```
> IF current_user.permissions DOES NOT CONTAIN required_permission
> THEN raise PermissionDeniedError
> END IF
> ```

---

### L3. 核心服务内核层（Core Kernel Layer）

- **职责**：提供跨模块共享的基础能力，是系统“中枢神经系统”。
- **子组件**：

#### 3.1 元数据引擎（Metadata Engine）

- **功能**：
  - 存储所有模块注册的模型（Model）、字段（Field）、关系（Relation）。
  - 提供统一查询接口，支持跨模块字段引用（如 `sales.order.customer.name`）。
- **数据结构（逻辑）**：

  ```pseudo
  Model = {
    name: string,          // e.g., "SalesOrder"
    module: atom,          // e.g., :sales
    table_name: string,    // e.g., "sales_orders"
    fields: [Field],
    row_level_policy: Policy  // 行级策略（默认必须声明）
  }

  Field = {
    name: string,
    type: enum(text, integer, date, reference),
    reference_to: optional(Model.name)  // if type == reference
  }

  Policy = {
    type: enum(tenant_only, owner_only, dept_scope, custom),
    rule: string  // e.g., "tenant_id = :tenant_id" or "owner_id = :user_id"
  }
  ```

#### 3.2 事务协调器（Transaction Coordinator）

- **功能**：确保跨模块操作的原子性（如创建销售订单 → 扣减库存）。
- **机制**：
  - 使用 **Saga 模式**：主事务失败时，触发补偿事务（如“取消库存预留”）。
  - 所有子操作必须注册 `on_success` 和 `on_failure` 回调。

> 🔄 **事务流程（伪代码）**：
>
> ```
> BEGIN TRANSACTION
>   CALL sales.create_order(...)
>   CALL inventory.reserve_stock(...)
>   IF ALL SUCCESS:
>     COMMIT
>   ELSE:
>     CALL inventory.cancel_reservation(...)  // 补偿
>     ROLLBACK
> END
> ```

#### 3.3 事件总线（Event Bus）

- **功能**：模块间松耦合通信。
- **协议**：
  - 事件格式：`{event_name, payload, metadata}`
  - 元数据必须包含：`event_id`, `dedup_key`, `occurred_at`, `tenant_id`
  - 示例：`{:order_created, %{id: 1001}, %{event_id: "...", dedup_key: "order:1001", tenant_id: "acme"}}`
- **持久化**：事件写入 Postgres（append-only），并通过 outbox 异步分发。
- **去重策略**：
  - 发布端生成 `dedup_key`；
  - 消费端按 `dedup_key` + 时间窗口做幂等去重；
  - 重放时允许重复投递，但保证业务处理幂等。
- **订阅机制**：模块在启动时声明 `subscribed_events`，系统自动绑定。

---

### L4. 业务模块运行时层（Business Module Runtime Layer）

- **核心抽象**：每个业务功能 = 一个 **OTP Application**。
- **模块生命周期状态机**：

  ```mermaid
  stateDiagram-v2
    [*] --> Unloaded
    Unloaded --> Loaded: load_module()
    Loaded --> Started: start_application()
    Started --> Stopped: stop_application()
    Stopped --> Unloaded: unload_module()
    Started --> Upgraded: hot_upgrade()
    Upgraded --> Started
  ```

- **模块标准接口（契约）**：

  ```pseudo
  ModuleSpec = {
    app_name: atom,           // e.g., :hr
    version: string,
    dependencies: [atom],     // e.g., [:core]
    web_prefix: string,       // e.g., "/hr"
    permissions: [string],    // e.g., ["hr.employee.view"]
    models: [Model],
    ui_components: [UIComponent]
  }
  ```

> 💡 **AI 实现提示**：  
> “每个模块必须实现 `start/0` 和 `stop/0` 函数，分别用于初始化和清理资源。”

---

### L5. 数据持久化层（Persistence Layer）

- **职责**：统一数据访问，屏蔽底层存储细节。
- **组件**：
  - `EctoRepo`：基于 Ecto 的数据库连接池，自动注入 `tenant_id` 到所有查询。
  - `CacheManager`：本地 ETS + 远程 Redis 双层缓存，缓存主数据（客户、产品）。
  - `AuditLogger`：记录所有写操作到独立审计表，包含 `user_id`, `old_value`, `new_value`。

> 🗂️ **多租户数据隔离策略（行级，伪代码）**：
>
> ```
> BEFORE executing ANY database query:
>   ADD row_level_policy WHERE clause
>   IF row_level_policy MISSING:
>     DENY QUERY
>   END IF
> ```

---

## 二、关键流程细化

### 流程 1：模块加载流程

```pseudo
FUNCTION load_module(module_zip_path)
  STEP 1: Validate digital signature and metadata
  STEP 2: Extract to /apps/<module_name>
  STEP 3: Execute Ecto migrations in priv/migrations/
  STEP 4: Register models to MetadataEngine
  STEP 5: Register routes to WebRouter
  STEP 6: Register permissions to PermissionSystem
  STEP 7: Call Application.ensure_all_started(module_name)
  STEP 8: Broadcast event: {:module_loaded, module_name}
END FUNCTION
```

### 流程 2：用户请求处理流程

```pseudo
FUNCTION handle_http_request(request)
  STEP 1: Extract tenant_id from token → set context
  STEP 2: Parse route → determine target module
  STEP 3: Check user has required permission
  STEP 4: Inject trace_id into logger context
  STEP 5: Forward to module's controller
  STEP 6: Log operation to AuditLogger
  STEP 7: Return response
END FUNCTION
```

### 流程 3：热升级流程（支持回滚）

```pseudo
FUNCTION hot_upgrade_module(module_name, new_beam_files)
  STEP 1: Precheck upgrade_plan + rollback_plan
  STEP 2: Enter forward_compat_period (旧接口保持可用)
  STEP 3: Load new .beam files into code server
  STEP 4: Verify health metrics & data consistency
  IF verification FAILS:
    STEP 5: Execute rollback_plan (restore old beams + reverse compatible migrations)
    STEP 6: Exit forward_compat_period
  ELSE:
    STEP 5: Commit upgrade (new code becomes primary)
    STEP 6: Enter cleanup_phase (删除兼容层/废弃字段)
  END IF
END FUNCTION
```

---

## 三、安全与隔离设计

### 权限模型（RBAC + 字段级控制）

- **角色**（Role）→ **权限点**（Permission）→ **数据范围**（Scope）
- **字段级控制**：在元数据中声明 `field.read_roles = ["manager"]`

### 行级策略（Row-Level Policy）

- **定义**：在每个模型上声明“行级可见范围”，用于生成强制 WHERE 条件。
- **默认规则**：未声明 `row_level_policy` 的模型，**禁止**查询与写入。
- **常见策略**：
  - `tenant_only`：`tenant_id = :tenant_id`
  - `owner_only`：`owner_id = :user_id`
  - `dept_scope`：`dept_id IN :user_departments`
  - `custom`：使用规则表达式（需安全审计）

### 沙箱约束

- 模块无法：
  - 直接访问未声明的数据库表
  - 调用未公开的 Kernel API
  - 发起外部网络请求（除非申请白名单）

---

## 四、兼容性与回滚策略

### 向前兼容阶段（Forward Compatibility Period）

- **目标**：新旧版本并存，旧接口仍可用，数据结构允许双写/双读。
- **规则**：
  - 禁止不可逆迁移；
  - 所有变更必须提供 `rollback_plan`；
  - 通过指标门控（错误率、延迟、关键业务指标）判断是否进入提交或回滚。

### 清理阶段（Cleanup Phase）

- **目标**：移除兼容层与废弃字段，完成最终收敛。
- **前置条件**：回滚窗口结束、兼容期指标稳定、审计记录完整。

## 五、部署与运维规范

### 节点类型

| 类型 | 职责 | 部署建议 |
|------|------|--------|
| Core Node | 运行 Kernel + Core 模块 | 至少 2 节点集群 |
| Edge Node | 运行业务模块（如 Inventory） | 按地理位置部署 |

### 监控指标

- `module_process_count{module="sales"}`
- `http_request_duration_seconds{path="/sales/orders"}`
- `sync_lag_seconds{source="warehouse_01"}`

---

## ✅ 总结：AI 实现友好性设计

本设计文档通过以下方式**最大化 AI 可理解性与可实现性**：

1. **分层清晰**：每层职责单一，依赖方向明确；
2. **接口契约化**：用伪代码定义函数签名与行为；
3. **状态显式化**：模块生命周期用状态机描述；
4. **流程步骤化**：关键操作拆解为顺序步骤；
5. **术语标准化**：使用 OTP、Ecto、BEAM 等 Elixir 生态标准术语。

> 📌 **最终提示词建议**：  
> “你是一个资深 Elixir 开发者，请基于上述设计文档，逐层实现 ERP 平台框架。从 Core Kernel 开始，依次实现 Metadata Engine、Event Bus、Module Loader，最后构建 Web Gateway。”
