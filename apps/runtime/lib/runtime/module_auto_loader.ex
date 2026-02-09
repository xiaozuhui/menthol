defmodule Runtime.ModuleAutoLoader do
  @moduledoc """
  启动时加载已安装模块。
  """

  use GenServer

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @impl true
  def init(state) do
    Process.send_after(self(), :load_installed, 0)
    {:ok, state}
  end

  @impl true
  def handle_info(:load_installed, state) do
    Persistence.ModuleRegistry.list_installed()
    |> Enum.each(fn record ->
      _ = Runtime.ModuleInstaller.install(record.module_name)
    end)

    {:noreply, state}
  end
end
