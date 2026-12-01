# 07 — Silo Architect, Sandbox & Game Mode Architecture

> **Long-Term Vision:** Design your own subterranean silo visually, wire its power/data/air infrastructure, seed its initial resources and population, run it autonomously at accelerated speed to watch whether it thrives or fails, save/share the blueprint, and step straight into any playable departmental seat inside that exact living world.

---

## 1. Unified Game Mode Taxonomy

All modes run on the **same `WorldState` engine** and **same `SiloStage` / `SiloWorkbench` renderer** — differing strictly by **Authority Profile** (`CommandBus`), **Knowledge Projection** (`KnowledgeStore`), and **UI Deck**:

| Mode | Authority Profile | Knowledge View | Starting Input | Core Experience & Milestone |
|---|---|---|---|---|
| **1. Departmental Campaign** | `department` (`"it"` or `"engineering"`; `"supply"` post-P2) | Strict role-projected `KnowledgeStore` (no ground-truth leaks!) | Canonical Blueprint (`SILO-09`) + Campaign Scenario | Curated 30-Cycle First Watch arc, progressive protocol/policy unlocks, rival Heads, generational endings (`P2` vertical slice → `P4` full SILO-09). |
| **2. Departmental Endless / Sandbox** | `department` (chosen role) | Strict role-projected `KnowledgeStore` | Any validated Blueprint + Scenario/Seed + Difficulty/Pop | Multi-generational open survival (`50+` years, Shadow succession, custom seeds & custom authored silos) (`P4`–`P5`). |
| **3. Silo Architect (Builder)** | `architect` (free room/equipment/network placement; **no** dev fault injection) | Full Blueprint/Topology preview | Blank / Starter Template / Cloned SILO-09 | Visual grid-snapped room & equipment placement, typed port wiring, live `TopologyValidator` checklist, initial stock/pop sliders, save/export blueprint, 1-click launch into Survival Lab or Departmental Play (`P5`). |
| **4. Observer / Survival Lab** | `observer` *(player sandbox: pause, step, `1×–20×`, inspect, role-entry)* vs. `dev_lab` *(developer-only: fault injection & raw state edit)* | Explicit `"OBSERVER · FULL TELEMETRY"` banner (clear visual distinction from departmental play!) | Any Blueprint + Seed (or running Save Snapshot) | Watch autonomous AI departments run your silo across years, inspect bottlenecks & causal logs, compare seeds, and click **ENTER SILO AS [ROLE]** (`P5`). |
| **5. Scenario Challenges** | `department` (scenario-defined allowed roles) | Strict role-projected `KnowledgeStore` | Authored `Scenario JSON v1.0` | Compact curated puzzles (e.g., *Sub-Sector 06 Seized Scrubber*, *Blackout Cascade*, *Crown Embargo*) with clear win/fail objectives (`P1`–`P4`). |

---

## 2. Three Persistent Concepts (Cleanly Separated — Zero Confusion)

A raw RNG seed alone **cannot** reproduce manually authored room layouts or custom wiring. SILO v2 therefore distinguishes three explicit, versioned persistence artifacts stored cleanly under `user://`:

```text
1. BLUEPRINT  (data/blueprints/*.json  or  user://blueprints/<id>.json)
   ├─ Immutable structure: schema_version, blueprint_id, content_sha256, grid, spine,
   │  rules (allow_lifts, level limits), rooms (+ semantic tags), initial equipment,
   │  initial network edges (power/data/water/air), initial warehouse inventories.
   └─ Shareable standalone JSON! Safe to import (strict schema validator, zero executable code).

2. SCENARIO / SEED CONFIG  (data/scenarios/*.json  or  user://scenarios/<id>.json)
   ├─ References blueprint_id (+ blueprint_sha256 check), initial_seed (uint64),
   │  difficulty, population_target, playable_roles, starting_role, initial_overrides
   │  (executed through CommandBus at tick 0), and win/loss objectives.
   └─ Guarantees bit-exact reproduction of any starting situation across machines!

3. SAVE SNAPSHOT  (user://saves/<slot>.json — SaveManager SAVE_VERSION = 2)
   ├─ Complete evolved runtime state at tick N:
   │  blueprint_id + blueprint_sha256 (+ embedded_blueprint if custom!),
   │  active_role_id, game_mode, lossless 64-bit RNG state (lo/hi), SimClock calendar,
   │  all rooms/equipment/components/edges/atmosphere/inventories/WorkJobs,
   │  all 28 DwellerStore SoA arrays, KnowledgeStore per-role beliefs,
   │  DepartmentHeads/Shadows/Informants/Vault/Dynasty/Telemetry/CausalEventLog.
   └─ Atomic .tmp -> .bak -> .json write + strict pre-apply validation!
```

