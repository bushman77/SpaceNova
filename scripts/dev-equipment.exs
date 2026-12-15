# Load explicitly in a running local dev IEx server. No automatic grants,
# production usage. The explicit move_to_earth_start helper is opt-in.
defmodule SpaceNova.DevEquipmentPlaytest do
  alias Core.Capability.Requirements
  alias Core.Inventory.{Catalog, ItemDefinition}
  alias SpaceNova.IndustrialInventory, as: Inventory
  alias SpaceNova.World.EquipmentAsset

  # Existing local pilot created before surface-first registration. Logout
  # before calling; refuse progressed voyages and never change ship/inventory.
  def move_to_earth_start(username) when is_binary(username) do
    unless Mix.env() == :dev and System.get_env("SPACENOVA_LOOPBACK_ONLY") == "1" and
             System.get_env("SPACENOVA_LOCAL_PLAYTEST") == "1" do
      raise "Explicit loopback-only development playtest required"
    end
    account = SpaceNova.Accounts.get_by_username(username) || raise("Local pilot account not found")
    alias Core.World.SessionManager
    alias Core.Universe.Navigation
    with :error <- SessionManager.fetch_player(SessionManager, account.id),
         {:ok, %{status: :idle, location_id: "earth", voyage_number: 0} = navigation} <-
           Navigation.snapshot(Module.concat(SessionManager, Navigation), account.id),
         {:ok, ship} <- SpaceNova.Fleet.get_active_ship(account.id),
         {:ok, report} <- SpaceNova.PilotLocation.earth_start_report(ship.id) do
      SpaceNova.PilotLocation.save_passenger_pose(account.id, "sol:earth", navigation, report)
    else
      _ -> {:error, :pilot_must_be_logged_out_at_initial_earth_voyage}
    end
  end

  def provision(username) when is_binary(username) do
    unless Mix.env() == :dev and System.get_env("SPACENOVA_LOOPBACK_ONLY") == "1" and
             System.get_env("SPACENOVA_LOCAL_PLAYTEST") == "1" do
      raise "Explicit loopback-only development playtest required"
    end

    root = Application.fetch_env!(:spacenova, :compiled_surface_root)
    unless Core.World.CompiledSurface.active?(), do: raise("Compiled Earth surface is not loaded")
    {:ok, asset} = EquipmentAsset.load(root, "territorial-claim", "0001")
    if asset.manifest["glb_sha256"] != "0dff4a25701e56256de5189836bb931dc3d47546b543294a36e351b9822d5aec",
      do: raise("Unexpected local equipment revision")

    account = SpaceNova.Accounts.get_by_username(username) || raise("Local pilot account not found")
    item_id = "dev_territorial_claim"
    item = %ItemDefinition{id: item_id, name: "Territorial Claim (DEV)", category: :equipment,
      mass_g: 1000, volume_ml: 1000, stack_limit: 1,
      requirements: %Requirements{id: item_id, category: :equipment}}
    definitions = [item | Enum.reject(Catalog.all(), &(&1.id == item_id))]
    :ok = Catalog.validate(definitions)
    binding = %{item_id: item_id, key: asset.key, revision: asset.revision, root: root,
      model_sha256: asset.manifest["glb_sha256"], manifest_sha256: asset.manifest_sha256}
    Application.put_env(:core, :inventory_catalog, definitions)
    configured = Application.get_env(:spacenova, :placeable_equipment, %{})
    Application.put_env(:spacenova, :placeable_equipment, Map.put(configured, item_id, binding))

    {:ok, snapshot} = Inventory.personal_snapshot(account.id)
    inventory_id =
      case snapshot.inventory_id do
        nil ->
          {:ok, storage} = Inventory.provision(account.id, "personal", "personal", 100_000, 100_000)
          storage.id
        id -> id
      end
    Inventory.grant(account.id, inventory_id, item_id, 1, "dev-territorial-claim-preview-v1")
  end
end
