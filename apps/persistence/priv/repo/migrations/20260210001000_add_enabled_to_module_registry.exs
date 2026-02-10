defmodule Persistence.Repo.Migrations.AddEnabledToModuleRegistry do
  use Ecto.Migration

  def change do
    alter table(:module_registry) do
      add(:enabled, :boolean, default: true, null: false)
    end
  end
end
