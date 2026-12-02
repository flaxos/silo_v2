# 05 — Godot-Native Development Tools, Equipment & Infrastructure Authoring

> **Design Objective:** Give both human developers and AI agents a visual, validated, zero-boilerplate Godot authoring environment where placing a room, dropping a generator/breaker/scrubber, wiring ports, validating topology, running a live simulation, and saving a reusable blueprint requires **zero manual JSON editing and zero handwritten `.tscn` scene wiring**.

---

## 1. Architecture Evaluation: Godot `EditorPlugin` vs. Runtime Tool Scene vs. Hybrid

| Criterion | Pure Godot `EditorPlugin` | Pure Runtime Tool Scene | **Recommended Hybrid (`ADR-031`): Pure `BlueprintService` + Runtime `SiloWorkbench` + Thin `EditorPlugin` Launcher** |
|---|---|---|---|
| **Reuse in Shipped Silo Architect Mode (Desktop + Android)** | ❌ Impossible (`EditorPlugin` stripped at export) | ✅ 100% shared | ✅ **100% shared** (same canvas, tools, validation, undo/redo) |
| **Reuse Real Cutaway Renderer (`RoomBayView`, `SpineShaftView`)** | ⚠️ Fragile `@tool` execution in Godot 4 editor viewport | ✅ Exact runtime scene graph & dynamic `PointLight2D` | ✅ **Exact runtime scene graph & lighting** |
| **Headless CI & AI Agent Parity (`tools/blueprint_cli.gd`)** | ❌ Breaks (`EditorInterface` unavailable headless) | ✅ Pure `BlueprintService` works headlessly | ✅ **100% parity** — GUI and CLI call identical `BlueprintService` commands |
| **Godot Editor Convenience** | ✅ Native dock | ⚠️ Must press F6 on scene | ✅ **30-line `addons/silo_author/plugin.gd` dock** gives 1-click "Launch Workbench", "Validate Blueprints", and "Run Sub-Sector 06 Testbed" directly inside the Godot Editor! |
| **Maintenance & Crash Risk** | ❌ High (`@tool` reload bugs, editor undo conflicts) | ✅ Low | ✅ **Lowest risk, highest reuse** |

### Core Three-Layer Tooling Separation
1. **`src/sim/blueprint/` (Zero SceneTree Dependencies — Pure Authoring Kernel):**
   - `blueprint_schema.gd` — Canonical data structures & version migrations (`v0.2.0` legacy → `v1.0.0`).
   - `blueprint_service.gd` — Transactional authoring API with full **Command-Pattern Undo/Redo stack** (`add_room`, `move_resize_room`, `delete_room`, `place_equipment`, `move_equipment`, `delete_equipment`, `connect_ports`, `disconnect_edge`, `set_room_tags`, `export_canonical_json`).
   - `topology_validator.gd` — Deterministic rule engine emitting structured diagnostics (`{severity, code, entity_id, room_id, message, quick_fix_hint}`).
   - `equipment_catalog.gd` — Loads and validates `data/equipment_catalog.json` definitions (footprints, ports, recipes, component slots, fault profiles).
2. **`src/tools_runtime/silo_workbench.tscn` (Visual Runtime Godot 2D Workbench):**
   - Reuses `CutawayLayoutBuilder`, `RoomBayView`, `SpineShaftView`, `CutawayDoorsOverlay`, and `CutawayCamera` directly — zero duplicated drawing logic!
   - Adds interactive authoring layers:
     - `GridSnapOverlay` (snaps rooms to `1024×576` bays / `512×576` half-bays / `768×576` Spine / `64px` equipment sub-grid).
     - `PortGraphOverlay` (draws color-coded typed sockets on every equipment node: **Amber** `power`, **Cyan** `data`, **Blue** `water`, **Mint** `air`; drag-to-wire with live orthogonal conduit preview and green/red compatibility snap!).
     - `WorkbenchInspector` (edit selected room metadata/tags/backdrop/lights, inspect equipment ports/components, toggle live validation warnings with 1-click jump).
     - `SimLabToolbar` (1-click **TEST RUN** boots live `WorldState` directly on the edited blueprint, lets dev Pause / Step 1 tick / `4×`–`20×` / toggle Ground Truth / Inject Component Fault / Reset cleanly back to Edit Mode!).
3. **`addons/silo_author/plugin.gd` (Thin ~40-line Godot EditorPlugin):**
   - Adds a compact `"SILO Tools"` toolbar inside the Godot 4 Editor providing 1-click launch of `silo_workbench.tscn`, headless blueprint validation, and asset compilation — with zero editor-coupled authoring logic.

