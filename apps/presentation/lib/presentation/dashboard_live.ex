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
    <main style="font-family: system-ui; padding: 24px;">
      <h1>ERP Platform</h1>
      <p>已注册模块菜单：</p>
      <ul>
        <%= for component <- Map.get(@grouped, :menu_item, []) do %>
          <%= Presentation.UIComponentRenderer.render_component(component) %>
        <% end %>
      </ul>

      <p style="margin-top:16px;">仪表板卡片：</p>
      <div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(180px, 1fr)); gap:12px;">
        <%= for component <- Map.get(@grouped, :card, []) do %>
          <%= Presentation.UIComponentRenderer.render_component(component) %>
        <% end %>
      </div>

      <p style="margin-top:16px;">表单：</p>
      <div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(240px, 1fr)); gap:12px;">
        <%= for component <- Map.get(@grouped, :form, []) do %>
          <%= Presentation.UIComponentRenderer.render_component(component) %>
        <% end %>
      </div>

      <p style="margin-top:16px;">表格：</p>
      <div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(320px, 1fr)); gap:12px;">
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

      <p style="margin-top:16px;">Tabs：</p>
      <div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(320px, 1fr)); gap:12px;">
        <%= for component <- Map.get(@grouped, :tabs, []) do %>
          <.live_component
            module={Presentation.TabsComponent}
            id={"tabs-" <> to_string(:erlang.phash2(component.title || "tabs"))}
            component={component}
            url_index={@url_tab}
          />
        <% end %>
      </div>

      <p style="margin-top:16px;">已注册模块路由：</p>
      <ul>
        <%= for route <- @routes do %>
          <li>
            <strong><%= route.module %></strong>
            <span style="color:#666">(<%= route.prefix %>)</span>
          </li>
        <% end %>
      </ul>
    </main>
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
