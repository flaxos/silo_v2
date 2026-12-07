# AGENTS.md — SILO v2 Agent Operating Model & Guardrails

This document governs every AI agent (including Antigravity sessions and subagents) working on `silo_v2`. **The repository is the sole source of truth** — read `docs/GDD.md`, `docs/ROADMAP.md`, `docs/CURRENT_SPRINT.md`, `docs/DECISIONS.md`, and `docs/pivot_plan/` before writing code or generating art.

---

## 1. Core Philosophy (Why v2 Exists & The v3.0 Systemic Cutaway Pivot)

SILO v1 failed because it spent 22 sprints building invisible headless simulation systems while forbidding visual polish and player agency. **`silo_v2` inverts that completely, and the approved v3.0 Pivot (`ADR-029`–`ADR-038`) extends it into a living systemic subterranean cutaway:**

1. **PLAYABLE & FUN FIRST:** Every sprint must end in a launchable, noticeably better, human-playable Godot 4 build (gameplay and/or authoring together). Headless tests protect correctness; they never substitute for a fun build or waive **Human Fun Gates**.
2. **THE LIVING CUTAWAY IS THE PRIMARY SURFACE:** Use our Style-A AI Art Pipeline (`art/style_bible.json`, `tools/art_pipeline/compile_assets.py`) + Godot 4 `PointLight2D` dynamic lighting. Problems announce themselves visually on the cutaway first (flickering bays, sparking breakers, haze, stalled porters, dead cable junctions); never build permanent wireframe debug viewers or HTML side-dashboards.
3. **THIN PEOPLE, THICK ROOMS, INTERACTIVE EQUIPMENT:** Simulate all 500–1,200 dwellers cleanly in flat, data-oriented arrays (`DwellerStore`, `MultiMeshInstance2D` in 1 draw call, `< 2.5 ms` full fixed sim step at `1,200` dwellers, `60+ FPS` Desktop & Android). Upgrade rooms with simulation-owned wired equipment (`Power`, `Air`, `Data`, `Logistics`), **never** adding Mendelian genetics, inbreeding math, per-tile fluid CFD, SPICE circuit solvers, or 40-alloy metallurgical chains.
4. **3–4 LINK PHYSICAL & INSTITUTIONAL CAUSALITY:** Outcomes emerge from real world state (`Component Wear → Breaker Trip → Scrubber Power Loss → Room Air Drop → Crew Slowdown / Grievance`) tracked by shared `causal_id` provenance — never canned timer spam or 12-variable opaque spreadsheets.
5. **REAL ROLE AUTHORITY & EPISTEMIC SEPARATION:** Every playable role (`Head of IT`, `Chief Engineer`) has hard physical and institutional limits enforced in `CommandBus` and sees only what its `KnowledgeStore` can observe (`WorldState.get_role_view(role_id, entity_id)`). Every lever (Spoof, Frame, Leverage, Override, Breaker Isolation, Component Swap) must visibly change the world with clear risk/reward. Never leak ground truth into gameplay UI or ship Dev Sim Lab cheat tools inside Campaign UI.
6. **CANONICAL ZERO-LIFT SPINE:** Canonical `SILO-09` and default `P1–P5` blueprints preserve the monumental double-helix Spine (`768×576`) with **zero lifts or goods lifts** (`ADR-007`/`ADR-008`/`ADR-038`).

---

## 2. Architecture & Folder Boundaries

Keep separation clean and pragmatic — **decoupled, never over-abstracted**:

