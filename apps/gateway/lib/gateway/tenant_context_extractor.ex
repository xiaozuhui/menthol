defmodule Gateway.TenantContextExtractor do
  @moduledoc """
  从请求上下文中提取 tenant_id。
  """

  @spec extract(map()) :: {:ok, String.t()} | {:error, term()}
  def extract(%{tenant_id: tenant_id}) when is_binary(tenant_id), do: {:ok, tenant_id}
  def extract(_), do: {:error, :tenant_id_missing}
end
