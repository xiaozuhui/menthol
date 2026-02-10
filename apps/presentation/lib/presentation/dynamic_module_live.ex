defmodule Presentation.DynamicModuleLive do
  @moduledoc """
  动态模块占位页面：根据路径前缀查找已注册模块。
  """

  use Phoenix.LiveView
  require Logger

  @impl true
  def mount(params, _session, socket) do
    path = "/" <> Enum.join(Map.get(params, "path", []), "/")
    route = Presentation.WebRouter.resolve_by_prefix(path)
    route = ensure_live_view_loaded(route)
    live_view_ready = live_view_ready(route)
    sidebar_routes = Presentation.WebRouter.list_app_routes()

    components =
      Presentation.UIViewRegistry.list_for_permissions(socket.assigns.permissions || [])

    url_tab = parse_int(Map.get(params, "tab"))
    table_id = Map.get(params, "table")
    sort_by = Map.get(params, "sort_by")
    sort_dir = Map.get(params, "sort_dir")
    page = parse_int(Map.get(params, "page"))

    scoped_components =
      case route do
        %{prefix: prefix} when is_binary(prefix) ->
          Enum.filter(components, fn component ->
            path = Map.get(component, :path, "")
            is_binary(path) and String.starts_with?(path, prefix)
          end)

        _ ->
          []
      end

    context = %{tenant_id: socket.assigns.tenant_id, permissions: socket.assigns.permissions}
    scoped_components = Enum.map(scoped_components, &Map.put(&1, :context, context))
    grouped = Enum.group_by(scoped_components, &Map.get(&1, :type, :unknown))

    {:ok,
     assign(socket,
       path: path,
       route: route,
       components: scoped_components,
       grouped: grouped,
       sidebar_routes: sidebar_routes,
       live_view_ready: live_view_ready,
       url_tab: url_tab,
       table_id: table_id,
       sort_by: sort_by,
       sort_dir: sort_dir,
       page: page,
       lv_socket: socket
     )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="app-layout">
      <Presentation.Sidebar.nav routes={@sidebar_routes} current_path={"/m" <> @path} />

      <main class="app-shell">
        <h1>模块占位页</h1>
        <p>访问路径：<%= @path %></p>

      <%= if @route do %>
        <p>命中模块：<strong><%= @route.module %></strong></p>
        <p>模块前缀：<strong><%= @route.prefix %></strong></p>
        <%= if @route.live_view_module do %>
          <%= if @live_view_ready do %>
            <div style="margin-top:12px;">
              <%= Phoenix.Component.live_render(
                @lv_socket,
                @route.live_view_module,
                id: "mod-" <> @route.module
              ) %>
            </div>
          <% else %>
            <p style="color:#666;">模块 LiveView 未加载或不可用。</p>
          <% end %>
        <% else %>
          <p style="color:#666;">这里后续可渲染该模块的 LiveView/Controller。</p>
        <% end %>

        <div style="margin-top:16px;">
          <p>模块菜单：</p>
          <ul>
            <%= for component <- Map.get(@grouped, :menu_item, []) do %>
              <%= Presentation.UIComponentRenderer.render_component(component) %>
            <% end %>
          </ul>

          <p style="margin-top:16px;">模块卡片：</p>
          <div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(180px, 1fr)); gap:12px;">
            <%= for component <- Map.get(@grouped, :card, []) do %>
              <%= Presentation.UIComponentRenderer.render_component(component) %>
            <% end %>
          </div>

          <p style="margin-top:16px;">模块表单：</p>
          <div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(240px, 1fr)); gap:12px;">
            <%= for component <- Map.get(@grouped, :form, []) do %>
              <%= Presentation.UIComponentRenderer.render_component(component) %>
            <% end %>
          </div>

          <p style="margin-top:16px;">模块表格：</p>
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

          <p style="margin-top:16px;">模块 Tabs：</p>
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
        </div>
      <% else %>
        <p style="color:#a00;">未找到匹配模块，请检查模块是否已加载。</p>
      <% end %>
      </main>
    </div>
    """
  end

  @impl true
  def handle_info({:tabs_selected, index}, socket) do
    params = build_query(%{tab: index}, socket.assigns)
    {:noreply, push_patch(socket, to: "/m" <> socket.assigns.path <> params)}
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
    {:noreply, push_patch(socket, to: "/m" <> socket.assigns.path <> params)}
  end

  @impl true
  def handle_info({:table_page, table_id, page}, socket) do
    params = build_query(%{table: table_id, page: page}, socket.assigns)
    {:noreply, push_patch(socket, to: "/m" <> socket.assigns.path <> params)}
  end

  @impl true
  def handle_info({:event, :module_loaded, _payload, _metadata}, socket) do
    route = Presentation.WebRouter.resolve_by_prefix(socket.assigns.path)
    route = ensure_live_view_loaded(route)
    live_view_ready = live_view_ready(route)

    components =
      Presentation.UIViewRegistry.list_for_permissions(socket.assigns.permissions || [])

    scoped_components =
      case route do
        %{prefix: prefix} when is_binary(prefix) ->
          Enum.filter(components, fn component ->
            path = Map.get(component, :path, "")
            is_binary(path) and String.starts_with?(path, prefix)
          end)

        _ ->
          []
      end

    context = %{tenant_id: socket.assigns.tenant_id, permissions: socket.assigns.permissions}
    scoped_components = Enum.map(scoped_components, &Map.put(&1, :context, context))
    grouped = Enum.group_by(scoped_components, &Map.get(&1, :type, :unknown))

    {:noreply,
     assign(socket,
       route: route,
       components: scoped_components,
       grouped: grouped,
       sidebar_routes: Presentation.WebRouter.list_app_routes(),
       live_view_ready: live_view_ready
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

  defp parse_int(nil), do: nil

  defp parse_int(value) when is_binary(value) do
    case Integer.parse(value) do
      {int, _} -> int
      :error -> nil
    end
  end

  defp live_view_available?(module) when is_atom(module) do
    Code.ensure_loaded?(module) and function_exported?(module, :__live__, 0)
  end

  defp live_view_ready(nil), do: false

  defp live_view_ready(route) do
    case route.live_view_module do
      module when is_atom(module) -> live_view_available?(module)
      _ -> false
    end
  end

  defp ensure_live_view_loaded(nil), do: nil

  defp ensure_live_view_loaded(route) do
    case route.live_view_module do
      module when is_atom(module) ->
        if live_view_available?(module) do
          route
        else
          case Runtime.ModuleCatalog.get_module(route.module) do
            nil ->
              route

            module_info ->
              _ = compile_module_code(module_info)
              route
          end
        end

      _ ->
        route
    end
  end

  defp compile_module_code(module_info) do
    lib_path = Path.join(module_info.root_path, "lib")

    if File.dir?(lib_path) do
      lib_path
      |> Path.join("**/*.ex")
      |> Path.wildcard()
      |> Enum.each(fn file ->
        try do
          Code.require_file(file)
        rescue
          error -> Logger.warning("Module compile failed: #{file}: #{inspect(error)}")
        end
      end)
    end

    :ok
  end
end
