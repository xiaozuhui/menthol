defmodule Persistence.EventStore.Postgres do
  @moduledoc """
  Postgres 事件存储（append-only + 去重）。
  """

  import Ecto.Query, only: [from: 2]

  alias Persistence.EventStore.Event
  alias Persistence.Repo

  @type event_name :: atom()
  @type payload :: map()
  @type metadata :: map()

  @spec append(event_name, payload, metadata) :: :ok | {:error, term()}
  def append(event_name, payload, metadata) do
    dedup_window = Application.get_env(:persistence, :event_dedup_window_seconds, 300)

    case dedup_exists?(metadata, dedup_window) do
      true ->
        :ok

      false ->
        with :ok <- insert_event(event_name, payload, metadata) do
          Persistence.EventOutbox.enqueue(event_name, payload, metadata)
        end
    end
  end

  defp dedup_exists?(
         %{dedup_key: dedup_key, occurred_at: occurred_at, tenant_id: tenant_id},
         window
       )
       when is_binary(dedup_key) and is_struct(occurred_at, DateTime) do
    since = DateTime.add(occurred_at, -window, :second)

    query =
      from(e in Event,
        where:
          e.dedup_key == ^dedup_key and e.tenant_id == ^tenant_id and e.occurred_at >= ^since,
        select: e.id,
        limit: 1
      )

    Repo.exists?(query)
  end

  defp dedup_exists?(_, _), do: false

  defp insert_event(event_name, payload, metadata) do
    changeset =
      %Event{}
      |> Ecto.Changeset.change(%{
        event_name: Atom.to_string(event_name),
        payload: payload,
        metadata: metadata,
        event_id: Map.get(metadata, :event_id),
        dedup_key: Map.get(metadata, :dedup_key),
        occurred_at: Map.get(metadata, :occurred_at),
        tenant_id: Map.get(metadata, :tenant_id)
      })

    case Repo.insert(changeset) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end
end
