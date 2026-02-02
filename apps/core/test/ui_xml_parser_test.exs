defmodule Core.UIXmlParserTest do
  use ExUnit.Case, async: true

  test "parses menu, form action/permission and table attrs" do
    xml = """
    <ui version=\"1.0\">
      <menu label=\"Contacts\" path=\"/contacts/partners\" permission=\"contacts.partner.view\" />
      <form title=\"New Partner\" action=\"contacts.partner.create\" permission=\"contacts.partner.create\">
        <field name=\"name\" type=\"text\" section=\"Basic\" />
      </form>
      <table title=\"Orders\" data_source=\"erp_sales.recent_orders\" page_size=\"10\" sort_by=\"id\" sort_dir=\"desc\">
        <column name=\"id\" label=\"Order ID\" />
      </table>
    </ui>
    """

    {:ok, components} = Core.UIXmlParser.parse_string(xml, "1.0")

    menu = Enum.find(components, &(&1.type == :menu_item))
    assert menu.permission == "contacts.partner.view"

    form = Enum.find(components, &(&1.type == :form))
    assert form.action == "contacts.partner.create"
    assert form.permission == "contacts.partner.create"

    table = Enum.find(components, &(&1.type == :table))
    assert table.data_source == "erp_sales.recent_orders"
    assert table.page_size == 10
    assert table.sort_by == "id"
    assert table.sort_dir == "desc"
  end

  test "version mismatch returns error" do
    xml = "<ui version=\"2.0\"></ui>"
    assert {:error, _} = Core.UIXmlParser.parse_string(xml, "1.0")
  end
end
