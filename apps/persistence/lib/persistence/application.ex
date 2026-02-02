defmodule Persistence.Application do
  @moduledoc """
  数据持久化层入口。
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      Persistence.Repo,
      {Persistence.CacheManager, []}
    ]

    opts = [strategy: :one_for_one, name: Persistence.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
