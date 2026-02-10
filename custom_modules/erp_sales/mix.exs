defmodule ErpSales.MixProject do
  use Mix.Project

  def project do
    [
      app: :erp_sales,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {ErpSales.Application, []}
    ]
  end

  defp deps do
    [
      {:core, path: "../../apps/core"},
      {:runtime, path: "../../apps/runtime"},
      {:presentation, path: "../../apps/presentation"},
      {:erp_base, path: "../erp_base"},
      {:erp_contacts, path: "../erp_contacts"}
    ]
  end
end
