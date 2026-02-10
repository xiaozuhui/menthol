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
        <meta name="csrf-token" content={Phoenix.Controller.get_csrf_token()} />
        <title>ERP Platform</title>
        <link rel="stylesheet" href="/css/app.css" />
        <script defer type="text/javascript" src="/phoenix/phoenix.js"></script>
        <script defer type="text/javascript" src="/phoenix_live_view/phoenix_live_view.js"></script>
        <script defer type="text/javascript">
          window.addEventListener("DOMContentLoaded", () => {
            const token = document.querySelector("meta[name='csrf-token']")?.getAttribute("content");
            if (!token || !window.LiveView || !window.Phoenix) {
              return;
            }

            const liveSocket = new LiveView.LiveSocket("/live", Phoenix.Socket, {
              params: { _csrf_token: token }
            });

            liveSocket.connect();
            window.liveSocket = liveSocket;
          });
        </script>
      </head>
      <body class="app-body">
        <%= @inner_content %>
      </body>
    </html>
    """
  end
end
