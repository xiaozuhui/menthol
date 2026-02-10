defmodule Core.UIXmlParser do
  @moduledoc """
  UI XML 解析器：将 XML 描述转为 UI 组件列表。

  支持：
  - <menu label="..." path="..." />
  - <card title="..." value="..." />
  - <form title="..."> <field name="..." type="..." /> ... </form>
  """

  @spec parse_file(String.t(), String.t() | nil) :: {:ok, [map()]} | {:error, term()}
  def parse_file(path, expected_version \\ nil) when is_binary(path) do
    with {:ok, xml} <- File.read(path) do
      parse_string(xml, expected_version)
    end
  end

  @spec parse_string(String.t(), String.t() | nil) :: {:ok, [map()]} | {:error, term()}
  def parse_string(xml, expected_version \\ nil) when is_binary(xml) do
    try do
      {doc, _} = :xmerl_scan.string(String.to_charlist(xml))
      root = List.first(:xmerl_xpath.string(~c"/ui", doc))
      :ok = ensure_version(root, expected_version)

      components =
        :xmerl_xpath.string(~c"/ui/*", doc)
        |> Enum.flat_map(&parse_node/1)

      {:ok, components}
    rescue
      error -> {:error, error}
    end
  end

  defp parse_node({:xmlElement, name, _, _, _, _, _, attributes, children, _, _, _}) do
    case to_string(name) do
      "menu" -> [build_menu(attributes)]
      "card" -> [build_card(attributes)]
      "form" -> [build_form(attributes, children)]
      "table" -> [build_table(attributes, children)]
      "tabs" -> [build_tabs(attributes, children)]
      _ -> []
    end
  end

  defp parse_node(_), do: []

  defp build_menu(attributes) do
    attrs = attrs_to_map(attributes)

    %{
      type: :menu_item,
      label: Map.get(attrs, "label"),
      path: Map.get(attrs, "path"),
      permission: Map.get(attrs, "permission")
    }
  end

  defp build_card(attributes) do
    attrs = attrs_to_map(attributes)

    %{
      type: :card,
      title: Map.get(attrs, "title"),
      value: Map.get(attrs, "value"),
      permission: Map.get(attrs, "permission")
    }
  end

  defp build_form(attributes, children) do
    attrs = attrs_to_map(attributes)

    fields =
      children
      |> Enum.filter(fn
        {:xmlElement, :field, _, _, _, _, _, _, _, _, _, _} -> true
        _ -> false
      end)
      |> Enum.map(fn {:xmlElement, :field, _, _, _, _, _, field_attrs, _field_children, _, _, _} ->
        field_attrs = attrs_to_map(field_attrs)

        %{
          name: Map.get(field_attrs, "name"),
          type: Map.get(field_attrs, "type"),
          section: Map.get(field_attrs, "section")
        }
      end)

    %{
      type: :form,
      title: Map.get(attrs, "title"),
      action: Map.get(attrs, "action"),
      permission: Map.get(attrs, "permission"),
      fields: fields
    }
  end

  defp build_table(attributes, children) do
    attrs = attrs_to_map(attributes)

    columns =
      children
      |> Enum.filter(fn
        {:xmlElement, :column, _, _, _, _, _, _, _, _, _, _} -> true
        _ -> false
      end)
      |> Enum.map(fn {:xmlElement, :column, _, _, _, _, _, column_attrs, _column_children, _, _,
                      _} ->
        col_attrs = attrs_to_map(column_attrs)

        %{
          name: Map.get(col_attrs, "name"),
          label: Map.get(col_attrs, "label")
        }
      end)

    %{
      type: :table,
      title: Map.get(attrs, "title"),
      data_source: Map.get(attrs, "data_source"),
      page_size: parse_int(Map.get(attrs, "page_size")),
      sort_by: Map.get(attrs, "sort_by"),
      sort_dir: Map.get(attrs, "sort_dir", "asc"),
      permission: Map.get(attrs, "permission"),
      columns: columns
    }
  end

  defp build_tabs(attributes, children) do
    attrs = attrs_to_map(attributes)

    tabs =
      children
      |> Enum.filter(fn
        {:xmlElement, :tab, _, _, _, _, _, _, _, _, _, _} -> true
        _ -> false
      end)
      |> Enum.map(fn {:xmlElement, :tab, _, _, _, _, _, tab_attrs, tab_children, _, _, _} ->
        tab_attrs = attrs_to_map(tab_attrs)

        fields =
          tab_children
          |> Enum.filter(fn
            {:xmlElement, :field, _, _, _, _, _, _, _, _, _, _} -> true
            _ -> false
          end)
          |> Enum.map(fn {:xmlElement, :field, _, _, _, _, _, field_attrs, _field_children, _, _,
                          _} ->
            field_attrs = attrs_to_map(field_attrs)

            %{
              name: Map.get(field_attrs, "name"),
              type: Map.get(field_attrs, "type"),
              section: Map.get(field_attrs, "section")
            }
          end)

        %{title: Map.get(tab_attrs, "title"), fields: fields}
      end)

    %{
      type: :tabs,
      title: Map.get(attrs, "title"),
      default_index: parse_int(Map.get(attrs, "default")),
      permission: Map.get(attrs, "permission"),
      tabs: tabs
    }
  end

  defp attrs_to_map(attributes) do
    attributes
    |> Enum.reduce(%{}, fn {:xmlAttribute, name, _, _, _, _, _, _, value, _}, acc ->
      Map.put(acc, to_string(name), to_string(value))
    end)
  end

  defp ensure_version(nil, _expected), do: :ok

  defp ensure_version({:xmlElement, :ui, _, _, _, _, _, attributes, _, _, _, _}, nil) do
    _ = attrs_to_map(attributes)
    :ok
  end

  defp ensure_version({:xmlElement, :ui, _, _, _, _, _, attributes, _, _, _, _}, expected)
       when is_binary(expected) do
    version = Map.get(attrs_to_map(attributes), "version")

    if version == expected do
      :ok
    else
      raise "ui_schema_version_mismatch"
    end
  end

  defp parse_int(nil), do: nil

  defp parse_int(value) when is_binary(value) do
    case Integer.parse(value) do
      {int, _} -> int
      :error -> nil
    end
  end
end
