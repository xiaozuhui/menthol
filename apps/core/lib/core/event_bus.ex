defmodule Core.EventBus do
  @moduledoc """
  事件总线：发布事件到 Postgres 事件存储，并分发给订阅者。
  """

  use GenServer

  @type event_name :: atom()
  @type payload :: map()
  @type metadata :: %{
          required(:event_id) => String.t(),
          required(:dedup_key) => String.t(),
          required(:occurred_at) => DateTime.t(),
          required(:tenant_id) => String.t()
        }

  # Public API
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{subscribers: %{}}, name: __MODULE__)
  end

  @spec subscribe(event_name, String.t()) :: :ok
  def subscribe(event_name, consumer) when is_binary(consumer) do
    GenServer.call(__MODULE__, {:subscribe, event_name, self(), consumer})
  end

  @spec publish(event_name, payload, metadata) :: :ok | {:error, term()}
  def publish(event_name, payload, metadata) do
    GenServer.call(__MODULE__, {:publish, event_name, payload, metadata})
  end

  @spec dispatch_local(event_name, payload, metadata) :: :ok
  def dispatch_local(event_name, payload, metadata) do
    GenServer.cast(__MODULE__, {:dispatch_local, event_name, payload, metadata})
  end

  # Callbacks
  @impl true
  def init(state), do: {:ok, state}

  @impl true
  def handle_call({:subscribe, event_name, pid, consumer}, _from, state) do
    subscribers =
      Map.update(
        state.subscribers,
        event_name,
        MapSet.new([{pid, consumer}]),
        &MapSet.put(&1, {pid, consumer})
      )

    {:reply, :ok, %{state | subscribers: subscribers}}
  end

  def handle_call({:publish, event_name, payload, metadata}, _from, state) do
    with :ok <- Core.EventStore.Postgres.append(event_name, payload, metadata) do
      {:reply, :ok, state}
    end
  end

  @impl true
  def handle_cast({:dispatch_local, event_name, payload, metadata}, state) do
    dispatch(event_name, payload, metadata, state.subscribers)
    {:noreply, state}
  end

  defp dispatch(event_name, payload, metadata, subscribers) do
    subscribers
    |> Map.get(event_name, MapSet.new())
    |> Enum.each(fn {pid, consumer} ->
      dedup_key = Map.get(metadata, :dedup_key)
      event_id = Map.get(metadata, :event_id)

      if is_binary(dedup_key) and is_binary(event_id) do
        if Persistence.ConsumerRegistry.seen?(consumer, dedup_key) do
          :ok
        else
          send(pid, {:event, event_name, payload, metadata})
          Persistence.ConsumerRegistry.mark_seen(consumer, event_id, dedup_key)
        end
      else
        send(pid, {:event, event_name, payload, metadata})
      end
    end)
  end
end
