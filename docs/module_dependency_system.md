# 模块依赖管理系统实施计划

## Context

当前项目的模块管理系统存在以下问题：

1. **双重依赖声明**：`mix.exs` 和 `module.toml` 都需要手动维护依赖关系
2. **无依赖验证**：模块安装时不检查依赖是否满足
3. **无加载顺序**：自动加载时没有拓扑排序
4. **无依赖持久化**：数据库中不存储依赖关系图（DAG）
5. **无版本管理**：缺少版本约束和回退支持

本计划旨在构建一个完整的依赖管理系统，实现：

- 从 `module.toml` 自动生成 `mix.exs` 依赖
- 完整的 DAG 构建和验证（循环检测、拓扑排序）
- 依赖关系持久化到数据库
- 版本历史管理和回退支持

## 用户需求确认

根据讨论，已确认以下设计决策：

1. **版本约束语法**：初期支持 `>= X.Y.Z`（最低版本要求）
2. **mix.exs 生成策略**：默认只显示代码，使用 `--update` 标志才更新文件（更安全）
3. **回退策略**：如果依赖不满足，阻止回退并显示需要一起回退的模块列表

## 实施方案

### 阶段 1：核心依赖解析引擎（高优先级）

#### 1.1 创建 DAG 数据结构

**文件**：`apps/runtime/lib/runtime/dependency_graph.ex`

**功能**：

- 有向图数据结构（节点 = 模块，边 = 依赖关系）
- 添加节点/边操作
- 图遍历和查询方法

**关键代码结构**：

```elixir
defstruct nodes: MapSet.new(), edges: %{}

def new()
def add_node(graph, node)
def add_edge(graph, from, to)
def neighbors(graph, node)
def has_node?(graph, node)
```

#### 1.2 实现循环依赖检测

**文件**：`apps/runtime/lib/runtime/cycle_detector.ex`

**算法**：DFS 三色标记法

- WHITE（未访问）→ GRAY（访问中）→ BLACK（已完成）
- 遇到 GRAY 节点表示发现循环

**关键 API**：

```elixir
@spec detect(DependencyGraph.t()) :: :ok | {:error, {:cycle, [atom()]}}
```

#### 1.3 实现拓扑排序

**文件**：`apps/runtime/lib/runtime/topological_sort.ex`

**算法**：Kahn's 算法

1. 计算所有节点的入度
2. 将入度为 0 的节点加入队列
3. 逐个移除节点，更新邻居的入度
4. 重复直到队列为空

**关键 API**：

```elixir
@spec sort(DependencyGraph.t()) :: {:ok, [atom()]} | {:error, :cycle_detected}
```

#### 1.4 创建依赖解析器

**文件**：`apps/runtime/lib/runtime/dependency_resolver.ex`

**功能**：

- 集成图操作模块
- 从 `module.toml` 解析依赖并构建 DAG
- 验证依赖完整性（依赖是否存在、是否已安装）
- 返回正确的加载顺序

**关键 API**：

```elixir
@spec resolve(String.t()) :: {:ok, [String.t()]} | {:error, term()}
@spec resolve_all([String.t()]) :: {:ok, [String.t()]} | {:error, term()}
@spec validate(String.t()) :: :ok | {:error, term()}
```

### 阶段 2：数据库持久化（高优先级）

#### 2.1 创建依赖关系表

**迁移文件**：`apps/persistence/priv/repo/migrations/20260209000300_create_module_dependencies.exs`

**表结构**：

```sql
CREATE TABLE module_dependencies (
  id BIGSERIAL PRIMARY KEY,
  module_name VARCHAR(255) NOT NULL,
  dependency_name VARCHAR(255) NOT NULL,
  version_constraint VARCHAR(255),
  load_order INTEGER,
  inserted_at TIMESTAMP NOT NULL
);

CREATE INDEX idx_module_dependencies_module ON module_dependencies(module_name);
CREATE INDEX idx_module_dependencies_dependency ON module_dependencies(dependency_name);
CREATE UNIQUE INDEX idx_module_dependencies_unique ON module_dependencies(module_name, dependency_name);
```

