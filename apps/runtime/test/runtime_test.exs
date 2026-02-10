defmodule RuntimeTest do
  use ExUnit.Case
  @moduledoc false

  alias Runtime.DependencyResolver

  test "dependency preview returns full order without missing" do
    assert {:ok, order, missing} = DependencyResolver.preview("erp_sales")
    assert missing == []

    expected = MapSet.new(["erp_base", "erp_contacts", "erp_sales"])
    assert MapSet.new(order) == expected
  end

  test "uninstall order removes dependents before dependencies" do
    installed = ["erp_base", "erp_contacts", "erp_sales"]

    assert {:ok, order} = DependencyResolver.uninstall_order("erp_base", installed)
    assert MapSet.new(order) == MapSet.new(installed)

    positions = Map.new(Enum.with_index(order))
    assert positions["erp_sales"] < positions["erp_contacts"]
    assert positions["erp_sales"] < positions["erp_base"]
    assert positions["erp_contacts"] < positions["erp_base"]
  end
end
