defmodule Persistence.EventStore.OutboxEvent do
  @moduledoc """
  Outbox 事件 Schema。
  """

  use Ecto.Schema

  @primary_key {:id, :binary_id, autogenerate: true}

  schema "event_outbox" do
    field(:event_name, :string)
    field(:payload, :map)
    field(:metadata, :map)
    field(:event_id, :string)
    field(:dedup_key, :string)
    field(:occurred_at, :utc_datetime_usec)
    field(:tenant_id, :string)

    field(:status, :string, default: "pending")
    field(:attempts, :integer, default: 0)
    field(:last_error, :string)
    field(:available_at, :utc_datetime_usec)

    timestamps(type: :utc_datetime_usec)
  end
end
