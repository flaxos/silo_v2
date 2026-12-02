# 06 — Art Pipeline Extensions & AI-Assisted Content Development

> **Core Principle:** Extend the proven Style-A `art/manifest.json` + `tools/art_pipeline/compile_assets.py` pipeline rather than replacing it, keep AI art generations strictly quota-disciplined (**only 1–2 new generations for the entire P1–P3 Vertical Slice!**), and give AI agents a deterministic, schema-validated headless CLI so neither humans nor agents ever hand-edit fragile `.tscn` files for routine content.

---

## 1. Extending the Style-A Art Pipeline for Interactive Equipment

### 1.1 Preserved Pipeline Strengths (Verified in `tools/art_pipeline/compile_assets.py`)
- Orthographic 64px tile unit (`1024×576` standard bays, `768×576` Spine, `512×576` narrow utility bays, `256×256` portraits/props).
- Chroma-excess `#FF00FF` extraction + magenta spill neutralization (`remove_chroma_background`), auto-gutter `3×2` prop sheet slicing (`find_grid_splits`), Style-Bible palette harmonization, multi-scale Sobel normal maps (`_n.png`), additive emission masks (`_e.png`), Godot 4 `CanvasTexture` (`.tres`), and `2×2` dynamic-light QA sheets (`art/qa/<id>_qa.png`).
- **Existing Reusable Assets Already Compiled (Zero Cost to Reuse Immediately):**
  - **13 Room Backdrops:** `room_deep_pump_station`, `room_generator_cavern`, `room_deep_workshop`, `room_deep_foundry`, `room_it_vault`, `room_crown_civic`, `room_crown_cafeteria`, `room_crown_clinic`, `room_crown_council_chamber`, `room_security_post`, `room_security_jail`, `room_topside_sensor_dome`, `room_mid_residential`, `room_mid_hydroponics`, plus `spine_chasm_backdrop`.
  - **6 Machine Props (`props_machines_sheet`):** `prop_deep_generator`, `prop_air_scrubber`, `prop_blast_door`, `prop_server_rack`, `prop_alert_beacon` *(note: `prop_freight_lift_car` remains unused per ADR-007 zero-lift rule)*.
  - **6 Damage/Hazard Decals (`props_riot_hazard_sheet`):** `decal_grime_stain`, `decal_riot_graffiti`, `decal_barricade_scrap`, `decal_spark_conduit`, `decal_warning_hazard`, `decal_steam_vent`.
  - **27 Portraits** across 3 contact sheets + **14 Procedural Pictogram Icons** (`generate_icons.py`).

### 1.2 Baked Room Shells vs. Simulation-Owned Interactive Equipment
To make rooms interactive without re-painting all 13 existing backdrops:
- **Layer A — Architectural Shell (Existing Backdrops):** Treated as weathered structural backgrounds (concrete arches, recessed pipes, ambient wall fixtures). No wholesale re-art before the Vertical Slice proves gameplay!
- **Layer B — Simulation-Owned Equipment Sprites (`EquipmentNodeView`):** Distinct normal-mapped interactive machines (`prop_deep_generator`, `prop_air_scrubber`, `prop_breaker_panel`, `prop_data_relay`, `prop_supply_rack`, `prop_water_pump_skid`, etc.) anchored cleanly to floor slabs (`anchor: "floor_center"`) or bulkheads (`anchor: "wall_mount"`), carrying clickable hitboxes and typed port sockets.
- **Layer C — Compositional Operational States (Zero 5× Sprite Bloat!):**
  Instead of burning 5× AI quota generating separate sprites for `off / operating / degraded / faulted / repaired`, compose all 5 states deterministically from **1 compiled `CanvasTexture` + 1 `_e.png` emission mask + existing `RoomFXLayer` decals/particles**:
  - `OFF / ISOLATED`: Emission alpha = `0.05`, subtle desaturated steel modulate, yellow/black Lockout Tag badge.
  - `OPERATING`: Emission alpha = `1.0` pulsing gently, green status LED dot, subtle animated fan/coil shimmer.
  - `DEGRADED` (`comp_health < 60%`): Flickering amber emission, `decal_grime_stain` + light `GPUParticles2D` steam puff.
  - `FAULTED` (`comp_health == 0%` or `TRIPPED`): Pulsing crimson emission, `decal_spark_conduit` + electrical arc sparks + unshaded floating fault icon.
  - `REPAIRED / TUNED`: Brief crisp phosphor-cyan pulse ring + restored emission glow.

