# This file is responsible for configuring your umbrella
# and **all applications** and their dependencies with the
# help of the Config module.
#
# Note that all applications in your umbrella share the
# same configuration and dependencies, which is why they
# all use the same configuration file. If you want different
# configurations or dependencies per app, it is best to
# move said applications out of the umbrella.
import Config

config :persistence, Persistence.Repo,
  database: System.get_env("ERP_DB_NAME", "erp_platform"),
  username: System.get_env("ERP_DB_USER", "postgres"),
  password: System.get_env("ERP_DB_PASS", "postgres"),
  hostname: System.get_env("ERP_DB_HOST", "localhost"),
  port: String.to_integer(System.get_env("ERP_DB_PORT", "5432")),
  pool_size: 10

config :persistence,
  ecto_repos: [Persistence.Repo],
  event_dedup_window_seconds: 300,
  event_outbox_poll_interval_ms: 500,
  event_outbox_backoff_seconds: 10

config :core,
  action_log_enabled: true

config :presentation, Presentation.Endpoint,
  url: [host: "localhost"],
  secret_key_base: String.duplicate("a", 64),
  render_errors: [view: Presentation.ErrorView, accepts: ~w(html json), layout: false],
  pubsub_server: Presentation.PubSub,
  live_view: [signing_salt: "change_me"],
  server: true

# Sample configuration:
#
#     config :logger, :default_handler,
#       level: :info
#
#     config :logger, :default_formatter,
#       format: "$date $time [$level] $metadata$message\n",
#       metadata: [:user_id]
#
