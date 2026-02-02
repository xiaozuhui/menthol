defmodule Persistence.Repo.Migrations.CreateActionLogs do
  use Ecto.Migration

  def change do
    create table(:action_logs, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :action, :string, null: false
      add :payload, :map, null: false
      add :tenant_id, :string
      add :user_id, :string
      add :result, :string, null: false

      timestamps(type: :utc_datetime_usec)
    end

    create index(:action_logs, [:action])
    create index(:action_logs, [:tenant_id])
  end
end
