# 00 — Executive Summary, Baseline Audit & Strategic Critique

> **Package Status:** Proposed Pivot Planning Package — **Awaiting Owner Review & Approval** (no gameplay code, assets, Git history, or canonical Sprint 0–9 documents modified).  
> **Review Date:** 2 December 2026  
> **Scope:** Authoritative local repository audit, baseline reconciliation, capability & coupling inventory, and critical evaluation of the pivot brief (`PIVOT_BOOTSTRAP.md`).

---

## 1. Planning Package Index

| Doc | Title | Primary Scope |
|---|---|---|
| `00` | **[00_EXECUTIVE_SUMMARY_AND_AUDIT.md](00_EXECUTIVE_SUMMARY_AND_AUDIT.md)** | Baseline/branch reconciliation, verified capability & coupling audit, 7 design/tech challenges to the pivot brief |
| `01` | **[01_REVISED_GDD.md](01_REVISED_GDD.md)** | Revised Game Design Document (v3.0 draft): thesis, pillars, Dual-Horizon Time, emergent loops, lore & non-goals |
| `02` | **[02_PRESERVATION_AND_MIGRATION.md](02_PRESERVATION_AND_MIGRATION.md)** | System-by-system keep/evolve/retire matrix, removing 183 hardcoded room IDs, single-source resource migration, Save v1→v2 |
| `03` | **[03_SIMULATION_AND_PHYSICS_ARCHITECTURE.md](03_SIMULATION_AND_PHYSICS_ARCHITECTURE.md)** | Fixed-step sim architecture, Power/Air/Data graphs, discrete Logistics/Jobs, `KnowledgeStore` truth separation, authority-checked `CommandBus` |
| `04` | **[04_DEPARTMENTAL_GAMEPLAY_DESIGN.md](04_DEPARTMENTAL_GAMEPLAY_DESIGN.md)** | Playable roles (**Head of IT**, **Chief Engineer [Eng+Maint]**, **Supply [Phase 2]**), AI heads, tactile Equipment Cutaway Inspector, delegation |
| `05` | **[05_AUTHORING_TOOLS_AND_EQUIPMENT.md](05_AUTHORING_TOOLS_AND_EQUIPMENT.md)** | Runtime-first `SiloWorkbench` + thin `EditorPlugin`, Blueprint/Equipment JSON v1.0 schemas, Power/Data Graph Editor, Sim Lab & Scenarios |
| `06` | **[06_ART_PIPELINE_AND_AI_CONTENT.md](06_ART_PIPELINE_AND_AI_CONTENT.md)** | Style-A semantic equipment pipeline extensions, anchors/ports/states, QA previewer, `tools/blueprint_cli.gd` AI agent authoring contract |
| `07` | **[07_ARCHITECT_SANDBOX_AND_MODES.md](07_ARCHITECT_SANDBOX_AND_MODES.md)** | Mode taxonomy, Blueprint vs. Scenario/Seed vs. Save Snapshot split, Silo Architect, Survival Lab, role entry & Android touch ergonomics |
| `08` | **[08_ROADMAP_SPRINTS_AND_ACCEPTANCE.md](08_ROADMAP_SPRINTS_AND_ACCEPTANCE.md)** | Vertical Slice (*Sub-Sector 06 Testbed*), dependency-aware P0–P6 master roadmap (`V3-0`–`V3-8`), detailed sprint specs & automated/human gates |
| `09` | **[09_ADRS_RISKS_AND_DECISIONS.md](09_ADRS_RISKS_AND_DECISIONS.md)** | Historical `ADR-001`–`ADR-028` reconciliation, proposed `ADR-029`–`ADR-038`, risk register, unresolved decisions & canonical doc diff plan |

---

## 2. Executive Synthesis: Why Pivot & How to Win Without Repeating SILO v1

