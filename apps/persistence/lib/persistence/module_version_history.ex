defmodule Persistence.ModuleVersionHistory do
  @moduledoc """
  模块版本历史记录。
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  @type t :: %__MODULE__{
          id: integer() | nil,
          module_name: String.t(),
          version: String.t(),
          previous_version: String.t() | nil,
          action: String.t(),
          dependencies_snapshot: map() | nil,
          success: boolean(),
          error_message: String.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "module_version_history" do
    field(:module_name, :string)
    field(:version, :string)
    field(:previous_version, :string)
    field(:action, :string)
    field(:dependencies_snapshot, :map)
    field(:success, :boolean, default: true)
    field(:error_message, :string)
    timestamps()
  end

  @spec list_by_module(String.t()) :: [t()]
  def list_by_module(module_name) when is_binary(module_name) do
    Persistence.Repo.all(
      from(h in __MODULE__, where: h.module_name == ^module_name, order_by: [desc: h.inserted_at])
    )
  end

  @spec record(map()) :: {:ok, t()} | {:error, term()}
  def record(attrs) when is_map(attrs) do
    %__MODULE__{}
    |> changeset(attrs)
    |> Persistence.Repo.insert()
  end

  defp changeset(struct, attrs) do
    struct
    |> cast(attrs, [
      :module_name,
      :version,
      :previous_version,
      :action,
      :dependencies_snapshot,
      :success,
      :error_message
    ])
    |> validate_required([:module_name, :version, :action, :success])
  end
end
