# 09 — Architecture Decision Records, Risk Register, Decision Register & Canonical Doc Plan

> **Purpose:** Preserve the entire Sprint 0–9 architectural record (`ADR-001`–`ADR-028`) without erasure, specify proposed Pivot ADRs (`ADR-029`–`ADR-038`), log concrete technical/gameplay risks, highlight every unresolved owner decision with a recommended default, and define the exact surgical edits to canonical docs **only after owner approval**.

---

## 1. Historical ADR Reconciliation Matrix (`ADR-001`–`ADR-028`)

| ADR(s) | Original Topic | Pivot Status | Impact / Notes |
|---|---|---|---|
| `ADR-001` | Watch Cycles (`1 Cycle = 1 Month`, `100s`/`96s`) | **REVISED → `ADR-029`** | Kept as single `5 Hz` `SimClock`; extended with Dual-Horizon semantics (`sim-seconds` physical jobs + Watch Cycle institutional aging + `0.25×` tactile slow-mo). |
| `ADR-002`, `ADR-003` | Thin People (`DwellerStore` SoA) & Single-Draw-Call `MultiMeshInstance2D` | **PRESERVED (CORE)** | Untouched core invariant (`+3` packed job/carry columns in P3 keep `< 2.5 ms` budget). |
| `ADR-004`, `ADR-006` | Style-A `1024×576` Grid, Sobel Normals, Emission, Chroma Despill | **EXTENDED → `ADR-036`** | Preserved intact; extended with optional `equipment_meta` anchors/ports and composite QA sheets. |
| `ADR-005` | Pragmatic `CommandBus` + `WorldState` Separation | **EXTENDED → `ADR-034`** | Preserved intact; upgraded with actor/role `AuthorityGuard` and `KnowledgeStore` projections. |
| `ADR-007`, `ADR-008` | Monumental Double-Helix Spine (`768×576`), Zero Lifts, Multi-Bay Layout | **PRESERVED (CANONICAL)** | Canonical SILO-09 retains zero lifts; `SpineShaftView` generalized to 3–12 levels (`has_generator_gantry` flag) for authored blueprints. |
| `ADR-009`–`ADR-013` | Front/Back Crowd, Real-Pop Shadows/Informants, Chains/Raids, UAT & APK Pipeline | **PRESERVED** | All retained and extended with `V3-*` UAT suites. |
| `ADR-014` | Dual-Duty IT Day Job & No-Magic-Cursor UI | **EVOLVED → `ADR-030` / `ADR-034`** | No-magic-cursor rule preserved for IT and generalized across all departmental roles; timer-driven IT tickets superseded by world-derived `CausalEvent` faults. |
| `ADR-015`–`ADR-022` | Campaign Discovery, Lossless RNG Save, Fixed-Step, Mediated Evidence, Sprint 5B–6 Depth | **PRESERVED & EVOLVED** | All institutional intrigue, non-reset baggage, and fixed-step determinism preserved; `SaveManager` bumped `v1 → v2` with backward-compatible adapter. |
| `ADR-023`–`ADR-027` | Android Touch `>= 48px`, Brightness, Pictograms, Monitor, Lenses, Art Pack 2, Sprint 9 Perf | **PRESERVED (CORE)** | Direct foundation for Desktop + Android usability and `91+ FPS` 1,200-dweller performance. |
| `ADR-028` | Sprint 10 IT-Only Opening Decision Flow *(Planned, Unimplemented)* | **SUPERSEDED → `ADR-029` / `ADR-030`** | Preserved in `DECISIONS.md` history as *Superseded*; its cutaway-first opening and fresh-player comprehension gates are absorbed into `V3-2` and `V3-8`. |

---

## 2. Proposed New Architecture Decision Records (`ADR-029`–`ADR-038`)

*(All marked **Status: Proposed — Pending Owner Pivot Approval**)*

