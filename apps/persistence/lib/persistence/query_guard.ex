defmodule Persistence.QueryGuard do
  @moduledoc """
  行级策略守卫：禁止无 row_level_policy 的访问。
  """

  @spec ensure_row_policy(map()) :: :ok | {:error, :row_level_policy_missing}
  def ensure_row_policy(%{row_level_policy: %{type: _type}}), do: :ok
  def ensure_row_policy(_), do: {:error, :row_level_policy_missing}
end