### 1.3 Proposed `art/manifest.json` Metadata Extension (`v0.3.0`)
Add optional `equipment_meta` blocks to `prop_sheet` / `prop` entries (100% backward-compatible with existing entries):

```json
"equipment_meta": {
  "prop_breaker_panel": {
    "footprint_tiles": [2, 3],
    "anchor": "floor_center",
    "floor_y_trim_px": 4,
    "hitbox_norm": [-0.36, -0.44, 0.72, 0.88],
    "ports": [
      { "id": "pwr_in", "type": "power", "dir": "in", "norm": [0.0, -0.44] },
      { "id": "pwr_out_a", "type": "power", "dir": "out", "norm": [-0.34, 0.34] },
      { "id": "pwr_out_b", "type": "power", "dir": "out", "norm": [0.34, 0.34] },
      { "id": "data_tap", "type": "data", "dir": "in", "norm": [0.38, -0.28] }
    ]
  }
}
```

### 1.4 Proposed `compile_assets.py` Upgrades (Incremental in P1 & P4)
- **Automated Validation Gate (`--validate`):** Exits nonzero if any manifest output has wrong pixel dimensions, missing `_n.png` / `_e.png` / `.tres`, residual magenta border fringe (`> 0.5%` edge pixels with magenta excess), out-of-bounds `ports` (`norm` outside `[-0.5, 0.5]`), or broken cross-reference from `data/equipment_catalog.json`.
- **Multi-Backdrop Lighting & Anchor QA Sheet (`art/qa/<id>_composite_qa.png`):** Automatically composites each compiled equipment sprite onto 2 real Style-A room backdrops (`room_deep_pump_station.png` and `room_deep_workshop.png`), renders simulated warm sodium lighting, and overlays **colored port-socket crosshairs + hitbox rectangles** so visual misalignment or scale mismatch is caught in 5 seconds before opening Godot!
- **Catalog Sync Check (`--sync-catalog-anchors`):** Verifies that every `asset_id` and `port.id` referenced in `data/equipment_catalog.json` matches `art/manifest.json` cleanly.

### 1.5 Strict AI Art Quota Budget (Pivot Phases P0–P5)

| Phase | New AI Image Generations | Assets Produced | Notes |
|---|---:|---|---|
| **P0 (Pivot Planning)** | **0** | 0 | Planning & audit only. |
| **P1–P2 (Vertical Slice)** | **1** (`3×2` chroma-key prop sheet: `props_pivot_equipment_sheet`) | **6 interactive equipment sprites:** `prop_breaker_panel`, `prop_data_relay`, `prop_water_pump_skid`, `prop_supply_rack`, `prop_maint_workbench`, `prop_cctv_camera_node` | Reuses existing `prop_deep_generator`, `prop_air_scrubber`, `prop_server_rack`, `prop_blast_door` + existing room backdrops! |
| **P3 (Logistics & Jobs)** | **0** | 0 | Uses procedural icons (`generate_icons.py`) for 6 carryable items + MultiMesh Porter pack tints! |
| **P4 (Authoring & Art Maturity)** | **1–2** (`3×2` sheet: `props_components_workbench_sheet` for Equipment Cutaway close-up modules + optional `props_pipes_tanks_sheet`) | **6–12 assets** (impeller seal, contactor, copper coil, pressure sensor, storage tank, manifold valve) | Anchored strictly to `room_deep_pump_station.png` & `art/style_bible.json`. |
| **P5 (Silo Architect)** | **0–1** (optional modular empty-shell room backdrop if needed for custom rooms) | 0–1 | Reuses all 13 existing room shells + dynamic lighting. |
| **TOTAL (P0–P5)** | **2–4 generations** | **12–19 new compiled assets** | Keeps total project art budget extraordinarily lean! |

---

## 2. AI-Assisted Content Development & Headless CLI Contract

> **Verification Notice:** The CLI commands below (`tools/blueprint_cli.gd`) are **PROPOSED tooling to implement in P1/P4** — they do **not** exist in the repository today. Existing verified commands are `godot --headless --import --quit`, `godot --headless -s tools/test_runner.gd`, `godot --headless -s tools/uat_runner.gd -- --report <path>`, `godot --headless -s tools/soak_50yr.gd`, `DISPLAY=:0.0 godot --windowed --resolution 1600x900 -s tools/profile_1200_dwellers.gd`, and `python3 tools/art_pipeline/compile_assets.py`.