### `ADR-029` — Single-Clock Dual-Horizon Time Semantics & Tactile Focus Slow-Mo
- **Context:** `96s = 1 Silo Month` makes generational succession playable (~48 min) but turns a 15-second physical component repair into 4.5 simulated days.
- **Decision:** Keep ONE deterministic `5 Hz` (`0.20s`) `SimClock`. Calibrate physical travel, Porter hauls, breaker trips, and repairs in **sim-seconds** (`10–30s` at `1×`), while institutional aging/cycles trigger every `seconds_per_cycle` (`120.0s` default in Systemic mode; `96.0s` preserved in Legacy mode; configurable `shifts_per_cycle = 1 or 2`). Opening a tactile Equipment Workbench smoothly engages `0.25×` Tactical Slow-Mo (or Pause on Touch) via `CommandBus`.
- **Consequences:** Physical repairs feel responsive and legible while preserving multi-generational Endless play and bit-exact `1×/2×/4×` replay.

### `ADR-030` — Combined Chief Engineer (Engineering + Maintenance) Second Playable Role & 3-Role Cap
- **Context:** Splitting Engineering (topology) and Maintenance (machine repair) before proving fun risks two thin half-loops; attempting 6–8 playable roles risks SILO v1 bloat.
- **Decision:** Merge Engineering & Maintenance into ONE second playable role (`"engineering"`, *Chief Engineer*), retaining canonical department IDs. Commit strictly to **2 roles (`"it"` + `"engineering"`)** through `V3-5`, evaluate **Supply/Logistics** as Role #3 only after Human Fun Gate #1 passes, and keep Security/Medical/Council/Deep Labor as belief-driven AI counterparties until P6+.
- **Consequences:** Immediate stark asymmetry (*Information & Cables* vs. *Power, Air & Wrenches*) with controlled scope.

### `ADR-031` — Runtime-First Shared Authoring Platform (`BlueprintService` + `SiloWorkbench` + Thin `EditorPlugin`)
- **Context:** A pure Godot `EditorPlugin` cannot ship inside Silo Architect Mode (Desktop/Android), duplicates cutaway render code, and breaks headless CI/AI tooling.
- **Decision:** Place all schema, undo/redo, and validation logic in SceneTree-free `src/sim/blueprint/` (`BlueprintService`, `TopologyValidator`); build one runtime Godot 2D visual workbench (`src/tools_runtime/silo_workbench.tscn`) reusing `CutawayLayoutBuilder`, `RoomBayView`, and `SpineShaftView`; expose a thin ~40-line `addons/silo_author/plugin.gd` Editor launcher and a headless `tools/blueprint_cli.gd` CLI sharing the identical service.
- **Consequences:** One tested codebase powers Dev Authoring, AI Agent CLI, Silo Architect Sandbox, and Engineering Planning overlays.

### `ADR-032` — Staged Graph & Room-Zone Simulation Architecture (`< 2.5 ms` Budget)
- **Context:** Full fluid CFD and Kirchhoff circuit solvers threaten Android mobile frame budgets (`1,200` dwellers) and risk repeating SILO v1's 22-sprint backend sinkhole.
- **Decision:** Implement four lightweight, deterministic abstractions staged across sprints: (1) `PowerNetworkSim` (`O(V+E)` directed supply/breaker islands, P1), (2) `RoomAtmosphereSim` (room-zone scalar air quality + door exchange, P1; heat/O2 in P6), (3) `DataNetworkSim` (IT trunk reachability graph, P2), and (4) `LogisticsSim` (6 discrete item types + `WorkJobQueue` over real SoA Porters/Techs, P3). Enforce single-source-of-truth resource migration (retiring legacy scalars as each layer lands).
- **Consequences:** Real spatial causality (`< 0.35 ms` incremental sim cost) while keeping total `1,200`-dweller tick `< 2.5 ms` and `60+ FPS`.

### `ADR-033` — Diagnostic Equipment Workbench & "Master → Delegate" Anti-Chore Loop
- **Context:** Repetitive manual repair minigames degrade replayability and hurt mobile thumb usability.
- **Decision:** Equipment inspection is a **diagnostic & risk-judgment workbench** (3–4 real internal components, symptom gauges, Safe Lockout vs. Risky Hot-Swap, right-part selection) using `>= 48px` touch tiles with zero arcade dexterity gates. Once mastered, Chief Engineer unlocks Standing Maintenance Policies to delegate routine work to autonomous crews.
- **Consequences:** Tactile, rewarding troubleshooting in crises without late-game click fatigue.

