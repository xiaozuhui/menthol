defmodule Persistence.Repo.Migrations.CreateModuleRegistry do
  use Ecto.Migration

  def change do
    create table(:module_registry) do
      add :module_name, :string, null: false
      add :version, :string, null: false
      add :status, :string, null: false, default: "installed"
      timestamps()
    end

    create unique_index(:module_registry, [:module_name])
    create index(:module_registry, [:status])
  end
end
