defmodule Presentation.Plugs.RequestContext do
  @moduledoc """
  请求上下文注入：tenant 与 permissions。
  """

  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    tenant_id = get_req_header(conn, "x-tenant-id") |> List.first() || "default"

    permissions =
      get_req_header(conn, "x-permissions")
      |> List.first()
      |> parse_permissions()

    conn
    |> assign(:tenant_id, tenant_id)
    |> assign(:permissions, permissions)
    |> put_session("tenant_id", tenant_id)
    |> put_session("permissions", permissions)
  end

  defp parse_permissions(nil), do: []

  defp parse_permissions(value) do
    value
    |> String.split(",", trim: true)
    |> Enum.map(&String.trim/1)
  end
end