The owner's diagnosis is empirically verified by the codebase: SILO v2 has built an impressive deterministic simulation (`470` tests, `89` live-scene UAT checks, `91+ FPS` with `1,200` animated MultiMesh dwellers, dynamic normal-mapped lighting, reactive FX, and signed Android APKs), **yet moment-to-moment play still routes too heavily through a 560px right-hand 8-tab text console (`InspectorPanel`) and timer-driven tickets (`ITOperations._spawn_next_recurring()`).** Meanwhile, `HabitatSim` aggregates machinery into 8 flat room-keyed dictionaries, sheds power along a static `LOAD_SHED_PRIORITY` array, teleports `spare_parts` into automatic repairs, and `SignalPulseOverlay` draws decorative orthogonal lines rather than tracing real cable connectivity.

The pivot succeeds if — and **only if** — we honor three rules simultaneously:
1. **Preserve the Gold:** Keep the deterministic `5 Hz` `WorldState`, `DwellerStore` (`1.6 ms` / 1,200 dwellers), `CrowdRenderer` (`91+ FPS` MultiMesh2D), `SpineShaftView` (zero-lift double-helix stairs), `SaveManager` (atomic + lossless 64-bit RNG), `RoomBayView`/`RoomFXLayer`, Style-A `compile_assets.py` pipeline, and Android `>= 48px` touch architecture.
2. **Prove One Living Physical-to-Political Chain First:** Build a tight **7-room Sub-Sector 06 Testbed** where a developer visually places/wires equipment, a real power/component fault degrades local air quality, **Chief Engineer** diagnoses/isolates/repairs it using physical parts & crews, and **Head of IT** traces cables/sensors and manipulates what departments believe — **before** scaling to 31 rooms, water/thermal networks, or 3+ departments.
3. **One Shared Runtime Architecture for Authoring & Play:** Never build a Godot-editor-only silo editor that cannot ship to Desktop/Android Silo Architect mode or run in headless CI/AI tooling. Build one pure `BlueprintService` + one runtime `SiloWorkbench` canvas reused across Dev Authoring, AI CLI, Silo Architect Sandbox, and Engineering Planning overlays.

---

## 3. Baseline & Branch Audit Report (Local Ground Truth vs. Remote Review)

> **Critical Audit Note:** `docs/PIVOT_BOOTSTRAP.md` was not present on disk in `/home/flax/games/silo_v2/docs/`; its full text was provided inline in the prompt. More importantly, the remote GitHub review in the brief could only see pushed refs (`origin/main` at Sprint 0 and `feat/sprint-8-...` at `19c7069`). Local inspection reveals **substantially newer, verified work** that must be preserved.

### 3.1 Verified Git Topology (Observed 2 December 2026)

| Ref / Artifact | Observed SHA / State | What It Contains |
|---|---|---|
| `origin/main` (remote) | `f733e2c54ec12552efa7c84de621a378a7608674` | Sprint 0 cutaway foundation (not fetched into local `main`). |
| `main` (local) | `ba441e5` (`Merge PR #1`) | Pre-Sprint 0 GDD, roadmap & art pipeline only — **13 commits behind Sprint 8**. |
| `feat/sprint-0` .. `feat/sprint-7b` | Linear chain `e64b926` → `89f3a28` | Stacked PRs `#2`–`#11`; tagged releases `v0.3.0-sprint3` through `v0.7.5-sprint7b`. Note: `origin/feat/sprint-0..3` SHAs differ from local (`41f8acc2`, `c1dc5198`, `f90d10ba`, `fea12b90`), while `feat/sprint-4` (`ec836c1`) through `feat/sprint-8` (`19c7069`) match `origin` identically. |
| `feat/sprint-8-art-pack-2-cutaway-atmosphere` / tag `v0.8.0-sprint8` | `19c706907c87397a5a12e63a0280ccecf5255633` | Latest **pushed, tagged, human-approved** GitHub Release (`PR #12`, `439/439` tests, `83/83` UAT, `silo_v2_v0.8.0-sprint8.apk`). |
| **Current Working Checkout:** `feat/sprint-9-determinism-50yr-soak-profiling` | `HEAD = 19c7069` + **24 modified, 6 untracked files** (`+1,087 / -302` lines across tracked files + `test_sprint9`, `soak_50yr`, `profile_1200_dwellers`) | **Complete, verified Sprint 9 build** awaiting human playtest sign-off, PLUS an uncommitted `07:22–07:26` Sprint 10 doc draft (`ADR-028` + `GDD.md`/`ROADMAP.md`/`CURRENT_SPRINT.md`/`ONBOARDING_LESSONS.md` edits). |

