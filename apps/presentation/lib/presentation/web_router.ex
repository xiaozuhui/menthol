defmodule Presentation.WebRouter do
  @moduledoc """
  动态路由注册器（内存注册表）。
  """

  use GenServer

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{routes: []}, name: __MODULE__)
  end

  @spec register_route(String.t(), String.t(), atom() | nil) :: :ok
  def register_route(module_name, prefix, live_view_module \\ nil) do
    GenServer.call(__MODULE__, {:register_route, module_name, prefix, live_view_module})
  end

  @spec list_routes() :: [map()]
  def list_routes do
    GenServer.call(__MODULE__, :list_routes)
  end

  @spec resolve_by_prefix(String.t()) :: map() | nil
  def resolve_by_prefix(path) when is_binary(path) do
    GenServer.call(__MODULE__, {:resolve_by_prefix, path})
  end

  @impl true
  def init(state), do: {:ok, state}

  @impl true
  def handle_call({:register_route, module_name, prefix, live_view_module}, _from, state) do
    route = %{module: module_name, prefix: prefix, live_view_module: live_view_module}
    {:reply, :ok, %{state | routes: [route | state.routes]}}
  end

  def handle_call(:list_routes, _from, state) do
    {:reply, Enum.reverse(state.routes), state}
  end

  def handle_call({:resolve_by_prefix, path}, _from, state) do
    route =
      state.routes
      |> Enum.find(fn %{prefix: prefix} ->
        is_binary(prefix) and String.starts_with?(path, prefix)
      end)

    {:reply, route, state}
  end
end
