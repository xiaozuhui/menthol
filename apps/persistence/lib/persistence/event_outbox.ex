defmodule Persistence.EventOutbox do
  @moduledoc """
  Outbox 队列操作：入队、取出、标记。
  """

  import Ecto.Query, only: [from: 2]

  alias Persistence.EventStore.OutboxEvent
  alias Persistence.Repo

  @type event_name :: atom()
  @type payload :: map()
  @type metadata :: map()

  @spec enqueue(event_name, payload, metadata) :: :ok | {:error, term()}
  def enqueue(event_name, payload, metadata) do
    now = DateTime.utc_now()

    changeset =
      %OutboxEvent{}
      |> Ecto.Changeset.change(%{
        event_name: Atom.to_string(event_name),
        payload: payload,
        metadata: metadata,
        event_id: Map.get(metadata, :event_id),
        dedup_key: Map.get(metadata, :dedup_key),
        occurred_at: Map.get(metadata, :occurred_at),
        tenant_id: Map.get(metadata, :tenant_id),
        status: "pending",
        attempts: 0,
        available_at: now
      })

    case Repo.insert(changeset) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @spec fetch_pending(non_neg_integer()) :: [OutboxEvent.t()]
  def fetch_pending(limit) do
    now = DateTime.utc_now()

    query =
      from(e in OutboxEvent,
        where: e.status == "pending" and e.available_at <= ^now,
        order_by: [asc: e.inserted_at],
        limit: ^limit
      )

    Repo.all(query)
  end

  @spec mark_sent([OutboxEvent.t()]) :: :ok
  def mark_sent(events) do
    ids = Enum.map(events, & &1.id)

    from(e in OutboxEvent, where: e.id in ^ids)
    |> Repo.update_all(set: [status: "sent", updated_at: DateTime.utc_now()])

    :ok
  end

  @spec mark_failed(OutboxEvent.t(), term()) :: :ok
  def mark_failed(event, reason) do
    backoff = Application.get_env(:persistence, :event_outbox_backoff_seconds, 10)
    available_at = DateTime.add(DateTime.utc_now(), backoff, :second)

    Repo.update_all(
      from(e in OutboxEvent, where: e.id == ^event.id),
      set: [
        status: "pending",
        attempts: event.attempts + 1,
        last_error: inspect(reason),
        available_at: available_at,
        updated_at: DateTime.utc_now()
      ]
    )

    :ok
  end
end
