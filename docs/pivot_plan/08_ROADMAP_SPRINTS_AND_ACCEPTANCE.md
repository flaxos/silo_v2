# 08 — Vertical Slice Spec, Master Roadmap, Detailed Sprints & Acceptance Criteria

> **Core Discipline:** Never build a huge invisible backend before testing gameplay. Every sprint delivers a **launchable, visually demonstrable upgrade** to gameplay and/or authoring together, protected by automated determinism/perf gates AND an explicit human fun playtest gate before advancing.

---

## 1. First Vertical Slice Specification: *"Sub-Sector 06 Testbed"* (Proves the Pivot in P1–P3)

Before migrating all 31 rooms of canonical `SILO-09`, prove the entire systemic + authoring + two-role thesis on a focused, tight **7-room, 4-level, 48-dweller blueprint** (`data/blueprints/testbed_subsector_06.json`):

```text
               LEFT WING (1024px)          CENTRAL SPINE (768px)          RIGHT WING (1024px)
L01 [IT/HAB]   [ r_hab_deck (Housing) ]  ◄═══ Double-Helix ═══►  [ r_it_relay (IT Core + Sensors) ]
L02 [LOGIST]   [ r_supply_bay (Parts) ]  ◄═══  Stairs &    ═══►  [ r_maint_shop (Eng Workshop)    ]
L03 [UTILITY]  [ r_scrubber_bay (Air) ]  ◄═══  Landings    ═══►  [ r_breaker_room (Switchboard)   ]
L04 [POWER]                                    (Zero Lifts!)     [ r_gen_deck (Turbine Generator) ]
```

### Equipment & Wired Topology in the Testbed (Zero Bespoke Hardcoding!)
- **Power Graph:** `eq_gen_01` (`r_gen_deck`, `42 MW`) → `eq_breaker_main` (`r_breaker_room`, `40 MW` rating) → splits to `eq_breaker_life` (feeds `eq_scrubber_01` + `r_hab_deck` lights) and `eq_breaker_ops` (feeds `eq_it_mainframe` + `eq_relay_l03` + `r_maint_shop`).
- **Data Graph:** `eq_it_mainframe` (`r_it_relay`) → `eq_relay_l03` (`r_breaker_room`, powered by `eq_breaker_ops`) → taps `eq_scrubber_01`, `eq_gen_01`, `r_hab_deck` CCTV & badge reader.
- **Initial Inventory:** `r_supply_bay` holds `3× part_seal`, `3× part_relay`, `1× part_coil`, `6× crate_rations`.

### End-to-End 7-Step Playable Chain (Verified Both Automatically & By Human Playtest)
1. **Visual Authoring (P1):** Developer opens `SiloWorkbench`, visually places/moves `eq_scrubber_01` or wires a backup power edge from `eq_breaker_main`, runs live `TopologyValidator` (0 errors), saves `testbed_subsector_06.json`, and clicks **TEST RUN** with zero code changes.
2. **Real Physical Fault Cascade (P1):** Deterministic wear causes `eq_scrubber_01`'s `impeller_seal` to fail → power draw spikes `+25%`, tripping `eq_breaker_life` (or choking airflow to `25%`) → `r_scrubber_bay` and adjacent `r_hab_deck` visibly drop in `air_quality_pct` (amber/red air haze + flickering lights + aggrieved coughing dwellers!).
3. **Head of IT Perspective (P2):** Data trunk `eq_relay_l03` is offline/noisy → IT sees `[NO SIGNAL]` on `r_scrubber_bay` and noisy drift on sensors. IT **cannot** click to fix the seal or breaker (`CommandBus` refuses). IT traces the red dead link on the Data Lens, restores `eq_relay_l03` (or queries an Informant in `r_hab_deck`), and chooses **Transmit Verified Fault** (AI Engineering prioritizes `r_scrubber_bay` immediately) vs. **Suppress / Spin Report** (AI Engineering routes parts to `r_gen_deck` instead while `r_hab_deck` air worsens and IT leaves an auditable signature!).
4. **Chief Engineer Perspective (P2):** Same seed & scenario, completely different view! Engineering sees live Power/Air overlay, spots the tripped breaker & overloaded scrubber, opens the **Equipment Cutaway Workbench** (auto-slows to `0.25×`), diagnoses *Impeller Seal* from high-amp/low-flow/steam symptoms, chooses **Safe Lockout** vs. **Risky Hot-Swap**, and dispatches a repair.
5. **Physical Logistics & Recovery (P3):** A real Porter visibly walks from `r_supply_bay` down the zero-lift double-helix Spine carrying `1× part_seal` to `r_scrubber_bay`; a Maintenance Technician swaps the seal (`14 sim-s`) → authoritative component health returns to `100%` → breaker resets → lights, FX, and `air_quality_pct` visibly recover!
6. **Autonomous AI & Counterfactual Replay (P3):** Run the exact same seed (`6001`) with **no player (`observer`)** — AI Engineering & AI IT respond organically based on their `KnowledgeStore` beliefs. Replay `6001` with different choices and confirm divergent physical & political outcomes.
7. **Persistence & Determinism (P3):** Save mid-job while the Porter is halfway down the Spine carrying `part_seal`, reload (`SaveManager` v2), advance 100 ticks — bit-exact `compute_state_signature()` parity!

