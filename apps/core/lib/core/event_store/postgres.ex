defmodule Core.EventStore.Postgres do
  @moduledoc """
  Postgres 事件存储（append-only）。

  备注：具体实现委托给 Persistence.EventStore.Postgres。
  """

  @type event_name :: atom()
  @type payload :: map()
  @type metadata :: map()

  @spec append(event_name, payload, metadata) :: :ok | {:error, term()}
  def append(event_name, payload, metadata) do
    Persistence.EventStore.Postgres.append(event_name, payload, metadata)
  end
end
