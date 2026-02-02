defmodule Presentation.ModuleController do
  @moduledoc false

  use Phoenix.Controller

  def show(conn, %{"path" => path}) do
    prefix = "/" <> Enum.join(path, "/")

    case Presentation.WebRouter.resolve_by_prefix(prefix) do
      nil ->
        json(conn, %{error: "module_not_found", prefix: prefix})

      route ->
        json(conn, %{module: route.module, prefix: route.prefix})
    end
  end
end
