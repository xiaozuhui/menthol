defmodule Persistence.ModuleRegistry do
  @moduledoc """
  模块安装登记表。
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  @type t :: %__MODULE__{
          id: integer() | nil,
          module_name: String.t(),
          version: String.t(),
          status: String.t(),
          enabled: boolean(),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "module_registry" do
    field(:module_name, :string)
    field(:version, :string)
    field(:status, :string, default: "installed")
    field(:enabled, :boolean, default: true)
    timestamps()
  end

  @spec list_installed() :: [t()]
  def list_installed do
    Persistence.Repo.all(from(m in __MODULE__, where: m.status == "installed"))
  end

  @spec list_enabled() :: [t()]
  def list_enabled do
    Persistence.Repo.all(
      from(m in __MODULE__, where: m.status == "installed" and m.enabled == true)
    )
  end

  @spec get_by_name(String.t()) :: t() | nil
  def get_by_name(name) when is_binary(name) do
    Persistence.Repo.one(from(m in __MODULE__, where: m.module_name == ^name))
  end

  @spec upsert(String.t(), String.t()) :: {:ok, t()} | {:error, term()}
  def upsert(name, version) when is_binary(name) and is_binary(version) do
    case get_by_name(name) do
      nil ->
        %__MODULE__{}
        |> changeset(%{module_name: name, version: version, status: "installed", enabled: true})
        |> Persistence.Repo.insert()

      record ->
        record
        |> changeset(%{version: version, status: "installed", enabled: true})
        |> Persistence.Repo.update()
    end
  end

  @spec mark_uninstalled(String.t()) :: {:ok, t()} | {:error, term()}
  def mark_uninstalled(name) when is_binary(name) do
    case get_by_name(name) do
      nil ->
        {:error, :module_not_found}

      record ->
        record
        |> changeset(%{status: "uninstalled", enabled: false})
        |> Persistence.Repo.update()
    end
  end

  @spec enable(String.t()) :: {:ok, t()} | {:error, term()}
  def enable(name) when is_binary(name) do
    case get_by_name(name) do
      nil ->
        {:error, :module_not_found}

      record ->
        record
        |> changeset(%{enabled: true})
        |> Persistence.Repo.update()
    end
  end

  @spec disable(String.t()) :: {:ok, t()} | {:error, term()}
  def disable(name) when is_binary(name) do
    case get_by_name(name) do
      nil ->
        {:error, :module_not_found}

      record ->
        record
        |> changeset(%{enabled: false})
        |> Persistence.Repo.update()
    end
  end

  @spec list_dependencies(String.t()) :: [Persistence.ModuleDependency.t()]
  def list_dependencies(name) when is_binary(name) do
    Persistence.ModuleDependency.list_by_module(name)
  end

  defp changeset(struct, attrs) do
    struct
    |> cast(attrs, [:module_name, :version, :status, :enabled])
    |> validate_required([:module_name, :version, :status])
  end
end