---

## 2. Canonical Data Schemas (Versioned JSON — Single Source of Truth)

### 2.1 Equipment Catalogue Schema (`data/equipment_catalog.json` — `v1.0.0`)
Separates **immutable template definitions** from **mutable runtime instances**:

```json
{
  "schema_version": "1.0.0",
  "items": {
    "part_seal": { "name": "Impeller & Pressure Seal", "icon": "parts", "mass": 1 },
    "part_relay": { "name": "Contactor & Data Relay", "icon": "power", "mass": 1 },
    "part_coil": { "name": "Heavy Copper Winding", "icon": "parts", "mass": 2 },
    "crate_rations": { "name": "Ration Supply Crate", "icon": "rations", "mass": 2 },
    "kit_medical": { "name": "Medical Trauma Kit", "icon": "water", "mass": 1 },
    "scrap_stock": { "name": "Reclaimed Steel Stock", "icon": "parts", "mass": 2 }
  },
  "equipment_defs": {
    "eq_def_breaker_panel": {
      "id": "eq_def_breaker_panel",
      "name": "Distribution Breaker Switchboard",
      "category": "power_control",
      "owner_dept": "engineering",
      "asset_id": "prop_breaker_panel",
      "footprint_tiles": [2, 3],
      "anchor": "floor_center",
      "interaction_hitbox_px": [128, 192],
      "power_role": "breaker",
      "trip_rating_mw": 28.0,
      "ports": [
        { "id": "pwr_in", "type": "power", "dir": "in", "local_pos": [0.0, -0.45], "max_mw": 40.0 },
        { "id": "pwr_out_a", "type": "power", "dir": "out", "local_pos": [-0.35, 0.35], "max_mw": 28.0 },
        { "id": "pwr_out_b", "type": "power", "dir": "out", "local_pos": [0.35, 0.35], "max_mw": 28.0 },
        { "id": "data_tap", "type": "data", "dir": "in", "local_pos": [0.40, -0.30] }
      ],
      "components": [
        { "id": "power_contactor", "name": "Main Contactor", "repair_item": "part_relay", "repair_s": 12.0, "wear_per_cycle": 2.2 },
        { "id": "trip_sensor", "name": "Load Shunt Sensor", "repair_item": "part_relay", "repair_s": 8.0, "wear_per_cycle": 1.4 }
      ],
      "sensor_outputs": ["load_mw", "breaker_state", "downstream_mw"],
      "fx_profile": "electrical_panel"
    },
    "eq_def_air_scrubber": {
      "id": "eq_def_air_scrubber",
      "name": "Industrial Atmospheric Scrubber",
      "category": "life_support",
      "owner_dept": "engineering",
      "asset_id": "prop_air_scrubber",
      "footprint_tiles": [3, 3],
      "anchor": "floor_center",
      "interaction_hitbox_px": [192, 192],
      "power_role": "consumer",
      "power_demand_mw": 12.0,
      "air_scrub_output": 38.0,
      "ports": [
        { "id": "pwr_in", "type": "power", "dir": "in", "local_pos": [-0.42, 0.10], "max_mw": 18.0 },
        { "id": "air_out", "type": "air", "dir": "out", "local_pos": [0.0, -0.45] },
        { "id": "data_tap", "type": "data", "dir": "in", "local_pos": [0.42, -0.20] }
      ],
      "components": [
        { "id": "impeller_seal", "name": "Blower Bearing & Seal", "repair_item": "part_seal", "repair_s": 14.0, "wear_per_cycle": 3.8 },
        { "id": "motor_winding", "name": "Drive Motor Coil", "repair_item": "part_coil", "repair_s": 18.0, "wear_per_cycle": 1.6 },
        { "id": "air_sensor", "name": "Intake Flow Sensor", "repair_item": "part_relay", "repair_s": 8.0, "wear_per_cycle": 1.2 }
      ],
      "sensor_outputs": ["airflow_pct", "power_draw_mw", "vibration_wear"],
      "fx_profile": "mechanical_scrubber"
    }
  }
}
```

### 2.2 Blueprint Schema (`data/blueprints/*.json` — `v1.0.0`)
Extends existing `data/silo_layout.json` cleanly while removing the hardcoded 10-level and SILO-09 assumptions:

