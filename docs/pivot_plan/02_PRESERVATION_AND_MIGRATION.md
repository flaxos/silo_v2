# 02 — Existing System Preservation & Migration Strategy

> **Core Principle:** Evolve `silo_v2` incrementally from the verified `v0.9.0-sprint9` foundation (`470` tests, `89` UAT checks, `91 FPS` at `1,200` dwellers). **Never rewrite working systems under new names, and never keep two contradictory simulation authorities alive for the same resource.**

---

## 1. System-by-System Preservation Matrix

| Existing Module(s) | Treatment | Exact Migration Plan |
|---|---|---|
| `src/sim/core/seeded_random.gd`, `sim_clock.gd` | **PRESERVE** | Keep lossless 64-bit RNG and fixed `0.20s` (`5 Hz`) clock untouched. Add optional `shift_seconds` / `shifts_per_cycle` config fields in `SimClock` (`default = 1`, backward-compatible with all Sprint 0–9 tests). |
| `src/sim/core/command_bus.gd` | **EVOLVE IN PLACE** | Extend `enqueue(type, payload, actor_ctx)` with backward-compatible default `actor_ctx = {"role": "it", "authority": "department"}` (so all 49 existing commands & 470 tests keep working). Add centralized `AuthorityGuard` pre-check before handler dispatch; unauthorized commands return `{"ok": false, "error": "unauthorized_role"}` with zero state mutation. |
| `src/sim/core/world_state.gd` (761 lines) | **EVOLVE & DECOMPOSE** | Keep as single authoritative simulation facade. Extract: (1) blueprint loading & semantic tag indexing into `src/sim/blueprint/blueprint_resolver.gd`, (2) command registration/routing into `src/sim/core/command_router.gd` so `world_state.gd` drops from `761` → `~380` lines while keeping all existing public properties/methods intact. |
| `src/sim/world/habitat_sim.gd` (473 lines) | **MIGRATE ONE RESOURCE AT A TIME** | **P1:** Power generation/demand/room power states move to `PowerNetworkSim`; `HabitatSim.power_output_mw` and `power_demand_mw` become **read-only derived summaries** from `PowerNetworkSim` when a power graph is present (retiring `LOAD_SHED_PRIORITY` in systemic blueprints while preserving legacy fallback for old unit tests during transition). **P1:** Local `RoomAirQuality` derives `water_air_pct` air component. **P3:** `LogisticsSim` replaces `_step_engineering_repairs()` instant repair teleport with real `WorkJob` + discrete warehouse inventory. **P6:** Water pressure graph replaces legacy `water_out`. |
| `src/sim/people/dweller_store.gd` (998 lines) | **PRESERVE CORE, EXTRACT POOLS & ADD JOBS** | Keep the `25` flat `Packed*Array` columns, exact `5 Hz` movement, and 4-cohort staggered wellbeing untouched (protects `1.6 ms` perf!). Replace the 21 hardcoded SILO-09 room IDs with `BlueprintResolver.get_rooms_by_tag(...)`. Add 3 lightweight packed arrays (`active_job_id: PackedInt32Array`, `carrying_item_id: PackedByteArray`, `carrying_qty: PackedByteArray`) in P3 (`< +0.05 ms` overhead!). Split generator/roster setup into `dweller_spawner.gd` to bring file size well below `600` lines. |
| `src/sim/people/department_heads.gd` (365 lines) | **EVOLVE FOR MULTI-ROLE** | Unify all 6 departments (`it`, `engineering`, `security`, `medical`, `council`, `deep_labor`) into one uniform `heads` dictionary with an `active_player_dept_id: String = "it"` pointer (preserving `player_director` compatibility getter for existing UI/tests!). Any department NOT controlled by the player runs a deterministic `DeptAIController`. |
| `src/sim/ops/it_operations.gd` (561 lines) | **PRESERVE MEDIATION, RETIRE TIMER SPAM** | Keep evidence channels, honest/alter/hold mechanics, and `signed_reports` audit ledger. In systemic scenarios, bind incidents to `CausalEvent` emissions from real equipment/network faults rather than `_spawn_next_recurring()`'s timer cursor. Preserve Ticket #01 in Legacy SILO-09 mode and migrate it onto the real `Pump_L06` + `DataTrunk_L06` hardware in P4! |
| `shadow_ops.gd`, `shadow_network.gd`, `vault_and_crises.gd`, `counter_espionage.gd`, `dynasty_politics.gd`, `campaign_director.gd` | **PRESERVE & DECOUPLE** | Replace hardcoded SILO-09 room IDs (`l03_it_core`, `l03_legacy_vault`, `l01_topside_airlock`, `l07_deep_mess_hall`) via `BlueprintResolver.primary_room("it_core")` etc. Gate IT-only commands via `AuthorityGuard` (`role == "it"`). Wire `vault_and_crises.gd` strike/riot triggers to real room air/power/grievance states. |
| `telemetry_monitor.gd`, `auto_pause_rules.gd` | **EVOLVE WITH KNOWLEDGE PROJECTION** | Replace 40 hardcoded room IDs in `telemetry_monitor.gd` with dynamic iteration over `EquipmentStore` & `PowerNetworkSim` nodes. Route displayed telemetry through `KnowledgeStore.get_role_view(active_role)` so blind spots and sensor noise propagate cleanly into Monitor sparklines! |
| `save_manager.gd` (668 lines) | **EVOLVE (`SAVE_VERSION 1 → 2`)** | Keep atomic `.tmp/.bak`, lossless 64-bit RNG split, and strict `validate_snapshot()`. Add optional `blueprint_meta` (`id`, `version`, `sha256`), `active_role_id`, `equipment`, `networks`, `logistics`, `knowledge`, and `causal_log`. **Backward compatibility:** `SAVE_VERSION = 1` saves continue to load cleanly in Legacy IT mode via an explicit `migrate_v1_to_v2()` adapter! |
| `src/game/silo_stage.gd` (865 lines), `room_bay_view.gd`, `spine_shaft_view.gd`, `cutaway_doors_overlay.gd`, `crowd_renderer.gd`, `room_fx_layer.gd`, `signal_pulse_overlay.gd`, `cutaway_atmosphere.gd`, `cutaway_camera.gd` | **PRESERVE & EXTRACT GEOMETRY** | Extract pure room-rect & doorway geometry math from `silo_stage.gd` into `src/game/cutaway_layout_builder.gd` so **both** runtime `SiloStage` and `SiloWorkbench` share 100% identical world coordinates, Spine bounds, and hitboxes! Remove `maxi(level_labels.size(), 10)` floor so 3–12 level silos render cleanly. Upgrade `RoomBayView` props into clickable `EquipmentNodeView` sprites with port sockets; connect `SignalPulseOverlay` to real `DataNetworkSim` paths! |
| `src/ui/tactical_hud.gd`, `inspector_panel.gd`, `*_tab_view.gd`, `command_palette.gd`, `silo_ui_theme.gd` | **PRESERVE THEME & TOUCH; ADD ROLE DECKS** | Keep `SiloUITheme`, 14 pictograms, Android `>= 48px` touch scaling, Brightness/Scale settings, `CommandPalette`, and `SaveSlotsPanel`. Refactor `InspectorPanel` into a **Role-Contextual Drawer** loading role-specific tab sets (IT keeps its tabs, upgraded to world-first focus; Chief Engineer loads *Equipment Inspector*, *Power/Air Grid*, *Work Orders & Crews*, *Parts & Requisitions*, *Monitor*). Audit and remove unused Sprint 0 `src/ui/stage_hud.gd` only after confirming zero references in tests. |
| `tools/art_pipeline/compile_assets.py`, `generate_icons.py`, `art/manifest.json`, `art/style_bible.json` | **EXTEND IN PLACE** | Add optional `equipment_meta` (`footprint_px`, `anchor`, `ports`, `states`) schema to `art/manifest.json` + validation & backdrop-composite QA output in `compile_assets.py`. Zero breaking changes to existing 22 manifest entries. |
| `tests/`, `tools/test_runner.gd`, `tools/uat_runner.gd`, `tools/soak_50yr.gd`, `tools/profile_1200_dwellers.gd`, `tools/release_sprint.sh` | **PRESERVE ALL 470 TESTS & 89 UAT** | Keep every existing Sprint 0–9 suite green! Add new `tests/pivot/` suites for Blueprint validation, Power/Data graphs, Authority enforcement, Knowledge separation, Logistics conservation, and Vertical Slice determinism. |