### `ADR-034` — Authority-Checked `CommandBus`, `KnowledgeStore` Projections & `CausalEventLog`
- **Context:** Direct UI reads of `WorldState` leak ground truth across blind spots and roles; unguarded commands allow role boundary violations.
- **Decision:** Wrap all `CommandBus` dispatches with `{actor_id, role_id, authority}` permission checks (rejecting unauthorized mutations with zero state change). Maintain a per-role `KnowledgeStore` of timestamped observations (`sensor`, `cctv_badge`, `visual_crew`, `informant`, `report`) and expose `WorldState.get_role_view(role_id, entity_id)` for all gameplay UI & `DeptAIController` decisions. Link faults, effects, jobs, and reports via bounded `CausalEventLog` (`MAX = 64`, deduplicated by `dedup_key`).
- **Consequences:** Zero truth leakage, genuinely belief-driven AI mistakes/audits when IT alters reports, and clean separation of Dev Sim Lab vs. Campaign UI.

### `ADR-035` — Versioned JSON Source of Truth & Blueprint/Scenario/Save Tri-Split (`SAVE_VERSION = 2`)
- **Context:** `.tres` authoring files create Git UID conflicts and security risks for player-shared blueprints; raw seeds cannot recreate manually edited layouts.
- **Decision:** Keep all blueprints, equipment catalogs, and scenarios as schema-validated JSON (`v1.0.0`). Strictly separate **Blueprint** (structure + SHA-256 hash), **Scenario/Seed** (initial state + seed + objectives), and **Save Snapshot** (`SAVE_VERSION = 2`, embedding custom blueprints when needed + lossless 64-bit RNG + `migrate_v1_to_v2()` backward compatibility).
- **Consequences:** Clean Git diffs, safe player blueprint sharing, AI CLI compatibility, and zero regression on Sprint 4–9 save fixtures.

### `ADR-036` — Compositional Style-A Equipment Pipeline & Anchor Metadata
- **Context:** Generating 5 separate state sprites per machine would blow the AI art quota and break visual consistency.
- **Decision:** Keep Style-A `compile_assets.py` workflow, extend `art/manifest.json` with optional `equipment_meta` (footprints, floor/wall anchors, hitboxes, typed port offsets), compose all 5 equipment states (`off/operating/degraded/faulted/repaired`) via emission/modulate/decal overlays, and add `--validate` + multi-backdrop composite QA previews. Budget `1` `3×2` sheet for the entire P1–P2 Vertical Slice.
- **Consequences:** Interactive, cleanly aligned machines across all rooms at near-zero AI art quota cost.

### `ADR-037` — Semantic Room Tagging (`BlueprintResolver`) to Retire 183 Hardcoded SILO-09 IDs
- **Context:** Audit uncovered 183 hardcoded `l01_*..l10_*` room IDs across 18 scripts and a `maxi(levels, 10)` floor in `silo_stage.gd`, blocking smaller testbeds and custom Architect silos.
- **Decision:** Tag every blueprint room with semantic capabilities (`housing`, `power_gen`, `air_scrubber`, `supply_warehouse`, `it_core`, etc.) and resolve all systemic lookups through `BlueprintResolver`, gracefully skipping absent tags (e.g., no `legacy_vault` on a 7-room testbed).
- **Consequences:** Arbitrary 3–12 level silos work out of the box while canonical `SILO-09` preserves 100% behavioral fidelity.

### `ADR-038` — Preserving Sprint 9 as Legacy Baseline (`baseline/pre-pivot-legacy-it`) & Single-Repo Pivot
- **Context:** Local checkout holds verified uncommitted Sprint 9 work (`470/470` tests, `89/89` UAT, `10/10` 50-year soak, `91 FPS`), while `origin/main` is at Sprint 0.
- **Decision:** Do not fork the repo or branch from `main`. Commit and tag Sprint 9 cleanly (`v0.9.0-sprint9` / `baseline/pre-pivot-legacy-it`), branch `feat/pivot-v3-systemic-silo` off it, retain a runnable `legacy_it` mode through `V3-1`–`V3-3` to protect all 470 tests, and converge onto unified systemic `SILO-09` in `V3-4`.
- **Consequences:** Zero lost Sprint 9 performance/soak engineering, instant rollback safety, and continuous regression coverage.

---

## 3. Technical & Gameplay Risk Register

