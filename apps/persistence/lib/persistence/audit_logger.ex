defmodule Persistence.AuditLogger do
  @moduledoc """
  审计日志记录器（骨架）。
  """

  require Logger

  @spec log(map()) :: :ok
  def log(entry) when is_map(entry) do
    Logger.info("audit_log=#{inspect(entry)}")
    :ok
  end
end
