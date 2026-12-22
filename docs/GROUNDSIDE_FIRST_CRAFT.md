# Groundside — first gathering and crafting

The approved Earth opening begins at Continental Gateway in ordinary clothing, with an empty backpack, zero credits and no usable tools. The first milestone is to make and power a Basic Cutter from materials gathered on foot. The [Groundside chapter](story/01-sol/00-groundside.md) follows that opening through the proposed SunRacer repair and first flight.

## Play the opening on the development surface

Groundside gathering and personal crafting require a commissioned Continental Gateway surface in a development server with `SPACENOVA_LOOPBACK_ONLY=1` and `SPACENOVA_LOCAL_PLAYTEST=1`. The habitat sidecar supplies the wild fibre, branches and stone. If only manufactured debris appears, check that the commissioned revision loaded its resource habitats. [Runtime configuration](../config/runtime.exs) · [Surface implementation notes](GROUNDSIDE_EXPLORATION.md)

### Meet the Gateway crew

Start the server with the local playtest flags above and launch the current desktop build. Look for the signs above the open south-facing entrances. Walk inside to within 2.5 m of a crew member and use **E** or **R3** to talk. Use the D-pad and **A** for choices or **B** to leave. The standard ground HUD shows your current direction. Each job needs a separate acceptance.

1. **Report to the Yard.** Head northwest from the pad to the **Shuttle Terminal** and talk to the blue attendant. Accept the job, then go east to the **Freight Depot** and check in with the supervisor in orange.
2. **Tool Check.** Accept the supervisor’s offer. Ask for the parts list. Follow steps 1–3 below or equip your existing tools. Take them to Anika Rao in green inside the **Research Facility** north of the depot and show her the kit. Press **R** in the settlement if the pack needs charging.
3. **First Cut.** Accept Anika’s offer before mining. Complete step 4 below, then submit the record to Elias Mercer in purple inside the **Inspection Office** southwest of the pad. Walk around to the south side to find the entrance. You keep the material.

To retry, reopen the relevant conversation. The shuttle remains free. A reconnect restores the saved step. A missing offer on a fresh pilot means you should check the local playtest flags, commissioned revision, crew posts and resource habitats.

### Build your kit

1. **Gather by hand.** Head for the debris patches along the Gateway’s eastern perimeter for scrap metal, copper wire, polymer scrap and salvaged cells. Look for plant fibre on grassy ground beyond the developed core. Approach within 2 m and press **E** or **R3** at the resource prompt.
2. **Collect enough for both tools.** Starting from an empty backpack, gather **6 scrap metal, 4 plant fibre, 3 polymer scrap, 3 copper wire and 2 salvaged energy cells**. This covers the pack and cutter together, including both units of Basic Polymer.
3. **Craft and equip.** In personal crafting, make **Basic Polymer twice**, then one **Basic Power Pack** and one **Basic Cutter**. Equip the pack in the power-pack slot. Equip the cutter in Primary or Secondary and select that hand. You can do all three recipes before using a bench or claiming land.
4. **Make the first powered cut.** Aim at a full granite deposit within 4 m and hold the cutter on target for three seconds. A completed cut gives **12 granite** and spends **6,000 J** from a **60,000 J** pack. A loose stone gives **1 granite** by hand. A cancelled cut spends no charge. The same tool can extract iron ore.
5. **Recharge.** Return to the developed settlement core and press **R** to refill the equipped pack. Check its charge in Inventory before heading back out.

Training progress is stored separately in `sol.groundside.gateway`. Gathering and crafting remain available before accepting a job. Registration currently places the pilot on Earth and provisions a starter ship with an orbital berth. Recovering a grounded hull remains the campaign goal. [Earth start](../apps/spacenova/lib/spacenova/pilot_location.ex) · [Chapter rules](../apps/spacenova/lib/spacenova/story/groundside.ex)

## Resource reference

Each successful collection depletes that generation for the collecting pilot. Sites replenish after a cooldown. Replaying the same collection gives no extra materials. The world asset keys below are proposed art bindings. [Surface gathering](../apps/spacenova/lib/spacenova/world/surface_gathering.ex) · [Habitat yields](../apps/spacenova/lib/spacenova/world/resource_habitats.ex)

