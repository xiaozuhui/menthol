defmodule Runtime.ModuleAutoLoader do
  @moduledoc """
  启动时加载已安装模块。
  """

  use GenServer
  require Logger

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
    module_names =
      Persistence.ModuleRegistry.list_installed()
      |> Enum.map(& &1.module_name)

    load_installed_in_order(module_names)

    {:noreply, state}
  end

  defp load_installed_in_order(module_names) do
    case Runtime.DependencyResolver.resolve_all(module_names) do
      {:ok, order} ->
        Enum.each(order, fn module_name ->
          _ = Runtime.ModuleInstaller.install(module_name)
        end)

      {:error, {:missing_dependencies, missing}} ->
        Logger.warning("Missing dependencies detected: #{Enum.join(missing, ", ")}")
        installed_set = MapSet.new(module_names)
        {eligible, _skipped} = filter_eligible_modules(module_names, installed_set)

        case Runtime.DependencyResolver.resolve_all(eligible) do
          {:ok, order} ->
            Enum.each(order, fn module_name ->
              _ = Runtime.ModuleInstaller.install(module_name)
            end)

          {:error, reason} ->
            Logger.warning("Dependency resolution failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        Logger.warning("Dependency resolution failed: #{inspect(reason)}")
    end
  end

  defp filter_eligible_modules(module_names, installed_set) do
    {eligible, skipped} =
      Enum.reduce(module_names, {[], []}, fn module_name, {eligible, skipped} ->
        case Runtime.ModuleCatalog.get_module(module_name) do
          nil ->
            Logger.warning("Module spec missing for #{module_name}, skipping")
            {eligible, [module_name | skipped]}

          module_info ->
            missing =
              Enum.reject(module_info.dependencies, fn dep ->
                MapSet.member?(installed_set, dep)
              end)

            if missing == [] do
              {[module_name | eligible], skipped}
            else
              Logger.warning(
                "Module #{module_name} missing dependencies: #{Enum.join(missing, ", ")}, skipping"
              )

              {eligible, [module_name | skipped]}
            end
        end
      end)

    {Enum.reverse(eligible), Enum.reverse(skipped)}
  end
end
