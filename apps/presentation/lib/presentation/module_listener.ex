defmodule Presentation.ModuleListener do
  @moduledoc """
  监听 :module_loaded 事件并同步 UI 与路由注册。
  """

  use GenServer
  require Logger

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @spec refresh_routes() :: :ok
  def refresh_routes do
    GenServer.cast(__MODULE__, :refresh_routes)
  end

  @impl true
  def init(state) do
    Core.EventBus.subscribe(:module_loaded, "presentation")
    Process.send_after(self(), :bootstrap_installed, 500)
    {:ok, state}
  end

  @impl true
  def handle_info({:event, :module_loaded, payload, _metadata}, state) do
    module_name = payload[:app_name] |> to_string()
    web_prefix = payload[:web_prefix]
    app_id = to_string(payload[:app_id] || module_name)
    app_label = to_string(payload[:app_label] || app_id)
    app_order = payload[:app_order] || 1000
    app_visible = Map.get(payload, :app_visible, true)
    ui_components = payload[:ui_components] || []

    case Runtime.ModuleCatalog.get_module(module_name) do
      nil -> :ok
      module_info -> compile_module_code(module_info)
    end

    if is_binary(web_prefix) do
      Presentation.WebRouter.register_route(
        module_name,
        app_id,
        app_label,
        app_order,
        app_visible,
        web_prefix,
        payload[:live_view_module]
      )
    end

    Enum.each(ui_components, &Presentation.UIViewRegistry.register/1)

    {:noreply, state}
  end

  @impl true
  def handle_info(:bootstrap_installed, state) do
    bootstrap_installed_modules()
    {:noreply, state}
  end

  @impl true
  def handle_cast(:refresh_routes, state) do
    bootstrap_installed_modules()
    {:noreply, state}
  end

  def handle_info(_msg, state), do: {:noreply, state}

  defp bootstrap_installed_modules do
    _ = Presentation.WebRouter.reset_routes()
    _ = Presentation.UIViewRegistry.reset()

    installed_names =
      Persistence.ModuleRegistry.list_enabled()
      |> Enum.map(& &1.module_name)

    Enum.each(installed_names, fn module_name ->
      case Runtime.ModuleCatalog.get_module(module_name) do
        nil ->
          Logger.warning("Installed module #{module_name} not found in catalog")

        module_info ->
          compile_module_code(module_info)
          register_route_from_info(module_info)
          register_ui_components_from_info(module_info)
      end
    end)
  end

  defp register_route_from_info(module_info) do
    web_prefix = Map.get(module_info, :web_prefix)

    if is_binary(web_prefix) do
      Presentation.WebRouter.register_route(
        module_info.name,
        module_info.app_id || module_info.name,
        module_info.app_label || module_info.name,
        module_info.app_order || 1000,
        Map.get(module_info, :app_visible, true),
        web_prefix,
        module_info.live_view_module
      )
    end
  end

  defp register_ui_components_from_info(module_info) do
    case Map.get(module_info, :ui_schema_path) do
      nil ->
        :ok

      path ->
        case Core.UIXmlParser.parse_file(path, Map.get(module_info, :ui_schema_version)) do
          {:ok, components} -> Enum.each(components, &Presentation.UIViewRegistry.register/1)
          {:error, error} -> Logger.warning("UI schema parse failed: #{inspect(error)}")
        end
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