### 2.1 Parity Architecture: One Service, Three Entry Points
Human developers (`SiloWorkbench`), AI agents (`tools/blueprint_cli.gd`), and CI regression tests all invoke the **exact same** `BlueprintService` + `TopologyValidator` + `WorldState` API — ensuring AI agents never guess `.tscn` node paths or hand-splice fragile JSON arrays!

### 2.2 Proposed `tools/blueprint_cli.gd` Command Contract (Implemented Incrementally P1 → P4)

All commands print structured JSON to stdout when `--json` is passed and return exit code `0` on success, `2` on validation error, `1` on runtime/IO error:

```bash
# 1. Validate a blueprint + equipment catalog + asset paths (P1)
godot --headless -s tools/blueprint_cli.gd -- validate \
  --blueprint data/blueprints/testbed_subsector_06.json --json

# 2. Apply atomic blueprint mutations via BlueprintService (P1/P4)
godot --headless -s tools/blueprint_cli.gd -- mutate \
  --blueprint data/blueprints/testbed_subsector_06.json \
  --ops-file /tmp/ops_patch.json \
  --out data/blueprints/testbed_subsector_06.json --json

# 3. Run deterministic headless simulation & export causal/resource summary (P1/P3)
godot --headless -s tools/blueprint_cli.gd -- simulate \
  --scenario data/scenarios/slice_subsector_06_fault.json \
  --seed 6001 --cycles 4 --role none \
  --summary-out builds/sim_summary_6001.json

# 4. Compare two seeded runs / role interventions deterministically (P3/P4)
godot --headless -s tools/blueprint_cli.gd -- compare \
  --scenario data/scenarios/slice_subsector_06_fault.json \
  --seed 6001 --cycles 4 \
  --script-a tests/fixtures/actions_it_honest.json \
  --script-b tests/fixtures/actions_it_alter.json

# 5. Capture rendered visual preview of an authored blueprint or equipment room (P4)
DISPLAY=:0.0 godot --windowed --resolution 1600x900 -s tools/blueprint_cli.gd -- preview \
  --blueprint data/blueprints/testbed_subsector_06.json \
  --lens power --out builds/qa_subsector_06_power.png
```

### 2.3 Structured Mutation Batch Example (`/tmp/ops_patch.json`)
```json
[
  { "op": "add_room", "id": "r_aux_substation", "level": 3, "wing": "right", "slot": 0, "template": "deep_mechanical", "tags": ["substation"] },
  { "op": "place_equipment", "instance_id": "eq_breaker_aux", "def_id": "eq_def_breaker_panel", "room_id": "r_aux_substation", "local_pos": [0.0, 0.20] },
  { "op": "connect_ports", "network": "power", "from_eq": "eq_gen_01", "from_port": "pwr_out", "to_eq": "eq_breaker_aux", "to_port": "pwr_in", "rated_mw": 30.0 }
]
```
If ANY operation fails validation (overlap, incompatible port, missing asset), the entire batch rolls back atomically and returns the exact `TopologyValidator` diagnostic array!

### 2.4 End-to-End Agent Asset & Content SOP
When adding a new machine/equipment type in P1+, an AI agent follows a 7-step deterministic loop without editing unrelated game code:
1. Register art entry + `equipment_meta` anchors/ports in `art/manifest.json`.
2. Run `python3 tools/art_pipeline/compile_assets.py --print-prompt <sheet_id>` and generate via Style-A anchored `image-generator` (respecting sprint art quota).
3. Run `python3 tools/art_pipeline/compile_assets.py --id <sheet_id> --validate`.
4. Visually inspect `art/qa/<id>_qa.png` and `art/qa/<id>_composite_qa.png` (confirm clean alpha, normal relief, emission mask, and port alignment).
5. Add equipment definition to `data/equipment_catalog.json` (components, ports, recipes, sensor outputs).
6. Place & wire equipment in target blueprint via `tools/blueprint_cli.gd -- mutate` (or `SiloWorkbench`) and run `-- validate`.
7. Run `tools/test_runner.gd` + `tools/blueprint_cli.gd -- simulate` + `tools/uat_runner.gd` and capture visual preview for human review.