---

## 2. Eliminating the 183 Hardcoded SILO-09 Room IDs (`BlueprintResolver`)

Hardcoded room IDs (`"l06_water_reservoir_tanks"`, `"l09_main_generator_cavern"`, `"l03_it_core"`, etc.) are the single biggest technical blocker to authored blueprints and smaller testbed silos.

### Clean 3-Step Decoupling Pattern
1. **Semantic Room Tags in Blueprint Schema (`data/silo_layout.json` → Blueprint v1.0):**
   Every room carries a `tags: Array[String]` list drawn from a small controlled vocabulary:
   - Stratum/Life: `housing`, `canteen`, `clinic`, `school`, `security_hq`, `jail`, `council_chamber`, `topside_airlock`
   - Infrastructure: `power_gen`, `substation`, `water_pump`, `water_filter`, `air_scrubber`, `workshop`, `foundry`, `supply_warehouse`, `porter_hub`, `agro_farm`
   - IT/Vault: `it_core`, `legacy_vault`, `sealed_vault`
2. **Deterministic `BlueprintResolver` (`src/sim/blueprint/blueprint_resolver.gd`):**
   Built once at `WorldState.load_blueprint()` time (`O(R)`), providing O(1) lookups:
   - `rooms_with_tag(tag: String) -> Array[String]`
   - `primary_room(tag: String) -> String` (first room with tag, or `""` safely — never crashes!)
   - `rooms_for_stratum_role(stratum: int, kind: String) -> Array[int]` (replaces `crown_homes`/`deep_works`/`_porter_stops_parts` in `DwellerStore`!)
   - `has_canonical_spine_gantry() -> bool` (replaces hardcoded Level 9/10 `center_mega` assumptions in `SpineShaftView`!)
