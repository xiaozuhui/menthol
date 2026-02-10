defmodule Runtime.TopologicalSort do
  @moduledoc """
  拓扑排序。
  """

  alias Runtime.DependencyGraph

  @spec sort(DependencyGraph.t()) :: {:ok, [String.t()]} | {:error, :cycle_detected}
  def sort(%DependencyGraph{} = graph) do
    nodes = DependencyGraph.list_nodes(graph)
    in_degree = build_in_degree(graph, nodes)

    {queue, in_degree} =
      Enum.reduce(nodes, {[], in_degree}, fn node, {queue, in_degree} ->
        if Map.get(in_degree, node, 0) == 0 do
          {[node | queue], in_degree}
        else
          {queue, in_degree}
        end
      end)

    {order, _in_degree} = process_queue(graph, Enum.reverse(queue), [], in_degree)

    if length(order) == length(nodes) do
      {:ok, order}
    else
      {:error, :cycle_detected}
    end
  end

  defp build_in_degree(graph, nodes) do
    in_degree = Map.new(nodes, &{&1, 0})

    Enum.reduce(nodes, in_degree, fn node, acc ->
      Enum.reduce(DependencyGraph.neighbors(graph, node), acc, fn neighbor, acc ->
        Map.update(acc, neighbor, 1, &(&1 + 1))
      end)
    end)
  end

  defp process_queue(_graph, [], order, in_degree), do: {Enum.reverse(order), in_degree}

  defp process_queue(graph, [node | rest], order, in_degree) do
    {rest, in_degree} =
      Enum.reduce(DependencyGraph.neighbors(graph, node), {rest, in_degree}, fn neighbor,
                                                                                {queue, in_degree} ->
        in_degree = Map.update(in_degree, neighbor, 0, &(&1 - 1))

        if Map.get(in_degree, neighbor, 0) == 0 do
          {[neighbor | queue], in_degree}
        else
          {queue, in_degree}
        end
      end)

    process_queue(graph, Enum.reverse(rest), [node | order], in_degree)
  end
end
