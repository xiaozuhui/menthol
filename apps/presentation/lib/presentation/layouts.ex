defmodule Presentation.Layouts do
  @moduledoc false
  use Phoenix.Component

  def root(assigns) do
    ~H"""
    <!DOCTYPE html>
    <html lang="zh">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <title>ERP Platform</title>
        <link rel="stylesheet" href="/css/app.css" />
      </head>
      <body class="app-body">
        <%= @inner_content %>
      </body>
    </html>
    """
  end
end
