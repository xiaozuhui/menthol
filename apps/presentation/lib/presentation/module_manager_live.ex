defmodule Presentation.ModuleManagerLive do
  @moduledoc """
  模块管理页：发现、安装模块。
  """

  use Phoenix.LiveView

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign_modules(socket)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <main class="app-shell">
      <header class="dashboard-hero compact">
        <div>
          <p class="eyebrow">模块中心</p>
          <h1>模块管理</h1>
          <p class="subtitle">扫描 modules/ 下的 module.toml，点击安装即可生效。</p>
        </div>
        <div class="hero-actions">
          <a class="btn ghost" href="/">返回仪表板</a>
        </div>
      </header>

      <section class="panel">
        <div class="panel-header">
          <h2>模块列表</h2>
          <span class="badge">Modules</span>
        </div>
        <table class="table">
        <thead>
          <tr>
            <th>模块</th>
            <th>版本</th>
            <th>简介</th>
            <th>状态</th>
            <th>操作</th>
          </tr>
        </thead>
        <tbody>
          <%= for module <- @modules do %>
            <tr>
              <td><strong><%= module.name %></strong></td>
              <td><%= module.version %></td>
              <td class="muted"><%= module.summary %></td>
              <td>
                <span class={if module.installed, do: "badge success", else: "badge"}>
                  <%= if module.installed, do: "已安装", else: "未安装" %>
                </span>
              </td>
              <td>
                <%= if module.installed do %>
                  <span class="muted">—</span>
                <% else %>
                  <button
                    phx-click="install"
                    phx-value-name={module.name}
                    class="btn primary"
                  >
                    安装
                  </button>
                <% end %>
              </td>
            </tr>
          <% end %>
        </tbody>
        </table>
      </section>
    </main>
    """
  end

  @impl true
  def handle_event("install", %{"name" => name}, socket) do
    _ = Runtime.ModuleInstaller.install(name)
    {:noreply, assign_modules(socket)}
  end

  defp assign_modules(socket) do
    modules = Runtime.ModuleCatalog.list_modules()
    installed = Runtime.ModuleInstaller.list_installed()

    installed_names = MapSet.new(Enum.map(installed, & &1.module_name))

    modules =
      Enum.map(modules, fn module ->
        Map.put(module, :installed, MapSet.member?(installed_names, module.name))
      end)

    assign(socket, modules: modules)
  end
end
