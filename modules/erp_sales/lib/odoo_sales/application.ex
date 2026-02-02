defmodule ErpSales.Application do
  @moduledoc """
  ErpSales 模块入口。

  说明：
  - 依赖 ErpBase 与 ErpContacts；
  - 提供订单模型与事件发布。
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = []
    opts = [strategy: :one_for_one, name: ErpSales.Supervisor]

    _ = ErpSales.register_module_spec()

    Supervisor.start_link(children, opts)
  end
end
