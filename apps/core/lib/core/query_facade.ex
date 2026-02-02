defmodule Core.QueryFacade do
  @moduledoc """
  统一查询入口：基于元数据获取行级策略并执行查询。
  """

  @spec all(String.t(), Ecto.Queryable.t(), map(), String.t() | nil) ::
          {:ok, list()} | {:error, term()}
  def all(model_name, queryable, context, required_permission \\ nil)
      when is_binary(model_name) and is_map(context) do
    with %Core.Metadata.Policy{} = policy <- Core.MetadataEngine.get_row_policy(model_name) do
      Persistence.QueryExecutor.all(queryable, policy, context, required_permission)
    else
      _ -> {:error, :row_level_policy_missing}
    end
  end

  @spec one(String.t(), Ecto.Queryable.t(), map(), String.t() | nil) ::
          {:ok, term() | nil} | {:error, term()}
  def one(model_name, queryable, context, required_permission \\ nil)
      when is_binary(model_name) and is_map(context) do
    with %Core.Metadata.Policy{} = policy <- Core.MetadataEngine.get_row_policy(model_name) do
      Persistence.QueryExecutor.one(queryable, policy, context, required_permission)
    else
      _ -> {:error, :row_level_policy_missing}
    end
  end
end
