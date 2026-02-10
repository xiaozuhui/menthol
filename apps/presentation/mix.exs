defmodule Presentation.MixProject do
  use Mix.Project

  def project do
    [
      app: :presentation,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger, :runtime_tools],
      mod: {Presentation.Application, []}
    ]
  end

  defp elixirc_paths(_env) do
    module_paths =
      __DIR__
      |> Path.expand("../../modules")
      |> Path.join("*/lib")
      |> Path.wildcard()

    ["lib" | module_paths]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:phoenix, "~> 1.7.14"},
      {:phoenix_html, "~> 4.0"},
      {:phoenix_live_view, "~> 0.20.17"},
      {:phoenix_pubsub, "~> 2.1"},
      {:plug_cowboy, "~> 2.7"},
      {:jason, "~> 1.4"},
      {:core, in_umbrella: true},
      {:runtime, in_umbrella: true}
    ]
  end
end