### 3.2 Verified Sprint 9 Performance & Quality Baseline (Re-Verified in This Checkout)

The uncommitted Sprint 9 work sitting on `feat/sprint-9-determinism-50yr-soak-profiling` is **directly foundational to the pivot** — it already solved the multi-decade archive caps, 3-shift staffing stability, and 1,200-dweller render bottleneck:
- **Headless Regression (`tools/test_runner.gd`):** `15/15` suites, **`470 passed, 0 failed`**, `0` script errors (`1,000`-dweller `step()` avg = `1.469 ms`; `1,200`-dweller `step_fixed(0.20)` avg = `1.594 ms` < `2.000 ms`).
- **50-Year Multi-Seed Soak (`tools/soak_50yr.gd`):** **`10/10` seeds PASS** (`600` Watch Cycles = 50 years across `800`/`1,200` dwellers, Archivist/Director/Puppetmaster, `gen=3`, `unrest=0.0%–0.1%`, bounded archives `2/40/40/0/0/0`, `159.0s`).
- **Live Vulkan Profiler (`tools/profile_1200_dwellers.gd`, RTX 3060 Forward+):** `1,200`-dweller `step_fixed(0.20)` = **`1.619 ms`** (`p95 = 2.797 ms`), Desktop `1600×900` = **`10.98 ms` (`91.0 FPS`)**, Android Touch `1.4×` = **`10.74 ms` (`93.1 FPS`)** (`CrowdRenderer` optimization cut ~`10 ms/frame`).
- **Automated Live-Scene UAT (`tools/uat_runner.gd`):** **`89 passed, 0 failed`** across `S0–S9` (`builds/uat_report_v0.9.0-sprint9.txt`).
- **Signed Preview APK:** `builds/silo_v2_v0.9.0-sprint9.apk` (`75M`, `versionCode=11`, SHA-256 `4875ac9f84f2688379afa9b8e50ca2bb39a51333aff752d2c913ccc29fa489a8`, verified via `apksigner` & `aapt2`).
- **Guardrail Audits:** `0` global `rand*` calls in `src/sim/` outside `SeededRandom`, `0` audio references (`AudioStream`/`AudioServer`/`AudioBus`), `0/0` AI art quota spent in Sprint 9.

### 3.3 Recommended Safe Baseline, Branching & Rollback Plan (Not Executed Until Approved)

1. **Do NOT branch the pivot from `main` (`ba441e5` / `f733e2c`)** — `main` lacks Sprints 1–9.
2. **Do NOT discard Sprint 9** — it is our cleanest, fastest, most deterministic foundation (`~1.6 ms` sim / `91 FPS` render at 1,200 dwellers).
3. **Recommended Lock-In Sequence (upon owner sign-off):**
   - **Step A (Cleanly Separate `07:22` Sprint 10 Draft if Desired):** Either commit Sprint 9 code + `ADR-027` cleanly (keeping `ADR-028` marked `Superseded by Pivot ADR-029` for historical record) on `feat/sprint-9-determinism-50yr-soak-profiling`, and push/tag **`v0.9.0-sprint9`** (and annotated recovery tag **`baseline/pre-pivot-legacy-it`**) as the preserved, permanently launchable Legacy IT Edition milestone.
   - **Step B (Fast-Forward `main` Optional, Separate Decision):** Open/merge PR `#13` (Sprint 9) or consolidate `main` to `v0.9.0-sprint9` ONLY after owner confirms PR merge hygiene for stacked PRs `#2`–`#12`.
   - **Step C (Create Pivot Branch or Worktree):** Branch **`feat/pivot-v3-systemic-silo`** (or `git worktree add ../silo_v2_pivot -b feat/pivot-p1-authoring-power v0.9.0-sprint9`) directly from `v0.9.0-sprint9` — same repository (no fork needed; preserves all compiled assets, `art/raw/`, tests, and git history).
   - **Step D (Rollback Plan):** Annotated tag `baseline/pre-pivot-legacy-it` + immutable `builds/silo_v2_v0.9.0-sprint9.apk` guarantee 1-command rollback (`git checkout baseline/pre-pivot-legacy-it`) at zero risk.

