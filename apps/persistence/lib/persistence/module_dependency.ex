defmodule Persistence.ModuleDependency do
  @moduledoc """
  模块依赖关系表。
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  @timestamps_opts [updated_at: false]

  @type t :: %__MODULE__{
          id: integer() | nil,
          module_name: String.t(),
          dependency_name: String.t(),
          version_constraint: String.t() | nil,
          load_order: integer() | nil,
          inserted_at: DateTime.t() | nil
        }

  schema "module_dependencies" do
    field(:module_name, :string)
    field(:dependency_name, :string)
    field(:version_constraint, :string)
    field(:load_order, :integer)
    timestamps()
  end

  @spec list_by_module(String.t()) :: [t()]
  def list_by_module(module_name) when is_binary(module_name) do
    Persistence.Repo.all(
      from(d in __MODULE__,
        where: d.module_name == ^module_name,
        order_by: [asc: d.load_order, asc: d.dependency_name]
      )
    )
  end

  @spec replace_for_module(String.t(), [{String.t(), String.t() | nil}], integer() | nil) ::
          {:ok, integer()} | {:error, term()}
  def replace_for_module(module_name, dependencies, load_order)
      when is_binary(module_name) and is_list(dependencies) do
    Persistence.Repo.transaction(fn ->
      Persistence.Repo.delete_all(from(d in __MODULE__, where: d.module_name == ^module_name))

      Enum.each(dependencies, fn {dependency_name, version_constraint} ->
        %__MODULE__{}
        |> changeset(%{
          module_name: module_name,
          dependency_name: dependency_name,
          version_constraint: version_constraint,
          load_order: load_order
        })
        |> Persistence.Repo.insert!()
      end)

      length(dependencies)
    end)
  end

  defp changeset(struct, attrs) do
    struct
    |> cast(attrs, [:module_name, :dependency_name, :version_constraint, :load_order])
    |> validate_required([:module_name, :dependency_name])
  end
end