```text
silo_v2/
├── addons/silo_author/     # Thin (~40-line) Godot EditorPlugin launcher into runtime SiloWorkbench
├── art/                    # Raw AI assets (raw/), QA sheets (qa/), style_bible.json, manifest.json
├── assets/                 # Compiled Godot-ready PNGs (_n.png, _e.png), icons/, CanvasTexture (.tres)
├── data/                   # Blueprints (blueprints/), scenarios/, equipment_catalog.json, balance configs
├── docs/                   # GDD.md, ROADMAP.md, CURRENT_SPRINT.md, ART_PIPELINE.md, DECISIONS.md, pivot_plan/
├── src/
│   ├── sim/                # Authoritative deterministic simulation (NO SceneTree/UI dependencies!)
│   │   ├── blueprint/      # BlueprintSchema, BlueprintResolver, BlueprintService, TopologyValidator, EquipmentCatalog
│   │   ├── core/           # SimClock (5 Hz Dual-Horizon), SeededRandom, WorldState, CommandBus (Role Authority), SaveManager (v2)
│   │   ├── world/          # SiloLayout, The Spine, Rooms, EquipmentStore, Power/Data/Air/Logistics Networks, HabitatSim
│   │   ├── people/         # DwellerStore (flat SoA arrays), DepartmentHeads, DeptAIController, Shadows, Informants, Agitators
│   │   └── ops/            # KnowledgeStore, CausalEventLog, Shadow-Ops, Rumors, Incident Chains, Legacy Vault, Telemetry
│   ├── game/               # Godot 2D/2.5D cutaway renderer, CutawayLayoutBuilder, EquipmentNodeView, MultiMesh crowd, FX, camera
│   ├── tools_runtime/      # Shared runtime SiloWorkbench (Dev Authoring + Silo Architect Mode + Sim Lab)
│   └── ui/                 # Diegetic industrial HUD, Role-contextual drawers, Equipment Workbench, Monitor, Lenses
├── tests/                  # Fast headless unit, invariant, blueprint, epistemic, save/load, and soak tests
└── tools/
    ├── art_pipeline/       # compile_assets.py (slicer, chroma removal, normals, emission, --validate, composite QA)
    ├── blueprint_cli.gd    # Headless CLI (validate, mutate, simulate, compare, preview) sharing BlueprintService
    ├── profile_1200_dwellers.gd # Live Vulkan Desktop & Android Touch 1,200-dweller profiler
    ├── release_sprint.sh   # Clean-commit regression + UAT + signed Android APK + GitHub Release pipeline
    ├── soak_50yr.gd        # 10-seed 600-cycle (50-year) generational soak verifier
    ├── test_runner.gd      # Godot headless test entrypoint
    └── uat_runner.gd       # Automated live-scene end-to-end UAT harness
```

