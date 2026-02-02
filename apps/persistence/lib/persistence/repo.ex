defmodule Persistence.Repo do
  @moduledoc """
  Ecto Repo。
  """

  use Ecto.Repo,
    otp_app: :persistence,
    adapter: Ecto.Adapters.Postgres
end
