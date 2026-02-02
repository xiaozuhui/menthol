defmodule Presentation.TabsComponentTest do
  use ExUnit.Case, async: true

  test "tab_select sends event and updates selected_index" do
    socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}, selected_index: 0}}

    {:noreply, socket} =
      Presentation.TabsComponent.handle_event("tab_select", %{"index" => "2"}, socket)

    assert_received {:tabs_selected, 2}
    assert socket.assigns.selected_index == 2
  end
end
