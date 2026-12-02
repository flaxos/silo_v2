# BOOTSTRAP_PROMPT.md — Antigravity Execution Prompt for SILO v2 (`V3` Systemic Cutaway Pivot)

Use the prompt below to kick off the active sprint listed in `docs/CURRENT_SPRINT.md` in a fresh Antigravity conversation (or continue cleanly across sessions). It enforces `silo_v2`'s Playable-First, Living-Cutaway, Epistemic-Boundary, Quota-Smart, and Human-Fun-Gate rules established across Sprints 0–9 (`v0.9.0-sprint9` / `baseline/pre-pivot-legacy-it`) and the approved v3.0 Pivot (`ADR-029`–`ADR-038`).

---

## Copy-Paste Active Sprint Execution Prompt (`V3-1`+)

```text
Continue `silo_v2` in `/home/flax/games/silo_v2` on branch `feat/pivot-v3-systemic-silo`.

### 1. Ground Yourself First (Mandatory)
Read these repository files before creating code or generating assets:
- `AGENTS.md`
- `docs/GDD.md`
- `docs/ROADMAP.md`
- `docs/CURRENT_SPRINT.md`
- `docs/DECISIONS.md` (especially `ADR-027` and `ADR-029`–`ADR-038`)
- `docs/ART_PIPELINE.md`
- Relevant specification docs in `docs/pivot_plan/` for the active sprint

### 2. Active Mission: Execute ONLY the Active Sprint in `docs/CURRENT_SPRINT.md`
Deliver every checklist item for the single active sprint in `docs/CURRENT_SPRINT.md`, satisfy all automated regression/UAT/performance gates, and STOP at the sprint gate (or Human Fun Gate) for owner playtest approval before advancing. Do NOT pull later sprint deliverables early.

### 3. Non-Negotiable Architecture & Craft Rules
1. **Living Cutaway & Playable First:** Every sprint ends in a launchable, visually improved Godot 4.4.1 (`/home/flax/bin/godot`) build on Desktop and Android Touch (`>= 48px` hit targets, `>= 12px` fonts).
2. **Preserve Golden Baseline Invariants:**
   - Single `5 Hz` (`0.20 s`) deterministic `SimClock` (`ADR-029`), `SeededRandom` only in `src/sim/` (zero global `rand*`).
   - Flat SoA `DwellerStore` + 1-draw-call `MultiMeshInstance2D` (`< 2.500 ms` fixed sim step at `1,200` dwellers; `<= 2.000 ms` in `V3-1`–`V3-3`; `60+ FPS` Desktop & Android).
   - Monumental double-helix Spine (`768×576`) with **zero lifts** in canonical `SILO-09` and default `P1–P5` blueprints (`ADR-007`/`ADR-008`).
   - All `470` legacy tests stay green during `V3-1`–`V3-3` via preserved `legacy_it` mode; zero audio implementation until explicitly lifted (`DEC-10`).
3. **Authority, Epistemic Isolation & Semantic Blueprints:**
   - Enforce `{actor_id, role_id, authority}` checks on `CommandBus`; never leak ground truth into gameplay UI or `DeptAIController` (`WorldState.get_role_view(role_id, entity_id)`).
   - Resolve room lookups via `BlueprintResolver` semantic tags (never add hardcoded `l01_*..l10_*` IDs).
   - Keep `src/sim/blueprint/` SceneTree-free so runtime `SiloWorkbench`, `addons/silo_author`, and `tools/blueprint_cli.gd` share one single source of truth.
4. **Quota-Smart Style-A Art Pipeline:**
   - Respect the sprint's strict generation quota in `docs/ROADMAP.md` / `docs/CURRENT_SPRINT.md`.
   - Anchor `image-generator` to `assets/rooms/deep_mechanical/room_deep_pump_station.png` + `art/style_bible.json` (`1024×576` standard bays, `768×576` Spine, `3×2` chroma `#FF00FF` prop sheets).
   - Compile via `python3 tools/art_pipeline/compile_assets.py` (with `--validate` once added) and visually inspect every `art/qa/*_qa.png` and composite QA sheet before wiring `.tres` files.

### 4. Verification & Sprint Gate Handoff
Before concluding:
1. Run full headless regression (`godot --headless -s tools/test_runner.gd`) and live-scene UAT (`godot --headless -s tools/uat_runner.gd -- --report builds/uat_report_latest.txt`), confirming exit code `0`, `0` failures, and `0` script errors.
2. Run live profiler (`DISPLAY=:0.0 godot --windowed --resolution 1600x900 -s tools/profile_1200_dwellers.gd`) when touching sim/render hot paths, and verify signed Android APK build via `./tools/release_sprint.sh <tag>` (never `--publish` until clean commit & owner gate sign-off).
3. Update `docs/CURRENT_SPRINT.md` and `docs/DECISIONS.md` (separating automated checks from human playtest sign-off).
4. Present a concise summary with clickable file links and a crisp Desktop + Android human playtest checklist, then STOP for owner approval.
```

---

## Historical Note (Pre-Pivot Sprint 0–9 Baseline)
The original Sprint 0–9 Legacy IT development cycle completed at **`v0.9.0-sprint9`** (`01efbc8`, recovery tag `baseline/pre-pivot-legacy-it`, PR `#13`), delivering the full 10-level, 31-room `SILO-09` cutaway, `470/470` tests, `89/89` UAT, `10/10` 50-year soak, and `91+ FPS` 1,200-dweller profiling. That original bootstrap history remains preserved in git tag `baseline/pre-pivot-legacy-it`.