### Strict Code Rules
1. **No Sim Logic in UI/Scene Nodes:** `src/game/`, `src/ui/`, and `src/tools_runtime/` never mutate live simulation state directly from button handlers or `_process()`. Dispatch typed, authority-checked commands through `CommandBus` (or `BlueprintService` for blueprint authoring).
2. **Epistemic UI Boundary (`KnowledgeStore` No-Leak Rule):** All Campaign / Gameplay UI (`src/ui/`, `src/game/` player overlays) and `DeptAIController` decisions must read through `WorldState.get_role_view(role_id, entity_id)` — never raw ground truth across offline data trunks or CCTV blind spots. Ground-truth inspection & fault injection require `observer` / `dev_lab` authority.
3. **No Per-Citizen / Per-Item Scene Nodes:** Never instantiate 1,000 `Node2D`/`CharacterBody2D` nodes for dwellers or carried items. Render the crowd with `MultiMeshInstance2D` in 1 draw call; keep `1,200`-dweller `WorldState.step_fixed(0.20)` `< 2.500 ms` (`<= 2.000 ms` target in `V3-1`–`V3-3`) and `60+ FPS` Desktop & Android.
4. **Seeded Determinism & Single Clock:** Never call global `randi()` / `randf()` inside `src/sim/`. Always route randomness through `WorldState.rng` (`SeededRandom`) and advance physics/cycles strictly via the single `5 Hz` (`0.20 s`) `SimClock` (`ADR-029`).
5. **No Hardcoded Room IDs in New Systemic Code:** Resolve room lookups via `BlueprintResolver` semantic tags (`ADR-037`) so arbitrary 3–12 level blueprints work seamlessly alongside canonical `SILO-09`.
6. **No Magic Numbers or Giant God Scripts:** Put balance constants in `data/` configs or top-level named constants. Keep scripts modular and focused (target `< 400–500` lines per file).
7. **No Scope Creep:** Only implement deliverables listed in the active sprint inside `docs/CURRENT_SPRINT.md`. Never expand into water graphs, thermal zones, or Role #3 before Human Fun Gates #1 & #2 pass.
8. **Zero Audio Scope (Deferred):** Do NOT implement music, SFX, or audio buses through `V3-2` (Fun Gate #1); re-evaluate explicitly via owner ADR at `V3-4`/`V3-6` (`DEC-10`).

---

## 3. Quota-Smart AI Art Rules

1. **Respect Quota Limits:** Every sprint has an explicit generation budget in `docs/ROADMAP.md`. Never spam speculative generations.
2. **Always Anchor Style:** When invoking `image-generator`, ALWAYS reference an approved Style-A anchor image (starting with `assets/rooms/deep_mechanical/room_deep_pump_station.png`) and pull prompt rules from `art/style_bible.json`.
3. **Sheet-First Multiplication:** Generate props in `3×2` chroma-key sheets (`#FF00FF`) and character portraits in `3×3` contact sheets — never 1 generation per tiny icon or portrait.
4. **Always Compile & Visually QA:** Drop raw files into `art/raw/`, register in `art/manifest.json` (with `equipment_meta` anchors/ports for interactive machines), run `python3 tools/art_pipeline/compile_assets.py` (with `--validate` once added in `V3-1`), and **visually inspect `art/qa/<id>_qa.png`** (plus composite backdrop QA sheets) before wiring `.tres` files into Godot.
5. **Grid Alignment:** Standard room bays compile to `1024×576` (`16×9` 64px tiles) to preserve 16:9 composition with zero cropping; monumental central Spine bays compile to `768×576` (`12×9` tiles — massive double-helix stairs & wide landing platforms, zero lifts); half-width utility bays compile to `512×576` (`8×9` tiles); dossier portraits compile to `256×256`.

---

## 4. Sprint Execution & Handoff Contract

Before concluding any work session or marking a sprint complete:

1. **Run Headless Regression, Blueprint Validation & Automated Live-Scene UAT:**
   ```bash
   godot --headless -s tools/test_runner.gd
   godot --headless -s tools/uat_runner.gd -- --report builds/uat_report_latest.txt
   ```
   Confirm exit code `0`, zero script errors, `< 2.500 ms` `1,200`-dweller sim step (`<= 2.000 ms` target in `V3-1`–`V3-3`), and 100% UAT scenario pass. Run `tools/blueprint_cli.gd -- validate` on modified blueprints (once landed in `V3-1`) and `tools/profile_1200_dwellers.gd` whenever touching sim/render hot paths.
2. **Build & Verify Sprint Android APK Release:**
   ```bash
   ./tools/release_sprint.sh <tag> [--publish]
   ```
   Confirm `project.godot` imports cleanly, the signed Android APK passes `apksigner` and `aapt2` verification, and attach the APK + UAT report to the sprint's GitHub Release upon clean-commit sprint lock-in. Clearly separate **automated checks / automated UAT** from **human playtest sign-off**.
3. **Update `docs/CURRENT_SPRINT.md`:** Check off completed tasks, record test counts, art quota spent, known issues, and the exact next task.
4. **Log Architectural Choices:** Record non-trivial technical decisions in `docs/DECISIONS.md`.
5. **Wait for Sprint Gate / Human Fun Gate Approval:** At the end of a sprint, summarize what's playable, give the user a crisp Desktop & Android playtest checklist (and enforce mandatory **Human Fun Gates #1 (`V3-2`) and #2 (`V3-6`)**), and confirm before advancing to the next sprint.