| ID | Risk | Likelihood | Impact | Early Warning Signal | Concrete Mitigation |
|---|---|---:|---:|---|---|
| **R1** | **SILO v1 Relapse:** Authoring + graph simulation drags across months without a fun loop | Med | **Crit** | `V3-1` expands to water/heat/6 depts before `V3-2` playtest | Hard stop at **Human Fun Gate #1 (`V3-2`)** on 7-room *Sub-Sector 06*; water/heat/Role #3 strictly locked behind Gate #1 & Gate #2. |
| **R2** | **Dual-Authority State Drift:** `HabitatSim` scalars and `PowerNetworkSim` / `LogisticsSim` contradict each other | High | High | HUD shows `112 MW` while rooms darken, or parts deduct twice | Single-writer invariant tested in CI (`test_single_source_truth.gd`); legacy scalars immediately become read-only derived rollups. |
| **R3** | **Repair Workbench Becomes Click-Chore:** Swapping components feels repetitive after 10 minutes | Med | **High** | Human playtesters sigh at 3rd repair or ask for auto-fix | Focus on *diagnostic judgment + safe-vs-hot-swap risk*, zero arcade minigames, and unlock **Standing Maintenance Policies** by `V3-4`. |
| **R4** | **1,200-Dweller Sim/Render Budget Blowout:** Added graphs + jobs push tick `> 2.5 ms` or drop Android `< 60 FPS` | Med | High | `profile_1200_dwellers.gd` exceeds `2.5 ms` sim or `16.67 ms` frame | Run `profile_1200_dwellers.gd` in every sprint gate; cap active graphs (`O(V+E)`), reuse packed arrays, never instantiate per-job/per-item SceneTree nodes. |
| **R5** | **UI Knowledge Leakage:** A HUD tooltip, Monitor sparkline, or Lens accidentally shows ground truth to IT/Engineering | High | Med | Blind room updates live in IT Inspector before CCTV repair | Route ALL gameplay UI reads through `ws.get_role_view(role_id, ...)`; enforce via `test_knowledge_no_leak.gd`. |
| **R6** | **Broken Legacy Tests During Migration:** Removing 183 hardcoded room IDs breaks Sprint 1–9 tests | Med | Med | `test_runner.gd` drops below `470/470` | Keep `legacy_it` mode intact during `V3-1`–`V3-3`; migrate canonical `SILO-09` in `V3-4` with explicit parity verification. |
| **R7** | **WorkJob Deadlocks / Ghost Parts:** Locked doors, arrests, or deaths trap a Porter carrying the last `part_seal` | High | High | Job stays `HAULING` forever; inventory count drops without repair | Mandatory blocked-timeout (`15 sim-s`) + worker-removal hook drops item safely into `current_room` container and reverts job to `PENDING`; covered by conservation fuzz test. |
| **R8** | **Mobile Touch Regression in Workbench / Architect:** Drag-wiring tiny port pins fails on phones | Med | High | Touch playtest misses port snaps or clips `>= 48px` controls | Tap-source-port → tap-target-port workflow on Touch + `>= 48px` hitbox padding + automated touch-size UAT assertions. |
| **R9** | **Git Branch & Uncommitted Sprint 9 Loss:** Branching from `main` or careless checkout overwrites dirty Sprint 9 files | Low | **Crit** | Missing `test_sprint9` or `07:22` doc changes | Zero destructive Git ops; commit & tag `baseline/pre-pivot-legacy-it` cleanly in `V3-0` before creating pivot branch/worktree. |
| **R10** | **Belief-Driven AI Softlock:** AI Engineering gets tricked by IT indefinitely and never notices a failing pump | Med | Med | Soak test shows AI never recovers from altered report | Scheduled crew walkthroughs (`visual_crew` channel) + physical cascading alerts guarantee discrepancies surface organically within `1–2` cycles. |
| **R11** | **Baked Backdrop vs. Equipment Visual Clutter:** Interactive equipment sprites clash visually with painted pumps inside existing backdrops | Med | Med | `composite_qa.png` shows doubled pumps or floating bases | Inspect `compile_assets.py` composite QA previews on actual backdrops before wiring; place interactive units on clean foreground floor zones (`floor_center`). |
| **R12** | **Scope Creep in Silo Architect Rules:** Supporting lifts, arbitrary geometry, and procedural generation too early | Med | Med | `V3-6` slips due to Spine/custom-shaft edge cases | Restrict `V3-6` Architect to the validated modular bay grid (`3–12` levels, central double-helix Spine, `allow_lifts: false` default); defer lifts & procedural gen to P6+. |

