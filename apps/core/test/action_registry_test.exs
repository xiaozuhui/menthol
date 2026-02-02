defmodule Core.ActionRegistryTest do
  use ExUnit.Case, async: false

  setup do
    Application.put_env(:core, :action_log_enabled, false)

    unless Process.whereis(Core.ActionRegistry) do
      {:ok, _pid} = Core.ActionRegistry.start_link([])
    end

    :ok = Core.ActionRegistry.reset()
    :ok
  end

  test "executes action when permission granted" do
    Core.ActionRegistry.register("demo.create", fn _payload, _ctx -> :ok end, "demo.create")

    assert :ok ==
             Core.ActionRegistry.execute("demo.create", %{}, %{permissions: ["demo.create"]})
  end

  test "rejects when permission missing" do
    Core.ActionRegistry.register("demo.create", fn _payload, _ctx -> :ok end, "demo.create")

    assert {:error, :permission_denied} ==
             Core.ActionRegistry.execute("demo.create", %{}, %{permissions: []})
  end

  test "unknown action returns error" do
    assert {:error, :action_not_found} ==
             Core.ActionRegistry.execute("missing", %{}, %{permissions: []})
  end
end
