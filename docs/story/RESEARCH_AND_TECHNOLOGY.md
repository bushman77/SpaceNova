# SpaceNova — Research and technology

**Revision:** 0.2 · 2026-12-03  
**Status:** Owner approved expanding the design to planet-specific research and manufactured access technology. The expansion catalogue, dependency details, ratings and balance are proposed for review before implementation. No technology, surface, construction or research gameplay is activated by this document.

**Related:** [Lore](LORE.md) · [Campaign](CAMPAIGN.md) · [Quest engine](QUEST_ENGINE.md) · [World events](WORLD_EVENTS.md) · [Persistence](QUEST_PERSISTENCE.md)

## 1. Design intent

Exploration produces knowledge. Knowledge enables technology. Technology expands civilization.

Research should create reasons to travel, observe, collect, cooperate and build. It must not become a universal experience bar, a login timer, a mandatory grind for every pilot, or a second campaign that all players must complete.

Humanity already has five centuries of interstellar history at the start of First Run. Players are not inventing basic spaceflight, electricity or habitats for the first time. They acquire access to established techniques, learn to reproduce and adapt them locally, and discover genuinely new applications where the lore permits. A basic licensed pilot retains existing ship functions and services without retroactive research requirements.

Research, fabrication, operation and legal authorization are different capabilities. A scientist can develop a design, a manufacturer can build it, a trader can distribute it, and a licensed operator can use it. Pilots may specialize or learn across disciplines. No permanent character class lock is proposed.

## 2. What actually advances research

| Input | Example activity | What it contributes |
| --- | --- | --- |
| Survey data | Scan a planet from orbit, map mineral deposits, monitor radiation | Observations tagged with source, environment and discipline |
| Physical samples | Recover ore, collect atmospheric samples with suitable equipment | Materials consumed by specific experiments |
| Engineering experience | Fabricate and instrument a prototype, conduct an approved trial | Verified test results, not repetitive crafting XP |
| Archives | Recover an existing design or purchase a technical reference | Knowledge or a project prerequisite, subject to access |
| Scientific expertise | Consult a researcher, work with an industrial laboratory | Project access, analysis, training and validation |

A project declares the evidence, samples, prerequisites, facility capabilities and validation steps it needs. Research Data (RD) is a proposed accounting unit for evidence credited within a discipline, not an interchangeable currency or tradable token. Typed evidence is more important than the numerical total; an astronomy scan cannot substitute for an experiment on seals.

A scanner records a verified observation. Repeating the same unchanged measurement must not mint unlimited progress. Distinct locations, conditions, specimens, verified improvements and specifically repeatable contracts may produce useful new evidence. Evidence definitions specify uniqueness and any repeatability rules. Credits and purchased samples may shorten collection work but do not bypass mandatory validation.

No time gate is necessary for the initial project. Later long-running experiments may have meaningful server-controlled processing time, if it reflects laboratory capacity, power, material consumption or logistics. Time alone cannot supply missing evidence or complete a required test.

### Core loop

1. Discover or obtain a research proposal.
2. Inspect requirements and choose to start it.
3. Acquire relevant observations, samples, technical documents or test results through gameplay.
4. Submit the required inputs at an authorized facility and conduct an experiment.
5. Validate the result and acquire the corresponding knowledge or blueprint entitlement.
6. Fabricate, purchase or commission suitable equipment; use it to access new opportunities.

Failure must be comprehensible and recoverable. The first implementation uses deterministic validation, not hidden random failure that consumes a player's entire investment. Experimental risk can be designed later with explicit costs and outcomes.

## 3. Research disciplines and dependency graph

Technologies form a directed acyclic graph (DAG), not a single linear leveling ladder. A node may require multiple prior technologies and a technology can contribute to several branches.

| Discipline | Example subjects |
| --- | --- |
| Engineering | Tools, fabrication, structural assembly, reliability |
| Materials science | Alloys, insulation, seals, radiation shielding |
| Energy systems | Solar generation, storage, distribution, reactors |
| Environmental science | Pressure, atmosphere, life support, radiation, thermal control |
| Survey and planetary science | Mapping, mineralogy, hazard measurement, site selection |
| Propulsion and navigation | Descent guidance, landing equipment, orbital operations |
| Automation and robotics | Mining machinery, maintenance, industrial control |
| Medicine and agriculture | Health systems and sustainable habitats |
| Defensive systems | Shields, defensive sensors and protective equipment |

Initial conceptual graph (identifiers illustrative):

