defmodule Persistence.QueryContextTest do
  use ExUnit.Case, async: true

  test "ensure_tenant accepts tenant_id" do
    assert :ok == Persistence.QueryContext.ensure_tenant(%{tenant_id: "t1"})
  end

  test "ensure_tenant rejects missing tenant" do
    assert {:error, :tenant_missing} == Persistence.QueryContext.ensure_tenant(%{})
  end

  test "ensure_permission allows nil requirement" do
    assert :ok == Persistence.QueryContext.ensure_permission(%{}, nil)
  end

  test "ensure_permission checks required permission" do
    assert :ok ==
             Persistence.QueryContext.ensure_permission(%{permissions: ["a"]}, "a")

    assert {:error, :permission_denied} ==
             Persistence.QueryContext.ensure_permission(%{permissions: ["b"]}, "a")
  end
end
