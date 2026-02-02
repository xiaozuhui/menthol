defmodule Runtime.Lifecycle do
  @moduledoc """
  模块生命周期管理与热升级入口（骨架）。
  """

  @spec start(atom()) :: :ok | {:error, term()}
  def start(app_name) do
    Application.ensure_all_started(app_name)
    :ok
  rescue
    error -> {:error, error}
  end

  @spec stop(atom()) :: :ok | {:error, term()}
  def stop(app_name) do
    Application.stop(app_name)
    :ok
  rescue
    error -> {:error, error}
  end

  @spec hot_upgrade(atom(), Runtime.UpgradePlan.t()) :: :ok | {:error, term()}
  def hot_upgrade(_app_name, %Runtime.UpgradePlan{rollback: nil}) do
    {:error, :rollback_required}
  end

  def hot_upgrade(app_name, %Runtime.UpgradePlan{} = plan) do
    Runtime.UpgradeOrchestrator.run(app_name, plan)
  end
end