| Technology ID | Prerequisites | Enables |
| --- | --- | --- |
| engineering.foundation | Existing introductory training or equivalent entitlement | Basic workshop methods |
| survey.planetary_basics | engineering.foundation | Survey instruments and site assessment |
| materials.structural_alloys | engineering.foundation | Structural components |
| energy.solar_power | engineering.foundation | Basic power modules |
| environment.life_support | engineering.foundation | Life-support equipment |
| construction.modular_assembly | materials.structural_alloys | Foundation and structural modules |
| construction.sealed_habitat | construction.modular_assembly, environment.life_support | Sealed habitat design |
| construction.basic_outpost | survey.planetary_basics, construction.sealed_habitat, energy.solar_power | Basic outpost construction kit |
| environment.thermal_protection | materials.structural_alloys, environment.life_support | Thermal protection modules |
| navigation.surface_landing | survey.planetary_basics, engineering.foundation | Landing qualification or equipment design |

The basic outpost is not automatically habitable on every world. Environmental compatibility, equipment ratings, site permissions, available construction resources and actual life-support capacity are checked independently. Additional technology may depend on these branches. Nothing in this graph overrides campaign travel restrictions or grants a new ship automatically.

### 3.1. Expansion catalogue (revision 0.2)

The owner requested planet-specific research and manufactured technology as a condition of hazardous-world access. The ten foundation nodes above remain unchanged. The following 78 candidate nodes extend them into a reusable expansion graph. IDs are proposed stable content identifiers, not runtime definitions. All listed prerequisites are conjunctive (AND); equivalent operating equipment or external licenses are governed by access policy, not graph traversal. A research entitlement enables the listed design or method, not an automatic item, permission, facility, settlement or safe landing. No research is required retroactively for existing lawful Earth passenger travel or current ship functions.

Each project will need typed evidence, appropriate facilities, prototype validation and explicit manufactured output definitions. Table outputs are design descriptions rather than committed blueprint IDs. Costs, quantities, ratings, project order and available NPC services remain unbalanced and require owner review. No new faction, location, ore deposit or lore fact is established here.

#### Shared planetary engineering

| Technology ID | Prerequisites | Enables design or capability |
| --- | --- | --- |
| survey.remote_sensing | survey.planetary_basics | Orbital topography, multispectral and atmospheric survey instruments |
| survey.field_geology | survey.planetary_basics | Field scanners, mineral samples and verified deposit maps |
| survey.hazard_mapping | survey.remote_sensing, survey.field_geology | Weather, radiation, slope, flood and geotechnical survey maps |
| engineering.precision_fabrication | engineering.foundation, materials.structural_alloys | Precision workshop, calibrated tools and quality control |
| materials.vacuum_seals | materials.structural_alloys, engineering.precision_fabrication | Vacuum-rated seals and pressure joints |
| materials.radiation_shielding | materials.structural_alloys, survey.hazard_mapping | Rated radiation protection panels |
| materials.high_temperature_alloys | materials.structural_alloys, environment.thermal_protection | Heat-resistant structural materials |
| materials.corrosion_resistance | materials.structural_alloys, engineering.precision_fabrication | Chemical-resistant coatings, seals and liners |
| materials.cryogenic_composites | materials.structural_alloys, environment.thermal_protection | Low-temperature structural and insulation components |
| materials.pressure_vessels | materials.vacuum_seals, engineering.precision_fabrication | Certified pressure containment components |
| energy.storage | energy.solar_power, engineering.precision_fabrication | Battery banks and mobile power storage |
| energy.distribution | energy.storage | Regulated power buses, metering and protection |
| energy.high_density_power | energy.distribution, materials.high_temperature_alloys | High-output power modules; specific generation method deferred |
| environment.active_thermal_control | environment.thermal_protection, energy.storage | Active heating and cooling loops |
| environment.radiation_protection | materials.radiation_shielding, environment.life_support | Dosimeters and rated protective systems |
| environment.vacuum_survival | environment.life_support, materials.vacuum_seals | Vacuum-rated suits and cabin life support |
| environment.dust_protection | materials.vacuum_seals, engineering.precision_fabrication | Dust seals, filters and maintenance tools |
| environment.atmospheric_analysis | survey.remote_sensing, environment.life_support | Atmosphere and contaminant measurement |
| environment.closed_loop_life_support | environment.vacuum_survival, energy.distribution | Water and air recovery, extended endurance |
| navigation.precision_descent | navigation.surface_landing, survey.hazard_mapping | Site-specific descent guidance and abort planning |
| navigation.surface_mapping | survey.hazard_mapping, navigation.surface_landing | Planetary waypoints, route risk estimates and navigation aids |

#### Planetary mobility, expedition and rescue