### Explicitly Out of Scope for the Vertical Slice (P1–P3)
- Water pipe pressure graphs, O2/CO2 gas splitting, room thermal/heat simulation (`P6`).
- Playable Supply/Medical/Security/Council roles (`P6`, Supply candidate post-P2 gate).
- Procedural blueprint generation, online sharing, and audio/SFX.
- Re-painting existing 13 SILO-09 room backdrops.

---

## 2. Dependency-Aware Master Roadmap (`P0`–`P6` → Sprints `V3-0` to `V3-8`)

```mermaid
flowchart LR
    P0["V3-0 (P0): Baseline Lock<br/>Tag v0.9.0-sprint9 + Pivot Branch"]
    P1A["V3-1 (P1A): Blueprint Schema,<br/>Workbench & Power/Air Graph"]
    P2["V3-2 (P2): KnowledgeStore, Authority,<br/>IT World Trace & Chief Engineer Slice"]
    GATE1{"HUMAN FUN GATE #1<br/>(2-Role Vertical Slice)"}
    P3["V3-3 (P3): Discrete Parts,<br/>WorkJobs, Spine Hauls, AI & Save v2"]
    P4A["V3-4 (P4A): SILO-09 Full Systemic<br/>Migration & Legacy Convergence"]
    P4B["V3-5 (P4B): Authoring Maturity,<br/>Art QA Composites & Agent CLI"]
    P5["V3-6 (P5): Silo Architect Mode<br/>& Observer Survival Lab"]
    GATE2{"HUMAN FUN GATE #2<br/>(Architect + Full SILO-09)"}
    P6A["V3-7 (P6A): Water Graph,<br/>Thermal Zones & Supply Role Eval"]
    P6B["V3-8 (P6B): Campaign Polish,<br/>50-Yr Soak & Release Gate"]

    P0 --> P1A --> P2 --> GATE1
    GATE1 -->|Fun Proven| P3 --> P4A --> P4B --> P5 --> GATE2
    GATE1 -.->|Iterate Loop| P2
    GATE2 -->|Approved| P6A --> P6B
```

### Handling Legacy Sprint 9 & Sprint 10 Work
- **Sprint 9 (`v0.9.0-sprint9`):** **Preserved 100%!** Locked and tagged as `baseline/pre-pivot-legacy-it` in `V3-0`; all 470 tests, 4-cohort wellbeing, bounded archives, and `CrowdRenderer` optimizations carry forward directly into `V3-1`+.
- **Old Sprint 10 (`ADR-028` IT-Only Opening & Tutorial):** **Superseded / Absorbed.** Its strongest lessons (cutaway-first entry, plain-language stakes, skippable contextual hints, fresh-player timing/comprehension checks) are folded directly into **`V3-2` (P2)** and **`V3-8` (P6B)** rather than spending a sprint polishing the old IT-service-desk loop first.

---

## 3. Detailed Sprint Specifications

