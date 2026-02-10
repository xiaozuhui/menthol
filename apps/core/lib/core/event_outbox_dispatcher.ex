defmodule Core.EventOutboxDispatcher do
  @moduledoc """
  轮询 outbox 并投递到本地订阅者。
  """

  use GenServer

  @default_poll_interval 500
  @default_idle_interval 2000
  @default_batch_size 200

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @impl true
  def init(state) do
    poll_interval =
      Application.get_env(:persistence, :event_outbox_poll_interval_ms, @default_poll_interval)

    idle_interval =
      Application.get_env(:persistence, :event_outbox_idle_interval_ms, @default_idle_interval)

    batch_size = Application.get_env(:persistence, :event_outbox_batch_size, @default_batch_size)

    schedule_poll(poll_interval)

    {:ok,
     Map.merge(state, %{
       poll_interval: poll_interval,
       idle_interval: idle_interval,
       batch_size: batch_size
     })}
  end

  @impl true
  def handle_info(:poll, state) do
    events = Persistence.EventOutbox.fetch_pending(state.batch_size)

    {sent, failed} =
      Enum.reduce(events, {[], []}, fn event, {sent_acc, failed_acc} ->
        try do
          Core.EventBus.dispatch_local(
            String.to_existing_atom(event.event_name),
            event.payload,
            event.metadata
          )

          {[event | sent_acc], failed_acc}
        rescue
          _error ->
            Core.EventBus.dispatch_local(
              String.to_atom(event.event_name),
              event.payload,
              event.metadata
            )

            {[event | sent_acc], failed_acc}
        catch
          _error ->
            {sent_acc, [{event, :dispatch_failed} | failed_acc]}
        end
      end)

    if sent != [] do
      Persistence.EventOutbox.mark_sent(sent)
    end

    Enum.each(failed, fn {event, error} ->
      Persistence.EventOutbox.mark_failed(event, error)
    end)

    schedule_next(events, state)
    {:noreply, state}
  end

  defp schedule_next(events, state) do
    cond do
      events == [] ->
        schedule_poll(state.idle_interval)

      length(events) >= state.batch_size ->
        schedule_poll(0)

      true ->
        schedule_poll(state.poll_interval)
    end
  end

  defp schedule_poll(interval_ms) do
    Process.send_after(self(), :poll, max(interval_ms, 0))
  end
end