| Technology ID | Prerequisites | Enables design or capability |
| --- | --- | --- |
| mobility.all_terrain_rovers | engineering.precision_fabrication, energy.storage, navigation.surface_mapping | Basic wheeled ground rover and maintenance tools |
| mobility.rough_terrain | mobility.all_terrain_rovers, survey.hazard_mapping | Traction, suspension and recovery equipment |
| mobility.expedition_vehicles | mobility.rough_terrain, environment.closed_loop_life_support, energy.distribution | Enclosed long-range rover platform |
| mobility.watercraft | engineering.precision_fabrication, materials.corrosion_resistance, navigation.surface_mapping | Boats and flotation; requires suitable liquids and routes |
| mobility.atmospheric_flight | navigation.precision_descent, energy.high_density_power, environment.atmospheric_analysis | Aircraft designs for suitable atmospheres only |
| mobility.cargo_transport | mobility.all_terrain_rovers, engineering.precision_fabrication | Cargo vehicles and rated towing systems |
| expedition.field_shelters | construction.modular_assembly, environment.life_support | Deployable shelter, field supplies and repair kits |
| expedition.hazard_protection | expedition.field_shelters, survey.hazard_mapping | Terrain- and climate-specific personal protection |
| expedition.rescue_systems | navigation.surface_mapping, expedition.hazard_protection | Distress beacons, rescue tools and emergency recovery equipment |

#### Mercury: thermal and vacuum engineering

| Technology ID | Prerequisites | Enables design or capability |
| --- | --- | --- |
| mercury.thermal_validation | environment.active_thermal_control, materials.high_temperature_alloys, survey.hazard_mapping | Mercury-specific thermal-cycle and solar-exposure validation |
| mercury.surface_systems | mercury.thermal_validation, environment.vacuum_survival, environment.radiation_protection, navigation.precision_descent | Mercury-rated passenger descent, suits and surface modules |
| mercury.expedition_systems | mercury.surface_systems, mobility.expedition_vehicles | Mercury-rated rover and extended-duration field systems |
| mercury.habitat_systems | mercury.surface_systems, construction.sealed_habitat, environment.closed_loop_life_support, energy.distribution | Thermally rated stationary habitat |

#### Mars: low-pressure and dust engineering

| Technology ID | Prerequisites | Enables design or capability |
| --- | --- | --- |
| mars.atmosphere_validation | environment.atmospheric_analysis, environment.vacuum_survival, environment.dust_protection | Mars-specific low-pressure, dust and atmospheric test data |
| mars.surface_systems | mars.atmosphere_validation, environment.radiation_protection, environment.active_thermal_control, navigation.precision_descent | Mars-rated passenger descent, suit and sealed surface equipment |
| mars.expedition_systems | mars.surface_systems, mobility.expedition_vehicles | Dust-resistant pressurized exploration vehicles |
| mars.habitat_systems | mars.surface_systems, construction.sealed_habitat, environment.closed_loop_life_support, energy.distribution | Mars-rated habitat and life-support integration |

#### Venus: high-pressure, heat and chemical engineering

| Technology ID | Prerequisites | Enables design or capability |
| --- | --- | --- |
| venus.extreme_pressure | materials.pressure_vessels, materials.high_temperature_alloys, materials.corrosion_resistance | High-pressure/high-temperature containment design |
| venus.extreme_cooling | environment.active_thermal_control, energy.high_density_power, materials.high_temperature_alloys | High-capacity refrigeration and heat management |
| venus.atmosphere_validation | environment.atmospheric_analysis, venus.extreme_pressure, venus.extreme_cooling | Venus-specific pressure, heat and chemical endurance tests |
| venus.surface_systems | venus.atmosphere_validation, environment.closed_loop_life_support, navigation.precision_descent | Venus-rated descent capsule and sealed short-duration surface equipment |
| venus.expedition_systems | venus.surface_systems, mobility.expedition_vehicles | Sealed Venus-rated mobile platform; unprotected walking not permitted |
| venus.habitat_systems | venus.surface_systems, construction.sealed_habitat, energy.high_density_power | Long-duration rated surface installation, contingent on heat rejection and redundancy |

#### Moon, Pluto and other solid bodies

| Technology ID | Prerequisites | Enables design or capability |
| --- | --- | --- |
| lunar.regolith_validation | environment.dust_protection, environment.vacuum_survival, survey.field_geology | Lunar dust, vacuum and low-gravity surface tests |
| lunar.surface_systems | lunar.regolith_validation, environment.radiation_protection, navigation.precision_descent, environment.active_thermal_control | Lunar-rated descent and exploration equipment |
| lunar.habitat_systems | lunar.surface_systems, construction.sealed_habitat, environment.closed_loop_life_support | Lunar-rated sealed installation |
| outer.cryogenic_validation | materials.cryogenic_composites, environment.active_thermal_control, survey.hazard_mapping | Body-specific low-temperature and ice stability tests |
| outer.surface_systems | outer.cryogenic_validation, environment.vacuum_survival, environment.radiation_protection, navigation.precision_descent | Cryogenic surface systems; certification remains body-specific |
| outer.expedition_systems | outer.surface_systems, mobility.expedition_vehicles, energy.high_density_power | Cold-rated expedition equipment |
| outer.habitat_systems | outer.surface_systems, construction.sealed_habitat, environment.closed_loop_life_support, energy.high_density_power | Cold-rated stationary installation |

#### Gas and ice giants: non-surface operations

