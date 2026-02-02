defmodule Gateway.PermissionInterceptor do
  @moduledoc """
  权限校验拦截器。
  """

  @spec check(map(), String.t()) :: :ok | {:error, :permission_denied}
  def check(%{permissions: permissions}, required_permission) do
    if required_permission in permissions do
      :ok
    else
      {:error, :permission_denied}
    end
  end

  def check(_, _), do: {:error, :permission_denied}
end
