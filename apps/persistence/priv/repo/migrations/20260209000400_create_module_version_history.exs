defmodule Persistence.Repo.Migrations.CreateModuleVersionHistory do
  use Ecto.Migration

  def change do
    create table(:module_version_history) do
      add :module_name, :string, null: false
      add :version, :string, null: false
      add :previous_version, :string
      add :action, :string, null: false
      add :dependencies_snapshot, :map
      add :success, :boolean, default: true
      add :error_message, :text
      timestamps()
    end

    create index(:module_version_history, [:module_name])
  end
end
