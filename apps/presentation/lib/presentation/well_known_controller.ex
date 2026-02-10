defmodule Presentation.WellKnownController do
  @moduledoc false

  use Phoenix.Controller

  def chrome_devtools(conn, _params) do
    send_resp(conn, 204, "")
  end
end