### Sprint `V3-0` (Phase P0) — Baseline Lock-In & Canonical Doc Reconciliation
- **Effort / Risk:** `S` (`0.5–1` session) | Uncertainty: **Low**
- **Art Quota:** `0`
- **Deliverables:**
  1. Owner approves this Planning Package (`docs/pivot_plan/`) and Decision Register (`DEC-01`–`DEC-10`).
  2. Commit Sprint 9 cleanly on `feat/sprint-9-determinism-50yr-soak-profiling`, tag `v0.9.0-sprint9` & `baseline/pre-pivot-legacy-it`, and create pivot branch `feat/pivot-v3-systemic-silo` (or dedicated worktree).
  3. Reconcile canonical `docs/GDD.md`, `docs/ROADMAP.md`, `docs/CURRENT_SPRINT.md`, `docs/DECISIONS.md` (`ADR-029`–`ADR-038`), `AGENTS.md`, `README.md`, and `docs/ART_PIPELINE.md` while preserving all historical Sprint 0–9 records verbatim.
- **Exit Gate:** Clean commit + recovery tag verified; `470/470` tests & `89/89` UAT pass untouched on the new pivot branch.

### Sprint `V3-1` (Phase P1) — Blueprint Schema, Visual Workbench & Live Power/Air Graph Prototype
- **Effort / Risk:** `M–L` | Uncertainty: **Medium**
- **Art Quota:** `1` generation (`props_pivot_equipment_sheet` `3×2`: Breaker Panel, Data Relay, Water Pump Skid, Supply Rack, Maint Workbench, CCTV Node) + `compile_assets.py --validate` & anchor metadata.
- **Dependencies:** `V3-0`
- **Deliverables (Authoring + Simulation + Playable Cutaway Together!):**
  - Extract `CutawayLayoutBuilder` from `silo_stage.gd` (remove 10-level floor; support 3–12 levels cleanly).
  - Implement SceneTree-free `src/sim/blueprint/` (`BlueprintSchema`, `BlueprintResolver`, `BlueprintService` with undo/redo, `TopologyValidator`, `EquipmentCatalog`) + `data/equipment_catalog.json` + `data/blueprints/testbed_subsector_06.json`.
  - Implement `EquipmentStore` (component slots & wear), `PowerNetworkSim` (`O(V+E)` islands, breaker overload trips, room power), and `RoomAtmosphereSim` (local `air_quality_pct` + scrubber + open-door exchange).
  - Build runtime `src/tools_runtime/silo_workbench.tscn` (room placement, equipment placement, visual Power Port wiring, live validation panel, 1-click **TEST RUN** Sim Lab) + thin 40-line `addons/silo_author/plugin.gd` launcher + `tools/blueprint_cli.gd` (`validate` & `simulate`).
  - Upgrade `RoomBayView` with clickable `EquipmentNodeView` sprites + live Power/Air overlay showing MW edge loads and room air quality.
- **Tangible Visual Demo:** Open `silo_workbench.tscn`, drop a Breaker and Scrubber in *Sub-Sector 06*, drag a power cable between ports, validate (0 errors), press **TEST RUN**, watch `impeller_seal` wear spike load → trip `eq_breaker_life` → darken the bay & degrade local air haze → flip breaker/swap component and watch power & air recover!
- **Exit Gate:** Blueprint round-trip test, invalid topology rejection tests, power conservation & no double-counting tests, all `470` legacy tests green, live visual playtest passed.

