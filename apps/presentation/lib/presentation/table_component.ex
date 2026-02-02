defmodule Presentation.TableComponent do
  @moduledoc """
  表格组件（支持分页与排序）。
  """

  use Phoenix.LiveComponent

  @impl true
  def update(%{component: component} = assigns, socket) do
    page_size = Map.get(component, :page_size)
    sort_by = Map.get(component, :sort_by)
    sort_dir = Map.get(component, :sort_dir, "asc")
    table_id = Map.get(assigns, :table_id)
    url_page = Map.get(assigns, :url_page)
    url_sort_by = Map.get(assigns, :url_sort_by)
    url_sort_dir = Map.get(assigns, :url_sort_dir)

    socket =
      socket
      |> assign(assigns)
      |> assign_new(:page, fn -> url_page || 1 end)
      |> assign(:page_size, page_size)
      |> assign(:sort_by, url_sort_by || sort_by)
      |> assign(:sort_dir, url_sort_dir || sort_dir)
      |> assign(:table_id, table_id)

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    data_source = Map.get(assigns.component, :data_source)
    context = Map.get(assigns.component, :context, %{})

    rows =
      if is_binary(data_source) do
        Presentation.TableDataSource.get_rows(data_source, context)
      else
        []
      end

    rows =
      if is_binary(assigns.sort_by) do
        Enum.sort_by(
          rows,
          &Map.get(&1, String.to_atom(assigns.sort_by)),
          sort_fun(assigns.sort_dir)
        )
      else
        rows
      end

    total_rows = length(rows)

    paged_rows =
      if is_integer(assigns.page_size) and assigns.page_size > 0 do
        rows
        |> Enum.drop((assigns.page - 1) * assigns.page_size)
        |> Enum.take(assigns.page_size)
      else
        rows
      end

    total_pages =
      if is_integer(assigns.page_size) and assigns.page_size > 0 do
        max(div(total_rows + assigns.page_size - 1, assigns.page_size), 1)
      else
        1
      end

    page = min(assigns.page, total_pages)

    assigns =
      assign(assigns,
        rows: paged_rows,
        total_rows: total_rows,
        total_pages: total_pages,
        page: page
      )

    ~H"""
    <div style="border:1px solid #eee; padding:12px; border-radius:8px;">
      <div style="font-weight:600; margin-bottom:8px;"><%= @component.title %></div>
      <table style="width:100%; border-collapse: collapse;">
        <thead>
          <tr>
            <%= for col <- @component.columns || [] do %>
              <% current = Map.get(col, :name) == @sort_by %>
              <th
                style={
                  "text-align:left; border-bottom:1px solid #eee; padding:4px; cursor:pointer; background:" <>
                    if current, do: "#f5faff", else: "transparent"
                }
                phx-click="table_sort"
                phx-value-column={Map.get(col, :name)}
                phx-target={@myself}
              >
                <%= Map.get(col, :label, Map.get(col, :name)) %>
                <%= if current do %>
                  <span style="margin-left:4px;"><%= if @sort_dir == "asc", do: "▲", else: "▼" %></span>
                <% end %>
              </th>
            <% end %>
          </tr>
        </thead>
        <tbody>
          <%= if length(@rows) > 0 do %>
            <%= for row <- @rows do %>
              <tr>
                <%= for col <- @component.columns || [] do %>
                  <td style="padding:4px; border-bottom:1px solid #f2f2f2;">
                    <%= Map.get(row, String.to_atom(Map.get(col, :name, "")), Map.get(row, Map.get(col, :name, ""))) %>
                  </td>
                <% end %>
              </tr>
            <% end %>
          <% else %>
            <tr>
              <td colspan={max(length(@component.columns || []), 1)} style="color:#666; padding:6px;">
                暂无数据（可通过 data_source 绑定）
              </td>
            </tr>
          <% end %>
        </tbody>
      </table>

      <div style="margin-top:6px; color:#888; font-size:12px; display:flex; gap:10px; align-items:center;">
        <%= if @page_size do %>
          <span>页码：<%= @page %> / <%= @total_pages %></span>
          <button
            phx-click="table_prev"
            phx-target={@myself}
            disabled={@page <= 1}
            style={
              "border:1px solid #ddd; padding:2px 6px; border-radius:4px; opacity:" <>
                if @page <= 1, do: "0.5", else: "1"
            }
          >
            上一页
          </button>
          <button
            phx-click="table_next"
            phx-target={@myself}
            disabled={@page >= @total_pages}
            style={
              "border:1px solid #ddd; padding:2px 6px; border-radius:4px; opacity:" <>
                if @page >= @total_pages, do: "0.5", else: "1"
            }
          >
            下一页
          </button>
        <% end %>
        <%= if @sort_by do %>
          <span>排序: <%= @sort_by %> (<%= @sort_dir %>)</span>
        <% end %>
      </div>
    </div>
    """
  end

  @impl true
  def handle_event("table_next", _params, socket) do
    socket = update(socket, :page, &(&1 + 1))
    send(self(), {:table_page, socket.assigns.table_id, socket.assigns.page})
    {:noreply, socket}
  end

  def handle_event("table_prev", _params, socket) do
    socket = update(socket, :page, &max(&1 - 1, 1))
    send(self(), {:table_page, socket.assigns.table_id, socket.assigns.page})
    {:noreply, socket}
  end

  def handle_event("table_sort", %{"column" => column}, socket) do
    {sort_by, sort_dir} =
      if socket.assigns.sort_by == column do
        {column, toggle_sort(socket.assigns.sort_dir)}
      else
        {column, "asc"}
      end

    socket = assign(socket, sort_by: sort_by, sort_dir: sort_dir)
    send(self(), {:table_sort, socket.assigns.table_id, sort_by, sort_dir})
    {:noreply, socket}
  end

  defp toggle_sort("asc"), do: "desc"
  defp toggle_sort(_), do: "asc"

  defp sort_fun("desc"), do: :desc
  defp sort_fun("asc"), do: :asc
  defp sort_fun(_), do: :asc
end
