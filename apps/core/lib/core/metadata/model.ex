defmodule Core.Metadata.Model do
  @moduledoc """
  模型元数据结构体。
  """

  @type t :: %__MODULE__{
          name: String.t(),
          module: atom(),
          table_name: String.t(),
          fields: [Core.Metadata.Field.t()],
          row_level_policy: Core.Metadata.Policy.t()
        }

  defstruct [:name, :module, :table_name, :row_level_policy, fields: []]
end

defmodule Core.Metadata.Field do
  @moduledoc """
  字段元数据结构体。
  """

  @type t :: %__MODULE__{
          name: String.t(),
          type: atom(),
          reference_to: String.t() | nil
        }

  defstruct [:name, :type, :reference_to]
end

defmodule Core.Metadata.Policy do
  @moduledoc """
  行级策略结构体。
  """

  @type t :: %__MODULE__{
          type: :tenant_only | :owner_only | :dept_scope | :custom,
          rule: String.t()
        }

  defstruct [:type, :rule]
end
