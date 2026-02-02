defmodule Persistence.RowPolicy do
  @moduledoc """
  行级策略注入与校验。
  """

  import Ecto.Query

  @spec apply(Ecto.Queryable.t(), map(), map()) ::
          {:ok, Ecto.Query.t()} | {:error, term()}
  def apply(queryable, %{type: _type} = policy, context) when is_map(context) do
    with :ok <- Persistence.QueryGuard.ensure_row_policy(%{row_level_policy: policy}) do
      apply_policy(queryable, policy, context)
    end
  end

  def apply(_queryable, _policy, _context), do: {:error, :row_level_policy_missing}

  defp apply_policy(queryable, %{type: :tenant_only}, %{tenant_id: tenant_id})
       when is_binary(tenant_id) do
    {:ok, from(q in queryable, where: field(q, :tenant_id) == ^tenant_id)}
  end

  defp apply_policy(queryable, %{type: :owner_only}, %{user_id: user_id})
       when is_binary(user_id) do
    {:ok, from(q in queryable, where: field(q, :owner_id) == ^user_id)}
  end

  defp apply_policy(queryable, %{type: :dept_scope}, %{
         user_departments: departments
       })
       when is_list(departments) do
    {:ok, from(q in queryable, where: field(q, :dept_id) in ^departments)}
  end

  defp apply_policy(_queryable, %{type: :custom}, _context) do
    {:error, :custom_policy_not_supported}
  end

  defp apply_policy(_queryable, _policy, _context), do: {:error, :row_scope_context_missing}
end
