defmodule Runtime.Application do
  @moduledoc """
  Runtime 层应用入口，负责模块生命周期管理。
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      {Runtime.ModuleLoader, []},
      {Runtime.ModuleAutoLoader, []}
    ]

    opts = [strategy: :one_for_one, name: Runtime.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