#### 2.2 创建版本历史表

**迁移文件**：`apps/persistence/priv/repo/migrations/20260209000400_create_module_version_history.exs`

**表结构**：

```sql
CREATE TABLE module_version_history (
  id BIGSERIAL PRIMARY KEY,
  module_name VARCHAR(255) NOT NULL,
  version VARCHAR(255) NOT NULL,
  previous_version VARCHAR(255),
  action VARCHAR(255) NOT NULL,  -- install, upgrade, rollback
  dependencies_snapshot JSONB,
  success BOOLEAN DEFAULT TRUE,
  error_message TEXT,
  inserted_at TIMESTAMP NOT NULL,
  updated_at TIMESTAMP NOT NULL
);
```

#### 2.3 创建 Ecto Schemas

**文件**：`apps/persistence/lib/persistence/module_dependency.ex`

- `module_name`：模块名称
- `dependency_name`：依赖的模块名称
- `version_constraint`：版本约束（如 ">= 1.0.0"）
- `load_order`：加载顺序

**文件**：`apps/persistence/lib/persistence/module_version_history.ex`

- `module_name`：模块名称
- `version`：版本号
- `previous_version`：前一个版本
- `action`：操作类型（install/upgrade/rollback）
- `dependencies_snapshot`：依赖关系快照（JSONB）
- `success`：操作是否成功
- `error_message`：错误信息

### 阶段 3：集成到现有流程（高优先级）

#### 3.1 增强 ModuleInstaller

**文件**：`apps/runtime/lib/runtime/module_installer.ex`（修改）

**改动**：

1. 安装前调用 `DependencyResolver.validate/1` 验证依赖
2. 使用 `DependencyResolver.resolve/1` 获取加载顺序
3. 按拓扑顺序递归安装依赖
4. 安装成功后调用 `ModuleDependency.persist/2` 保存依赖关系
5. 记录版本历史到 `ModuleVersionHistory`

**新增辅助函数**：

```elixir
defp install_dependencies_in_order(load_order)
defp persist_dependencies(module_name, dependencies)
defp record_version_history(module_name, version, action)
defp build_dependencies_snapshot(module_name)
```

#### 3.2 增强 ModuleAutoLoader

**文件**：`apps/runtime/lib/runtime/module_auto_loader.ex`（修改）

**改动**：

1. 启动时解析所有已安装模块的依赖关系
2. 使用 `DependencyResolver.resolve_all/1` 计算拓扑排序
3. 按顺序加载模块
4. 依赖不满足时记录警告并跳过

**修改位置**：

- `handle_info(:load_installed, state)` 函数

#### 3.3 扩展 ModuleSpec

**文件**：`apps/runtime/lib/runtime/module_spec.ex`（修改）

**新增字段**：

```elixir
defstruct [
  # ... 现有字段
  version_constraints: %{},  # %{dep_name => ">= 1.0"}
  dependency_list: []        # [{:erp_base, ">= 1.0"}]
]
```

#### 3.4 增强 ModuleCatalog

**文件**：`apps/runtime/lib/runtime/module_catalog.ex`（修改）

**改动**：

- 解析 `module.toml` 中的版本约束（如 `[dependencies.erp_base]`）
- 返回完整的依赖信息（包含版本约束）

### 阶段 4：Mix CLI 工具（中优先级）

#### 4.1 生成 mix.exs 依赖

**文件**：`apps/runtime/lib/mix/tasks/module.gen_deps.ex`

**功能**：

- 读取 `module.toml` 的 `dependencies.modules`
- 生成 `deps()` 函数代码
- **默认只显示代码，使用 `--update` 标志才更新文件**（更安全）

**使用**：

```bash
mix module.gen_deps                    # 显示代码（默认行为）
mix module.gen_deps erp_sales          # 特定模块
mix module.gen_deps --update           # 自动更新 mix.exs 文件
```

**输出示例**：