| Technology ID | Prerequisites | Enables design or capability |
| --- | --- | --- |
| robotics.remote_probes | survey.remote_sensing, engineering.precision_fabrication, energy.storage | Autonomous survey and sampling probes |
| robotics.radiation_hardened | robotics.remote_probes, materials.radiation_shielding | Radiation-hardened probe electronics |
| atmosphere.high_pressure_probes | robotics.remote_probes, materials.pressure_vessels, environment.atmospheric_analysis | Pressure-rated atmospheric probes with finite rated depth |
| atmosphere.jovian_operations | atmosphere.high_pressure_probes, robotics.radiation_hardened, environment.active_thermal_control | Jupiter atmospheric survey equipment |
| atmosphere.saturnian_operations | atmosphere.high_pressure_probes, environment.active_thermal_control | Saturn atmospheric survey equipment |
| atmosphere.uranian_operations | atmosphere.high_pressure_probes, outer.cryogenic_validation | Uranus-rated cold atmospheric probes |
| atmosphere.neptunian_operations | atmosphere.high_pressure_probes, outer.cryogenic_validation, mobility.atmospheric_flight | Neptune-rated wind and cold atmospheric probes |
| atmosphere.remote_harvesting | atmosphere.high_pressure_probes, energy.high_density_power, engineering.precision_fabrication | Conceptual remote collection systems; not surface mining or automatic access |

#### Resource extraction, manufacturing and logistics

| Technology ID | Prerequisites | Enables design or capability |
| --- | --- | --- |
| industry.resource_extraction | survey.field_geology, engineering.precision_fabrication | Hand tools and small extraction machines |
| industry.refining | industry.resource_extraction, energy.distribution | Ore processing and material separation |
| industry.fabrication | industry.refining, engineering.precision_fabrication | Component fabrication and blueprint-based production |
| robotics.mining_automation | industry.resource_extraction, robotics.remote_probes, energy.distribution | Automated mining equipment with bounded operation |
| robotics.industrial_automation | industry.fabrication, robotics.mining_automation | Assembly lines, maintenance robotics and production control |
| industry.freight_logistics | mobility.cargo_transport, navigation.surface_mapping | Cargo handling, freight manifests and surface depots |
| industry.advanced_manufacturing | industry.fabrication, robotics.industrial_automation, energy.high_density_power | Specialized component production and quality testing |
| industry.recycling | industry.refining, environment.closed_loop_life_support | Material recovery and waste processing |

#### Settlements, medicine, agriculture and defense

| Technology ID | Prerequisites | Enables design or capability |
| --- | --- | --- |
| construction.site_engineering | construction.modular_assembly, survey.hazard_mapping | Graded foundations, roads and site stability assessment |
| construction.utility_networks | construction.basic_outpost, energy.distribution, construction.site_engineering | Power distribution, conduits and utility networks |
| construction.industrial_outpost | construction.utility_networks, industry.fabrication, industry.freight_logistics | Workshops, storage, industrial buildings |
| medicine.field_care | environment.life_support, expedition.hazard_protection | Emergency treatment equipment and exposure monitoring |
| medicine.clinical_systems | medicine.field_care, construction.utility_networks | Medical facilities and sustained treatment capacity |
| agriculture.controlled_growth | environment.closed_loop_life_support, construction.sealed_habitat, energy.distribution | Controlled-environment food production |
| agriculture.habitat_ecology | agriculture.controlled_growth, industry.recycling | Habitat-scale biological recycling and food systems |
| construction.settlement_services | construction.industrial_outpost, medicine.clinical_systems, agriculture.controlled_growth | Settlement utilities and civilian service infrastructure |
| defense.environmental_sensors | survey.hazard_mapping, engineering.precision_fabrication | Perimeter, weather and hazard monitoring |
| defense.infrastructure_protection | defense.environmental_sensors, materials.radiation_shielding, construction.utility_networks | Protected facilities and emergency isolation systems |
| construction.orbital_facilities | construction.sealed_habitat, navigation.precision_descent, industry.advanced_manufacturing | Orbital assembly designs; separate construction mode |

## 4. Planetary accessibility

Geographic capability is a property of the celestial body and local region, separate from a player's learned technology, owned equipment and permission to enter/build. Research cannot change an ice giant into a rocky world.

| Body | Surface landing | Player construction | Representative environmental constraint |
| --- | --- | --- | --- |
| Mercury | Possible in designated regions | Conditional | Thermal extremes, radiation, vacuum |
| Venus | Possible with highly specialized capability | Conditional, late progression | Extreme heat, pressure and corrosive atmosphere |
| Earth | Possible in designated regions | Jurisdiction-controlled | Land use, permits and established settlements |
| Mars | Possible in designated regions | Conditional | Low pressure, dust, radiation, cold |
| Moon | Possible in designated regions | Conditional | Vacuum, dust, radiation, low gravity |
| Jupiter and Saturn | No solid-surface landing | No surface base | Atmospheric operations only with suitable technology |
| Uranus and Neptune | No solid-surface landing | No surface base | Specialized atmospheric or orbital operations |
| Pluto and rocky/icy moons | Possible where terrain and hazards permit | Conditional | Body-specific temperature, radiation, ice and gravity |

