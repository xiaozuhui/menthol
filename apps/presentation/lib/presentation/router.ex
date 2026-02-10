defmodule Presentation.Router do
  @moduledoc false

  use Phoenix.Router
  import Phoenix.LiveView.Router

  pipeline :browser do
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:fetch_live_flash)
    plug(Presentation.Plugs.RequestContext)
    plug(:put_root_layout, {Presentation.Layouts, :root})
    plug(:protect_from_forgery)
    plug(:put_secure_browser_headers)
  end

  pipeline :api do
    plug(:accepts, ["json"])
    plug(:fetch_session)
    plug(Presentation.Plugs.RequestContext)
  end

  scope "/", Presentation do
    pipe_through(:browser)

    live_session :default, on_mount: Presentation.LiveContext do
      live("/", DashboardLive, :index)
      live("/modules", ModuleManagerLive, :index)
      live("/m/*path", DynamicModuleLive, :show)
    end

    get("/sale", RedirectController, :sale)
  end

  scope "/api", Presentation do
    pipe_through(:api)

    get("/module/*path", ModuleController, :show)
  end

  scope "/.well-known", Presentation do
    pipe_through(:api)

    get("/appspecific/com.chrome.devtools.json", WellKnownController, :chrome_devtools)
  end
end