```elixir
defp deps do
  [
    {:core, path: "../../apps/core"},
    {:runtime, path: "../../apps/runtime"},
    {:presentation, path: "../../apps/presentation"},
    {:erp_base, path: "../erp_base"},
    {:erp_contacts, path: "../erp_contacts"}
  ]
end
```

#### 4.2 验证依赖一致性

**文件**：`apps/runtime/lib/mix/tasks/module.deps.check.ex`

**功能**：

- 对比 `module.toml` 和 `mix.exs` 的依赖
- 报告不一致的依赖
- 显示缺失的依赖

**使用**：

```bash
mix module.deps.check                  # 检查所有模块
mix module.deps.check erp_sales        # 检查特定模块
```

**输出示例**：

```
✓ erp_base: dependencies consistent
✗ erp_contacts: mix.exs missing dependency: erp_base
✗ erp_sales: module.toml has extra dependency: erp_inventory (not in mix.exs)
```

#### 4.3 显示依赖树

**文件**：`apps/runtime/lib/mix/tasks/module.deps.tree.ex`

**功能**：

- 树形显示模块的依赖关系
- 显示版本信息
- 标记缺失的依赖

**使用**：

```bash
mix module.deps.tree                   # 所有模块
mix module.deps.tree erp_sales         # 特定模块
```

**输出示例**：

```
erp_sales 0.1.0
└── erp_contacts 0.1.0
    └── erp_base 0.1.0

erp_inventory 0.1.0
└── erp_products 0.1.0 (missing)
    └── erp_base 0.1.0
```

#### 4.4 生成依赖图

**文件**：`apps/runtime/lib/mix/tasks/module.deps.graph.ex`

**功能**：

- 生成 Graphviz DOT 格式
- 支持输出到文件
- 颜色编码（按状态/版本）

**使用**：

```bash
mix module.deps.graph > deps.dot
dot -Tpng deps.dot -o deps.png
```

**依赖模块**：创建 `apps/runtime/lib/runtime/graphviz_generator.ex` 生成 DOT 格式

**DOT 输出示例**：

```dot
digraph module_dependencies {
  rankdir=BT;
  node [shape=box];

  "erp_base" [version="0.1.0"];
  "erp_contacts" [version="0.1.0"];
  "erp_sales" [version="0.1.0"];

  "erp_contacts" -> "erp_base";
  "erp_sales" -> "erp_base";
  "erp_sales" -> "erp_contacts";
}
```

#### 4.5 显示可升级模块

**文件**：`apps/runtime/lib/mix/tasks/module.upgradeable.ex`

**功能**：

- 扫描模块目录，对比已安装版本
- 显示可升级的模块
- 计算升级影响范围

**使用**：

```bash
mix module.upgradeable
```

**输出示例**：

```
Upgradeable modules:
  erp_contacts: 0.1.0 → 0.2.0
    Affects: erp_sales (depends on >= 0.1.0)

  erp_base: 0.1.0 → 0.2.0
    Affects: erp_contacts, erp_sales
```

**依赖模块**：创建 `apps/runtime/lib/runtime/upgrade_path_calculator.ex` 计算升级路径

#### 4.6 回退模块版本

**文件**：`apps/runtime/lib/mix/tasks/module.rollback.ex`

**功能**：

- 显示模块版本历史
- 回退到指定版本
- **验证回退安全性：如果依赖不满足，阻止回退并显示需要一起回退的模块列表**

**使用**：

```bash
mix module.rollback erp_sales                           # 查看历史
mix module.rollback erp_sales --version 0.1.0          # 回退
```

**回退策略示例**：

```bash
$ mix module.rollback erp_sales --version 0.1.0
Error: Cannot safely rollback erp_sales to 0.1.0

The following dependencies must be rolled back together:
  - erp_contacts (currently 0.2.0, requires 0.1.0)

Run: mix module.rollback erp_sales erp_contacts --version 0.1.0
```

**历史记录示例**：

```bash
$ mix module.rollback erp_sales

Version history for erp_sales:
  2025-02-09 10:30:00 | 0.2.0 | upgrade
    Previous: 0.1.0
    Status: Success

  2025-02-08 15:20:00 | 0.1.0 | install
    Previous: N/A
    Status: Success
```

