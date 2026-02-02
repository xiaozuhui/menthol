defmodule Core.MetadataEngine do
  @moduledoc """
  元数据引擎，提供模型注册与查询接口。
  """

  use GenServer

  @type model :: Core.Metadata.Model.t()

  # Public API
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @spec register_model(model) :: :ok | {:error, term()}
  def register_model(model) do
    GenServer.call(__MODULE__, {:register_model, model})
  end

  @spec get_model(String.t()) :: model | nil
  def get_model(name) do
    GenServer.call(__MODULE__, {:get_model, name})
  end

  @spec get_row_policy(String.t()) :: Core.Metadata.Policy.t() | nil
  def get_row_policy(name) do
    GenServer.call(__MODULE__, {:get_row_policy, name})
  end

  @spec list_models() :: [model]
  def list_models do
    GenServer.call(__MODULE__, :list_models)
  end

  # Callbacks
  @impl true
  def init(state) do
    {:ok, state}
  end

  @impl true
  def handle_call({:register_model, %Core.Metadata.Model{row_level_policy: nil}}, _from, state) do
    {:reply, {:error, :row_level_policy_required}, state}
  end

  def handle_call({:register_model, %Core.Metadata.Model{name: name} = model}, _from, state) do
    {:reply, :ok, Map.put(state, name, model)}
  end

  def handle_call({:get_model, name}, _from, state) do
    {:reply, Map.get(state, name), state}
  end

  def handle_call({:get_row_policy, name}, _from, state) do
    policy =
      case Map.get(state, name) do
        %Core.Metadata.Model{row_level_policy: policy} -> policy
        _ -> nil
      end

    {:reply, policy, state}
  end

  def handle_call(:list_models, _from, state) do
    {:reply, Map.values(state), state}
  end
end
