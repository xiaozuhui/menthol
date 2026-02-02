defmodule Presentation.Application do
  @moduledoc """
  Phoenix 表现层应用入口。
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      {Phoenix.PubSub, name: Presentation.PubSub},
      {Presentation.TableDataSource, []},
      {Presentation.UIViewRegistry, []},
      {Presentation.WebRouter, []},
      {Presentation.ModuleListener, []},
      Presentation.Endpoint
    ]

    opts = [strategy: :one_for_one, name: Presentation.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
