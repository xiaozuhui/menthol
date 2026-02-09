# 模块标准（Module Standard）

目标：模块开发只需要放入 modules/，通过“安装/启用”即可生效，不修改底层代码。

## 1. 目录约定

```
modules/<module_name>/
  module.toml
  lib/
  priv/
    ui.xml
```

## 2. module.toml 规范

```toml
[module]
name = "erp_sales"
version = "0.1.0"
summary = "Sales orders"
web_prefix = "/sales"
ui_schema_path = "priv/ui.xml"
ui_schema_version = "1.0"
# 可选：模块级 LiveView
live_view_module = "ErpSales.OrdersLive"
# 可选：安装时执行注册逻辑（ActionRegistry / TableDataSource 等）
bootstrap_module = "ErpSales"

[dependencies]
# 依赖模块列表
modules = ["erp_base", "erp_contacts"]

[permissions]
# 暴露给系统的权限列表（用于菜单/按钮显示）
list = [
  "sales.order.view",
  "sales.order.create"
]

[actions]
# 表单 action 对应（供 ActionRegistry 注册）
# 仅声明，不要求改底层代码
list = [
  "sales.order.create"
]

[data_sources]
# 表格数据源（供 TableDataSource 注册）
list = [
  "erp_sales.recent_orders"
]
```

## 3. 安装/启用流程（标准流程）

1) **发现模块**：扫描 modules/ 下所有 module.toml。
2) **解析元信息**：读取 module.toml，构造 ModuleSpec。
3) **注册模块**：

- 注册 UI XML（UIViewRegistry）。
- 触发 bootstrap_module.on_install（注册 actions / data_sources）。

4) **安装/启用**：

- 写入已安装模块清单（module_registry）。
- UI“模块管理页”读取该清单。

> 说明：目前系统已具备 ModuleSpec、UI XML、ActionRegistry、TableDataSource 的基础能力。
> 若需要完整“模块管理页/安装按钮”，可新增 module_registry 与对应页面即可实现。

## 4. 开发者最小步骤

1) 新建 modules/<name>/module.toml。
2) 编写 priv/ui.xml。
3) 可选实现 LiveView 或 action/provider。
4) 通过模块管理页面安装即可生效。
