defmodule Presentation.FormComponent do
  @moduledoc """
  表单组件：支持数据绑定与提交事件。
  """

  use Phoenix.LiveComponent

  @impl true
  def update(%{component: component} = assigns, socket) do
    fields = component.fields || []

    data =
      fields
      |> Enum.reduce(%{}, fn field, acc ->
        Map.put(acc, Map.get(field, :name), "")
      end)

    socket =
      socket
      |> assign(assigns)
      |> assign_new(:data, fn -> data end)

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    assigns =
      assign(
        assigns,
        :sections,
        Presentation.UILayoutParser.group_fields_by_section(assigns.component.fields || [])
      )

    ~H"""
    <div style="border:1px dashed #ccc; padding:12px; border-radius:8px;">
      <div style="font-weight:600"><%= @component.title %></div>
      <form phx-submit="form_submit" phx-target={@myself} style="margin-top:8px; display:grid; gap:12px;">
        <%= for section <- @sections do %>
          <div>
            <div style="font-size:12px; font-weight:600; color:#444;"><%= section.title %></div>
            <div style="margin-top:6px; display:grid; gap:8px;">
              <%= for field <- section.fields do %>
                <label style="display:grid; gap:4px;">
                  <span style="font-size:12px; color:#666"><%= Map.get(field, :name) %></span>
                  <input
                    name={"fields[" <> Map.get(field, :name) <> "]"}
                    type={Presentation.UIComponentRenderer.input_type(Map.get(field, :type, "text"))}
                    placeholder={Map.get(field, :type, "text")}
                    value={Map.get(@data, Map.get(field, :name))}
                    style="padding:6px 8px; border:1px solid #ddd; border-radius:6px;"
                  />
                </label>
              <% end %>
            </div>
          </div>
        <% end %>
        <button type="submit" style="padding:6px 12px; border:1px solid #ddd; border-radius:6px; width:120px;">提交</button>
      </form>
    </div>
    """
  end

  @impl true
  def handle_event("form_submit", %{"fields" => fields}, socket) do
    action = Map.get(socket.assigns.component, :action)
    context = Map.get(socket.assigns.component, :context, %{})
    send(self(), {:form_submit, action, fields, context})
    {:noreply, assign(socket, :data, fields)}
  end
end
