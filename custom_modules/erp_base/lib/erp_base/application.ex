defmodule ErpBase.Application do
  @moduledoc """
  ErpBase 模块入口。

  说明：
  - 该模块提供基础模型（公司、用户）。
  - 其他模块依赖它以复用基础表与权限。
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = []
    opts = [strategy: :one_for_one, name: ErpBase.Supervisor]

    _ = ErpBase.register_module_spec()

    Supervisor.start_link(children, opts)
  end
end
