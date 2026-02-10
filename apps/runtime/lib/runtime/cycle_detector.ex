defmodule Runtime.CycleDetector do
  @moduledoc """
  依赖图循环检测。
  """

  alias Runtime.DependencyGraph

  @spec detect(DependencyGraph.t()) :: :ok | {:error, {:cycle, [String.t()]}}
  def detect(%DependencyGraph{} = graph) do
    nodes = DependencyGraph.list_nodes(graph)
    colors = Map.new(nodes, &{&1, :white})

    Enum.reduce_while(nodes, {:ok, colors, %{}}, fn node, {:ok, colors, parents} ->
      if Map.get(colors, node) != :white do
        {:cont, {:ok, colors, parents}}
      else
        case dfs(node, graph, colors, parents) do
          {:ok, colors, parents} -> {:cont, {:ok, colors, parents}}
          {:error, cycle} -> {:halt, {:error, {:cycle, cycle}}}
        end
      end
    end)
    |> case do
      {:ok, _colors, _parents} -> :ok
      {:error, _} = error -> error
    end
  end

  defp dfs(node, graph, colors, parents) do
    colors = Map.put(colors, node, :gray)

    Enum.reduce_while(DependencyGraph.neighbors(graph, node), {:ok, colors, parents}, fn neighbor,
                                                                                         {:ok,
                                                                                          colors,
                                                                                          parents} ->
      case Map.get(colors, neighbor, :white) do
        :white ->
          parents = Map.put(parents, neighbor, node)

          case dfs(neighbor, graph, colors, parents) do
            {:ok, colors, parents} -> {:cont, {:ok, colors, parents}}
            {:error, cycle} -> {:halt, {:error, cycle}}
          end

        :gray ->
          {:halt, {:error, build_cycle_path(node, neighbor, parents)}}

        :black ->
          {:cont, {:ok, colors, parents}}
      end
    end)
    |> case do
      {:ok, colors, parents} -> {:ok, Map.put(colors, node, :black), parents}
      {:error, cycle} -> {:error, cycle}
    end
  end

  defp build_cycle_path(current, target, parents) do
    path = build_path(current, target, parents)
    path ++ [target]
  end

  defp build_path(current, target, parents) do
    do_build_path(current, target, parents, [current])
  end

  defp do_build_path(node, target, parents, acc) do
    case Map.get(parents, node) do
      nil ->
        acc

      parent ->
        if parent == target do
          [target | acc]
        else
          do_build_path(parent, target, parents, [parent | acc])
        end
    end
  end
end