---

## 4. Deep Codebase Capability & Technical Debt Inventory

Total repository footprint: **21,124 lines** across `src/`, `data/`, `art/`, and `tools/`, plus **2,765 lines** across `15` test suites (`470` assertions).

### 4.1 Subsystem Capability Matrix (Verified Against Local Files)

| Layer & Key Files | Lines | Actual Verified Behavior | Pivot Readiness & Gaps |
|---|---:|---|---|
| **Sim Core:** `world_state.gd` (761), `command_bus.gd` (48), `seeded_random.gd` (54), `sim_clock.gd` (118), `save_manager.gd` (668) | 1,649 | 49 registered FIFO commands; deterministic `0.20s` fixed-step; lossless 64-bit RNG split; atomic `.tmp/.bak` JSON save with strict pre-apply validation (`SAVE_VERSION = 1`). | **Gaps:** `CommandBus` has **zero actor/role/authority validation**; `WorldState` is 761 lines and hardcodes 8 SILO-09 room IDs + `l03_legacy_vault`/`l10_sealed_bedrock_vault` initial locks; `SaveManager` binds to fixed `room_order` without blueprint identity/hash or role `KnowledgeStore`. |
| **World & Resources:** `habitat_sim.gd` (473) | 473 | 5 resources (`power_output_mw`, `water_air_pct`, `rations_pct`, `spare_parts`, `it_compute`), 3 pressures, 8 flat room-keyed `machines`, tier breakers, IT overclock, porter fatigue, auto-repairs. | **Gaps:** No power/water/air/data graph topology — scalar `power_output_mw - power_demand_mw` shed down hardcoded `LOAD_SHED_PRIORITY` (18 room IDs); `water_air_pct` fuses water & air into 1 global percentage; `_step_engineering_repairs()` deducts global `spare_parts` instantly with zero physical part haul or crew travel. |
| **Population & Politics:** `dweller_store.gd` (998), `department_heads.gd` (365), `shadow_network.gd` (837) | 2,200 | 500–1,200 persistent SoA dwellers (`25` packed arrays), exact `5 Hz` Spine/room movement + 4-cohort wellbeing, 3-shift crew balancing, 5 Department Heads, rival Shadows, informants, emergent agitators, voluntary/purge/interim succession. | **Gaps:** `dweller_store.gd` (998 lines — largest script!) hardcodes **21 SILO-09 room IDs** (`crown_homes`, `deep_works`, `_porter_stops_parts`, `l09_main_generator_cavern` 33-worker floor); dwellers have no `JobQueue` / physical item carry state; `DepartmentHeads` assumes player is always `"it"` (`player_director` separate from `heads`). |
| **IT Ops, Intrigue & Telemetry:** `it_operations.gd` (561), `shadow_ops.gd` (235), `vault_and_crises.gd` (680), `counter_espionage.gd` (230), `dynasty_politics.gd` (566), `campaign_director.gd` (376), `telemetry_monitor.gd` (444), `auto_pause_rules.gd` (124) | 3,216 | Ticket #01 mediated evidence & `signed_reports`; recurring 3-ticket rotation; 3 Smoke & Mirrors chains; Vault dossiers/relics; Topside dilemmas; Audit probes & canary traps; Cold cases, coalitions, moles; 48-sample sparkline telemetry; smart auto-pause. | **Gaps:** `it_operations.gd` spawns recurring tickets on a fixed `2.6`-cycle timer cursor (`_recurring_cursor`) instead of real equipment/network faults; `telemetry_monitor.gd` hardcodes **40 SILO-09 room IDs**; `vault_and_crises.gd` (26 room IDs) and `dynasty_politics.gd` (15 room IDs) assume IT is the player and mutate loyalty directly rather than via belief/observation discrepancies. |
| **Cutaway Presentation:** `silo_stage.gd` (865), `spine_shaft_view.gd` (579), `crowd_renderer.gd` (571), `room_bay_view.gd` (473), `room_fx_layer.gd` (330), `cutaway_camera.gd` (154), `signal_pulse_overlay.gd` (124), `cutaway_doors_overlay.gd` (118), `silo_backdrop_frame.gd` (108), `cutaway_atmosphere.gd` (55) | 3,377 | Gorgeous normal-mapped 10-level cutaway, parametric double-helix Spine, 4-batch front/back `MultiMeshInstance2D` (`91 FPS`), reactive steam/sparks/strobes/CRT static, 6 Strategic Lenses, slam shake/shockwaves, gesture-safe touch picking. | **Gaps:** `silo_stage.gd` (865 lines) mixes layout geometry calculation, scene mounting, input, HUD wiring, and `maxi(level_labels.size(), 10)` min-10-level floor; `SpineShaftView` assumes a bottom Level-9/10 `center_mega` Generator Cavern gantry (`num_spine_levels + 1`); `RoomBayView` spawns props as decorative `Sprite2D`s with no click picking, port markers, or equipment IDs; `SignalPulseOverlay` draws fake orthogonal risers from `l03_it_core` with no real data graph. |
| **UI Layer:** `tactical_hud.gd` (497), `hud_overlays.gd` (492), `desk_tab_view.gd` (481), `vault_tab_view.gd` (401), `shadow_tab_view.gd` (389), `network_tab_view.gd` (360), `inspect_tab_view.gd` (340), `stage_hud.gd` (330 — legacy unused?), `silo_ui_theme.gd` (297), `monitor_tab_view.gd` (287), `inspector_panel.gd` (275), `ops_tab_view.gd` (244), `heads_tab_view.gd` (235), `command_palette.gd` (208), `save_slots_panel.gd` (146), `sparkline_graph.gd` (93) | 4,675 | High-contrast semantic palette, bundled fonts `>= 12px`, 14 crisp procedural pictograms, `>= 48px` Android touch mode, collapsible drawer, fuzzy search palette, sparkline monitor. | **Gaps:** UI reads `WorldState` ground truth directly (no `RoleViewProjection`, risking knowledge leakage); hardcoded `"SILO-09 // IT OPS"` header and IT-only 8-tab layout; `src/ui/stage_hud.gd` (330 lines) appears to be Sprint 0 legacy dead code (audit before cleanup); zero in-world equipment inspector or visual cable/port interaction layer. |
| **Data, Art & Tooling:** `data/*.json` (1,722), `art/*.json` (419), `compile_assets.py` (584), `generate_icons.py` (216), `uat_runner.gd` (1,327), `soak_50yr.gd` (282), `profile_1200_dwellers.gd` (153), `capture_uat_screens.gd` (144), `test_runner.gd` (125), `release_sprint.sh` (114) | 5,086 | 13 compiled room backdrops, 12 compiled props/decals, 27 portraits, 14 icons; full automated test/UAT/soak/Vulkan profiler/APK release pipeline. | **Gaps:** Zero visual blueprint/layout editor, zero port/graph editor, zero equipment definition catalogue, zero headless authoring CLI; `silo_layout.json` embeds only decorative prop positions (`{"id", "pos", "scale"}`) with zero equipment instance IDs, ports, or edges; `art/manifest.json` lacks footprint/anchor/port metadata. |

