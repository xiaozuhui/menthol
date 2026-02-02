defmodule Persistence.EventStore.ConsumerCheckpoint do
  @moduledoc """
  订阅者消费位点与去重记录。
  """

  use Ecto.Schema

  @primary_key {:id, :binary_id, autogenerate: true}

  schema "event_consumer_checkpoints" do
    field(:consumer, :string)
    field(:last_event_id, :string)
    field(:last_dedup_key, :string)
    field(:last_seen_at, :utc_datetime_usec)

    timestamps(type: :utc_datetime_usec)
  end
end
