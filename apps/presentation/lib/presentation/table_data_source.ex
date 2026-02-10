defmodule Presentation.TableDataSource do
  @moduledoc """
  表格数据源注册表（内存）。
  """

  use GenServer

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @spec register(String.t(), list(map())) :: :ok
  def register(source, rows) when is_binary(source) and is_list(rows) do
    GenServer.call(__MODULE__, {:register, source, rows})
  end

  @spec register_provider(String.t(), (map() -> list(map()))) :: :ok
  def register_provider(source, fun) when is_binary(source) and is_function(fun, 1) do
    GenServer.call(__MODULE__, {:register_provider, source, fun})
  end

  @spec get_rows(String.t(), map()) :: list(map())
  def get_rows(source, context \\ %{}) when is_binary(source) and is_map(context) do
    GenServer.call(__MODULE__, {:get_rows, source, context})
  end

  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset)
  end

  @impl true
  def init(_state), do: {:ok, %{rows: %{}, providers: %{}}}

  @impl true
  def handle_call({:register, source, rows}, _from, state) do
    {:reply, :ok, %{state | rows: Map.put(state.rows, source, rows)}}
  end

  def handle_call({:register_provider, source, fun}, _from, state) do
    {:reply, :ok, %{state | providers: Map.put(state.providers, source, fun)}}
  end

  def handle_call({:get_rows, source, context}, _from, state) do
    rows =
      case Map.get(state.providers, source) do
        nil -> Map.get(state.rows, source, [])
        fun -> fun.(context)
      end

    {:reply, rows, state}
  end

  def handle_call(:reset, _from, _state) do
    {:reply, :ok, %{rows: %{}, providers: %{}}}
  end
end
