defmodule Persistence.QueryExecutor do
  @moduledoc """
  统一查询入口，强制注入行级策略。
  """

  alias Persistence.Repo

  @spec all(Ecto.Queryable.t(), map(), map(), String.t() | nil) ::
          {:ok, list()} | {:error, term()}
  def all(queryable, policy, context, required_permission \\ nil) do
    with :ok <- Persistence.QueryContext.ensure_tenant(context),
         :ok <- Persistence.QueryContext.ensure_permission(context, required_permission),
         {:ok, query} <- Persistence.RowPolicy.apply(queryable, policy, context) do
      {:ok, Repo.all(query)}
    end
  end

  @spec one(Ecto.Queryable.t(), map(), map(), String.t() | nil) ::
          {:ok, term() | nil} | {:error, term()}
  def one(queryable, policy, context, required_permission \\ nil) do
    with :ok <- Persistence.QueryContext.ensure_tenant(context),
         :ok <- Persistence.QueryContext.ensure_permission(context, required_permission),
         {:ok, query} <- Persistence.RowPolicy.apply(queryable, policy, context) do
      {:ok, Repo.one(query)}
    end
  end
end
