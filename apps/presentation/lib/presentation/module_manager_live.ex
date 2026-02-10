defmodule Presentation.ModuleManagerLive do
  @moduledoc """
  模块管理页：发现、安装模块。
  """

  use Phoenix.LiveView

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign_modal_defaults()
      |> assign_modules()
      |> assign_sidebar()

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="app-layout">
      <Presentation.Sidebar.nav routes={@sidebar_routes} current_path="/modules" />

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
            <th>来源</th>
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
              <td>
                <span class="badge"><%= source_label(module.source) %></span>
              </td>
              <td class="muted"><%= module.summary %></td>
              <td>
                <span class={status_badge_class(module)}>
                  <%= status_label_text(module) %>
                </span>
              </td>
              <td>
                <%= if module.installed do %>
                  <button
                    phx-click="toggle_enabled"
                    phx-value-name={module.name}
                    phx-value-action={if module.enabled, do: "disable", else: "enable"}
                    class="btn ghost"
                  >
                    <%= if module.enabled, do: "停用", else: "启用" %>
                  </button>
                  <button
                    phx-click="prepare_uninstall"
                    phx-value-name={module.name}
                    class="btn danger"
                  >
                    卸载
                  </button>
                <% else %>
                  <button
                    phx-click="prepare_install"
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

      <%= if @modal_open? do %>
        <div class="modal-backdrop" phx-click="close_modal">
          <div class="modal-card" phx-click-stop>
            <header class="modal-header">
              <div>
                <p class="eyebrow"><%= modal_title(@modal_kind) %></p>
                <h2><%= @modal_module %></h2>
              </div>
              <button class="btn ghost" phx-click="close_modal">关闭</button>
            </header>

            <%= if @modal_kind == :install do %>
              <p class="muted">
                依赖数量：<%= @dependency_counts.total %> ，已安装：
                <%= @dependency_counts.installed %> ，未安装：
                <%= @dependency_counts.pending %>
              </p>
            <% end %>

            <%= if @modal_error do %>
              <p class="badge danger"><%= @modal_error %></p>
            <% end %>

            <%= if @modal_kind == :install do %>
              <ol class="dep-list">
                <%= for item <- @dependency_items do %>
                  <li class="dep-item">
                    <span><%= item.name %></span>
                    <span class={status_class(item.status)}><%= status_label(item.status) %></span>
                  </li>
                <% end %>
              </ol>

              <%= if @can_install do %>
                <p class="muted">将按依赖顺序自动安装并执行迁移。</p>
              <% end %>
            <% else %>
              <p class="muted">
                卸载会执行模块回退迁移并标记为未安装。
                依赖此模块的数量：<%= @uninstall_counts.total %>，已安装：
                <%= @uninstall_counts.installed %>。
              </p>

              <%= if @uninstall_order != [] do %>
                <ol class="dep-list">
                  <%= for item <- @uninstall_order do %>
                    <li class="dep-item">
                      <span><%= item.name %></span>
                      <span class={status_class(item.status)}><%= status_label(item.status) %></span>
                    </li>
                  <% end %>
                </ol>
                <p class="muted">将按依赖反向顺序卸载。</p>
              <% else %>
                <p class="muted">暂无卸载顺序可用。</p>
              <% end %>

              <%= if @requires_uninstall_confirm do %>
                <label class="confirm-row">
                  <input
                    type="checkbox"
                    phx-click="toggle_uninstall_confirm"
                    checked={@uninstall_confirmed}
                  />
                  <span>我已知晓依赖方将被先卸载</span>
                </label>
              <% end %>
            <% end %>

            <div class="modal-actions">
              <button class="btn ghost" phx-click="close_modal">取消</button>
              <%= if @modal_kind == :install do %>
                <button
                  class="btn primary"
                  phx-click="confirm_install"
                  disabled={!@can_install}
                >
                  按顺序安装
                </button>
              <% else %>
                <button
                  class="btn danger"
                  phx-click="confirm_uninstall"
                  disabled={!@can_uninstall or not allow_uninstall?(assigns)}
                >
                  确认卸载
                </button>
              <% end %>
            </div>
          </div>
        </div>
      <% end %>

      <%= if @disable_modal_open? do %>
        <div class="modal-backdrop" phx-click="close_disable_modal">
          <div class="modal-card" phx-click-stop>
            <header class="modal-header">
              <div>
                <p class="eyebrow">无法停用</p>
                <h2><%= @disable_target %></h2>
              </div>
              <button class="btn ghost" phx-click="close_disable_modal">关闭</button>
            </header>

            <p class="muted">以下模块仍依赖该模块，请先停用或卸载它们：</p>

            <ol class="dep-list">
              <%= for item <- @disable_dependents do %>
                <li class="dep-item">
                  <span><%= item %></span>
                  <span class="badge warning">已启用</span>
                </li>
              <% end %>
            </ol>

            <div class="modal-actions">
              <button class="btn ghost" phx-click="close_disable_modal">知道了</button>
            </div>
          </div>
        </div>
      <% end %>
      </main>
    </div>
    """
  end

  @impl true
  def handle_event("prepare_install", %{"name" => name}, socket) do
    {preview, counts, can_install, error} = build_dependency_preview(name)

    socket =
      socket
      |> assign(
        modal_open?: true,
        modal_kind: :install,
        modal_module: name,
        dependency_items: preview,
        dependency_counts: counts,
        can_install: can_install,
        modal_error: error
      )

    {:noreply, socket}
  end

  def handle_event("prepare_uninstall", %{"name" => name}, socket) do
    {order, counts, can_uninstall, error, requires_confirm} = build_uninstall_preview(name)

    socket =
      socket
      |> assign(
        modal_open?: true,
        modal_kind: :uninstall,
        modal_module: name,
        uninstall_order: order,
        uninstall_counts: counts,
        can_uninstall: can_uninstall,
        uninstall_confirmed: false,
        requires_uninstall_confirm: requires_confirm,
        modal_error: nil
      )

    socket =
      if error do
        assign(socket, modal_error: error)
      else
        socket
      end

    {:noreply, socket}
  end

  def handle_event("confirm_install", _params, socket) do
    if socket.assigns.can_install do
      module_name = socket.assigns.modal_module

      case Runtime.ModuleInstaller.install(module_name) do
        :ok ->
          socket =
            socket
            |> assign_modal_defaults()
            |> assign_modules()
            |> assign_sidebar()

          {:noreply, socket}

        {:error, reason} ->
          {:noreply, assign(socket, modal_error: format_install_error(reason))}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_event("confirm_uninstall", _params, socket) do
    if socket.assigns.can_uninstall and allow_uninstall?(socket.assigns) do
      module_name = socket.assigns.modal_module

      case Runtime.ModuleInstaller.uninstall(module_name) do
        :ok ->
          socket =
            socket
            |> assign_modal_defaults()
            |> assign_modules()
            |> assign_sidebar()

          {:noreply, socket}

        {:error, reason} ->
          {:noreply, assign(socket, modal_error: format_uninstall_error(reason))}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_event("toggle_enabled", %{"name" => name, "action" => "enable"}, socket) do
    socket =
      case Runtime.ModuleInstaller.enable(name) do
        :ok ->
          socket
          |> assign_modules()
          |> assign_sidebar()

        {:error, reason} ->
          put_flash(socket, :error, "模块启用失败：#{inspect(reason)}")
      end

    {:noreply, socket}
  end

  def handle_event("toggle_enabled", %{"name" => name, "action" => "disable"}, socket) do
    dependents = disable_dependents(name)

    socket =
      if dependents == [] do
        case Runtime.ModuleInstaller.disable(name) do
          :ok ->
            socket
            |> assign_modules()
            |> assign_sidebar()

          {:error, reason} ->
            put_flash(socket, :error, "模块停用失败：#{inspect(reason)}")
        end
      else
        assign(socket,
          disable_modal_open?: true,
          disable_target: name,
          disable_dependents: dependents
        )
      end

    {:noreply, socket}
  end

  def handle_event("toggle_enabled", _params, socket), do: {:noreply, socket}

  def handle_event("close_disable_modal", _params, socket) do
    {:noreply,
     assign(socket, disable_modal_open?: false, disable_target: nil, disable_dependents: [])}
  end

  def handle_event("toggle_uninstall_confirm", _params, socket) do
    {:noreply, assign(socket, uninstall_confirmed: !socket.assigns.uninstall_confirmed)}
  end

  def handle_event("close_modal", _params, socket) do
    {:noreply, assign_modal_defaults(socket)}
  end

  @impl true
  def handle_info({:event, :module_loaded, _payload, _metadata}, socket) do
    {:noreply, socket |> assign_modules() |> assign_sidebar()}
  end

  defp assign_modules(socket) do
    modules = Runtime.ModuleCatalog.list_modules()
    installed = Runtime.ModuleInstaller.list_installed()

    installed_map =
      Enum.reduce(installed, %{}, fn record, acc ->
        Map.put(acc, record.module_name, record)
      end)

    modules =
      Enum.map(modules, fn module ->
        case Map.get(installed_map, module.name) do
          nil ->
            Map.merge(module, %{installed: false, enabled: false})

          record ->
            Map.merge(module, %{installed: true, enabled: record.enabled})
        end
      end)

    assign(socket, modules: modules)
  end

  defp disable_dependents(name) do
    enabled_names = Runtime.ModuleInstaller.list_enabled() |> Enum.map(& &1.module_name)

    Runtime.ModuleCatalog.list_modules()
    |> Enum.filter(fn module ->
      module.name != name and module.dependencies != [] and name in module.dependencies
    end)
    |> Enum.map(& &1.name)
    |> Enum.filter(&(&1 in enabled_names))
  end

  defp assign_sidebar(socket) do
    _ = Presentation.ModuleListener.refresh_routes()
    assign(socket, sidebar_routes: Presentation.WebRouter.list_app_routes())
  end

  defp assign_modal_defaults(socket) do
    assign(socket,
      modal_open?: false,
      modal_kind: nil,
      modal_module: nil,
      dependency_items: [],
      dependency_counts: %{total: 0, installed: 0, pending: 0},
      uninstall_order: [],
      uninstall_counts: %{total: 0, installed: 0},
      uninstall_confirmed: false,
      requires_uninstall_confirm: false,
      disable_modal_open?: false,
      disable_target: nil,
      disable_dependents: [],
      disable_modal_open?: false,
      disable_target: nil,
      disable_dependents: [],
      can_install: false,
      can_uninstall: false,
      modal_error: nil
    )
  end

  defp build_dependency_preview(name) do
    installed = Runtime.ModuleInstaller.list_installed()
    installed_set = MapSet.new(Enum.map(installed, & &1.module_name))

    case Runtime.DependencyResolver.preview(name) do
      {:ok, order, missing} ->
        missing_set = MapSet.new(missing)
        deps = Enum.reject(order, &(&1 == name))
        installed_count = Enum.count(deps, &MapSet.member?(installed_set, &1))

        pending_count =
          Enum.count(deps, fn dep ->
            not MapSet.member?(installed_set, dep) and not MapSet.member?(missing_set, dep)
          end)

        items =
          Enum.map(order, fn module_name ->
            status =
              cond do
                module_name == name -> :target
                MapSet.member?(missing_set, module_name) -> :missing
                MapSet.member?(installed_set, module_name) -> :installed
                true -> :pending
              end

            %{name: module_name, status: status}
          end)

        can_install = MapSet.size(missing_set) == 0
        error = if can_install, do: nil, else: "存在缺失依赖，无法安装"

        {items, %{total: length(deps), installed: installed_count, pending: pending_count},
         can_install, error}

      {:error, reason} ->
        {[], %{total: 0, installed: 0, pending: 0}, false, "依赖解析失败：#{inspect(reason)}"}
    end
  end

  defp build_uninstall_preview(name) do
    modules = Runtime.ModuleCatalog.list_modules()
    installed = Runtime.ModuleInstaller.list_installed()
    installed_set = MapSet.new(Enum.map(installed, & &1.module_name))

    case Runtime.DependencyResolver.uninstall_order(name, MapSet.to_list(installed_set)) do
      {:ok, order} ->
        dependents =
          Enum.filter(modules, fn module ->
            module.name != name and Enum.member?(module.dependencies, name)
          end)

        items =
          Enum.map(order, fn module_name ->
            status =
              cond do
                module_name == name -> :target
                MapSet.member?(installed_set, module_name) -> :installed
                true -> :pending
              end

            %{name: module_name, status: status}
          end)

        installed_count =
          Enum.count(dependents, fn module -> MapSet.member?(installed_set, module.name) end)

        requires_confirm = installed_count > 0

        {items, %{total: length(dependents), installed: installed_count}, true, nil,
         requires_confirm}

      {:error, :module_not_installed} ->
        {[], %{total: 0, installed: 0}, false, "模块未安装", false}

      {:error, reason} ->
        {[], %{total: 0, installed: 0}, false, "卸载顺序计算失败：#{inspect(reason)}", false}
    end
  end

  defp allow_uninstall?(assigns) do
    if Map.get(assigns, :requires_uninstall_confirm, false) do
      Map.get(assigns, :uninstall_confirmed, false)
    else
      true
    end
  end

  defp status_class(:installed), do: "badge success"
  defp status_class(:pending), do: "badge"
  defp status_class(:missing), do: "badge danger"
  defp status_class(:target), do: "badge"

  defp status_badge_class(%{installed: true, enabled: true}), do: "badge success"
  defp status_badge_class(%{installed: true}), do: "badge warning"
  defp status_badge_class(_), do: "badge"

  defp status_label(:installed), do: "已安装"
  defp status_label(:pending), do: "待安装"
  defp status_label(:missing), do: "缺失"
  defp status_label(:target), do: "目标模块"

  defp status_label_text(%{installed: true, enabled: true}), do: "已启用"
  defp status_label_text(%{installed: true}), do: "已停用"
  defp status_label_text(_), do: "未安装"

  defp source_label(:system), do: "system"
  defp source_label(:custom), do: "custom"
  defp source_label(_), do: "legacy"

  defp modal_title(:install), do: "依赖预览"
  defp modal_title(:uninstall), do: "确认卸载"
  defp modal_title(_), do: "操作确认"

  defp format_install_error({:missing_dependencies, missing}) do
    "缺少依赖：#{Enum.join(missing, ", ")}"
  end

  defp format_install_error({:non_rollbackable_migrations, modules}) do
    "以下迁移缺少 down/0：#{format_modules(modules)}"
  end

  defp format_install_error(reason), do: "安装失败：#{inspect(reason)}"

  defp format_uninstall_error({:non_rollbackable_migrations, modules}) do
    "以下迁移缺少 down/0：#{format_modules(modules)}"
  end

  defp format_uninstall_error(reason), do: "卸载失败：#{inspect(reason)}"

  defp format_modules(modules) do
    modules
    |> Enum.map(&inspect/1)
    |> Enum.join(", ")
  end
end