---

## 4. Unresolved Decision Register (For Owner Review & Sign-Off)

Please confirm or override these **10 decisions** before `V3-0` execution begins:

| ID | Decision Question | Options Considered | Recommended Default | Rationale |
|---|---|---|---|---|
| **DEC-01** | **Baseline & Sprint 9 Lock-In** | (A) Commit Sprint 9 as `v0.9.0-sprint9` + tag `baseline/pre-pivot-legacy-it`, then branch pivot off it; (B) Discard Sprint 9 and branch from `v0.8.0-sprint8` (`19c7069`). | **(A) Lock Sprint 9 & branch off it** | Sprint 9 already solved 1,200-dweller perf (`91 FPS`, `1.6 ms`), bounded archives, and 50-year soaks (`10/10`) — critical for the pivot! |
| **DEC-02** | **Handling `07:22` Uncommitted `ADR-028` Sprint 10 Draft** | (A) Commit it in history marked `Superseded by Pivot`; (B) Revert `docs/GDD.md`/`ROADMAP.md`/`ONBOARDING_LESSONS.md`/`CURRENT_SPRINT.md` Sprint 10 draft lines back to pure Sprint 9 before tagging `v0.9.0-sprint9`. | **(B) Keep Sprint 9 clean on `v0.9.0-sprint9`, archive useful Sprint 10 playtest metrics inside Pivot `V3-2`/`V3-8`** | Keeps the `v0.9.0-sprint9` Legacy IT tag laser-clean without contradictory Sprint 10 promises, while preserving the Sprint 10 research & playtest methodology. |
| **DEC-03** | **First Additional Playable Role** | (A) Combined **Chief Engineer (Engineering + Maintenance)**; (B) Separate Maintenance-only role; (C) Separate Engineering-only role. | **(A) Combined Chief Engineer (`"engineering"`)** | Delivers both cutaway power/air graph strategy AND close-up tactile component diagnosis in one cohesive, fun role without department fragmentation. |
| **DEC-04** | **Time Compression Model** | (A) Single `5 Hz` clock with Dual-Horizon Semantics (`120s` shift cycle, physical jobs in sim-seconds, `0.25×` tactile workbench auto-slow); (B) Separate decoupled real-time vs. strategic clocks; (C) Abandon generational aging entirely. | **(A) Single `5 Hz` clock + Dual-Horizon + `0.25×` focus slow-mo** | Preserves generational Shadow succession AND bit-exact determinism while making physical repairs & Porter trips feel natural. |
| **DEC-05** | **Direct Interaction Fantasy** | (A) **Delegated Crew Execution + Hands-On Diagnostic/Switch Authority** (Chief Engineer flips local switchgear / diagnoses & directly oversees a dispatched tech for precision bonus, or delegates via standing policy — never teleporting personally); (B) Avatar walks room-to-room; (C) Pure abstract dispatch with zero close-up interaction. | **(A) Diagnostic/Switch Authority + Dispatched Physical Crew** | Respects no-teleport realism, preserves zero-lift Spine value, feels tactile, and scales cleanly to 31 rooms via delegation. |
| **DEC-06** | **Authoring Tool Architecture** | (A) Runtime `SiloWorkbench` + Pure `BlueprintService` + thin Godot `EditorPlugin` launcher + CLI; (B) Pure Godot `EditorPlugin` only. | **(A) Runtime-First Hybrid** | Reuses 100% of authoring canvas, renderer, and validator for shipped **Silo Architect Mode** (Desktop + Android) and AI CLI. |
| **DEC-07** | **Role Switching Mid-Run** | (A) Committed role per Campaign run + **Snapshot Forking** in Survival Lab/Sandbox (`ENTER SILO AS [ROLE]` auto-saves checkpoint); (B) Free hot-switching inside Campaign. | **(A) Committed Role in Campaign + Sandbox Forking** | Prevents trivial information-asymmetry exploits in Campaign while making multi-role experimentation effortless in Sandbox/Lab. |
| **DEC-08** | **Canonical SILO-09 Zero-Lift Rule** | (A) Keep zero lifts mandatory in canonical SILO-09 and default Architect blueprints (optional non-canonical lift module deferred to P6+); (B) Allow lifts in all blueprints immediately. | **(A) Preserve Zero Lifts in Canonical SILO-09 & P1–P5** | Protects Porter logistics and IT's speed advantage (`ADR-007/008`). |
| **DEC-09** | **Silo Architect Scope in P5 (`V3-6`)** | (A) Validated manual room/equipment/network authoring (`3–12` levels, modular grid, save/share JSON, Survival Lab + role entry); (B) Include procedural generator & freeform non-grid geometry in P5. | **(A) Validated Manual Grid Architect First** | Ships a rock-solid, fun builder in P5 without destabilizing Spine/cutaway geometry; procedural gen follows in P6+. |
| **DEC-10** | **Audio / SFX Guardrail** | (A) Keep Zero-Audio guardrail through `V3-1`–`V3-6` until systemic gameplay & Architect pass Human Fun Gates; (B) Lift zero-audio guardrail immediately in `V3-2` for breaker clicks/alarms. | **(A) Keep Zero-Audio Through Fun Gate #1 (`V3-2`), Re-Evaluate at `V3-4`/`V3-6`** | Keeps focus 100% on visual/systemic craft & fun first; tactile sound feedback (breaker clunks, steam hiss, CRT hum) becomes a clean post-core polish layer. |