### 阶段 5：版本管理（中优先级）

#### 5.1 版本约束解析

**文件**：`apps/runtime/lib/runtime/version_manager.ex`

**功能**：

- **支持 `>= X.Y.Z` 语法**（最低版本要求）
- 版本比较和验证
- 版本冲突检测

**关键 API**：

```elixir
@spec parse_constraint(String.t()) :: {:ok, constraint()} | {:error, term()}
@spec satisfied?(String.t(), String.t()) :: boolean()
@spec compare(String.t(), String.t()) :: :lt | :eq | :gt
```

**注**：初期只支持 `>=` 语法，后续可扩展 `~>`, `==` 等

**示例**：

```elixir
# 解析版本约束
{:ok, constraint} = VersionManager.parse_constraint(">= 1.2.3")

# 检查版本是否满足
VersionManager.satisfied?("1.5.0", ">= 1.2.3")  # => true
VersionManager.satisfied?("1.1.0", ">= 1.2.3")  # => false

# 比较版本
VersionManager.compare("1.2.0", "1.2.3")  # => :lt
VersionManager.compare("1.2.3", "1.2.3")  # => :eq
VersionManager.compare("1.3.0", "1.2.3")  # => :gt
```

#### 5.2 升级路径计算

**文件**：`apps/runtime/lib/runtime/upgrade_path_calculator.ex`

**功能**：

- 计算升级影响的模块（使用传递闭包）
- 确定升级顺序
- 验证升级可行性

**关键 API**：

```elixir
@spec calculate_upgrade_order(atom(), DependencyGraph.t()) :: {:ok, [atom()]} | {:error, term()}
@spec get_affected_modules(atom(), DependencyGraph.t()) :: MapSet.t(atom())
```

**示例**：

```elixir
# 计算 erp_base 升级影响的模块
{:ok, order} = UpgradePathCalculator.calculate_upgrade_order(:erp_base, graph)
# => [:erp_base, :erp_contacts, :erp_sales]
```

#### 5.3 集成升级框架

**文件**：`apps/runtime/lib/runtime/upgrade_orchestrator.ex`（修改）

**改动**：

- 在升级前调用 `UpgradePathCalculator` 确定升级顺序
- 使用 `DependencyResolver` 验证新版本的依赖
- 记录升级历史到 `ModuleVersionHistory`

### 阶段 6：高级功能（低优先级）

#### 6.1 依赖冲突自动解决

**文件**：`apps/runtime/lib/runtime/conflict_resolver.ex`

**功能**：

- 检测版本冲突
- 建议兼容版本
- 计算最小升级路径

**示例**：

```bash
$ mix module.install erp_advanced
Error: Version conflict detected

  erp_advanced requires:
    - erp_base >= 2.0.0
    - erp_contacts >= 1.5.0

  Currently installed:
    - erp_base 1.5.0
    - erp_contacts 1.2.0

Suggested resolution:
  $ mix module.upgrade erp_base --to 2.0.0
  $ mix module.upgrade erp_contacts --to 1.5.0
  $ mix module.install erp_advanced

Or use automatic resolution:
  $ mix module.install erp_advanced --resolve-deps
```

#### 6.2 性能优化

**缓存机制**：

- 缓存依赖解析结果
- 智能失效策略（模块变更时失效）
- 使用 ETS 或 Agent 实现缓存

**批量操作**：

- `ModuleDependency.persist_batch/1` 批量插入
- 减少数据库往返

**优化示例**：

```elixir
defmodule Runtime.DependencyResolver.Cache do
  use Agent

  def start_link(_opts) do
    Agent.start_link(fn -> %{} end, name: __MODULE__)
  end

  def get(module_name) do
    Agent.get(__MODULE__, &Map.get(&1, module_name))
  end

  def put(module_name, result) do
    Agent.update(__MODULE__, &Map.put(&1, module_name, result))
  end

  def invalidate(module_name) do
    Agent.update(__MODULE__, &Map.delete(&1, module_name))
  end
end
```

