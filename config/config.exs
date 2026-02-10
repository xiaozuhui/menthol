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

env = config_env()
config_dir = Path.expand("../conf", __DIR__)
env_file = Path.join(config_dir, "app.#{env}.toml")
default_file = Path.join(config_dir, "app.toml")

config_file =
  cond do
    File.exists?(env_file) -> env_file
    File.exists?(default_file) -> default_file
    true -> nil
  end

parse_value = fn quoted ->
  cond do
    String.starts_with?(quoted, "\"") and String.ends_with?(quoted, "\"") ->
      quoted
      |> String.trim_leading("\"")
      |> String.trim_trailing("\"")

    quoted in ["true", "false"] ->
      quoted == "true"

    match?({_, ""}, Integer.parse(quoted)) ->
      {int, ""} = Integer.parse(quoted)
      int

    match?({_, ""}, Float.parse(quoted)) ->
      {flt, ""} = Float.parse(quoted)
      flt

    true ->
      quoted
  end
end

put_section_value = fn acc, section, key, value ->
  if is_nil(section) do
    Map.put(acc, key, value)
  else
    current = Map.get(acc, section, %{})
    Map.put(acc, section, Map.put(current, key, value))
  end
end

parse_toml = fn content ->
  lines = String.split(content, ~r/\r?\n/)

  Enum.reduce(lines, {%{}, nil}, fn line, {acc, section} ->
    cleaned =
      line
      |> String.split("#", parts: 2)
      |> List.first()
      |> String.trim()

    cond do
      cleaned == "" ->
        {acc, section}

      String.starts_with?(cleaned, "[") and String.ends_with?(cleaned, "]") ->
        new_section =
          cleaned
          |> String.trim_leading("[")
          |> String.trim_trailing("]")
          |> String.trim()

        {acc, new_section}

      true ->
        case String.split(cleaned, "=", parts: 2) do
          [key, value] ->
            key = String.trim(key)
            value = value |> String.trim() |> parse_value.()
            {put_section_value.(acc, section, key, value), section}

          _ ->
            {acc, section}
        end
    end
  end)
  |> elem(0)
end

config_data =
  case config_file do
    nil ->
      raise "Missing config file. Please create #{default_file} (or #{env_file})."

    path ->
      path
      |> File.read!()
      |> parse_toml.()
  end

get_in_config = fn keys, default ->
  value = get_in(config_data, Enum.map(keys, &Access.key(&1)))
  if is_nil(value), do: default, else: value
end

config :persistence, Persistence.Repo,
  database: get_in_config.(["persistence", "database"], "erp_platform"),
  username: get_in_config.(["persistence", "username"], "postgres"),
  password: get_in_config.(["persistence", "password"], "postgres"),
  hostname: get_in_config.(["persistence", "hostname"], "localhost"),
  port: get_in_config.(["persistence", "port"], 5432),
  pool_size: get_in_config.(["persistence", "pool_size"], 10)

config :persistence,
  ecto_repos: [Persistence.Repo],
  event_dedup_window_seconds: get_in_config.(["persistence", "event_dedup_window_seconds"], 300),
  event_outbox_poll_interval_ms:
    get_in_config.(["persistence", "event_outbox_poll_interval_ms"], 500),
  event_outbox_idle_interval_ms:
    get_in_config.(["persistence", "event_outbox_idle_interval_ms"], 2000),
  event_outbox_batch_size: get_in_config.(["persistence", "event_outbox_batch_size"], 200),
  event_outbox_backoff_seconds:
    get_in_config.(["persistence", "event_outbox_backoff_seconds"], 10)

config :core,
  action_log_enabled: get_in_config.(["core", "action_log_enabled"], true)

config :presentation, Presentation.Endpoint,
  url: [host: get_in_config.(["presentation", "host"], "localhost")],
  http: [ip: {0, 0, 0, 0}, port: get_in_config.(["presentation", "port"], 4000)],
  secret_key_base: get_in_config.(["presentation", "secret_key_base"], String.duplicate("a", 64)),
  render_errors: [view: Presentation.ErrorView, accepts: ~w(html json), layout: false],
  pubsub_server: Presentation.PubSub,
  live_view: [signing_salt: get_in_config.(["presentation", "signing_salt"], "change_me")],
  server: true

config :runtime,
  modules_path:
    Path.expand(
      get_in_config.(["runtime", "modules_path"], "modules"),
      Path.expand("..", __DIR__)
    ),
  modules_paths: [
    Path.expand("system_modules", Path.expand("..", __DIR__)),
    Path.expand("custom_modules", Path.expand("..", __DIR__))
  ]

config :lager,
  handlers: [
    {:lager_console_backend, [{:level, :info}]},
    {:lager_file_backend,
     [file: ~c"log/erp_platform.log", level: :info, size: 10_485_760, count: 5]}
  ],
  error_logger_redirect: false,
  crash_log: ~c"log/crash.log",
  crash_log_msg_size: 65536,
  crash_log_size: 10_485_760,
  crash_log_count: 5

# Sample configuration:
#
#     config :logger, :default_handler,
#       level: :info
#
#     config :logger, :default_formatter,
#       format: "$date $time [$level] $metadata$message\n",
#       metadata: [:user_id]
#
