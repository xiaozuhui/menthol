defmodule Presentation.TableComponentTest do
  use ExUnit.Case, async: true

  test "table_next increments page and notifies" do
    socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}, page: 1, table_id: "orders"}}

    {:noreply, socket} = Presentation.TableComponent.handle_event("table_next", %{}, socket)

    assert_received {:table_page, "orders", 2}
    assert socket.assigns.page == 2
  end

  test "table_prev clamps at 1 and notifies" do
    socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}, page: 1, table_id: "orders"}}

    {:noreply, socket} = Presentation.TableComponent.handle_event("table_prev", %{}, socket)

    assert_received {:table_page, "orders", 1}
    assert socket.assigns.page == 1
  end

  test "table_sort toggles direction on same column" do
    socket =
      %Phoenix.LiveView.Socket{
        assigns: %{__changed__: %{}, sort_by: "id", sort_dir: "asc", table_id: "orders"}
      }

    {:noreply, socket} =
      Presentation.TableComponent.handle_event("table_sort", %{"column" => "id"}, socket)

    assert_received {:table_sort, "orders", "id", "desc"}
    assert socket.assigns.sort_by == "id"
    assert socket.assigns.sort_dir == "desc"
  end

  test "table_sort resets to asc on new column" do
    socket =
      %Phoenix.LiveView.Socket{
        assigns: %{__changed__: %{}, sort_by: "id", sort_dir: "desc", table_id: "orders"}
      }

    {:noreply, socket} =
      Presentation.TableComponent.handle_event("table_sort", %{"column" => "name"}, socket)

    assert_received {:table_sort, "orders", "name", "asc"}
    assert socket.assigns.sort_by == "name"
    assert socket.assigns.sort_dir == "asc"
  end
end
