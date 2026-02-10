defmodule Presentation.Sidebar do
  @moduledoc false

  use Phoenix.Component

  attr(:routes, :list, default: [])
  attr(:current_path, :string, default: "/")

  def nav(assigns) do
    ~H"""
    <aside class="sidebar">
      <div class="sidebar-brand">ERP Platform</div>
      <nav class="sidebar-nav">
        <a class={nav_class(@current_path == "/")} href="/">控制台</a>
        <a class={nav_class(@current_path == "/modules")} href="/modules">模块管理</a>

        <div class="sidebar-section">应用</div>
        <%= for route <- @routes do %>
          <a class={nav_class(String.starts_with?(@current_path, "/m" <> route.prefix))} href={"/m" <> route.prefix}>
            <span><%= route.app_label %></span>
          </a>
        <% end %>
      </nav>
    </aside>
    """
  end

  defp nav_class(true), do: "sidebar-link active"
  defp nav_class(false), do: "sidebar-link"
end
