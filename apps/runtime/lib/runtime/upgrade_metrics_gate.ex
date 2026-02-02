defmodule Runtime.UpgradeMetricsGate do
  @moduledoc """
  指标门控：用于在升级后判断是否通过验证。

  备注：当前为占位实现，后续可接入监控系统。
  """

  @spec verify() :: :ok | {:error, term()}
  def verify do
    :ok
  end
end