Orbital facilities remain a distinct future construction mode. Atmospheric harvesting is not equivalent to surface access and would need its own vehicle and safety rules. These are intended capability categories, not promises that every listed environment will be playable at launch.

Define a body/region capability catalog with stable IDs, surface availability, supported landing/construction modes, environmental profile, required equipment capabilities, legal restrictions and accessible transfer points. Reject unsupported actions server-side; explain the reason in the client before a pilot commits to travel or spends resources. Never advertise impossible landings merely because a player researched advanced propulsion.

### 4.1. Planet-specific authorization and manufactured capability

For Mercury, Mars and Venus, technology-dependent access means a local research program must have established the relevant design and certification, and actual compatible equipment must have been manufactured, installed and checked. A pilot may obtain a certified finished product or use an authorized passenger service without personally completing every manufacturer's research project; any personal operator training, permit or specific research requirement must be separately defined. No player research or item bypasses a physically unsupported destination, an unavailable region or the existing lethal personal-ship collision sphere. Retain the approved orbital forward-base/passenger shuttle model until a separate controlled descent vehicle design is approved.

| Body | Candidate research gate | Actual equipment and operations | Access limits |
| --- | --- | --- | --- |
| Earth | No new research for the existing development shuttle | Ordinary surface clothing, optional expedition gear and appropriate transport | Geography, land-use permissions, weather and local hazards; protected passenger route unchanged |
| Mercury | mercury.surface_systems | Rated shuttle, vacuum suit or protected cabin, thermal regulation and radiation protection | Approved site and thermal exposure envelope; day/night conditions and endurance matter |
| Mars | mars.surface_systems | Rated descent system, pressurized suit/cabin, dust protection, heating and radiation monitoring | Approved sites; dust, pressure, cold and supply limits |
| Venus | venus.surface_systems | Specialized certified descent capsule, pressure/heat/corrosion containment, cooling and life support | Late progression, protected environments only; no ordinary exposed walking; verified abort and return capability |
| Moon | lunar.surface_systems | Vacuum/dust-rated lander or passenger service, suit and radiation protection | Low gravity, regolith, exposure and rated mission duration |
| Pluto and other supported solid worlds | outer.surface_systems plus body-specific certification (or appropriate other branch) | Cold-rated modules, vacuum/pressure protection as applicable, sufficient energy and emergency reserves | Terrain, local radiation and volatile/ice stability; no automatic enablement for every moon |
| Jupiter | atmosphere.jovian_operations | Rated remote probes; separately reviewed atmospheric platforms | No solid-surface landing or construction |
| Saturn | atmosphere.saturnian_operations | Rated remote probes; separately reviewed atmospheric platforms | No solid-surface landing or construction |
| Uranus | atmosphere.uranian_operations | Cold/pressure-rated remote probes | No solid-surface landing or construction |
| Neptune | atmosphere.neptunian_operations | Cold/pressure/wind-rated remote probes | No solid-surface landing or construction |

Research gates above are conceptual design/certification gates, not currently implemented access flags. The actual authorization check is server-owned and combines: body mode, registered region and commissioned route, authenticated pilot and berth, equipment ownership/installed configuration, certified capability envelope, condition and remaining supplies, environmental forecast/current hazard, any permit/training and a recoverable arrival/return plan. Evaluate separately for transport, on-foot activity, vehicle operation, and construction. An orbital berth or generic outpost never satisfies these checks by itself. Baseline Earth access remains compatible with current gameplay. No route becomes available merely by editing a document or unlocking knowledge.

### 4.2. Hazard-driven travel and expedition ratings

Make terrain and environment the obstacle, not arbitrary map walls. Geography supplies slope, cliffs, water, ice, vegetation and settlement obstacles; separate authoritative environmental profiles supply weather, gravity, pressure, ambient temperature, radiation, atmosphere composition and local hazard zones. Elevation alone cannot identify water, biome, storm risk, navigability or a safe site. Coarse global ETOPO remains visual background; ground collision requires verified local-resolution data and object colliders. Treat unverified terrain as unavailable, not as automatically safe. Source geography and future fictional city/settlement layouts must remain distinct; Earth capital locations may anchor authored cities without claiming present-day buildings are reproduced.

