defmodule Persistence.MigrationRunner do
  @moduledoc """
  迁移执行器：框架与模块级迁移。
  """

  require Logger

  @spec migrate_framework() :: :ok | {:error, term()}
  def migrate_framework do
    run_migrations(framework_migrations_path(), :up)
  end

  @spec migrate_module(map()) :: :ok | {:error, term()}
  def migrate_module(%{root_path: module_dir, name: name}) when is_binary(module_dir) do
    run_module_migrations(module_dir, name, :up)
  end

  def migrate_module(_), do: :ok

  @spec rollback_module(map()) :: :ok | {:error, term()}
  def rollback_module(%{root_path: module_dir, name: name}) when is_binary(module_dir) do
    run_module_migrations(module_dir, name, :down)
  end

  def rollback_module(_), do: :ok

  defp framework_migrations_path do
    :persistence
    |> Application.app_dir("priv/repo/migrations")
    |> Path.expand()
  end

  defp run_module_migrations(module_dir, name, direction) do
    path = Path.join([module_dir, "priv", "repo", "migrations"])

    if migrations_present?(path) do
      Logger.info("Running #{direction} migrations for module #{name}")

      with :ok <- ensure_rollbackable(path) do
        run_migrations(path, direction)
      end
    else
      :ok
    end
  end

  defp migrations_present?(path) do
    File.dir?(path) and
      path
      |> Path.join("*.exs")
      |> Path.wildcard()
      |> Enum.any?()
  end

  defp run_migrations(path, direction) when direction in [:up, :down] do
    try do
      Ecto.Migrator.with_repo(Persistence.Repo, fn repo ->
        Ecto.Migrator.run(repo, path, direction, all: true)
      end)

      :ok
    rescue
      error ->
        {:error, error}
    end
  end

  defp ensure_rollbackable(path) do
    case non_rollbackable_migrations(path) do
      [] ->
        :ok

      modules ->
        :lager.log(
          :error,
          self(),
          "~s",
          [String.to_charlist("Non-rollbackable migrations detected: #{inspect(modules)}")]
        )

        {:error, {:non_rollbackable_migrations, modules}}
    end
  end

  defp non_rollbackable_migrations(path) do
    path
    |> Path.join("*.exs")
    |> Path.wildcard()
    |> Enum.flat_map(&modules_from_file/1)
    |> Enum.uniq()
    |> Enum.filter(&migration_module?/1)
    |> Enum.filter(fn module ->
      not function_exported?(module, :down, 0)
    end)
  end

  defp modules_from_file(file) do
    file
    |> Code.compile_file()
    |> Enum.map(fn {module, _} -> module end)
  rescue
    _ -> []
  end

  defp migration_module?(module) do
    function_exported?(module, :up, 0) or
      function_exported?(module, :down, 0) or
      function_exported?(module, :change, 0)
  end
end
