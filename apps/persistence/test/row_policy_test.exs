defmodule Persistence.RowPolicyTest do
  use ExUnit.Case, async: true

  import Ecto.Query

  test "tenant_only policy builds query" do
    queryable = from(q in "orders")
    policy = %{type: :tenant_only, rule: ""}

    assert {:ok, %Ecto.Query{}} =
             Persistence.RowPolicy.apply(queryable, policy, %{tenant_id: "t1"})
  end

  test "tenant_only policy requires tenant_id" do
    queryable = from(q in "orders")
    policy = %{type: :tenant_only, rule: ""}

    assert {:error, :row_scope_context_missing} =
             Persistence.RowPolicy.apply(queryable, policy, %{})
  end

  test "custom policy not supported" do
    queryable = from(q in "orders")
    policy = %{type: :custom, rule: ""}

    assert {:error, :custom_policy_not_supported} =
             Persistence.RowPolicy.apply(queryable, policy, %{tenant_id: "t1"})
  end
end
