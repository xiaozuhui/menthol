defmodule Presentation.ModuleListener do
  @moduledoc """
  监听 :module_loaded 事件并同步 UI 与路由注册。
  """

  use GenServer

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @impl true
  def init(state) do
    Core.EventBus.subscribe(:module_loaded, "presentation")
    {:ok, state}
  end

  @impl true
  def handle_info({:event, :module_loaded, payload, _metadata}, state) do
    module_name = payload[:app_name] |> to_string()
    web_prefix = payload[:web_prefix]
    ui_components = payload[:ui_components] || []

    if is_binary(web_prefix) do
      Presentation.WebRouter.register_route(module_name, web_prefix, payload[:live_view_module])
    end

    Enum.each(ui_components, &Presentation.UIViewRegistry.register/1)

    {:noreply, state}
  end

  def handle_info(_msg, state), do: {:noreply, state}
end
