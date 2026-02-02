defmodule Persistence.QueryContext do
  @moduledoc """
  查询上下文守卫（租户与权限）。
  """

  @spec ensure_permission(map(), String.t() | nil) :: :ok | {:error, :permission_denied}
  def ensure_permission(_context, nil), do: :ok

  def ensure_permission(context, required) when is_binary(required) do
    if required in Map.get(context, :permissions, []) do
      :ok
    else
      {:error, :permission_denied}
    end
  end

  @spec ensure_tenant(map()) :: :ok | {:error, :tenant_missing}
  def ensure_tenant(%{tenant_id: tenant_id}) when is_binary(tenant_id), do: :ok
  def ensure_tenant(_), do: {:error, :tenant_missing}
end
