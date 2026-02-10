defmodule Persistence.EventStore.Event do
  @moduledoc """
  事件存储 Schema。
  """

  use Ecto.Schema

  @primary_key {:id, :binary_id, autogenerate: true}
  schema "event_store" do
    field(:event_name, :string)
    field(:payload, :map)
    field(:metadata, :map)
    field(:event_id, :string)
    field(:dedup_key, :string)
    field(:occurred_at, :utc_datetime_usec)
    field(:tenant_id, :string)

    timestamps(type: :utc_datetime_usec)
  end
end
