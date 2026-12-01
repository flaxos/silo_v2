# AGENTS.md — SILO v2 Agent Operating Model & Guardrails

This document governs every AI agent (including Antigravity sessions and subagents) working on `silo_v2`. **The repository is the sole source of truth** — read `docs/GDD.md`, `docs/ROADMAP.md`, and `docs/CURRENT_SPRINT.md` before writing code or generating art.

---

## 1. Core Philosophy (Why v2 Exists)

SILO v1 failed because it spent 22 sprints building invisible headless simulation systems while forbidding visual polish and player agency. **`silo_v2` inverts that completely:**

1. **PLAYABLE FIRST:** Every sprint must end in a launchable, noticeably better, human-playable Godot 4 build. Headless tests protect correctness; they never substitute for a fun build.
2. **VISUAL CRAFT FIRST:** Use our Style-A AI Art Pipeline (`art/style_bible.json`, `tools/art_pipeline/compile_assets.py`) + Godot 4 `PointLight2D` dynamic lighting from Sprint 0. Never build permanent wireframe debug viewers or HTML side-dashboards.
3. **THIN PEOPLE, THICK ROOMS:** Simulate all 500–1,200 dwellers cleanly in flat, data-oriented arrays (`DwellerStore`, ~12–16 lightweight fields per dweller, `< 1 ms` tick). **Never** add Mendelian genetics, inbreeding math, bilateral romance graphs, or 10-step metallurgical mass-conservation chains.
4. **3–4 LINK GAMEPLAY TRUTH:** Outcomes must emerge from real simulation state (wear → output drop → tier shortage → grievance → unrest/agitators), kept readable within 3–4 causal links.
5. **SHADOW POWER MUST FEEL JUICY:** Every player lever (Spoof, Frame, Bias, Leverage, Override) must visibly change the world with clear risk/reward against **Habitat Integrity**, **Civil Unrest**, and **IT Suspicion**. Never build passive "anti-magic" UI disclaimers explaining why buttons barely work.

---

## 2. Architecture & Folder Boundaries

Keep separation clean and pragmatic — **decoupled, never over-abstracted**:

```text
silo_v2/
├── art/                    # Raw AI assets (raw/), QA sheets (qa/), style_bible.json, manifest.json
├── assets/                 # Compiled Godot-ready PNGs (_n.png, _e.png) & CanvasTexture (.tres)
├── data/                   # Named balance configs, room defs, event chains, department defs (JSON/tres)
├── docs/                   # GDD.md, ROADMAP.md, CURRENT_SPRINT.md, ART_PIPELINE.md, DECISIONS.md
├── src/
│   ├── sim/                # Authoritative deterministic simulation (NO SceneTree/UI dependencies!)
│   │   ├── core/           # SimClock (Watch Cycles), SeededRandom, WorldState, CommandBus
│   │   ├── world/          # SiloLayout, The Spine, Rooms, Machines, Resources
│   │   ├── people/         # DwellerStore (flat arrays), DepartmentHeads, Shadows, Informants, Agitators
│   │   └── ops/            # Shadow-Ops levers, Rumors, Incident Chains, Legacy Vault, Suspicion
│   ├── game/               # Godot 2D/2.5D cutaway renderer, MultiMesh crowd, PointLight2D rig, camera
│   └── ui/                 # Diegetic industrial HUD, Inspector, Ops Console, Vault UI, Lenses
├── tests/                  # Fast headless unit, invariant, save/load, and soak tests
└── tools/
    ├── art_pipeline/       # compile_assets.py (slicer, chroma removal, normal/emission maps, QA sheet)
    └── test_runner.gd      # Godot headless test entrypoint
```

### Strict Code Rules
1. **No Sim Logic in UI/Scene Nodes:** `src/game/` and `src/ui/` read `WorldState` snapshots and dispatch typed commands through `CommandBus`. Never mutate dweller/resource state directly from button handlers or `_process()`.
2. **No Per-Citizen Scene Nodes:** Never instantiate 1,000 `Node2D`/`CharacterBody2D` nodes for dwellers. Render the crowd with `MultiMeshInstance2D` in 1 draw call.
3. **Seeded Determinism:** Never call global `randi()` / `randf()` inside `src/sim/`. Always route randomness through `WorldState.rng` (`SeededRandom`).
4. **No Magic Numbers in Code:** Put balance constants (wear rates, suspicion costs, cycle lengths, unrest weights) in `data/` configs or top-level named constants.
5. **No Giant God Scripts:** Keep scripts modular and focused (target `< 400–500` lines per file; split cleanly if a file grows unwieldy).
6. **No Scope Creep:** Only implement deliverables listed in the active sprint inside `docs/CURRENT_SPRINT.md`. If a great idea arises for a later sprint, note it in `docs/ROADMAP.md` or `docs/DECISIONS.md` — do not build it early.
7. **Zero Audio Scope:** Do NOT implement music, SFX, or audio buses during Sprints 0–10.

---

## 3. Quota-Smart AI Art Rules

1. **Respect Quota Limits:** Every sprint has an explicit generation budget in `docs/ROADMAP.md`. Never spam speculative generations.
2. **Always Anchor Style:** When invoking `image-generator`, ALWAYS reference an approved Style-A anchor image (starting with `assets/rooms/deep_mechanical/room_deep_pump_station.png`) and pull prompt rules from `art/style_bible.json`.
3. **Sheet-First Multiplication:** Generate props in `3×2` chroma-key sheets (`#FF00FF`) and character portraits in `3×3` contact sheets — never 1 generation per tiny icon or portrait.
4. **Always Compile & Visually QA:** Drop raw files into `art/raw/`, register in `art/manifest.json`, run `python3 tools/art_pipeline/compile_assets.py`, and **visually inspect `art/qa/<id>_qa.png`** before wiring the `.tres` into Godot.
5. **Grid Alignment:** Standard room bays compile to `1024×576` (`16×9` 64px tiles) to preserve 16:9 composition with zero cropping; monumental central Spine bays compile to `768×576` (`12×9` tiles — massive double-helix stairs & wide landing platforms, zero lifts); half-width utility bays compile to `512×576` (`8×9` tiles); dossier portraits compile to `256×256`.

---

## 4. Sprint Execution & Handoff Contract

Before concluding any work session or marking a sprint complete:

1. **Run Headless Regression & Automated Live-Scene UAT:**
   ```bash
   godot --headless -s tools/test_runner.gd
   godot --headless -s tools/uat_runner.gd -- --report builds/uat_report_latest.txt
   ```
   Confirm exit code `0`, zero script errors, and 100% UAT scenario pass.
2. **Build & Verify Sprint Android APK Release:**
   ```bash
   ./tools/release_sprint.sh v0.<sprint>.0-sprint<N> [--publish]
   ```
   Confirm `project.godot` imports cleanly, the signed Android APK passes `apksigner` and `aapt2` verification, and attach the APK + UAT report to the sprint's GitHub Release upon sprint lock-in. Clearly separate **automated checks / automated UAT** from **human playtest sign-off**.
3. **Update `docs/CURRENT_SPRINT.md`:** Check off completed tasks, record test counts, art quota spent, known issues, and the exact next task.
4. **Log Architectural Choices:** Record non-trivial technical decisions in `docs/DECISIONS.md`.
5. **Wait for Sprint Gate Approval:** At the end of a sprint, summarize what's playable, give the user a crisp 2-minute playtest checklist, and confirm before advancing to the next sprint.
