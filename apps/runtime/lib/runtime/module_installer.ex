defmodule Runtime.ModuleInstaller do
  @moduledoc """
  模块安装器：读取模块信息、注册模块并落库。
  """

  @spec install(String.t()) :: :ok | {:error, term()}
  def install(name) when is_binary(name) do
    with :ok <- Runtime.DependencyResolver.validate(name),
         {:ok, load_order} <- Runtime.DependencyResolver.resolve(name),
         :ok <- install_dependencies_in_order(load_order) do
      :ok
    else
      {:error, reason} ->
        log_error("Module install failed for #{name}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @spec uninstall(String.t()) :: :ok | {:error, term()}
  def uninstall(name) when is_binary(name) do
    installed_names = list_installed() |> Enum.map(& &1.module_name)

    with {:ok, order} <- Runtime.DependencyResolver.uninstall_order(name, installed_names),
         :ok <- uninstall_dependencies_in_order(order) do
      :ok
    else
      {:error, :module_not_installed} ->
        log_error("Module uninstall failed for #{name}: not installed")
        {:error, :module_not_installed}

      {:error, reason} ->
        log_error("Module uninstall failed for #{name}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @spec list_installed() :: [Persistence.ModuleRegistry.t()]
  def list_installed do
    Persistence.ModuleRegistry.list_installed()
  end

  @spec list_enabled() :: [Persistence.ModuleRegistry.t()]
  def list_enabled do
    Persistence.ModuleRegistry.list_enabled()
  end

  @spec enable(String.t()) :: :ok | {:error, term()}
  def enable(name) when is_binary(name) do
    case Persistence.ModuleRegistry.enable(name) do
      {:ok, _record} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @spec disable(String.t()) :: :ok | {:error, term()}
  def disable(name) when is_binary(name) do
    enabled_names = list_enabled() |> Enum.map(& &1.module_name)

    dependents =
      Runtime.ModuleCatalog.list_modules()
      |> Enum.filter(fn module ->
        module.name != name and module.dependencies != [] and name in module.dependencies
      end)
      |> Enum.map(& &1.name)
      |> Enum.filter(&(&1 in enabled_names))

    if dependents == [] do
      case Persistence.ModuleRegistry.disable(name) do
        {:ok, _record} -> :ok
        {:error, reason} -> {:error, reason}
      end
    else
      {:error, {:dependent_modules, dependents}}
    end
  end

  defp install_dependencies_in_order(load_order) when is_list(load_order) do
    load_order_index = Map.new(Enum.with_index(load_order, 1))

    Enum.reduce_while(load_order, :ok, fn module_name, :ok ->
      case install_single(module_name, load_order_index) do
        :ok -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp uninstall_dependencies_in_order(uninstall_order) when is_list(uninstall_order) do
    Enum.reduce_while(uninstall_order, :ok, fn module_name, :ok ->
      case uninstall_single(module_name) do
        :ok -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp install_single(module_name, load_order_index) when is_binary(module_name) do
    with module_info when is_map(module_info) <- Runtime.ModuleCatalog.get_module(module_name),
         {:ok, _} <- install_module(module_info, load_order_index) do
      :ok
    else
      nil -> {:error, :module_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  defp uninstall_single(module_name) when is_binary(module_name) do
    with module_info when is_map(module_info) <- Runtime.ModuleCatalog.get_module(module_name),
         :ok <- Persistence.MigrationRunner.rollback_module(module_info),
         {:ok, _record} <- Persistence.ModuleRegistry.mark_uninstalled(module_name),
         {:ok, _} <- Persistence.ModuleDependency.replace_for_module(module_name, [], nil),
         {:ok, _} <-
           Persistence.ModuleVersionHistory.record(uninstall_history_attrs(module_info)) do
      :ok
    else
      nil -> {:error, :module_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  defp install_module(module_info, load_order_index) do
    spec = to_spec(module_info)
    previous = Persistence.ModuleRegistry.get_by_name(module_info.name)
    action = action_for(previous, module_info.version)
    load_order = Map.get(load_order_index, module_info.name)

    with :ok <- Persistence.MigrationRunner.migrate_module(module_info),
         :ok <-
           Runtime.ModuleLoader.load_module(Path.dirname(module_info.ui_schema_path || ""), spec),
         :ok <- run_bootstrap(module_info),
         {:ok, _record} <-
           Persistence.ModuleRegistry.upsert(module_info.name, module_info.version),
         {:ok, _} <-
           Persistence.ModuleDependency.replace_for_module(
             module_info.name,
             module_dependencies(module_info),
             load_order
           ),
         {:ok, _} <-
           Persistence.ModuleVersionHistory.record(
             version_history_attrs(module_info, previous, action)
           ) do
      {:ok, module_info}
    end
  end

  defp to_spec(module_info) do
    %Runtime.ModuleSpec{
      app_name: String.to_atom(module_info.name),
      app_id: module_info.app_id,
      app_label: module_info.app_label,
      app_order: module_info.app_order,
      app_visible: module_info.app_visible,
      version: module_info.version,
      dependencies: module_info.dependencies,
      version_constraints: module_info.version_constraints,
      dependency_list: module_info.dependency_list,
      web_prefix: module_info.web_prefix,
      permissions: module_info.permissions,
      models: [],
      ui_components: [],
      ui_schema_path: module_info.ui_schema_path,
      ui_schema_version: module_info.ui_schema_version,
      live_view_module: module_info.live_view_module
    }
  end

  defp run_bootstrap(%{bootstrap_module: nil}), do: :ok

  defp run_bootstrap(%{bootstrap_module: mod} = module_info) do
    if Code.ensure_loaded?(mod) do
      cond do
        function_exported?(mod, :on_install, 1) ->
          mod.on_install(module_info)
          :ok

        function_exported?(mod, :on_install, 0) ->
          mod.on_install()
          :ok

        true ->
          :ok
      end
    else
      :ok
    end
  end

  defp action_for(nil, _version), do: "install"

  defp action_for(%{version: previous_version}, version) do
    if previous_version == version, do: "install", else: "upgrade"
  end

  defp module_dependencies(module_info) do
    constraints = Map.get(module_info, :version_constraints, %{})

    Enum.map(module_info.dependencies, fn dependency_name ->
      {dependency_name, Map.get(constraints, dependency_name)}
    end)
  end

  defp version_history_attrs(module_info, previous, action) do
    %{
      module_name: module_info.name,
      version: module_info.version,
      previous_version: previous && previous.version,
      action: action,
      dependencies_snapshot: %{
        dependencies: module_info.dependencies,
        version_constraints: module_info.version_constraints
      },
      success: true
    }
  end

  defp uninstall_history_attrs(module_info) do
    %{
      module_name: module_info.name,
      version: module_info.version,
      previous_version: module_info.version,
      action: "uninstall",
      dependencies_snapshot: %{
        dependencies: module_info.dependencies,
        version_constraints: module_info.version_constraints
      },
      success: true
    }
  end

  defp log_error(message) when is_binary(message) do
    :lager.log(:error, self(), "~s", [String.to_charlist(message)])
  end
end
