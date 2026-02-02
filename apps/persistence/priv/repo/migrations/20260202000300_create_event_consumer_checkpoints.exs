defmodule Persistence.Repo.Migrations.CreateEventConsumerCheckpoints do
  use Ecto.Migration

  def change do
    create table(:event_consumer_checkpoints, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :consumer, :string, null: false
      add :last_event_id, :string, null: false
      add :last_dedup_key, :string, null: false
      add :last_seen_at, :utc_datetime_usec, null: false

      timestamps(type: :utc_datetime_usec)
    end

    create index(:event_consumer_checkpoints, [:consumer])
    create unique_index(:event_consumer_checkpoints, [:consumer, :last_dedup_key])
  end
end