```json
{
  "schema_version": "1.0.0",
  "blueprint_id": "testbed_subsector_06",
  "silo_name": "SUB-SECTOR 06 TESTBED",
  "rules": {
    "allow_lifts": false,
    "min_levels": 3,
    "max_levels": 12
  },
  "grid": {
    "bay_width": 1024, "bay_gap": 12, "spine_width": 768,
    "wing_slots": 1, "level_height": 576, "slab_gap": 18,
    "wall_margin": 320, "crown_cap_height": 220, "bedrock_floor_height": 220
  },
  "spine": {
    "spine_levels": 4,
    "has_generator_gantry": false,
    "chasm_tres": "res://assets/rooms/spine/spine_chasm_backdrop.tres",
    "chasm_emission": "res://assets/rooms/spine/spine_chasm_backdrop_e.png"
  },
  "level_labels": [
    { "level": 1, "tier": "it_core", "label": "L01 · IT RELAY & HABITATION" },
    { "level": 2, "tier": "mid_deck", "label": "L02 · SUPPLY & WORKSHOPS" },
    { "level": 3, "tier": "deep_mechanical", "label": "L03 · AIR SCRUBBERS & BREAKERS" },
    { "level": 4, "tier": "deep_mechanical", "label": "L04 · TURBINE GENERATOR DECK" }
  ],
  "rooms": [
    {
      "id": "r_scrubber_bay",
      "name": "Sector 6 Scrubber Bay",
      "level": 3, "wing": "left", "slot": 0, "col_span": 1, "row_span": 1,
      "tier": "deep_mechanical", "department": "engineering",
      "tags": ["air_scrubber", "workplace_deep"],
      "backdrop_tres": "res://assets/rooms/deep_mechanical/room_deep_pump_station.tres",
      "emission_png": "res://assets/rooms/deep_mechanical/room_deep_pump_station_e.png",
      "lights": [{ "pos": [-0.25, -0.24], "color": "#E8A24A", "energy": 1.25, "scale": 2.2 }],
      "decorative_props": []
    }
  ],
  "equipment": [
    {
      "instance_id": "eq_scrubber_01",
      "def_id": "eq_def_air_scrubber",
      "room_id": "r_scrubber_bay",
      "local_pos": [-0.22, 0.24],
      "initial_components": { "impeller_seal": { "health": 42.0 } },
      "initial_state": { "isolated": false }
    },
    {
      "instance_id": "eq_breaker_01",
      "def_id": "eq_def_breaker_panel",
      "room_id": "r_scrubber_bay",
      "local_pos": [0.28, 0.20],
      "initial_state": { "closed": true }
    }
  ],
  "networks": {
    "power": [
      { "edge_id": "pe_01", "from_eq": "eq_gen_01", "from_port": "pwr_out", "to_eq": "eq_breaker_01", "to_port": "pwr_in", "rated_mw": 40.0 },
      { "edge_id": "pe_02", "from_eq": "eq_breaker_01", "from_port": "pwr_out_a", "to_eq": "eq_scrubber_01", "to_port": "pwr_in", "rated_mw": 20.0 }
    ],
    "data": [
      { "edge_id": "de_01", "from_eq": "eq_it_mainframe", "from_port": "data_trunk_a", "to_eq": "eq_relay_l03", "to_port": "data_in" },
      { "edge_id": "de_02", "from_eq": "eq_relay_l03", "from_port": "data_out", "to_eq": "eq_scrubber_01", "to_port": "data_tap" }
    ]
  },
  "initial_inventories": {
    "r_supply_bay": { "max_slots": 24, "items": { "part_seal": 3, "part_relay": 3, "part_coil": 1, "crate_rations": 6 } }
  }
}
```

### 2.3 Scenario Schema (`data/scenarios/*.json` — `v1.0.0`)
Cleanly composes a **Blueprint** + **Seed** + **Role/Rules** + **Initial Conditions** without embedding script code that bypasses `CommandBus`:
```json
{
  "schema_version": "1.0.0",
  "scenario_id": "slice_subsector_06_fault",
  "title": "Sub-Sector 06 — Seized Scrubber & Blind Trunk",
  "blueprint_id": "testbed_subsector_06",
  "default_seed": 6001,
  "population": 48,
  "difficulty": "director",
  "playable_roles": ["it", "engineering"],
  "default_role": "engineering",
  "initial_overrides": [
    { "cmd": "set_component_health", "authority": "scenario_init", "payload": { "eq_id": "eq_scrubber_01", "comp_id": "impeller_seal", "health": 32.0 } },
    { "cmd": "set_equipment_fault", "authority": "scenario_init", "payload": { "eq_id": "eq_relay_l03", "fault": "offline" } }
  ],
  "objectives": {
    "engineering": ["restore_air_quality_above_85", "zero_prolonged_blackout"],
    "it": ["resolve_scrubber_disclosure", "survive_audit_below_60_suspicion"]
  }
}
```

---

## 3. Infrastructure Network Editor & `TopologyValidator`