## 关键文件清单

### 新增文件（18个）

#### 核心依赖管理（5个）

- `apps/runtime/lib/runtime/dependency_resolver.ex`
- `apps/runtime/lib/runtime/dependency_graph.ex`
- `apps/runtime/lib/runtime/cycle_detector.ex`
- `apps/runtime/lib/runtime/topological_sort.ex`
- `apps/runtime/lib/runtime/version_manager.ex`

#### 持久化（2个）

- `apps/persistence/lib/persistence/module_dependency.ex`
- `apps/persistence/lib/persistence/module_version_history.ex`

#### 数据库迁移（2个）

- `apps/persistence/priv/repo/migrations/20260209000300_create_module_dependencies.exs`
- `apps/persistence/priv/repo/migrations/20260209000400_create_module_version_history.exs`

#### Mix 任务（6个）

- `apps/runtime/lib/mix/tasks/module.gen_deps.ex`
- `apps/runtime/lib/mix/tasks/module.deps.check.ex`
- `apps/runtime/lib/mix/tasks/module.deps.tree.ex`
- `apps/runtime/lib/mix/tasks/module.deps.graph.ex`
- `apps/runtime/lib/mix/tasks/module.upgradeable.ex`
- `apps/runtime/lib/mix/tasks/module.rollback.ex`

#### 工具（3个）

- `apps/runtime/lib/runtime/graphviz_generator.ex`
- `apps/runtime/lib/runtime/upgrade_path_calculator.ex`
- `apps/runtime/lib/runtime/conflict_resolver.ex`

### 修改文件（5个）

- `apps/runtime/lib/runtime/module_spec.ex` - 添加版本约束字段
- `apps/runtime/lib/runtime/module_catalog.ex` - 解析版本约束
- `apps/runtime/lib/runtime/module_installer.ex` - 集成依赖验证和持久化
- `apps/runtime/lib/runtime/module_auto_loader.ex` - 使用拓扑排序
- `apps/persistence/lib/persistence/module_registry.ex` - 添加依赖查询方法

## 验证测试

### 单元测试

**循环检测测试**：

```elixir
# 测试简单循环
graph = DependencyGraph.new() |> add_edges([a: :b, b: :c, c: :a])
assert {:error, [:a, :b, :c, :a]} = CycleDetector.detect(graph)

# 测试无环图
graph = DependencyGraph.new() |> add_edges([a: :b, b: :c])
assert :ok = CycleDetector.detect(graph)
```

**拓扑排序测试**：

```elixir
graph = DependencyGraph.new() |> add_edges([c: :b, b: :a])
assert {:ok, order} = TopologicalSort.sort(graph)
assert order == [:a, :b, :c] or order == [:b, :a, :c]
```

**版本约束测试**：

```elixir
assert VersionManager.satisfied?("1.5.0", ">= 1.2.3") == true
assert VersionManager.satisfied?("1.1.0", ">= 1.2.3") == false
assert VersionManager.compare("1.2.0", "1.2.3") == :lt
```

### 集成测试

**依赖安装测试**：

```elixir
# 安装 erp_sales（依赖 erp_base, erp_contacts）
assert :ok = ModuleInstaller.install("erp_sales")

# 验证加载顺序
assert [:erp_base, :erp_contacts, :erp_sales] = ModuleDependency.load_order()

# 验证数据库记录
assert [%ModuleDependency{module_name: "erp_sales", dependency_name: "erp_base"}]
  = Persistence.ModuleDependency.get_for("erp_sales")
```

**循环依赖检测测试**：

```elixir
# 创建循环依赖：a -> b -> c -> a
# 验证安装失败并显示循环路径
assert {:error, {:circular_dependency, [:a, :b, :c, :a]}}
  = ModuleInstaller.install("module_a")
```

**版本历史测试**：

```elixir
# 安装模块
:ok = ModuleInstaller.install("erp_sales")

# 升级模块
:ok = ModuleInstaller.install("erp_sales")

# 验证历史记录
history = Persistence.ModuleVersionHistory.get_for("erp_sales")
assert length(history) == 2
assert Enum.at(history, 0).action == "install"
assert Enum.at(history, 1).action == "upgrade"
```