| Hazard | Gameplay consequence | Candidate countermeasure |
| --- | --- | --- |
| Cliffs, steep grades, unstable slopes | Block unsafe traversals; falls or rollover risk when those mechanics exist | Survey route, traction, recovery tools, rated climbing or alternative route |
| Rivers, lakes and oceans | Impassable or dangerous without suitable transport | Verified hydrology, boats, approved crossings |
| Forest, rocks and structures | Physical collision, visibility and vehicle clearance limits | Swept authoritative colliders, suitable vehicle and mapped routes |
| Heat/cold, storms and exposure | Load on power, cooling/heating and protective equipment; visibility restrictions | Thermal systems, shelter, weather instruments and reserves |
| Vacuum, low pressure, toxic atmosphere | Protection and supply endurance limits | Rated suit/cabin, closed-loop life support and emergency reserve |
| Extreme pressure and corrosive conditions | Containment degradation and limited safe operations | Rated pressure vessel, compatible materials, monitoring and cooling |
| Radiation | Cumulative exposure and equipment degradation if implemented | Shielding, monitoring, shelter and mission planning |
| Dust and severe winds | Visibility, maintenance, traction and flight-envelope constraints | Filters/seals, rated airframe/rover, forecasts |
| Remote travel and equipment failure | Stranding, interrupted expeditions, resource shortage | Redundant supplies, field repair, distress beacon and rescue services |
| Hostile wildlife or actors, rockslides or volcanic hazards | Authored encounters or changing routes, not random unavoidable damage | Survey, warnings, safe routes and optional rescue/escort contracts |

Equipment profiles should declare capability ratings and resources independently of technology IDs (e.g. pressure range, temperature range, radiation tolerance, cooling/power budget, reserve duration, corrosion resistance, dust sealing, traction, vehicle capacity). No final numeric ratings yet. A vehicle's rating is not inherited automatically by a pilot outside it. Combine the weakest required protection and actual available power/consumables; alert before departure, warn as operating limits approach, provide safe abort/recovery where possible, and never allow a client to assert protection or a hazard-free position. Hazard exposure, suit failure, death and offline effects require their own reviewed lifecycle and recovery design before activation.

### 4.3. Example specialization projects

| Branch | Evidence and experiment (illustrative) | Physical outcome and validation |
| --- | --- | --- |
| Mercury | Distinct orbital thermal observations; materials sample; thermal-cycle and vacuum test | Manufacture thermal panel, integrate into rated protective system; verify endurance in representative conditions before approved site access |
| Mars | Atmospheric and dust observations, sample or archive, low-pressure seal and filter test | Manufacture pressurized life-support and dust-resistant module; verify pressure retention and endurance |
| Venus | Remote atmospheric measurements and archive; high-pressure, heat rejection and corrosion tests in a suitable facility | Manufacture pressure-rated shell and cooling/chemical protection; validate integrated descent/return and protected surface duration |
| Moon/outer solid bodies | Remote regolith or cryogenic evidence; dust/vacuum or cold-cycle tests | Manufacture body-specific equipment; validate local environmental profile |
| Giants | Orbital observations and remote probe telemetry; pressure/radiation/cold/wind tests as relevant | Manufacture rated probe; verify retrieval/telemetry and abort limits; no surface route |

Early evidence must be obtainable without entering the environment whose protection is being researched: use orbital scans, existing approved facilities, archives, remote samples or appropriately rated probes. No circular requirement to land first. Exact producers, materials, recipes and labs must be implemented before a project is offered. Research should support specializations, trade and optional expeditions, not force every pilot through every branch.

## 5. Facilities, equipment and economic participation

- Established station laboratories provide early research services, potentially for an openly quoted fee. Green Starbase is a proposed initial access point, not an addition to the existing NPC roster in this design change.
- Shipboard laboratories require an installed module, sufficient power and appropriate analysis capability. Portable analysis cannot perform every industrial experiment.
- Player-owned laboratories and industrial workshops become possible after surface construction, facility operation and permission systems are implemented.
- A facility capability is distinct from a technology ID and from the facility's owner. The service checks real access, available capacity and operational status, not a client assertion.

Distinguish personal knowledge (nontransferable by default), blueprint entitlement (copying and transfer governed by its design), physical blueprint or license items (if implemented), and finished equipment. A buyer can use a commercially obtained item if they meet its operating, safety and jurisdictional requirements, without reproducing the manufacturer's entire research history.

A proposed first implementation uses nontransferable pilot research unlocks and ordinary server-authorized manufacturing or service purchase. Tradable blueprint licenses, royalties, guild ownership, player service contracts and public markets are deferred until a separate economy and permission design. Avoid a mandatory dependency on online specialists: NPC alternatives should provide essential baseline goods or services at published costs, while specialists can compete on convenience, efficiency or advanced options.

## 6. A first vertical slice: thermal protection

**Working project name:** Thermal Protection Systems. **Location:** an established laboratory, with Mercury orbital/forward-base evidence as a future source. This is an optional technical project proposal, not a new main-story mission and not a change to Orin Dask's existing role or dialogue.

Illustrative flow:

