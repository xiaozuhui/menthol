defmodule ErpSales do
  @moduledoc """
  ERP 销售模块（Sales）。

  说明：
  - 依赖 ErpContacts，复用 Partner（客户）数据；
  - 发布 :order_created 事件供其他模块订阅；
  - 演示如何构造事件元数据与去重键。
  """

  @spec start() :: :ok
  def start, do: register_module_spec()

  @spec stop() :: :ok
  def stop, do: :ok

  @spec on_install(map()) :: :ok
  def on_install(_meta), do: register_hooks()

  @spec module_spec() :: Runtime.ModuleSpec.t()
  def module_spec do
    %Runtime.ModuleSpec{
      app_name: :erp_sales,
      version: "0.1.0",
      dependencies: [:core, :erp_base, :erp_contacts],
      web_prefix: "/sales",
      live_view_module: ErpSales.OrdersLive,
      ui_schema_path: "/Users/xuzh/codes/self/menthol/modules/erp_sales/priv/ui.xml",
      ui_schema_version: "1.0",
      permissions: [
        "sales.order.view",
        "sales.order.create"
      ],
      models: [order_model()],
      ui_components: []
    }
  end

  @spec register_module_spec() :: :ok | {:error, term()}
  def register_module_spec do
    case Runtime.ModuleLoader.load_module("/modules/erp_sales", module_spec()) do
      :ok ->
        register_hooks()

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp register_hooks do
    Presentation.TableDataSource.register("erp_sales.recent_orders", [
      %{id: 1001, partner: "ACME", total: 1200},
      %{id: 1002, partner: "Globex", total: 860}
    ])

    :ok
  end

  # --- 模型定义（元数据层）---

  defp order_model do
    %Core.Metadata.Model{
      name: "SalesOrder",
      module: :erp_sales,
      table_name: "sales_orders",
      fields: [
        %Core.Metadata.Field{name: "id", type: :integer},
        %Core.Metadata.Field{name: "tenant_id", type: :text},
        %Core.Metadata.Field{name: "partner_id", type: :integer},
        %Core.Metadata.Field{name: "total_amount", type: :integer}
      ],
      row_level_policy: %Core.Metadata.Policy{
        type: :tenant_only,
        rule: "tenant_id = :tenant_id"
      }
    }
  end

  # --- 事件发布示例 ---

  @spec publish_order_created(map(), String.t()) :: :ok | {:error, term()}
  def publish_order_created(payload, tenant_id) when is_map(payload) and is_binary(tenant_id) do
    metadata = %{
      event_id: generate_event_id(),
      dedup_key: "order:" <> to_string(Map.get(payload, :id, "unknown")),
      occurred_at: DateTime.utc_now(),
      tenant_id: tenant_id
    }

    Core.EventBus.publish(:order_created, payload, metadata)
  end

  defp generate_event_id do
    16
    |> :crypto.strong_rand_bytes()
    |> Base.encode16(case: :lower)
  end
end