### 端到端测试

**CLI 工具测试**：

```bash
# 1. 生成依赖
mix module.gen_deps erp_sales
# 验证输出包含正确的 deps() 内容

# 2. 检查依赖一致性
mix module.deps.check
# 验证能检测到不一致

# 3. 显示依赖树
mix module.deps.tree erp_sales
# 验证输出正确的树形结构

# 4. 生成依赖图
mix module.deps.graph > deps.dot
dot -Tpng deps.dot -o deps.png
# 验证生成正确的图像
```

## 实施步骤

### 第 1 步：核心算法（1-2天）

1. 实现 `DependencyGraph` 模块
2. 实现 `CycleDetector` 模块
3. 实现 `TopologicalSort` 模块
4. 编写单元测试

### 第 2 步：依赖解析器（1天）

1. 实现 `DependencyResolver` 模块
2. 集成图操作模块
3. 编写集成测试

### 第 3 步：数据库持久化（1天）

1. 创建迁移文件
2. 实现 `ModuleDependency` schema
3. 实现 `ModuleVersionHistory` schema
4. 运行迁移并验证表结构

### 第 4 步：集成现有流程（2-3天）

1. 修改 `ModuleInstaller` 集成依赖解析
2. 修改 `ModuleAutoLoader` 使用拓扑排序
3. 扩展 `ModuleSpec` 和 `ModuleCatalog`
4. 端到端测试

### 第 5 步：Mix CLI 工具（2-3天）

1. 实现 `mix module.gen_deps`
2. 实现 `mix module.deps.check`
3. 实现 `mix module.deps.tree`
4. 实现 `mix module.deps.graph`
5. 用户测试和文档

### 第 6 步：版本管理（2-3天）

1. 实现 `VersionManager` 模块
2. 实现 `UpgradePathCalculator` 模块
3. 实现 `mix module.upgradeable`
4. 实现 `mix module.rollback`
5. 集成升级框架

### 第 7 步：优化和文档（1-2天）

1. 性能优化（缓存、批量操作）
2. 错误处理优化
3. 编写用户文档
4. 编写 API 文档

**总计**：约 10-15 天

## 注意事项

1. **向后兼容**：保持现有 API 不变，新功能通过可选参数或新函数提供
2. **错误处理**：提供清晰、友好的错误信息
3. **测试覆盖**：核心算法要求 100% 测试覆盖率
4. **文档同步**：每个阶段完成后更新文档
5. **性能监控**：添加日志和性能指标
6. **渐进式实施**：每个阶段完成后都可以独立使用

## 参考资源

### 现有代码文件

- `apps/runtime/lib/runtime/module_loader.ex` - 模块加载器
- `apps/runtime/lib/runtime/module_installer.ex` - 模块安装器
- `apps/runtime/lib/runtime/module_auto_loader.ex` - 自动加载器
- `apps/runtime/lib/runtime/module_catalog.ex` - 模块目录扫描
- `apps/runtime/lib/runtime/module_spec.ex` - 模块规范结构
- `apps/persistence/lib/persistence/module_registry.ex` - 模块注册表
- `apps/runtime/lib/runtime/upgrade_plan.ex` - 升级计划结构
- `apps/runtime/lib/runtime/upgrade_orchestrator.ex` - 升级执行器

### 示例模块

- `modules/erp_base/module.toml` - 基础模块配置（无依赖）
- `modules/erp_contacts/module.toml` - 联系人模块（依赖 erp_base）
- `modules/erp_sales/module.toml` - 销售模块（依赖 erp_base, erp_contacts）

## 我的要求

- 在用户安装一个有依赖的模块时，可以在页面上使用模态框展示出来依赖数，并标注哪些已经安装，哪些还没能安装，如果可以，是否能够自动化按照顺序安装。因为我知道不同的模块可能对数据库的迁移不同，如果说不按照顺序迁移数据库表，那么就会出问题。
