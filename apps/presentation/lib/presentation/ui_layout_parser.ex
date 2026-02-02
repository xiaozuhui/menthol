defmodule Presentation.UILayoutParser do
  @moduledoc """
  UI 布局解析器（tabs/section）。

  约定：
  - form 可以包含 tabs/section 节点，解析为布局结构
  - 当前仅在渲染阶段读取结构，不影响字段定义
  """

  @spec group_fields_by_section(list()) :: list()
  def group_fields_by_section(fields) when is_list(fields) do
    # 简化实现：如果 field 带 section 属性，按 section 分组
    fields
    |> Enum.group_by(&Map.get(&1, :section, "Default"))
    |> Enum.map(fn {section, items} -> %{title: section, fields: items} end)
  end
end
