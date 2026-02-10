defmodule ErpContacts.ContactsLive do
  @moduledoc """
  联系人模块示例 LiveView。
  """

  use Phoenix.LiveView

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :message, "Contacts LiveView")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div style="padding:10px; border:1px dashed #ddd; border-radius:6px; margin-top:8px;">
      <strong><%= @message %></strong>
    </div>
    """
  end
end