---

## 3. Entering an Authored / Observed World as a Department Head (Anti-Leakage Design)

> **Design Decision Needed & Proposed Default (`DEC-07`):** Should players be able to hot-switch roles mid-run (`IT ↔ Engineering`) inside the same live campaign, or only enter from Architect/Observer into a committed role (or fork an alternate-role save from the same snapshot)?

### Recommended Model: **Committed Role Entry + Snapshot Forking**
1. **From Silo Architect → Launch:** Player picks **Observe (Survival Lab)** OR **Enter as Head of IT / Chief Engineer**.
2. **From Survival Lab (Observer) → Enter Role:** At any paused cycle (e.g., Cycle 14 after watching AI Engineering struggle with an under-wired Deep deck!), clicking **ENTER SILO AS [ROLE]**:
   - **Auto-saves an Observer checkpoint** (`user://saves/lab_fork_<timestamp>.json`) so you can later replay the *exact* same Crisis moment as the *other* role!
   - Switches `active_role_id` to the chosen department, swaps `CommandBus` authority from `observer` → `department`, hides Observer Ground-Truth overlays, and initializes the player's HUD strictly from that department's existing `KnowledgeStore` (`get_role_view(role_id)`) — **zero accidental leakage of other departments' secrets or ground truth**!
   - Preserves 100% of elapsed world state (RNG, clock, wear, jobs, inventories, citizen positions, histories) with zero state reset.
3. **Mid-Campaign Hot-Switching (Blocked in Standard Campaign, Optional Sandbox Toggle):**
   - In **Campaign Mode**, players commit to one departmental seat per run (preserving authentic information asymmetry — you can't peek at IT's Vault dossiers, then swap to Chief Engineer!).
   - In **Sandbox / Survival Lab**, an explicit `"Allow Role Handoff (Sandbox)"` toggle lets players test both sides freely while visibly stamping `"SANDBOX ROLE SWITCH"` on the run metadata.

---

## 4. Autonomous No-Player Survival Laboratory

To prove the simulation is genuinely alive and self-directed:
- Running any validated blueprint with `active_role_id = "observer"` delegates **every** department (`it`, `engineering`, `security`, `medical`, `council`, `deep_labor`) to its belief-driven `DeptAIController`.
- **Accelerated Time (`1× / 2× / 4× / 10× / 20×`):**
  - At `1×–4×`: full 60 FPS animated cutaway + MultiMesh crowd + signal pulses.
  - At `10×–20×` (Survival Lab only): runs fixed `0.20s` sim batches cleanly up to `40` ticks/frame (`MAX_STEPS_PER_FRAME = 40`), refreshing crowd visuals at `15 Hz` so a decade (`120` cycles) simulates visibly in ~30–60 seconds while remaining bit-exact with `1×` replay!
- **Survival Report Card:** Tracks uptime %, peak power load %, lowest room air %, part stockouts, crew injuries, generational handovers, and cause-of-death causal chain if the silo collapses — rewarding architectural iteration (*"My L03 breaker was undersized — let me split it into two branches and re-run Seed #7742!"*).

---

## 5. Desktop-First Authoring vs. Android Touch Runtime Usability

- **Runtime Gameplay (All Departmental Modes + Survival Lab) — Full Desktop & Android Touch Parity:**
  - Preserves Sprint 7A/7B `>= 48px` touch targets, `100%–160%` UI scale, `85%–160%` cutaway brightness, gesture-safe release picking, collapsible drawers, and touch Lens Bar.
  - The new **Equipment Cutaway Workbench** and **Contextual IT Disclosure Card** are designed **touch-first** (large `>= 52px` component slot tiles, physical toggle switches for Lockout/Isolation, inline readable symptoms with zero hover-only trade-offs!).
- **Authoring & Silo Architect Mode — Desktop-First Ergonomics, Touch-Safe Subset on Tablets/Phones:**
  - Full `SiloWorkbench` (`DEV_AUTHOR`) targets Desktop mouse/keyboard (`1600×900+`, drag-wiring, `Ctrl+Z/Y`, inspector docks).
  - Player-facing **Silo Architect Mode** works seamlessly on Desktop and degrades cleanly on Android touchscreens via tap-to-select-slot → tap-template placement and tap-source-port → tap-target-port wiring (avoiding finicky drag-from-tiny-pin gestures on small phone screens!).
- **Deferred Scope (Explicitly Out of P0–P5):** Procedural silo layout generation, Steam Workshop / online blueprint sharing servers, and non-canonical elevator/lift transport modules are deferred to **P6+** after core Architect manual authoring and multi-role gameplay are proven fun.
