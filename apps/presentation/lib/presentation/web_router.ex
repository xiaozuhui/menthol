defmodule Presentation.WebRouter do
  @moduledoc """
  动态路由注册器（内存注册表）。
  """

  use GenServer

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{routes: []}, name: __MODULE__)
  end

  @spec register_route(String.t(), String.t(), String.t(), integer(), boolean(), atom() | nil) ::
          :ok
  def register_route(
        module_name,
        app_id,
        app_label,
        app_order,
        app_visible,
        prefix,
        live_view_module \\ nil
      )
      when is_binary(module_name) and is_binary(app_id) and is_binary(app_label) do
    GenServer.call(
      __MODULE__,
      {
        :register_route,
        module_name,
        app_id,
        app_label,
        app_order,
        app_visible,
        prefix,
        live_view_module
      }
    )
  end

  @spec list_routes() :: [map()]
  def list_routes do
    GenServer.call(__MODULE__, :list_routes)
  end

  @spec reset_routes() :: :ok
  def reset_routes do
    GenServer.call(__MODULE__, :reset_routes)
  end

  @spec list_app_routes() :: [map()]
  def list_app_routes do
    list_routes()
    |> Enum.filter(& &1.app_visible)
    |> Enum.reduce(%{}, fn route, acc ->
      key = route.app_id || route.module

      Map.update(acc, key, route, fn existing ->
        if route.app_order < existing.app_order, do: route, else: existing
      end)
    end)
    |> Map.values()
    |> Enum.sort_by(fn route -> {route.app_order, route.app_label} end)
  end

  @spec resolve_by_prefix(String.t()) :: map() | nil
  def resolve_by_prefix(path) when is_binary(path) do
    GenServer.call(__MODULE__, {:resolve_by_prefix, path})
  end

  @impl true
  def init(state), do: {:ok, state}

  @impl true
  def handle_call(
        {:register_route, module_name, app_id, app_label, app_order, app_visible, prefix,
         live_view_module},
        _from,
        state
      ) do
    route = %{
      module: module_name,
      app_id: app_id,
      app_label: app_label,
      app_order: app_order,
      app_visible: app_visible,
      prefix: prefix,
      live_view_module: live_view_module
    }

    {:reply, :ok, %{state | routes: [route | state.routes]}}
  end

  def handle_call(:list_routes, _from, state) do
    {:reply, Enum.reverse(state.routes), state}
  end

  def handle_call(:reset_routes, _from, state) do
    {:reply, :ok, %{state | routes: []}}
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