| Hand-gathered item | Where to look | Units per collection | Proposed world asset key |
| --- | --- | ---: | --- |
| Plant fibre | Grassy habitat | 4 | `plant_fibre_clump` |
| Branch | Near trees | 2 | `branch_debris` |
| Granite | Loose stone | 1 | `loose_granite` |
| Scrap metal | Perimeter debris | 3 | `scrap_metal_pile` |
| Polymer scrap | Perimeter debris | 2 | `polymer_debris` |
| Copper wire | Perimeter debris | 2 | `discarded_electronics` |
| Salvaged energy cell | Perimeter debris | 1 | `energy_cell_salvage` |

## Personal recipes

Each recipe makes one output. For the power pack, process the polymer scrap and fibre into Basic Polymer first. [Recipe definitions](../apps/core/lib/core/inventory/personal_craft.ex)

| Output | Inputs per craft | Use |
| --- | --- | --- |
| Basic Polymer | 1 polymer scrap, 1 plant fibre | Crafting material |
| Basic Power Pack | 3 scrap metal, 2 copper wire, 2 salvaged energy cells, 2 Basic Polymer | Power-pack slot |
| Basic Cutter | 3 scrap metal, 2 plant fibre, 1 polymer scrap, 1 copper wire | Held mining tool |
| Fibre Wraps | 4 plant fibre | Hands |
| Improvised Boots | 2 plant fibre, 1 polymer scrap | Feet |
| Scrap Vest | 5 scrap metal, 3 plant fibre | Body |
| Utility Sling | 3 plant fibre, 1 branch | Back |
| Basic Research Bench | 3 scrap metal, 2 branches, 1 copper wire, 1 salvaged energy cell | Portable research |
| Territorial Claim | 3 scrap metal, 1 copper wire, 1 Basic Polymer, 1 salvaged energy cell | Establish a plot |
| Construction Projector | 2 scrap metal, 1 copper wire, 1 Basic Polymer | Held building tool |

## Where the opening leads

**Research and construction are available in the playtest.** Carry the Basic Research Bench into the settlement. In Technology, complete Foundation Engineering (2 scrap metal and 1 branch across its stages), then Basic Masonry (3 granite). To build, place a Territorial Claim on eligible land outside the settlement, equip the Construction Projector and charged pack, and confirm a researched design inside your plot. Players can build granite foundations, walls, doorways and stairs. A permanent base is optional in the opening design. [Research stages](../apps/core/lib/core/technology/starter_research.ex) · [Claim and building rules](GROUNDSIDE_EXPLORATION.md#territorial-claim-starter-commissioning)

**The ship-recovery objectives are planned.** Survey the grounded hull and recover its drive specification plate, extract and refine the required alloy, research the drive, fabricate and fit its component, obtain yard sign-off and take that hull into orbit. The chapter design keeps a public-facility route open for pilots who do not build a base. [Groundside chapter](story/01-sol/00-groundside.md) · [Groundside infrastructure](GROUNDSIDE_INFRASTRUCTURE.md)

## Playtest acceptance

Start with an empty backpack, follow the five opening steps, then reconnect and check the items, selected equipment and pack charge. Check a cancelled cut and a completed cut separately, including a replay of the completed request. The server should grant the mineral and spend charge only once. Native-client verification of this walkthrough is pending. [Crafting regression tests](../apps/spacenova/test/spacenova/personal_craft_test.exs) · [Gathering, power and research regression tests](../apps/spacenova/test/spacenova/world/surface_gathering_test.exs)

## Original AI3D asset brief

Generate original reusable GLB assets under the SpaceNova project, using the seven world asset keys in the table above for gathering nodes, and the original pack, cutter and four wearable keys for their item models. These keys are proposed logical bindings, not published asset IDs.

Prioritize plant fibre clump, scrap pile, loose granite, polymer debris, branch debris, discarded electronics, energy cell salvage, Basic Power Pack and Basic Cutter. Fibre Wraps, Improvised Boots, Scrap Vest and Utility Sling follow when wearable model attachment and fitting are ready. Inventory icons may be rendered from the item models; no need to put each inventory stack into the world. Ground props require metre-scale dimensions, ground origin and interaction metadata. The power pack needs a wearable attachment in the power_pack slot, independent of the back/utility-sling slot. The cutter needs a hand-grip anchor and a separate held-item presentation; wearable meshes need a compatible character rig and attachment contract. Use the existing validated asset workflow rather than assuming industrial-placeable equipment metadata fits every category. AI3D owns visual assets; SpaceNova owns yields, inventory, recipes, eligibility and game effects. No asset generation or publishing is performed by this specification.
