defmodule Persistence.Repo.Migrations.CreateModuleDependencies do
  use Ecto.Migration

  def change do
    create table(:module_dependencies) do
      add :module_name, :string, null: false
      add :dependency_name, :string, null: false
      add :version_constraint, :string
      add :load_order, :integer
      timestamps(updated_at: false)
    end

    create index(:module_dependencies, [:module_name])
    create index(:module_dependencies, [:dependency_name])
    create unique_index(:module_dependencies, [:module_name, :dependency_name])
  end
end