### 4.2 Hardcoded Canonical SILO-09 Coupling Audit (**183 Room-ID References!**)

Empirical `rg` scan found **183 hardcoded SILO-09 room IDs (`l01_*`..`l10_*`) across 18 scripts**:
- Top offenders: `telemetry_monitor.gd` (40), `vault_and_crises.gd` (26), `dweller_store.gd` (21), `shadow_network.gd` (18), `dynasty_politics.gd` (15), `habitat_sim.gd` (13), `it_operations.gd` (12), `world_state.gd` (8), `desk_tab_view.gd` (6), `vault_tab_view.gd` (5), `silo_stage.gd` (5), `counter_espionage.gd` (4), `campaign_director.gd` (4), `auto_pause_rules.gd` (2), plus 4 UI/ops scripts (1 each).
- **Hardcoded Structural Assumptions:**
  1. `silo_stage.gd:118` forces `maxi(level_labels.size(), 10)` — blocks authoring smaller 3–6 level silos!
  2. `spine_shaft_view.gd:107,378` assumes `num_spine_levels` ends above a 2-story `center_mega` Generator Cavern gantry.
  3. `habitat_sim.gd:58` hardcodes `LOAD_SHED_PRIORITY` with 18 SILO-09 room IDs.
  4. `dweller_store.gd:155–164,850–865` hardcodes residential, canteen, workplace, and porter stop pools by SILO-09 ID.
  5. `department_heads.gd` + `world_state.gd` hardcode 5 NPC department IDs (`engineering`, `security`, `medical`, `council`, `deep_labor`) with player implicitly locked to `"it"`.

