defmodule Presentation.RedirectController do
  @moduledoc false

  use Phoenix.Controller

  def sale(conn, _params) do
    redirect(conn, to: "/m/sales")
  end
end
