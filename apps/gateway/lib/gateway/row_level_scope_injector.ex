defmodule Gateway.RowLevelScopeInjector do
  @moduledoc """
  解析用户数据范围并注入行级过滤条件（Row Scope）。
  """

  @spec inject(map(), Core.Metadata.Policy.t()) :: {:ok, map()} | {:error, term()}
  def inject(context, %Core.Metadata.Policy{} = policy) do
    {:ok, Map.put(context, :row_scope_policy, policy)}
  end

  def inject(_context, _), do: {:error, :row_level_policy_missing}
end