### Interactive Visual Authoring Workflow
1. **Room Placement:** Click empty grid slot → choose template (*Habitation*, *Mechanical*, *IT Core*, *Supply*, *2-Story Atrium*) → auto-generates stable unique `room_id`, floor-aligned doorways (`CutawayLayoutBuilder`), default lights, and semantic `tags`.
2. **Equipment Placement:** Drag/tap equipment from the **Equipment Catalogue Palette** into any valid room bay → snaps cleanly to floor (`anchor = "floor_center"`) or wall mount on `64px` sub-grid → live visual preview under real `PointLight2D` lighting!
3. **Port-to-Port Wiring:** Switch to **Power Wire Tool** or **Data Wire Tool** → hover port socket to see type, direction (`IN`/`OUT`), and MW rating → drag to compatible target port → renders orthogonal Spine-routed conduit immediately, backed by the exact authoritative edge in `blueprint.networks[type]`.
4. **Live Validation Bar (`TopologyValidator`):** Runs incrementally after every command and blocks export on `ERROR`-severity violations:

| Code | Severity | Condition Checked |
|---|---|---|
| `ROOM_OVERLAP` | `ERROR` | Two rooms occupy the same `(level, wing, slot)` cell(s). |
| `ROOM_UNREACHABLE` | `ERROR` | Room has no walkable BFS path to the Central Spine (`CutawayLayoutBuilder` door graph). |
| `DUPLICATE_ID` | `ERROR` | Duplicate `room_id`, `instance_id`, or `edge_id`. |
| `MISSING_ASSET` | `ERROR` | Referenced `backdrop_tres`, `emission_png`, or `def_id` missing from disk/catalogue. |
| `INVALID_PORT_CONNECT` | `ERROR` | Mismatched port types (`power`→`data`), invalid directions (`in`→`in`), self-loop, or dangling equipment ID. |
| `UNPOWERED_CRITICAL` | `WARNING` | Equipment marked `life_support` or `it_core` has no path from any `power_gen` source. |
| `BREAKER_UNDERSIZED` | `WARNING` | Sum of downstream rated consumer demand exceeds upstream breaker `trip_rating_mw`. |
| `NO_SUPPLY_PATH` | `WARNING` | Room with repairable equipment has no walkable path from any `supply_warehouse` container. |

---

## 4. Simulation Lab & Diagnostics (Developer & Sandbox Boundary)

Mounted directly inside `SiloWorkbench` (`TEST RUN` tab) AND callable headlessly via CLI:
- **Controls:** Pause, Step `+1` tick (`0.20s`), `1× / 4× / 10× / 20×`, Role Perspective Switcher (`Observer [GROUND TRUTH]` / `Head of IT` / `Chief Engineer`), Live Graph Overlay (shows MW per edge, air % per room, active `WorkJob` paths), and **Causal Event Inspector**.
- **Developer-Only Fault Injection (`authority = "developer"`):** Trigger a specific component wear spike, trip a breaker, cut a data relay, or compare two seeded runs side-by-side (`seed_a` vs. `seed_b` diff summary) + capture PNG diagnostic screenshots.
- **Strict Shipping Gate:** `DevSimLab` fault-injection buttons and Ground-Truth bypass are **compile/mode-gated** so they can NEVER appear in Campaign or Departmental Sandbox UI (`test_authority_isolation.gd` verifies `CMD_INJECT_FAULT` is rejected in Campaign/Sandbox/Architect!).

---

## 5. Dev Tool vs. Player Feature Reuse Boundary

| Shared Engine / Visual Primitive | Developer Workbench (`DEV_AUTHOR`) | Player Feature (Role / Mode Gated) |
|---|---|---|
| `BlueprintService` + `GridSnapOverlay` | Unrestricted free room & equipment placement | **Silo Architect Mode** (custom builder) — *never* in Departmental Campaign |
| `PortGraphOverlay` | Free instant power/data wire creation & deletion | **Chief Engineer Power Lens** (view loads, flip breakers; rerouting in P5+ costs Parts + Crew Labor!) |
| `EquipmentInspectorDrawer` | Edit raw health/wear & inject faults directly | **Chief Engineer Workbench** (read physical gauges, isolate, diagnose, dispatch/oversee real part repair) |
| `DataNetworkOverlay` | View all true paths + inject relay faults | **Head of IT Data Lens** (trace live cables, spot broken relays, restore/wiretap/spoof within Compute & authority) |
| `TopologyValidator` | Live pre-export blueprint validator | **Silo Architect Launch Checklist** (prevents launching broken/unwalkable custom silos!) |
