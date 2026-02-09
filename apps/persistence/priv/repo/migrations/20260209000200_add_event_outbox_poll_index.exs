defmodule Persistence.Repo.Migrations.AddEventOutboxPollIndex do
  use Ecto.Migration

  def change do
    create index(:event_outbox, [:status, :available_at, :inserted_at])
  end
end
