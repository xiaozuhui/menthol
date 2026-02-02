defmodule Core.ActionRegistry do
  @moduledoc """
  动作注册中心：用于表单 action 绑定。
  """

  use GenServer

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @spec register(String.t(), (map(), map() -> any()), String.t() | nil) :: :ok
  def register(action, fun, permission \\ nil)
      when is_binary(action) and is_function(fun, 2) do
    GenServer.call(__MODULE__, {:register, action, fun, permission})
  end

  @spec execute(String.t(), map(), map()) :: :ok | {:error, term()}
  def execute(action, payload, context) do
    GenServer.call(__MODULE__, {:execute, action, payload, context})
  end

  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset)
  end

  @impl true
  def init(state), do: {:ok, state}

  @impl true
  def handle_call({:register, action, fun, permission}, _from, state) do
    {:reply, :ok, Map.put(state, action, %{fun: fun, permission: permission})}
  end

  def handle_call({:execute, action, payload, context}, _from, state) do
    case Map.get(state, action) do
      nil ->
        {:reply, {:error, :action_not_found}, state}

      %{fun: fun, permission: permission} ->
        if permission && !(permission in Map.get(context, :permissions, [])) do
          {:reply, {:error, :permission_denied}, state}
        else
          result = fun.(payload, context)
          _ = maybe_log(action, payload, context, result)
          {:reply, result, state}
        end
    end
  end

  def handle_call(:reset, _from, _state) do
    {:reply, :ok, %{}}
  end

  defp maybe_log(action, payload, context, result) do
    if Application.get_env(:core, :action_log_enabled, true) do
      status = if result == :ok, do: "ok", else: "error"

      try do
        Persistence.ActionLog.record(action, payload, context, status)
      rescue
        _ -> :ok
      end
    else
      :ok
    end
  end
end
