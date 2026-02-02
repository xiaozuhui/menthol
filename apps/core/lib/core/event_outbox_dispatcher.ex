defmodule Core.EventOutboxDispatcher do
  @moduledoc """
  轮询 outbox 并投递到本地订阅者。
  """

  use GenServer

  @poll_interval Application.compile_env(:persistence, :event_outbox_poll_interval_ms, 500)
  @batch_size 100

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @impl true
  def init(state) do
    schedule_poll()
    {:ok, state}
  end

  @impl true
  def handle_info(:poll, state) do
    events = Persistence.EventOutbox.fetch_pending(@batch_size)

    Enum.each(events, fn event ->
      try do
        Core.EventBus.dispatch_local(
          String.to_existing_atom(event.event_name),
          event.payload,
          event.metadata
        )

        Persistence.EventOutbox.mark_sent([event])
      rescue
        error ->
          Core.EventBus.dispatch_local(
            String.to_atom(event.event_name),
            event.payload,
            event.metadata
          )

          Persistence.EventOutbox.mark_sent([event])
      catch
        error ->
          Persistence.EventOutbox.mark_failed(event, error)
      end
    end)

    schedule_poll()
    {:noreply, state}
  end

  defp schedule_poll do
    Process.send_after(self(), :poll, @poll_interval)
  end
end
