defmodule Presentation.DashboardLive do
  @moduledoc """
  简单的首页面板，展示动态注册的菜单项。
  """

  use Phoenix.LiveView

  @impl true
  def mount(params, _session, socket) do
    components =
      Presentation.UIViewRegistry.list_for_permissions(socket.assigns.permissions || [])

    routes = Presentation.WebRouter.list_routes()
    sidebar_routes = Presentation.WebRouter.list_app_routes()
    url_tab = parse_int(Map.get(params, "tab"))
    table_id = Map.get(params, "table")
    sort_by = Map.get(params, "sort_by")
    sort_dir = Map.get(params, "sort_dir")
    page = parse_int(Map.get(params, "page"))
    context = %{tenant_id: socket.assigns.tenant_id, permissions: socket.assigns.permissions}
    components = Enum.map(components, &Map.put(&1, :context, context))
    grouped = group_by_type(components)

    {:ok,
     assign(socket,
       components: components,
       grouped: grouped,
       routes: routes,
       sidebar_routes: sidebar_routes,
       url_tab: url_tab,
       table_id: table_id,
       sort_by: sort_by,
       sort_dir: sort_dir,
       page: page
     )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="app-layout">
      <Presentation.Sidebar.nav routes={@sidebar_routes} current_path="/" />

      <main class="app-shell">
        <header class="dashboard-hero">
          <div>
            <p class="eyebrow">ERP 控制台</p>
            <h1>ERP Platform</h1>
            <p class="subtitle">统一管理模块、权限与业务数据的低代码平台。</p>
          </div>
          <div class="hero-actions">
            <a class="btn primary" href="/modules">模块管理</a>
          </div>
        </header>

      <section class="stat-grid">
        <div class="stat-card">
          <p class="stat-label">已注册菜单</p>
          <p class="stat-value"><%= length(Map.get(@grouped, :menu_item, [])) %></p>
          <p class="stat-meta">来自已安装模块</p>
        </div>
        <div class="stat-card">
          <p class="stat-label">模块路由</p>
          <p class="stat-value"><%= length(@sidebar_routes || []) %></p>
          <p class="stat-meta">动态挂载可扩展</p>
        </div>
        <div class="stat-card">
          <p class="stat-label">仪表板组件</p>
          <p class="stat-value"><%= length(@components || []) %></p>
          <p class="stat-meta">可配置 UI XML</p>
        </div>
      </section>

      <section class="panel">
        <div class="panel-header">
          <h2>已注册模块菜单</h2>
          <span class="badge">Menu</span>
        </div>
        <ul class="menu-list">
        <%= for component <- Map.get(@grouped, :menu_item, []) do %>
          <%= Presentation.UIComponentRenderer.render_component(component) %>
        <% end %>
        </ul>
      </section>

      <section class="panel">
        <div class="panel-header">
          <h2>仪表板卡片</h2>
          <span class="badge">Cards</span>
        </div>
        <div class="card-grid">
        <%= for component <- Map.get(@grouped, :card, []) do %>
          <%= Presentation.UIComponentRenderer.render_component(component) %>
        <% end %>
        </div>
      </section>

      <section class="panel">
        <div class="panel-header">
          <h2>表单</h2>
          <span class="badge">Forms</span>
        </div>
        <div class="card-grid">
        <%= for component <- Map.get(@grouped, :form, []) do %>
          <%= Presentation.UIComponentRenderer.render_component(component) %>
        <% end %>
        </div>
      </section>

      <section class="panel">
        <div class="panel-header">
          <h2>表格</h2>
          <span class="badge">Tables</span>
        </div>
        <div class="table-grid">
        <%= for component <- Map.get(@grouped, :table, []) do %>
          <% table_id = to_string(:erlang.phash2(component.title || "table")) %>
          <.live_component
            module={Presentation.TableComponent}
            id={"table-" <> table_id}
            component={component}
            table_id={table_id}
            url_sort_by={if @table_id == table_id, do: @sort_by, else: nil}
            url_sort_dir={if @table_id == table_id, do: @sort_dir, else: nil}
            url_page={if @table_id == table_id, do: @page, else: nil}
          />
        <% end %>
        </div>
      </section>

      <section class="panel">
        <div class="panel-header">
          <h2>Tabs</h2>
          <span class="badge">Tabs</span>
        </div>
        <div class="table-grid">
        <%= for component <- Map.get(@grouped, :tabs, []) do %>
          <.live_component
            module={Presentation.TabsComponent}
            id={"tabs-" <> to_string(:erlang.phash2(component.title || "tabs"))}
            component={component}
            url_index={@url_tab}
          />
        <% end %>
        </div>
      </section>

      <section class="panel">
        <div class="panel-header">
          <h2>已注册模块路由</h2>
          <span class="badge">Routes</span>
        </div>
        <ul class="route-list">
        <%= for route <- @routes do %>
          <li>
            <strong><%= route.module %></strong>
            <span class="muted">(<%= route.prefix %>)</span>
          </li>
        <% end %>
        </ul>
      </section>
      </main>
    </div>
    """
  end

  defp group_by_type(components) do
    Enum.group_by(components, &Map.get(&1, :type, :unknown))
  end

  defp parse_int(nil), do: nil

  defp parse_int(value) when is_binary(value) do
    case Integer.parse(value) do
      {int, _} -> int
      :error -> nil
    end
  end

  @impl true
  def handle_info({:tabs_selected, index}, socket) do
    {:noreply, push_patch(socket, to: "/" <> build_query(%{tab: index}, socket.assigns))}
  end

  @impl true
  def handle_info({:form_submit, action, fields, _context}, socket) do
    context = %{tenant_id: socket.assigns.tenant_id, permissions: socket.assigns.permissions}
    _ = Core.ActionRegistry.execute(action, fields, context)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:table_sort, table_id, sort_by, sort_dir}, socket) do
    params = build_query(%{table: table_id, sort_by: sort_by, sort_dir: sort_dir}, socket.assigns)
    {:noreply, push_patch(socket, to: "/" <> params)}
  end

  @impl true
  def handle_info({:table_page, table_id, page}, socket) do
    params = build_query(%{table: table_id, page: page}, socket.assigns)
    {:noreply, push_patch(socket, to: "/" <> params)}
  end

  @impl true
  def handle_info({:event, :module_loaded, _payload, _metadata}, socket) do
    components =
      Presentation.UIViewRegistry.list_for_permissions(socket.assigns.permissions || [])

    routes = Presentation.WebRouter.list_routes()
    sidebar_routes = Presentation.WebRouter.list_app_routes()
    context = %{tenant_id: socket.assigns.tenant_id, permissions: socket.assigns.permissions}
    components = Enum.map(components, &Map.put(&1, :context, context))
    grouped = group_by_type(components)

    {:noreply,
     assign(socket,
       components: components,
       grouped: grouped,
       routes: routes,
       sidebar_routes: sidebar_routes
     )}
  end

  defp build_query(new, assigns) do
    tab = Map.get(new, :tab, assigns.url_tab)
    table = Map.get(new, :table, assigns.table_id)
    sort_by = Map.get(new, :sort_by, assigns.sort_by)
    sort_dir = Map.get(new, :sort_dir, assigns.sort_dir)
    page = Map.get(new, :page, assigns.page)

    params =
      []
      |> add_param("tab", tab)
      |> add_param("table", table)
      |> add_param("sort_by", sort_by)
      |> add_param("sort_dir", sort_dir)
      |> add_param("page", page)

    case params do
      [] -> ""
      _ -> "?" <> Enum.join(params, "&")
    end
  end

  defp add_param(list, _key, nil), do: list
  defp add_param(list, key, value), do: list ++ ["#{key}=#{value}"]
end
