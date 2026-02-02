defmodule Gateway.TraceIdInjector do
  @moduledoc """
  生成并注入 trace_id。
  """

  @spec inject(map()) :: map()
  def inject(context) when is_map(context) do
    Map.put_new(context, :trace_id, generate_trace_id())
  end

  defp generate_trace_id do
    16
    |> :crypto.strong_rand_bytes()
    |> Base.encode16(case: :lower)
  end
end
