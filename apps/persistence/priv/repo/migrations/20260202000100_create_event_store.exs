defmodule Persistence.Repo.Migrations.CreateEventStore do
  use Ecto.Migration

  def change do
    create table(:event_store, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :event_name, :string, null: false
      add :payload, :map, null: false
      add :metadata, :map, null: false
      add :event_id, :string, null: false
      add :dedup_key, :string, null: false
      add :occurred_at, :utc_datetime_usec, null: false
      add :tenant_id, :string, null: false

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:event_store, [:event_id])
    create index(:event_store, [:dedup_key, :tenant_id, :occurred_at])
  end
end
