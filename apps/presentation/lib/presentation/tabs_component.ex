defmodule Presentation.TabsComponent do
  @moduledoc """
  Tabs 组件（支持点击切换）。
  """

  use Phoenix.LiveComponent

  @impl true
  def update(%{component: component} = assigns, socket) do
    default_index = Map.get(component, :default_index, 0) || 0
    url_index = Map.get(assigns, :url_index)
    selected = if is_integer(url_index), do: url_index, else: default_index

    socket =
      socket
      |> assign(assigns)
      |> assign_new(:selected_index, fn -> selected end)

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div style="border:1px solid #eee; padding:12px; border-radius:8px;">
      <div style="font-weight:600; margin-bottom:8px;"><%= @component.title %></div>
      <div style="display:flex; gap:8px; flex-wrap: wrap;">
        <%= for {tab, index} <- Enum.with_index(@component.tabs || []) do %>
          <button
            phx-click="tab_select"
            phx-target={@myself}
            phx-value-index={index}
            style={tab_style(index == @selected_index)}
          >
            <%= tab.title %>
          </button>
        <% end %>
      </div>

      <div style="margin-top:8px;">
        <%= for {tab, index} <- Enum.with_index(@component.tabs || []) do %>
          <%= if index == @selected_index do %>
            <div style="border:1px dashed #ddd; padding:8px; border-radius:6px;">
              <div style="font-size:12px; font-weight:600; color:#444"><%= tab.title %></div>
              <div style="margin-top:6px; display:grid; gap:6px;">
                <%= for field <- tab.fields || [] do %>
                  <label style="display:grid; gap:4px;">
                    <span style="font-size:12px; color:#666"><%= Map.get(field, :name) %></span>
                    <input
                      type={Presentation.UIComponentRenderer.input_type(Map.get(field, :type, "text"))}
                      placeholder={Map.get(field, :type, "text")}
                      style="padding:6px 8px; border:1px solid #ddd; border-radius:6px;"
                    />
                  </label>
                <% end %>
              </div>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  @impl true
  def handle_event("tab_select", %{"index" => index}, socket) do
    index = String.to_integer(index)
    send(self(), {:tabs_selected, index})
    {:noreply, assign(socket, :selected_index, index)}
  end

  defp tab_style(true),
    do:
      "padding:4px 8px; background:#2563eb; color:#fff; border-radius:6px; border:none; cursor:pointer;"

  defp tab_style(false),
    do: "padding:4px 8px; background:#f2f2f2; border-radius:6px; border:none; cursor:pointer;"
end