3. **Graceful Degradation on Minimal Blueprints:**
   If a 7-room testbed has no `legacy_vault` or `topside_airlock`, `VaultAndCrises` and `DynastyPolitics` safely skip Topside/Vault ticks instead of crashing or emitting phantom alerts. Canonical `SILO-09` passes a migration validator confirming 100% behavioral parity with Sprint 9!

---

## 3. Single Source of Truth: Phased Resource Migration (Zero Dual-Authority Drift)

To avoid the classic migration bug where `HabitatSim` and a new graph simulation disagree about power or air:

```text
PHASE P1 (Power + Local Air):
  EquipmentStore + PowerNetworkSim  ──(authoritative MW & room power)──▶ HabitatSim reads summary!
  RoomAtmosphereSim                 ──(authoritative local air %)──────▶ HabitatSim reads summary!
  (Legacy SILO-09 without power_edges uses automatic BlueprintMigrator to synthesize default edges OR LegacyMode flag!)

PHASE P2 (Data & Surveillance):
  DataNetworkSim + KnowledgeStore   ──(authoritative CCTV/sensor reach)─▶ ITOperations & RoomBayView read!
  SignalPulseOverlay                ──(renders real shortest live path)─▶ No fake orthogonal lines!

PHASE P3 (Parts, Inventory & Crew Jobs):
  LogisticsSim + WorkJobQueue       ──(authoritative parts & repairs)───▶ Retires HabitatSim._step_engineering_repairs()!
  DwellerStore Porters/Techs        ──(physically walk & carry items)───▶ Real Spine transit delay!

PHASE P4 (SILO-09 Full Blueprint Upgrade):
  data/blueprints/silo_09_canonical.json replaces legacy data/silo_layout.json as canonical blueprint
  (with data/silo_layout.json kept as a thin compat fixture for legacy tests or migrated seamlessly).

PHASE P6 (Water & Thermal Expansion):
  FluidNetworkSim (water pipes/tanks) replaces HabitatSim legacy water_out scalar;
  ThermalZoneSim adds room heat exchange cleanly to RoomAtmosphereSim.
```

**Invariant Rule Enforced by Automated Tests:** At every phase, **exactly one module** writes each physical quantity. Legacy fields on `HabitatSim` (`power_output_mw`, `water_air_pct`, `spare_parts`) remain readable as **derived rollups** for existing HUD pills and Monitor sparklines so no UI breaks during incremental migration.

---

## 4. Legacy Compatibility & Dual-Mode Safety Net

During **P1–P3** (while the new systemic engine is proven on the 7-room *Sub-Sector 06 Testbed*):
- **Legacy SILO-09 Mode (`mode = "legacy_it"`):** Continues to load `data/silo_layout.json` and pass all `470/470` existing Sprint 0–9 regression tests and `89/89` UAT checks unchanged.
- **Systemic Mode (`mode = "systemic"`):** Boots from a Blueprint v1.0 file (`data/blueprints/testbed_subsector_06.json` in P1–P3; `data/blueprints/silo_09_canonical.json` in P4+) using `EquipmentStore`, `PowerNetworkSim`, `DataNetworkSim`, `LogisticsSim`, and `KnowledgeStore`.
- **Convergence in P4:** Once `silo_09_canonical.json` passes full 30-cycle campaign and 50-year soak parity on the systemic engine, legacy scalar shortcuts (`LOAD_SHED_PRIORITY`, instant global repair teleport) are cleanly retired behind a documented ADR — leaving **one unified, maintainable simulation engine**.

---

## 5. `SaveManager` v1 → v2 Persistence Migration

| Aspect | Current (`SAVE_VERSION = 1`) | Target (`SAVE_VERSION = 2`) |
|---|---|---|
| **World Identity** | `silo_name` string only | `blueprint_id`, `blueprint_version`, `blueprint_hash` (SHA-256 of canonical blueprint JSON), `embedded_blueprint` (optional for custom Architect silos so saves are self-contained!) |
| **Role & Authority** | Implicitly Head of IT | `active_role_id` (`"it"`, `"engineering"`, `"supply"`, `"observer"`), `game_mode` (`"campaign"`, `"sandbox"`, `"architect"`, `"lab"`) |
| **Systemic State** | Flat `machines` dict | `equipment_instances` (wear, component slots, breaker/switch state, operational state), `network_edges` (runtime edits/faults), `room_atmosphere`, `inventories`, `work_jobs` |
| **Epistemic State** | None (UI read truth) | `knowledge_store` (per-role timestamped `ObservationRecord`s & `ReportRecord`s), `causal_events` (bounded ring buffer, `MAX = 64`) |
| **Legacy v1 Loading** | Direct load | `SaveManager.deserialize_world()` detects `save_version == 1`, routes to `migrate_v1_to_v2()` (populating default `"it"` role and Legacy SILO-09 mode), and preserves 100% Sprint 4–9 save-test compatibility! |
