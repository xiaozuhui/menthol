defmodule Runtime.ModuleLoader do
  @moduledoc """
  模块加载器：负责模块包验证、迁移、注册与启动。
  """

  use GenServer

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @spec load_module(String.t(), Runtime.ModuleSpec.t()) :: :ok | {:error, term()}
  def load_module(_zip_path, %Runtime.ModuleSpec{} = spec) do
    GenServer.call(__MODULE__, {:load_module, spec})
  end

  @impl true
  def init(state), do: {:ok, state}

  @impl true
  def handle_call({:load_module, spec}, _from, state) do
    spec = load_ui_schema(spec)

    with :ok <- register_models(spec.models),
         :ok <- register_permissions(spec.permissions),
         :ok <- publish_module_loaded(spec) do
      {:reply, :ok, Map.put(state, spec.app_name, spec)}
    end
  end

  defp register_models(models) do
    models
    |> Enum.reduce_while(:ok, fn model, _acc ->
      case Core.MetadataEngine.register_model(model) do
        :ok -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp register_permissions(_permissions), do: :ok

  defp publish_module_loaded(%Runtime.ModuleSpec{} = spec) do
    payload = %{
      app_name: spec.app_name,
      app_id: spec.app_id,
      app_label: spec.app_label,
      app_order: spec.app_order,
      app_visible: spec.app_visible,
      web_prefix: spec.web_prefix,
      ui_components: spec.ui_components,
      live_view_module: spec.live_view_module
    }

    metadata = %{
      event_id: generate_event_id(),
      dedup_key: "module_loaded:" <> Atom.to_string(spec.app_name),
      occurred_at: DateTime.utc_now(),
      tenant_id: "system"
    }

    Core.EventBus.publish(:module_loaded, payload, metadata)
  end

  defp load_ui_schema(%Runtime.ModuleSpec{ui_schema_path: nil} = spec), do: spec

  defp load_ui_schema(%Runtime.ModuleSpec{ui_schema_path: path} = spec) do
    components =
      case Core.UIXmlParser.parse_file(path, spec.ui_schema_version) do
        {:ok, parsed} -> parsed
        {:error, _} -> []
      end

    Map.update!(spec, :ui_components, fn existing -> existing ++ components end)
  end

  defp generate_event_id do
    16
    |> :crypto.strong_rand_bytes()
    |> Base.encode16(case: :lower)
  end
end
