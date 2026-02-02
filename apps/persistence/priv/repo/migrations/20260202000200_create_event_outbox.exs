defmodule Persistence.Repo.Migrations.CreateEventOutbox do
  use Ecto.Migration

  def change do
    create table(:event_outbox, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :event_name, :string, null: false
      add :payload, :map, null: false
      add :metadata, :map, null: false
      add :event_id, :string, null: false
      add :dedup_key, :string, null: false
      add :occurred_at, :utc_datetime_usec, null: false
      add :tenant_id, :string, null: false

      add :status, :string, null: false, default: "pending"
      add :attempts, :integer, null: false, default: 0
      add :last_error, :text
      add :available_at, :utc_datetime_usec, null: false

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:event_outbox, [:event_id])
    create index(:event_outbox, [:status, :available_at])
    create index(:event_outbox, [:dedup_key, :tenant_id])
  end
end
