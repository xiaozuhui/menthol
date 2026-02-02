defmodule Presentation.TableDataSourceTest do
  use ExUnit.Case, async: false

  setup do
    unless Process.whereis(Presentation.TableDataSource) do
      {:ok, _pid} = Presentation.TableDataSource.start_link([])
    end

    :ok = Presentation.TableDataSource.reset()
    :ok
  end

  test "returns static rows" do
    Presentation.TableDataSource.register("demo", [%{id: 1}])
    assert [%{id: 1}] == Presentation.TableDataSource.get_rows("demo", %{})
  end

  test "uses provider with context" do
    Presentation.TableDataSource.register_provider("demo", fn ctx ->
      [%{tenant: ctx[:tenant_id]}]
    end)

    assert [%{tenant: "t1"}] == Presentation.TableDataSource.get_rows("demo", %{tenant_id: "t1"})
  end
end
