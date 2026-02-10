defmodule Runtime.DependencyResolver do
  @moduledoc """
  依赖解析与排序。
  """

  alias Runtime.{CycleDetector, DependencyGraph, ModuleCatalog, TopologicalSort}

  @spec resolve(String.t()) :: {:ok, [String.t()]} | {:error, term()}
  def resolve(module_name) when is_binary(module_name) do
    module_map = ModuleCatalog.list_modules() |> Map.new(&{&1.name, &1})

    with {:ok, graph} <- build_graph([module_name], module_map),
         :ok <- CycleDetector.detect(graph),
         {:ok, order} <- TopologicalSort.sort(graph) do
      {:ok, order}
    end
  end

  @spec resolve_all([String.t()]) :: {:ok, [String.t()]} | {:error, term()}
  def resolve_all(module_names) when is_list(module_names) do
    module_map = ModuleCatalog.list_modules() |> Map.new(&{&1.name, &1})

    with {:ok, graph} <- build_graph(module_names, module_map),
         :ok <- CycleDetector.detect(graph),
         {:ok, order} <- TopologicalSort.sort(graph) do
      {:ok, order}
    end
  end

  @spec preview(String.t()) :: {:ok, [String.t()], [String.t()]} | {:error, term()}
  def preview(module_name) when is_binary(module_name) do
    module_map = ModuleCatalog.list_modules() |> Map.new(&{&1.name, &1})

    if Map.has_key?(module_map, module_name) do
      {graph, missing, _visited} =
        Enum.reduce(
          [module_name],
          {DependencyGraph.new(), MapSet.new(), MapSet.new()},
          fn name, {graph, missing, visited} ->
            build_graph_for_preview(name, module_map, graph, missing, visited)
          end
        )

      with :ok <- CycleDetector.detect(graph),
           {:ok, order} <- TopologicalSort.sort(graph) do
        {:ok, order, MapSet.to_list(missing)}
      end
    else
      {:error, :module_not_found}
    end
  end

  @spec uninstall_order(String.t(), [String.t()]) :: {:ok, [String.t()]} | {:error, term()}
  def uninstall_order(module_name, installed_names)
      when is_binary(module_name) and is_list(installed_names) do
    module_map = ModuleCatalog.list_modules() |> Map.new(&{&1.name, &1})

    if Enum.member?(installed_names, module_name) do
      with {:ok, graph} <- build_graph(installed_names, module_map),
           :ok <- CycleDetector.detect(graph),
           {:ok, order} <- TopologicalSort.sort(graph) do
        dependents = collect_dependents(graph, module_name)
        uninstall_order = order |> Enum.filter(&MapSet.member?(dependents, &1)) |> Enum.reverse()
        {:ok, uninstall_order}
      end
    else
      {:error, :module_not_installed}
    end
  end

  @spec validate(String.t()) :: :ok | {:error, term()}
  def validate(module_name) when is_binary(module_name) do
    module_map = ModuleCatalog.list_modules() |> Map.new(&{&1.name, &1})

    if Map.has_key?(module_map, module_name) do
      with {:ok, graph} <- build_graph([module_name], module_map),
           :ok <- CycleDetector.detect(graph) do
        if DependencyGraph.has_node?(graph, module_name) do
          :ok
        else
          {:error, :module_not_found}
        end
      end
    else
      {:error, :module_not_found}
    end
  end

  defp build_graph(module_names, module_map) do
    {graph, missing, _visited} =
      Enum.reduce(
        module_names,
        {DependencyGraph.new(), MapSet.new(), MapSet.new()},
        fn module_name, {graph, missing, visited} ->
          {graph, missing, visited} =
            build_graph_for(module_name, module_map, graph, missing, visited)

          {graph, missing, visited}
        end
      )

    if MapSet.size(missing) > 0 do
      {:error, {:missing_dependencies, MapSet.to_list(missing)}}
    else
      {:ok, graph}
    end
  end

  defp build_graph_for(module_name, module_map, graph, missing, visited) do
    cond do
      MapSet.member?(visited, module_name) ->
        {graph, missing, visited}

      true ->
        case Map.get(module_map, module_name) do
          nil ->
            {graph, MapSet.put(missing, module_name), visited}

          module_info ->
            graph = DependencyGraph.add_node(graph, module_name)
            visited = MapSet.put(visited, module_name)

            Enum.reduce(module_info.dependencies, {graph, missing, visited}, fn dep,
                                                                                {graph, missing,
                                                                                 visited} ->
              graph = DependencyGraph.add_edge(graph, dep, module_name)
              build_graph_for(dep, module_map, graph, missing, visited)
            end)
        end
    end
  end

  defp build_graph_for_preview(module_name, module_map, graph, missing, visited) do
    cond do
      MapSet.member?(visited, module_name) ->
        {graph, missing, visited}

      true ->
        case Map.get(module_map, module_name) do
          nil ->
            graph = DependencyGraph.add_node(graph, module_name)
            {graph, MapSet.put(missing, module_name), visited}

          module_info ->
            graph = DependencyGraph.add_node(graph, module_name)
            visited = MapSet.put(visited, module_name)

            Enum.reduce(module_info.dependencies, {graph, missing, visited}, fn dep,
                                                                                {graph, missing,
                                                                                 visited} ->
              graph = DependencyGraph.add_edge(graph, dep, module_name)
              build_graph_for_preview(dep, module_map, graph, missing, visited)
            end)
        end
    end
  end

  defp collect_dependents(graph, module_name) do
    do_collect_dependents(graph, [module_name], MapSet.new())
  end

  defp do_collect_dependents(_graph, [], visited), do: visited

  defp do_collect_dependents(graph, [node | rest], visited) do
    if MapSet.member?(visited, node) do
      do_collect_dependents(graph, rest, visited)
    else
      neighbors = DependencyGraph.neighbors(graph, node)
      do_collect_dependents(graph, rest ++ neighbors, MapSet.put(visited, node))
    end
  end
end
