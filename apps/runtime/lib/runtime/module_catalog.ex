defmodule Runtime.ModuleCatalog do
  @moduledoc """
  模块目录扫描与 module.toml 解析。
  """

  @spec list_modules() :: [map()]
  def list_modules do
    modules_path = Application.get_env(:runtime, :modules_path, "modules")

    modules_path
    |> Path.expand()
    |> Path.join("*")
    |> Path.wildcard()
    |> Enum.filter(&File.dir?/1)
    |> Enum.map(&read_module_info/1)
    |> Enum.reject(&is_nil/1)
  end

  @spec get_module(String.t()) :: map() | nil
  def get_module(name) when is_binary(name) do
    list_modules()
    |> Enum.find(fn module -> module.name == name end)
  end

  defp read_module_info(module_dir) do
    toml_path = Path.join(module_dir, "module.toml")

    with true <- File.exists?(toml_path),
         {:ok, content} <- File.read(toml_path),
         {:ok, data} <- Toml.decode(content) do
      build_module_info(module_dir, data)
    else
      _ -> nil
    end
  end

  defp build_module_info(module_dir, data) do
    module = Map.get(data, "module", %{})
    name = Map.get(module, "name")

    if is_nil(name) or name == "" do
      nil
    else
      build_module_info_with_name(module_dir, name, data)
    end
  end

  defp build_module_info_with_name(module_dir, name, data) do
    module = Map.get(data, "module", %{})
    dependencies = Map.get(data, "dependencies", %{})
    permissions = Map.get(data, "permissions", %{})
    actions = Map.get(data, "actions", %{})
    data_sources = Map.get(data, "data_sources", %{})

    {dependency_names, version_constraints, dependency_list} =
      parse_dependencies(dependencies)

    %{
      root_path: module_dir,
      name: name,
      version: Map.get(module, "version", "0.1.0"),
      summary: Map.get(module, "summary", ""),
      web_prefix: Map.get(module, "web_prefix") || "/" <> name,
      ui_schema_path: abs_path(module_dir, Map.get(module, "ui_schema_path")),
      ui_schema_version: Map.get(module, "ui_schema_version"),
      live_view_module: to_atom_or_nil(Map.get(module, "live_view_module")),
      bootstrap_module: to_atom_or_nil(Map.get(module, "bootstrap_module")),
      dependencies: dependency_names,
      version_constraints: version_constraints,
      dependency_list: dependency_list,
      permissions: Map.get(permissions, "list", []),
      actions: Map.get(actions, "list", []),
      data_sources: Map.get(data_sources, "list", [])
    }
  end

  defp parse_dependencies(dependencies) when is_map(dependencies) do
    modules =
      dependencies
      |> Map.get("modules", [])
      |> Enum.filter(&is_binary/1)
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    version_constraints =
      Enum.reduce(modules, %{}, fn name, acc ->
        case Map.get(dependencies, name) do
          %{"version" => version} when is_binary(version) and version != "" ->
            Map.put(acc, name, version)

          _ ->
            acc
        end
      end)

    dependency_list = Enum.map(modules, fn name -> {name, Map.get(version_constraints, name)} end)

    {modules, version_constraints, dependency_list}
  end

  defp abs_path(_module_dir, nil), do: nil
  defp abs_path(module_dir, rel) when is_binary(rel), do: Path.join(module_dir, rel)

  defp to_atom_or_nil(nil), do: nil

  defp to_atom_or_nil(value) when is_binary(value) do
    String.to_atom(value)
  end
end