1. Obtain engineering/materials prerequisites (training or project entitlement).
2. Use a suitable scanner to acquire a distinct, verified Mercury thermal observation from an already accessible region.
3. Acquire an appropriate ore sample by permitted mining or purchase.
4. Submit the observation and sample to a materials laboratory; validate a thermal panel test.
5. Unlock the thermal protection design and display it in the research journal.
6. Fabricate or commission a rated protection module once the fabrication service exists.

This deliberately starts without a surface landing or a player base. An orbital survey and existing station service can demonstrate meaningful research, persistence and entitlement before the surface engine is ready. Later, a habitat can require the relevant module rating alongside actual structural, power and life-support components. A blueprint alone never authorizes a Mercury landing.

Use the existing Mercury forward base only within its established accessibility and services; adding a laboratory or new NPC is a separate authored change. The first playable project must not leak future campaign revelations or bypass Leaked Routes / Following the Money sequencing.

## 7. Declarative content and engine boundaries

Proposed file layout, separate from the current quest loader:

    apps/spacenova/priv/
      quests/
      technology/
        engineering/
        materials/
        energy/
        environmental/
        construction/
        navigation/
        survey/
        mobility/
        expedition/
        mercury/
        mars/
        venus/
        lunar/
        outer/
        atmosphere/
        industry/
        robotics/
        medicine/
        agriculture/
        defense/
      research_projects/
      blueprints/
      resources/
      world_capabilities/

Each root has a specific schema and loader. Files contain literal maps, not executable Elixir. Use existing atoms only for schema keys and bounded string identifiers for content. Validate IDs, graph acyclicity, exact reference types, ownership compatibility, known effects, bounded numbers, facility references and unlock targets as a complete candidate before publishing. Reject ambiguous definitions and unsupported features, preserving the last valid catalog. Do not add these maps to the existing NPC discovery root.

Illustrative definition, not executable or accepted by the current loader:

```elixir
%{
  id: "environment.thermal_protection",
  revision: 1,
  name: "Thermal Protection Systems",
  discipline: "materials_science",
  prerequisites: [
    "materials.structural_alloys",
    "environment.life_support"
  ],
  project: "research.thermal_panel_validation",
  unlocks: ["blueprint.thermal_protection_module"]
}
```

An associated project could require:

```elixir
%{
  id: "research.thermal_panel_validation",
  revision: 1,
  technology: "environment.thermal_protection",
  facility: "materials_laboratory",
  evidence: [
    %{kind: "thermal_observation", target: "sol:mercury", quantity: 1}
  ],
  samples: [
    %{resource: "titanium_ore", quantity: 20}
  ],
  validation: "thermal_panel_test"
}
```

The sample ID, quantity, facility, test and unlock names are placeholders for reviewed content and economy balance. No global RD threshold is imposed here. Evidence, resource and test references must resolve against implemented producers before a project becomes available. No arbitrary function calls or content-defined database writes.

Potential boundaries, not existing modules:

- **Core:** server-authoritative simulation, scanning, sample collection, proximity, region access and environment facts.
- **SpaceNova.Research:** project lifecycle, eligibility, evidence matching and pure progression decisions.
- **Persistence/Inventory/Economy:** authoritative ownership, atomic input consumption, entitlement and receipt settlement, durable event publication.
- **Technology catalog:** validated immutable definitions and prerequisite indexes.
- **Quest/event scripting:** NPC offers and requested actions; research can consume verified quest receipts or other committed gameplay facts and publish a completion fact. Scripts do not award unverified research or directly execute economic effects.
- **SpaceNovaWeb / Tauri:** technology graph, research journal, requirements, facility interface, and presentation of server results.

Research must also function independently of a campaign. A pilot may initiate a legitimate facility project without receiving a quest, while an authored NPC can introduce or request that same project. This follows the desired entity-driven scripting architecture, but does not require arbitrary NPC code execution.

## 8. Persistence, lifecycle and correctness

The first ownership mode is personal. A definition ID is stable independently of revision; a pilot's technology unlock is once-only. Suggested durable records: technology entitlements; research project instances; evidence provenance and consumption/credit receipts; sample reservation or consumption receipts; validated test results. Exact schemas are deferred until the implementation milestone.

Project lifecycle: discoverable/available (derived) -> active -> ready_for_validation -> completed. Pause/cancellation, facility loss, expiration and refunds require deliberate rules before they can be enabled. No background-only progress or client-provided elapsed time. The first slice can complete with no timer. Later time-based processing uses durable server deadlines and idempotent recovery, not client clocks or unbounded timers per pilot.

Pin active project requirements to an immutable definition revision or use explicit reviewed migrations. Never silently reset progress, change already paid inputs, duplicate an entitlement or invalidate previously lawful equipment operation after content edits. Retain historical receipts. A completed unlock stays completed unless a separately reviewed administrative correction is necessary.

