defmodule Runtime.DependencyGraph do
  @moduledoc """
  依赖关系图的数据结构。
  """

  @type t :: %__MODULE__{
          nodes: MapSet.t(),
          edges: map()
        }

  defstruct nodes: MapSet.new(), edges: %{}

  @spec new() :: t()
  def new, do: %__MODULE__{}

  @spec add_node(t(), String.t()) :: t()
  def add_node(%__MODULE__{} = graph, node) when is_binary(node) do
    %__MODULE__{
      graph
      | nodes: MapSet.put(graph.nodes, node),
        edges: Map.put_new(graph.edges, node, MapSet.new())
    }
  end

  @spec add_edge(t(), String.t(), String.t()) :: t()
  def add_edge(%__MODULE__{} = graph, from, to) when is_binary(from) and is_binary(to) do
    graph = graph |> add_node(from) |> add_node(to)
    neighbors = graph.edges |> Map.get(from, MapSet.new()) |> MapSet.put(to)
    %__MODULE__{graph | edges: Map.put(graph.edges, from, neighbors)}
  end

  @spec neighbors(t(), String.t()) :: [String.t()]
  def neighbors(%__MODULE__{edges: edges}, node) when is_binary(node) do
    edges |> Map.get(node, MapSet.new()) |> MapSet.to_list()
  end

  @spec has_node?(t(), String.t()) :: boolean()
  def has_node?(%__MODULE__{nodes: nodes}, node) when is_binary(node) do
    MapSet.member?(nodes, node)
  end

  @spec list_nodes(t()) :: [String.t()]
  def list_nodes(%__MODULE__{nodes: nodes}) do
    MapSet.to_list(nodes)
  end
end
