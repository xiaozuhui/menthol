defmodule Runtime.UpgradeOrchestrator do
  @moduledoc """
  热升级执行器：预检 → 升级 → 验证 → 提交/回滚 → 清理。
  """

  @spec run(atom(), Runtime.UpgradePlan.t()) :: :ok | {:error, term()}
  def run(_app_name, %Runtime.UpgradePlan{} = plan) do
    with :ok <- call(plan.precheck),
         :ok <- call(plan.upgrade),
         :ok <- call(plan.verify || fn -> Runtime.UpgradeMetricsGate.verify() end) do
      _ = enter_forward_compat(plan.forward_compat_period)
      result = call(plan.cleanup)
      _ = enter_cleanup(plan.cleanup_phase)
      result
    else
      {:error, reason} ->
        _ = call(plan.rollback)
        {:error, reason}
    end
  end

  defp enter_forward_compat(0), do: :ok

  defp enter_forward_compat(seconds) when is_integer(seconds) and seconds > 0 do
    Process.sleep(seconds * 1000)
    :ok
  end

  defp enter_cleanup(0), do: :ok

  defp enter_cleanup(seconds) when is_integer(seconds) and seconds > 0 do
    Process.sleep(seconds * 1000)
    :ok
  end

  defp call(nil), do: :ok

  defp call(fun) when is_function(fun, 0) do
    fun.()
  rescue
    error -> {:error, error}
  end
end
