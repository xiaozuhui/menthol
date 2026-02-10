defmodule Presentation.UIViewRegistry do
  @moduledoc """
  UI 组件注册中心：模块启动时注册菜单/表单/仪表板。
  """

  use GenServer

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{components: []}, name: __MODULE__)
  end

  @spec register(map()) :: :ok
  def register(component) when is_map(component) do
    case Presentation.UIComponentValidator.validate(component) do
      :ok -> GenServer.call(__MODULE__, {:register, component})
      {:error, _} -> :ok
    end
  end

  @spec list() :: [map()]
  def list do
    GenServer.call(__MODULE__, :list)
  end

  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset)
  end

  @spec list_for_permissions([String.t()]) :: [map()]
  def list_for_permissions(permissions) when is_list(permissions) do
    if permissions == [] do
      list()
    else
      list()
      |> Enum.filter(fn component ->
        case Map.get(component, :permission) do
          nil -> true
          required -> required in permissions
        end
      end)
    end
  end

  @impl true
  def init(state), do: {:ok, state}

  @impl true
  def handle_call({:register, component}, _from, state) do
    if Enum.any?(state.components, &(&1 == component)) do
      {:reply, :ok, state}
    else
      {:reply, :ok, %{state | components: [component | state.components]}}
    end
  end

  def handle_call(:list, _from, state) do
    {:reply, Enum.reverse(state.components), state}
  end

  def handle_call(:reset, _from, state) do
    {:reply, :ok, %{state | components: []}}
  end
end
