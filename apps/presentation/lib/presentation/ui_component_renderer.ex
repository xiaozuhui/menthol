defmodule Presentation.UIComponentRenderer do
  @moduledoc """
  UI 组件渲染规范（最小实现）。

  支持：
  - menu_item: 菜单项
  - card: 仪表板卡片
  - form: 表单（占位）
  """

  use Phoenix.Component

  @spec render_component(map()) :: Phoenix.LiveView.Rendered.t()
  def render_component(%{type: :menu_item} = component) do
    assigns = %{label: component.label, path: component.path}

    ~H"""
    <li>
      <strong><%= @label %></strong>
      <span style="color:#666">(<%= @path %>)</span>
    </li>
    """
  end

  def render_component(%{type: :card} = component) do
    assigns = %{title: component.title, value: component.value}

    ~H"""
    <div style="border:1px solid #eee; padding:12px; border-radius:8px;">
      <div style="font-size:14px; color:#666"><%= @title %></div>
      <div style="font-size:20px; font-weight:600"><%= @value %></div>
    </div>
    """
  end

  def render_component(%{type: :form} = component) do
    assigns = %{component: component, id: form_id(component)}

    ~H"""
    <.live_component module={Presentation.FormComponent} id={@id} component={@component} />
    """
  end

  def render_component(%{type: :table} = component) do
    assigns = %{component: component, id: table_id(component)}

    ~H"""
    <.live_component module={Presentation.TableComponent} id={@id} component={@component} />
    """
  end

  def render_component(%{type: :tabs} = component) do
    assigns = %{component: component, id: tabs_id(component)}

    ~H"""
    <.live_component module={Presentation.TabsComponent} id={@id} component={@component} />
    """
  end

  def render_component(component) do
    assigns = %{raw: inspect(component)}

    ~H"""
    <pre style="background:#f7f7f7; padding:8px; border-radius:6px;">
    <%= @raw %>
    </pre>
    """
  end

  def input_type("number"), do: "number"
  def input_type("integer"), do: "number"
  def input_type("date"), do: "date"
  def input_type("email"), do: "email"
  def input_type("text"), do: "text"
  def input_type(_), do: "text"

  defp tabs_id(component) do
    (component.title || "tabs")
    |> :erlang.phash2()
    |> Integer.to_string()
  end

  defp table_id(component) do
    (component.title || "table")
    |> :erlang.phash2()
    |> Integer.to_string()
  end

  defp form_id(component) do
    (component.title || "form")
    |> :erlang.phash2()
    |> Integer.to_string()
  end
end
