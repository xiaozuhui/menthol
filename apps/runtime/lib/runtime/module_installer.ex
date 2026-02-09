defmodule Runtime.ModuleInstaller do
  @moduledoc """
  模块安装器：读取模块信息、注册模块并落库。
  """

  @spec install(String.t()) :: :ok | {:error, term()}
  def install(name) when is_binary(name) do
    with module_info when is_map(module_info) <- Runtime.ModuleCatalog.get_module(name),
         {:ok, _} <- install_module(module_info) do
      :ok
    else
      nil -> {:error, :module_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec list_installed() :: [Persistence.ModuleRegistry.t()]
  def list_installed do
    Persistence.ModuleRegistry.list_installed()
  end

  defp install_module(module_info) do
    spec = to_spec(module_info)

    with :ok <-
           Runtime.ModuleLoader.load_module(Path.dirname(module_info.ui_schema_path || ""), spec),
         :ok <- run_bootstrap(module_info),
         {:ok, _record} <-
           Persistence.ModuleRegistry.upsert(module_info.name, module_info.version) do
      {:ok, module_info}
    end
  end

  defp to_spec(module_info) do
    %Runtime.ModuleSpec{
      app_name: String.to_atom(module_info.name),
      version: module_info.version,
      dependencies: module_info.dependencies,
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
end
