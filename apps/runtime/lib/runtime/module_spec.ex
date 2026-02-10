defmodule Runtime.ModuleSpec do
  @moduledoc """
  模块标准接口（契约）。
  """

  @type t :: %__MODULE__{
          app_name: atom(),
          version: String.t(),
          dependencies: [String.t()],
          version_constraints: %{String.t() => String.t()},
          dependency_list: [{String.t(), String.t() | nil}],
          web_prefix: String.t(),
          permissions: [String.t()],
          models: [Core.Metadata.Model.t()],
          ui_components: [map()],
          ui_schema_path: String.t() | nil,
          ui_schema_version: String.t() | nil,
          live_view_module: atom() | nil
        }

  defstruct [
    :app_name,
    :version,
    :web_prefix,
    dependencies: [],
    version_constraints: %{},
    dependency_list: [],
    permissions: [],
    models: [],
    ui_components: [],
    ui_schema_path: nil,
    ui_schema_version: nil,
    live_view_module: nil
  ]
end