---

## 5. Proposed Canonical Documentation Update Plan (Executed ONLY After Approval in `V3-0`)

No authoritative repository docs have been overwritten during this audit. Upon your approval of this planning package and `DEC-01`–`DEC-10`, `V3-0` will apply the following clean, non-destructive updates:

1. **`AGENTS.md`:** Update Core Philosophy #1/#3/#5 and Section 2 Architecture to add `src/sim/blueprint/`, `src/tools_runtime/`, `KnowledgeStore` no-leak rule, `CommandBus` role-authority rule, `< 2.5 ms` `1,200`-dweller budget, and revised human-fun playtest gates (retaining playable-first, thin-people, Style-A art, determinism, and zero-audio guardrails).
2. **`docs/GDD.md`:** Preserve existing Sprint 0–9 Lore/IT sections; adopt `01_REVISED_GDD.md` thesis, Dual-Horizon Time, Chief Engineer role, and cutaway-first interaction model, linking to `docs/pivot_plan/` (or promoted canonical specs `docs/SIM_ARCHITECTURE.md` & `docs/AUTHORING_TOOLS.md`).
3. **`docs/ROADMAP.md`:** Keep Phases I–VI (`Sprints 0–9`) verbatim as completed historical record; mark old Sprint 10 as *Superseded by Pivot Roadmap (`V3-0`–`V3-8`)* and append the approved `P0`–`P6` (`V3-0`–`V3-8`) roadmap cleanly.
4. **`docs/CURRENT_SPRINT.md`:** Mark Sprint 9 as **LOCKED (`v0.9.0-sprint9` / `baseline/pre-pivot-legacy-it`)** and set **`V3-1` (Sub-Sector 06 Testbed, Blueprint Workbench & Power/Air Graph)** as the active sprint once `V3-0` completes.
5. **`docs/DECISIONS.md`:** Append approved **`ADR-029`–`ADR-038`** right below `ADR-028` (marking `ADR-028` *Superseded by ADR-029/030*, preserving its full text).
6. **`docs/ART_PIPELINE.md`:** Append Section 5 (*Interactive Equipment Metadata, Anchors, Port Offsets & Compositional Operational States*) from `06_ART_PIPELINE_AND_AI_CONTENT.md`.
7. **`docs/BOOTSTRAP_PROMPT.md` & `README.md`:** Refresh outdated Sprint 0 descriptions (remove stale *"freight lift"* / *"512×576 Spine"* references in `BOOTSTRAP_PROMPT.md` and *"Current Sprint 0 deliverables"* in `README.md`) to reflect the locked Sprint 9 baseline and active `V3` pivot workflow.
8. **Optional Archive:** Save the owner's `PIVOT_BOOTSTRAP.md` text verbatim to `docs/PIVOT_BOOTSTRAP.md` if desired so the strategic brief lives permanently in git history alongside `docs/pivot_plan/`.