**Architectural Conclusion:** Supporting authored silos, a 7-room testbed, and Silo Architect Mode requires introducing **Room Semantic Tags** (`["housing", "canteen", "power_gen", "water_pump", "air_scrub", "workshop", "supply", "it_core", "legacy_vault", "porter_hub"]`) and a **`BlueprintResolver` service** in P1 — NOT patching 18 scripts ad hoc!

---

## 5. Critical Evaluation: 7 Challenges to `PIVOT_BOOTSTRAP.md`

Rather than blindly accepting every proposal in the bootstrap brief, this planning package explicitly challenges seven areas where a sharper or leaner design produces better gameplay and avoids SILO v1 traps:

| # | Proposal in `PIVOT_BOOTSTRAP.md` | Principal Critique & Risk | Recommended Counter-Proposal (Baked Into This Package) |
|---|---|---|---|
| **C1** | Reassess Watch Cycle (`96s = 1 month`) with multiple time scales | Running a 15-second tactile equipment repair while 1 month ticks every 96s means tightening one bolt takes **4.5 simulated days** — breaking physical intelligibility and fast-forward parity. | **Single `5 Hz` Clock, Dual-Horizon Semantics (`ADR-029`):** Keep ONE `SimClock` (`0.20s` fixed step). Calibrate physical jobs/travel/repairs in **sim-seconds** (`12–30s` at `1×`), decouple institutional aging into `cycles_per_year` (`120s` per Operational Cycle in Systemic mode), and drop smoothly to `0.25×` Tactical Slow-Mo when inspecting an open machine cabinet (maintaining bit-exact fixed-step replay). |
| **C2** | Consider separate playable Engineering and Maintenance roles + up to 8 departments | Splitting Engineering (graphs) and Maintenance (repairs) before proving fun creates two half-loops (wiring-only vs. repair-chore-only), and promising 8 roles invites v1 horizontal bloat. | **Merge into ONE Flagship Second Role: Chief Engineer (`"engineering"`) (`ADR-030`):** Combines network topology/breakers at cutaway zoom + machine diagnostics/isolation/component repair/crew dispatch at close-up zoom. Commit to **2 roles for the Vertical Slice (IT + Engineering)**, **3rd role (Supply/Logistics)** only after P2 fun gate passes, and keep Security/Medical/Council/Deep Labor as rich autonomous AI counterparties until P6+. |
| **C3** | Evaluate Godot `EditorPlugin` vs. dedicated tool scene vs. hybrid | A pure Godot `EditorPlugin` cannot ship inside Desktop/Android **Silo Architect Mode**, suffers fragile `@tool` reloads, duplicates cutaway rendering, and breaks headless CI/UAT. | **Runtime-First `SiloWorkbench` + Pure `BlueprintService` + Thin `EditorPlugin` Launcher (`ADR-031`):** 95% of authoring logic lives in SceneTree-free `BlueprintService` + runtime `silo_workbench.tscn` reusing `RoomBayView`/`SpineShaftView`. Powers Dev Authoring, AI CLI (`blueprint_cli.gd`), Silo Architect Sandbox, and Engineering Planning from one tested codebase. |
| **C4** | Investigate water/air/O2/CO2/heat/structural simulation domains | Building O2/CO2/heat/structural physics upfront risks repeating v1's invisible-backend trap and blowing the `< 2.5 ms` Android `1,200`-dweller budget. | **Staged 4-Graph Abstraction (`ADR-032`):** P1 ships ONLY **Power Graph (`O(V+E)`) + local Room Air Quality scalar** (`< 0.13 ms`). P2 adds **Data/Surveillance Graph**. P3 adds **Discrete Inventory (5–6 part/crate types) & `WorkJob` Porter/Tech hauling**. Water pressure graphs, thermal transfer, and O2/CO2 wait for P6 *after* P1–P5 prove fun! |
| **C5** | Tactile machine repair interactions | Manual minigames repeated 30 times per run become tedious click-chores worse than IT tickets and fail mobile thumb ergonomics. | **Diagnostic Workbench + "Master → Delegate" Loop (`ADR-033`):** Equipment inspector exposes 3–4 real internal components with physical telemetry tells. Skill is *diagnosing the right fault, choosing safe isolation vs. risky hot-swap, and allocating scarce parts/crews* — NOT arcade wire-matching. Players can directly oversee for a precision bonus OR set standing crew policies once mastered. |
| **C6** | Separate physical truth, observations, and report manipulation | Maintaining separate parallel simulation copies per role would double memory and introduce desync bugs; reading `WorldState` directly from UI leaks truth. | **Single Truth + Lightweight `KnowledgeStore` Projection (`ADR-034`):** One authoritative `WorldState`. A compact `KnowledgeStore` stores timestamped `ObservationRecord`s per role (`sensor`/`cctv`/`visual_crew`/`informant`/`report`). All gameplay UI queries `get_role_view(role_id, entity_id)`. Altered IT reports inject false `ReportRecord` beliefs into target departments — driving *organic* AI mistakes and visual discrepancy audits! |
| **C7** | Evaluate JSON vs. Godot `.tres` Resources for blueprints/equipment | Godot `.tres` files suffer UID churn, awkward Git diffs, AI-authoring fragility, and security risks if shared by players as custom silos. | **Versioned JSON Source of Truth (`ADR-035`):** `data/equipment_catalog.json`, `data/blueprints/*.json`, `data/scenarios/*.json` are canonical JSON validated by `BlueprintValidator` (shared by runtime, CLI, and Python art compiler). Compiled visuals remain Godot `CanvasTexture` `.tres` generated exclusively by `compile_assets.py`. |

---

## 6. Summary of Verification Boundaries (What Was Verified vs. Not Yet Run)

- **Verified directly on this local checkout:** Full Git branch/tag/remote ref audit, `git diff --stat`, full line-count & hardcoded-ID scan across all 49 scripts + 15 test suites, full read of all 9 canonical docs, and Sprint 9 verification runs (`470/470` tests, `89/89` UAT, `10/10` 50-year soak, `91.0 FPS` / `93.1 FPS` live Vulkan profiler, signed APK `v0.9.0-sprint9`).
- **Not verified / requires future execution after owner approval:** Physical Android hardware playtest of `v0.9.0-sprint9`, real-device Android GPU thermal/FPS telemetry at `1,200` dwellers, and fresh-player human fun playtesting of the proposed P1–P2 Vertical Slice (no pivot code has been written yet).