### Sprint `V3-2` (Phase P2) — Asymmetric Two-Role Vertical Slice (IT World-Surface + Chief Engineer Workbench)
- **Effort / Risk:** `L` | Uncertainty: **High (Core Fun Proof!)**
- **Art Quota:** `0` (reuses `V3-1` sheet + existing Style-A icons/portraits)
- **Dependencies:** `V3-1`
- **Deliverables:**
  - Implement **Authority-Checked `CommandBus`** (`role_id` + `authority` enforcement; unauthorized commands rejected cleanly).
  - Implement **`DataNetworkSim`** (`IT Core → Trunk Relay → Sensors/CCTV/Locks`) and wire `SignalPulseOverlay` to trace actual shortest live data paths (sparking out at broken junctions!).
  - Implement **`KnowledgeStore` + `RoleViewProjection`** (`get_role_view(role_id, entity_id)`) + **`CausalEventLog`** (`causal_id` provenance & deduplication).
  - Build **Chief Engineer Playable Loop**: Role-contextual HUD deck, interactive Breaker switching, and touch-friendly (`>= 48px`) **Equipment Cutaway Workbench** (*Diagnose symptoms → Safe Lockout vs. Risky Hot-Swap → Swap Component*, auto-slow `0.25×` option).
  - Build **Head of IT World-First Upgrade**: Click offline relays/cameras directly on the cutaway, Data Lens (`F5`), Contextual Disclosure Card tied to real `CausalEvent` faults (Honest vs. Altered `ReportRecord` injected into Engineering's `KnowledgeStore`).
  - Implement baseline `DeptAIController` for non-player Engineering / IT on *Sub-Sector 06*.
  - Dual-Horizon `SimClock` calibration (`ADR-029`).
- **Tangible Visual Demo & HUMAN FUN GATE #1 (Mandatory Stop-and-Evaluate):**
  - Play `slice_subsector_06_fault.json` **twice on the same seed (`6001`)** — once as **Chief Engineer**, once as **Head of IT** — on Desktop and Android APK.
  - **If either role feels chore-like, confusing, or indistinguishable, iterate `V3-2` before starting `V3-3`!**

### Sprint `V3-3` (Phase P3) — Physical Parts Logistics, Spine Hauls, Belief-Driven AI & Save v2
- **Effort / Risk:** `M–L` | Uncertainty: **Medium**
- **Art Quota:** `0` (procedural item pictograms via `generate_icons.py`)
- **Dependencies:** `V3-2` + **Human Fun Gate #1 PASS**
- **Deliverables:**
  - Implement **`LogisticsSim`**: discrete room container slots (`6` item types), `WorkJobQueue` (`FETCH_PART`, `HAUL_CARGO`, `REPAIR_COMPONENT`, `INSPECT_ROOM`), item conservation & safe cancellation on worker block/arrest/death.
  - Extend `DwellerStore` with 3 packed columns (`active_job_id`, `carrying_item_id`, `carrying_qty`) so real Porters and Technicians visibly climb the zero-lift Double-Helix Spine carrying parts (`CrowdRenderer` cargo badge tells!).
  - Upgrade `DeptAIController`: AI Engineering dispatches real crews/parts based on `KnowledgeStore` beliefs and triggers real **Visual Discrepancy Audits** when a mechanic walks into a room IT falsified!
  - Upgrade **`SaveManager` (`SAVE_VERSION = 2`)** with blueprint identity/hash, `active_role_id`, equipment/networks/inventories/jobs/`KnowledgeStore`/`CausalEventLog`, plus `migrate_v1_to_v2()` backward compatibility.
  - Add headless counterfactual comparison & no-player baseline (`tools/blueprint_cli.gd -- compare`).
- **Tangible Visual Demo:** Watch a Porter grab `part_seal` from `r_supply_bay`, climb down the Spine, hand off to a technician, complete repair; save mid-haul, reload, verify bit-exact resume; run no-player Observer baseline!

### Sprint `V3-4` (Phase P4A) — Full Canonical SILO-09 Systemic Migration & Engine Convergence
- **Effort / Risk:** `L` | Uncertainty: **Medium**
- **Art Quota:** `0`
- **Dependencies:** `V3-3`
- **Deliverables:**
  - Author complete **`data/blueprints/silo_09_canonical.json`** (all 31 rooms, semantic tags, all core machines, real multi-tier Power & Data trunks, initial warehouse stocks) using `SiloWorkbench` + `BlueprintService`.
  - Complete removal of all **183 hardcoded SILO-09 room IDs** across the 18 scripts via `BlueprintResolver`.
  - Bind canonical **Ticket #01 (L06 Contested Spare-Parts Shipment)** to real `eq_pump_l06`, `eq_relay_l06`, and physical `part_seal` warehouse stock; retire `ITOperations._spawn_next_recurring()` timer spam in favor of real `CausalEvent`-driven incidents.
  - Add **Chief Engineer Standing Maintenance Policies** (anti-chore delegation once mastered) and full 30-cycle Engineering & IT Campaign support on `SILO-09`.
  - Re-verify `1,200`-dweller `< 2.5 ms` sim budget and `60+ FPS` Desktop/Android render on full 31-room `SILO-09`!

### Sprint `V3-5` (Phase P4B) — Authoring Maturity, Component Art QA & Complete AI Agent CLI
- **Effort / Risk:** `M` | Uncertainty: **Low–Medium**
- **Art Quota:** `1–2` generations (`props_components_workbench_sheet` `3×2` + optional `props_pipes_tanks_sheet` `3×2`)
- **Dependencies:** `V3-4`
- **Deliverables:**
  - Upgrade Equipment Cutaway Workbench visuals with compiled Style-A component artwork and `compile_assets.py` multi-backdrop anchor composite QA sheets (`art/qa/*_composite_qa.png`).
  - Complete `tools/blueprint_cli.gd` (`validate`, `mutate`, `simulate`, `compare`, `preview`) + `ScenarioEditor` drawer inside `SiloWorkbench` (import/export/validate/test scenarios).
  - Prove **"Zero-Code Content Test"**: author a brand-new 12-room custom scenario (*"Sub-Sector 09 Cold Reserve"*) and a new equipment variant purely via `SiloWorkbench` / `blueprint_cli.gd` + `data/equipment_catalog.json` with **zero GDScript edits**!

### Sprint `V3-6` (Phase P5) — Silo Architect Mode & Observer Survival Laboratory
- **Effort / Risk:** `M–L` | Uncertainty: **Medium**
- **Art Quota:** `0–1` (optional neutral concrete bay shell)
- **Dependencies:** `V3-5`
- **Deliverables:**
  - Expose player-facing **Silo Architect Mode** from Main Menu / `MODE [M]` (reusing `SiloWorkbench` canvas with Architect authority, `TopologyValidator` launch checklist, initial resource/population sliders, `user://blueprints/*.json` save/load/clone SILO-09, touch-safe tap-to-place/wire on Android).
  - Ship **Observer / Survival Laboratory** (`1×–20×` accelerated sim, causal diagnostics, Survival Report Card, seed comparison, and 1-click **ENTER SILO AS [ROLE]** with auto-forked checkpoint & strict `KnowledgeStore` isolation).
- **HUMAN FUN GATE #2:** Owner authors a custom silo, stress-tests it across 5+ years autonomously, fixes a wiring bottleneck, saves the blueprint, and enters that exact world as IT and Chief Engineer.

### Sprint `V3-7` (Phase P6A) — Water Pressure Graph, Thermal Zones & Third Role Evaluation
- **Effort / Risk:** `L` | Uncertainty: **Medium–High**
- **Art Quota:** `1` (optional water/thermal valve & manifold prop sheet)
- **Dependencies:** `V3-6` + **Human Fun Gate #2 PASS**
- **Deliverables (Strictly Gated Behind Proven Performance & Fun):**
  - Upgrade Water from legacy scalar to `FluidNetworkSim` (pumps, reservoir tanks, filtration, leaks on the exact same port-graph vocabulary).
  - Extend `RoomAtmosphereSim` with optional room-zone **Heat (`temp_c`)** & **O2/CO2** (still `O(R + D)`, zero per-tile CFD!).
  - Prototype **Playable Role #3 (Quartermaster / Supply & Logistics)** — warehouse slot allocation, Porter Spine route squads, and Workshop part crafting — evaluated by its own dedicated 15-minute fun gate.

### Sprint `V3-8` (Phase P6B) — Multi-Role 50-Year Hardening, Contextual Onboarding & Release Readiness
- **Effort / Risk:** `M` | Uncertainty: **Low**
- **Art Quota:** `0`
- **Dependencies:** `V3-7`
- **Deliverables:**
  - Multi-role 50-year 10-seed soak (`tools/soak_50yr.gd` expanded to cover IT, Chief Engineer, and No-Player Autonomous Observer across 600 cycles!).
  - Skippable cutaway-first contextual onboarding hints (incorporating ADR-028 & `ONBOARDING_LESSONS.md` findings) across Desktop and Android.
  - Full Linux, Windows, and signed Android APK release verification (`release_sprint.sh`) + final human Desktop & Android hardware sign-off.

---

## 4. Automated & Human Playtest Acceptance Criteria

### 4.1 Automated Technical Gates (Mandatory Every Sprint)

| Gate Category | Exact Automated Assertions & Numeric Tolerances |
|---|---|
| **Blueprint & Schema Integrity** | `BlueprintService` save → reload → re-export JSON is byte-identical; `TopologyValidator` rejects overlap, unreachable room, duplicate ID, missing asset, incompatible port, and dangling edge with nonzero CLI exit code (`2`). |
| **Physical Causality & Conservation** | Zero double-counted MW across islands (`sum(allocated_mw) <= sum(supply_mw) + 0.001`); disconnected island delivers `0.0 MW`; broken breaker sheds ONLY downstream subtree; discrete inventory conservation (`total_parts_before == total_parts_after + parts_consumed_in_completed_repairs`); zero repair without required part physically delivered! |
| **Authority & Epistemic Separation** | Unauthorized role command (`IT → CMD_REPAIR_COMPONENT`, `Engineering → CMD_WIRETAP_ROOM`, `Campaign → CMD_INJECT_FAULT`) returns `ok == false, error == "unauthorized_role"` with **zero state signature delta**; mutating wear behind a severed data trunk causes **zero change** in `get_role_view("it", eq_id)` until repaired or observed by an informant. |
| **Determinism & Fast-Forward Parity** | Identical `compute_state_signature()` and 64-bit RNG state across `30 / 60 / 120 FPS` and `1× / 2× / 4× / 10×` speeds; `SaveManager` v2 mid-haul / mid-crisis save + reload + `100` fixed ticks matches uninterrupted run bit-for-bit; legacy v1 saves migrate without error. |
| **Deduplication & Stability** | Repeated fault checks emit zero duplicate active incidents or duplicate `WorkJob`s (`dedup_key`); cancelled/arrested/blocked workers release reservations with zero orphaned items; zero NaNs across 600-cycle soaks (`tools/soak_50yr.gd`). |
| **Performance Budgets (Measured Baseline + Headroom)** | `1,200`-dweller `WorldState.step_fixed(0.20)` **`< 2.500 ms`** (`<= 2.000 ms` target in `V3-1`–`V3-3`); Live Vulkan Desktop `1600×900` **`>= 60 FPS`** (`< 16.67 ms` avg); Live Vulkan Android Touch `1.4×` **`>= 60 FPS`** (`< 16.67 ms` avg on RTX 3060 proxy + verified playable on real Android device). |
| **UI, Touch & Guardrail Regression** | All `470` legacy tests (or explicitly ADR-migrated replacements) + all new pivot tests pass (`0 failed`); live-scene UAT `S0–S9 + V3-*` `100%` pass (`0` script errors); `>= 12px` typography, `>= 48px` Touch targets, `0` global `rand*` in `src/sim/`, `0` audio references until lifted. |

### 4.2 Human Playtest Fun Gates (Cannot Be Waived by Automated Tests)

Each milestone (`V3-1`, `V3-2` Gate #1, `V3-3`, `V3-6` Gate #2, `V3-8`) runs a structured **10–15 minute human playtest** on Desktop AND Android APK, recording observed answers (never presumed approval):
1. **Cutaway Comprehension (`<= 30s`):** Without reading a tutorial wall, can the player point to *what broke* and *which connected rooms are suffering* purely from cutaway visuals + 1 lens?
2. **Tactile Engagement (`V3-2` Gate #1):** Playing *Sub-Sector 06* as **Chief Engineer**, did diagnosing the component, deciding Lockout vs. Hot-Swap, and watching power/air recover feel genuinely fun — and would you want to do it across a larger silo?
3. **Asymmetric Replay (`V3-2` Gate #1):** Replaying the *exact same seed (`6001`)* as **Head of IT**, did tracing the dead relay and manipulating what Engineering learned feel like a genuinely different, compelling game?
4. **Zero-Chore Check (`V3-3` / `V3-4`):** After 15 minutes, did parts hauling, breaker switching, or inspections stay strategically interesting — or did any step feel like repetitive clicking that needs better delegation?
5. **Architect Payoff (`V3-6` Gate #2):** After designing a custom silo, running it autonomously, and entering as a leader, did your own architectural choices visibly create the emergencies you had to solve?