Use trusted gameplay facts with server-issued IDs, source, actor/owner, scope and relevant object identity. A consumed observation may contribute only as explicitly permitted by its authored policy; a project cannot manufacture its own proof. Unique constraints and transactional locks prevent double credit, double sample spending and repeated unlocks across reconnects or concurrent requests. Derive an inventory/account lock order from the existing writers before adding transactions. Do not hold simulation processes waiting for database operations. Publish events only after commit, with a durable outbox where retry is needed. Clients never supply arbitrary evidence, progress, samples, facility authority or entitlement.

Bound evidence matching and avoid dispatch on every physics tick. Project inputs and effects must be inspectable for debugging; structured diagnostics should distinguish missing prerequisites, evidence, resources, facility or incompatible content without logging private data unnecessarily.

## 9. Surface and construction integration

Build a reusable on-foot controller rather than a starbase-only controller: responsive local camera and visual prediction, server reconciliation, collision, input lifecycle and verified interaction range. Proposed walking/sprinting speeds are tuning targets only. Preserve authoritative movement and existing station services.

The owner-approved passenger-taxi direction is detailed in [PLANETARY_TRANSIT.md](PLANETARY_TRANSIT.md): personal ships remain berthed at orbital forward bases, while a dedicated service transfers pilots to approved surface regions without weakening the existing lethal planetary collision rule. The transit design separates pilot location from ship location and defines the return/recovery contract.

Surface regions can be independently supervised simulation maps with terrain, spawn points and environmental data. Start with a bounded landing region and explicit orbit/surface transfer. Do not require seamless planetary descent, entire planet terrain generation or a higher global space simulation tick rate. Each transition verifies the relevant transport and passenger capabilities, pilot eligibility, target/body rules and durable session ownership; a pilot cannot exist simultaneously in mutually exclusive regions or duplicate a ship/cargo by transferring.

A base construction loop could include site survey, claim authorization, material delivery, foundation, habitat, power, life support, machinery and production. Base structures must be durable world entities with stable identity, validated collision placement, ownership, access permissions, storage and operational state. Require atomic resource settlement and server-verified placement; reject overlapping claims/structures and impossible environments. Preserve offline bases and inventories across restarts; any future power consumption or decay while offline requires explicit design. No claim, construction, territory or survival mechanics are implemented by this proposal.

## 10. Delivery milestones and verification gates

| Stage | Scope | Gate |
| --- | --- | --- |
| 0 | This design and owner review | Agree progression model, first project and licensing policy |
| 1 | Technology and project definitions, DAG and reference validation | Reject invalid/cyclic content; no runtime activation |
| 2 | Pure research transitions, durable evidence and unlock settlement | Replay, concurrency, insufficient resources, reconnect and content revision tests |
| 3 | One optional laboratory project and research journal | Actual pilot obtains relevant evidence, spends inputs once, receives one unlock, reconnects successfully |
| 4 | Reusable character movement and bounded surface transfer | Existing station services, movement security, capability denial and transfer recovery verified |
| 5 | One explorable solid-body region and one usable technology-dependent item | Manual surface playthrough, hazards and equipment compatibility verified |
| 6 | Personal base claim, construction and operational habitat | Collision, permission, inventory, power and restart tests |
| Later | Specialized labs, player economy, guild industry, additional worlds | Separate reviewed designs and balancing |

Stages 1–3 can be designed without landing support. Work on the on-foot controller and entity event dispatcher is foundational and may occur before or alongside research; do not start new runtime systems until the current quest review regression gate is satisfied and the owner approves the next implementation milestone. Keep the existing main campaign order unchanged. The Mercury Ledger remains pending, and the current quest work is not replaced by this proposal.

Minimum eventual acceptance tests: invalid references and cycles; exact typed evidence; duplicate and out-of-scope facts; missing prerequisites, facilities or authority; atomic failure and concurrent requests; stable completed unlocks across compatible content edits and reconnect; actual item operation separate from knowledge; no unauthorized landings or construction; existing spaceflight, inventory, station and campaign regressions. Every activated feature needs a real desktop playthrough, plus the umbrella and relevant client suites.

## 11. Decisions still open

- Final discipline names, project prerequisites, item IDs and balancing quantities.
- Whether numeric RD is useful beyond project-specific evidence; defer universal currency, XP conversions and passive research.
- Facility fees, capacity, processing time and refunds.
- Exact blueprint transfer/licensing policy, NPC service prices and player market rules.
- Earth's existing development arrival site and shuttle remain the first playable surface slice; later approved destinations, regional environmental ratings and route permissions remain open. Mercury remains the proposed first thermal research project.
- Ground movement, hazard simulation, land claim and offline base policies need their own design reviews.

**Implementation status of this research expansion:** documentation only. The existing Earth arrival shuttle, local terrain and global visual terrain preview are separate implemented development milestones; they do not activate research, global walking or hazardous-world landing. No schema migration, code, test cases, NPC, technology unlock, new surface, quest reward or deployment has been created. No gameplay verification claimed. Repository test commands are subject to toolchain availability; see the milestone entries in the roadmap and changelog.
