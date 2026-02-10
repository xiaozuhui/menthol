defmodule Presentation.LiveContext do
  @moduledoc """
  LiveView 上下文注入（tenant/permissions）。
  """

  import Phoenix.Component, only: [assign: 2]

  def on_mount(:default, _params, session, socket) do
    tenant_id = Map.get(session, "tenant_id", "default")
    permissions = Map.get(session, "permissions", [])
    _ = Core.EventBus.subscribe(:module_loaded, "presentation-live")
    {:cont, assign(socket, tenant_id: tenant_id, permissions: permissions)}
  end
end
