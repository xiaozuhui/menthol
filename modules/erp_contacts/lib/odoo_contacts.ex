defmodule ErpContacts do
  @moduledoc """
  ERP 联系人模块（Contacts）。

  说明：
  - 依赖 ErpBase（公司、用户等基础数据）；
  - 提供 Partner（联系人）模型；
  - 演示事件订阅：监听 :order_created 进行简单处理。
  """

  @spec start() :: :ok
  def start, do: register_module_spec()

  @spec stop() :: :ok
  def stop, do: :ok

  @spec module_spec() :: Runtime.ModuleSpec.t()
  def module_spec do
    %Runtime.ModuleSpec{
      app_name: :erp_contacts,
      version: "0.1.0",
      dependencies: [:core, :erp_base],
      web_prefix: "/contacts",
      permissions: [
        "contacts.partner.view",
        "contacts.partner.create"
      ],
      models: [partner_model()],
      ui_components: [
        %{type: :menu_item, label: "Contacts", path: "/contacts/partners"}
      ]
    }
  end

  @spec register_module_spec() :: :ok | {:error, term()}
  def register_module_spec do
    case Runtime.ModuleLoader.load_module("/modules/erp_contacts", module_spec()) do
      :ok ->
        # 订阅订单创建事件（示例）
        Core.EventBus.subscribe(:order_created, "odoo_contacts")
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  # --- 模型定义（元数据层）---

  defp partner_model do
    %Core.Metadata.Model{
      name: "Partner",
      module: :erp_contacts,
      table_name: "partners",
      fields: [
        %Core.Metadata.Field{name: "id", type: :integer},
        %Core.Metadata.Field{name: "tenant_id", type: :text},
        %Core.Metadata.Field{name: "name", type: :text},
        %Core.Metadata.Field{name: "email", type: :text}
      ],
      row_level_policy: %Core.Metadata.Policy{
        type: :tenant_only,
        rule: "tenant_id = :tenant_id"
      }
    }
  end
end
