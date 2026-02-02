defmodule ErpContacts.Application do
  @moduledoc """
  ErpContacts 模块入口。

  说明：
  - 依赖 OdooBase，提供联系人（Partner）模型；
  - 示例中注册事件订阅，用于演示模块通信。
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = []
    opts = [strategy: :one_for_one, name: ErpContacts.Supervisor]

    _ = ErpContacts.register_module_spec()

    Supervisor.start_link(children, opts)
  end
end
