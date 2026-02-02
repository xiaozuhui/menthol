defmodule Persistence.ConsumerRegistry do
  @moduledoc """
  订阅者去重与位点更新。
  """

  import Ecto.Query, only: [from: 2]

  alias Persistence.EventStore.ConsumerCheckpoint
  alias Persistence.Repo

  @spec seen?(String.t(), String.t()) :: boolean()
  def seen?(consumer, dedup_key) do
    query =
      from(c in ConsumerCheckpoint,
        where: c.consumer == ^consumer and c.last_dedup_key == ^dedup_key,
        select: c.id,
        limit: 1
      )

    Repo.exists?(query)
  end

  @spec mark_seen(String.t(), String.t(), String.t()) :: :ok
  def mark_seen(consumer, event_id, dedup_key) do
    now = DateTime.utc_now()

    changeset =
      %ConsumerCheckpoint{}
      |> Ecto.Changeset.change(%{
        consumer: consumer,
        last_event_id: event_id,
        last_dedup_key: dedup_key,
        last_seen_at: now
      })

    Repo.insert!(changeset,
      on_conflict: [set: [last_event_id: event_id, last_seen_at: now]],
      conflict_target: [:consumer, :last_dedup_key]
    )

    :ok
  end
end
