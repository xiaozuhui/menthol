defmodule Core.TransactionCoordinator do
  @moduledoc """
  简化的 Saga 协调器：顺序执行步骤，失败触发补偿。
  """

  @type step :: {(-> any()), (-> any())}

  @spec run([step]) :: :ok | {:error, term()}
  def run(steps) when is_list(steps) do
    do_run(steps, [])
  end

  defp do_run([], _compensations), do: :ok

  defp do_run([{action, compensate} | rest], compensations) do
    case safe_call(action) do
      :ok ->
        do_run(rest, [compensate | compensations])

      {:error, reason} ->
        compensations |> Enum.each(&safe_call/1)
        {:error, reason}
    end
  end

  defp safe_call(fun) when is_function(fun, 0) do
    case fun.() do
      :ok -> :ok
      other -> {:error, other}
    end
  rescue
    error -> {:error, error}
  end
end
