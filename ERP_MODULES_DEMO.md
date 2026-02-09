# ERP 模块整体示例（Modules Demo）

补充：模块标准见 [MODULE_STANDARD.md](MODULE_STANDARD.md)。

本示例演示一组“从底层开始构建”的模块（统一存放在 modules/ 目录）：

- **erp_base**：基础模块（公司、用户）
- **erp_contacts**：联系人模块（Partner），依赖 erp_base
- **erp_sales**：销售模块（订单），依赖 erp_base 与 erp_contacts

## 1. 架构关系

```
core/runtime/persistence
        ↑
     erp_base
        ↑
   erp_contacts
        ↑
     erp_sales
```

## 2. 模块定位

> 说明：这些模块位于 modules/ 下，作为“可被服务加载的模块包”。
> 通过 `Runtime.ModuleLoader.load_module/2` 传入对应路径进行注册与加载。

> UI 说明：模块 UI 使用 XML 描述（如 `modules/erp_base/priv/ui.xml`），
> 服务端解析后注册到 `UIViewRegistry`，由 Phoenix LiveView 统一渲染。
> UI 版本：`ui_schema_version` 必须与 XML 根节点 `<ui version="...">` 一致，否则加载失败。
> 权限说明：组件可设置 `permission`，会按请求上下文过滤。
> 动作说明：form 的 `action` 会调用 `Core.ActionRegistry`。
> 统一标准：模块开发推荐按 module.toml + priv/ui.xml 规范组织（见 MODULE_STANDARD）。

### erp_base

- 提供最基础的数据模型：Company、User。
- 每个模型都有 **行级策略**，默认使用 `tenant_only`。
- 其他模块直接复用基础模型与权限。

### erp_contacts

- 提供 Partner（联系人）模型。
- 启动后订阅 `:order_created` 事件（演示模块通信）。
- 依赖 erp_base 的基础模型。

### erp_sales

- 提供 SalesOrder 模型。
- 发布 `:order_created` 事件（演示事件总线）。
- 依赖 erp_base 与 erp_contacts。

## 3. 从底层开始的构建路径

1) **定义元数据**：
   - 每个模块定义 `Core.Metadata.Model`，并声明 `row_level_policy`。

2) **注册模块契约**：
   - 调用 `Runtime.ModuleLoader.load_module/2` 注册模型与权限（示例路径：`/modules/erp_base`）。

3) **加载 UI XML**：
   - `ui_schema_path` 指向 `priv/ui.xml`，由 `Core.UIXmlParser` 解析。
   - 支持组件：menu/card/form/table/tabs。
   - table 支持 `data_source` 绑定（示例：`erp_sales.recent_orders`）。
   - table 支持 `page_size`、`sort_by`、`sort_dir`。
   - URL 参数：`table`、`sort_by`、`sort_dir`、`page`。
   - table 可绑定 provider（示例：`Presentation.TableDataSource.register_provider/2`）。
   - 模块可在 `ModuleSpec` 中声明 `live_view_module` 进行模块级挂载。
   - tabs 支持 `default` 设置默认选中索引。
   - 可通过 URL `?tab=<index>` 覆盖默认 tabs 选中。
   - 表格支持点击表头排序并显示排序箭头。
   - form 支持 `<field name="..." type="..." />` 字段定义。
   - field 可选 `section` 用于分组（如 Basic/Contact）。
   - type 映射：text/email/date/number/integer。
   - form 支持 `action`，提交时触发 LiveView 事件。

4) **事件通信**：
   - `erp_sales` 发布 `:order_created`，`erp_contacts` 订阅。

5) **统一查询入口**：
   - 业务查询统一走 `Core.QueryFacade`，保证行级策略生效。

## 4. 入口文件索引

- [modules/erp_base/lib/erp_base.ex](modules/erp_base/lib/erp_base.ex)
- [modules/erp_contacts/lib/erp_contacts.ex](modules/erp_contacts/lib/erp_contacts.ex)
- [modules/erp_sales/lib/erp_sales.ex](modules/erp_sales/lib/erp_sales.ex)
