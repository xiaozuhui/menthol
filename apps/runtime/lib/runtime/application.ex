defmodule Runtime.Application do
  @moduledoc """
  Runtime 层应用入口，负责模块生命周期管理。
  """

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    case Persistence.MigrationRunner.migrate_framework() do
      :ok ->
        start_children()

      {:error, reason} ->
        Logger.error("Framework migrations failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp start_children do
    children = [
      {Runtime.ModuleLoader, []},
      {Runtime.ModuleAutoLoader, []}
    ]

    opts = [strategy: :one_for_one, name: Runtime.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
