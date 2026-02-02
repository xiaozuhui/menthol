defmodule Runtime.UpgradePlan do
  @moduledoc """
  升级/回滚计划描述。
  """

  @type t :: %__MODULE__{
          version: String.t(),
          rollback_version: String.t(),
          forward_compat_period: non_neg_integer(),
          cleanup_phase: non_neg_integer(),
          precheck: (-> :ok | {:error, term()}) | nil,
          upgrade: (-> :ok | {:error, term()}) | nil,
          verify: (-> :ok | {:error, term()}) | nil,
          rollback: (-> :ok | {:error, term()}) | nil,
          cleanup: (-> :ok | {:error, term()}) | nil
        }

  defstruct [
    :version,
    :rollback_version,
    forward_compat_period: 0,
    cleanup_phase: 0,
    precheck: nil,
    upgrade: nil,
    verify: nil,
    rollback: nil,
    cleanup: nil
  ]
end
