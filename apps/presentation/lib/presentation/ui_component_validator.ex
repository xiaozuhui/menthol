defmodule Presentation.UIComponentValidator do
  @moduledoc """
  UI 组件最小校验器。
  """

  @spec validate(map()) :: :ok | {:error, term()}
  def validate(%{type: :menu_item, label: label, path: path})
      when is_binary(label) and is_binary(path),
      do: :ok

  def validate(%{type: :card, title: title, value: value})
      when is_binary(title) and is_binary(value),
      do: :ok

  def validate(%{type: :form, title: title}) when is_binary(title), do: :ok

  def validate(%{type: :form, title: title, fields: fields})
      when is_binary(title) and is_list(fields),
      do: :ok

  def validate(%{type: :table, title: title, columns: columns})
      when is_binary(title) and is_list(columns),
      do: :ok

  def validate(%{type: :table, title: title, columns: columns, data_source: source})
      when is_binary(title) and is_list(columns) and is_binary(source),
      do: :ok

  def validate(%{type: :table, title: title, columns: columns, page_size: page_size})
      when is_binary(title) and is_list(columns) and (is_integer(page_size) or is_nil(page_size)),
      do: :ok

  def validate(%{type: :tabs, title: title, tabs: tabs})
      when is_binary(title) and is_list(tabs),
      do: :ok

  def validate(%{type: :tabs, title: title, tabs: tabs, default_index: index})
      when is_binary(title) and is_list(tabs) and (is_integer(index) or is_nil(index)),
      do: :ok

  def validate(_), do: {:error, :invalid_ui_component}
end
