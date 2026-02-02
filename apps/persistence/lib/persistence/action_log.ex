defmodule Persistence.ActionLog do
  @moduledoc """
  动作日志表（Action Logs）。
  """

  use Ecto.Schema

  @primary_key {:id, :binary_id, autogenerate: true}

  schema "action_logs" do
    field(:action, :string)
    field(:payload, :map)
    field(:tenant_id, :string)
    field(:user_id, :string)
    field(:result, :string)

    timestamps(type: :utc_datetime_usec)
  end

  @spec record(String.t(), map(), map(), String.t()) :: :ok | {:error, term()}
  def record(action, payload, context, result) do
    changeset =
      %__MODULE__{}
      |> Ecto.Changeset.change(%{
        action: action,
        payload: payload,
        tenant_id: Map.get(context, :tenant_id),
        user_id: Map.get(context, :user_id),
        result: result
      })

    case Persistence.Repo.insert(changeset) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end
end
