defmodule ErpBase do
  @moduledoc """
  ERP 基础模块（Base）。

  这个模块是“底座”，提供最基础的数据模型：
  - Company（公司）
  - User（用户）

  设计要点：
  - 所有模型必须声明行级策略；
  - 权限以模块前缀命名，便于统一治理；
  - 其他业务模块通过依赖本模块获取基础数据。
  """

  @spec start() :: :ok
  def start, do: register_module_spec()

  @spec stop() :: :ok
  def stop, do: :ok

  @spec on_install(map()) :: :ok
  def on_install(_meta), do: :ok

  @spec module_spec() :: Runtime.ModuleSpec.t()
  def module_spec do
    %Runtime.ModuleSpec{
      app_name: :erp_base,
      version: "0.1.0",
      dependencies: [:core],
      web_prefix: "/base",
      ui_schema_path: "/Users/xuzh/codes/self/menthol/modules/erp_base/priv/ui.xml",
      ui_schema_version: "1.0",
      permissions: [
        "base.company.view",
        "base.user.view"
      ],
      models: [
        company_model(),
        user_model()
      ],
      ui_components: []
    }
  end

  @spec register_module_spec() :: :ok | {:error, term()}
  def register_module_spec do
    case Runtime.ModuleLoader.load_module("/modules/erp_base", module_spec()) do
      :ok ->
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  # --- 模型定义（元数据层）---

  defp company_model do
    %Core.Metadata.Model{
      name: "Company",
      module: :erp_base,
      table_name: "companies",
      fields: [
        %Core.Metadata.Field{name: "id", type: :integer},
        %Core.Metadata.Field{name: "tenant_id", type: :text},
        %Core.Metadata.Field{name: "name", type: :text}
      ],
      row_level_policy: %Core.Metadata.Policy{
        type: :tenant_only,
        rule: "tenant_id = :tenant_id"
      }
    }
  end

  defp user_model do
    %Core.Metadata.Model{
      name: "User",
      module: :erp_base,
      table_name: "users",
      fields: [
        %Core.Metadata.Field{name: "id", type: :integer},
        %Core.Metadata.Field{name: "tenant_id", type: :text},
        %Core.Metadata.Field{name: "email", type: :text}
      ],
      row_level_policy: %Core.Metadata.Policy{
        type: :tenant_only,
        rule: "tenant_id = :tenant_id"
      }
    }
  end
end
