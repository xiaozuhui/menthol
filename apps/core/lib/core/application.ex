defmodule Core.Application do
  @moduledoc """
  Core 层应用入口，启动元数据引擎与事件总线。
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      {Core.MetadataEngine, []},
      {Core.EventBus, []},
      {Core.ActionRegistry, []},
      {Core.EventOutboxDispatcher, []}
    ]

    opts = [strategy: :one_for_one, name: Core.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
