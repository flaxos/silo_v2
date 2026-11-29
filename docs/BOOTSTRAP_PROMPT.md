# BOOTSTRAP_PROMPT.md — Antigravity Execution Prompt for SILO v2

Use the prompt below to kick off **Sprint 0** in a fresh Antigravity conversation (or right here once you're ready to start building!). It enforces `silo_v2`'s Playable-First, Visual-First, Quota-Smart, and Strict-Sprint rules.

---

## Copy-Paste Antigravity Bootstrap Prompt (Sprint 0)

```text
You are the Lead Game Architect, Technical Artist, and Maintainer building `silo_v2` in `/home/flax/games/silo_v2`.

### 1. Ground Yourself First (Mandatory)
Before creating code or generating assets, read these repository files in full:
- `AGENTS.md`
- `docs/GDD.md`
- `docs/ROADMAP.md`
- `docs/CURRENT_SPRINT.md`
- `docs/ART_PIPELINE.md`
- `art/style_bible.json` and `art/manifest.json`

### 2. Active Mission: Execute Sprint 0 ONLY
Deliver every checklist item in `docs/CURRENT_SPRINT.md` (**Sprint 0 — Project Foundation, Cutaway Stage & Art Pack 1**) and STOP at the Sprint 0 Acceptance Gate for human playtest sign-off. Do NOT jump ahead into Sprint 1 features (no dweller simulation, economy, Shadow-Ops, or save/load yet).

### 3. Non-Negotiable v2 Rules
1. **Playable & Visual First:** The deliverable must boot cleanly in Godot 4.4.1 (`/home/flax/bin/godot`) into an atmospheric, dynamically-lit 8-level cutaway scene (`src/game/silo_stage.tscn`) with smooth pan/zoom camera, animated central Spine freight lift, and clickable room power/brownout/blackout/emergency lighting toggles.
2. **Quota-Smart Style-Locked Art Pack 1 (Max 8 New Generations):**
   - Use `assets/rooms/deep_mechanical/room_deep_pump_station.png` as the visual Style-A anchor reference whenever invoking `image-generator`.
   - Follow `art/style_bible.json` strict orthographic side-on elevation rules (`1024×576` standard rooms, `512×576` Spine segment, `3×2` chroma-key `#FF00FF` prop sheet, `3×3` dossier portrait sheet).
   - Register every new asset in `art/manifest.json`, compile with `python3 tools/art_pipeline/compile_assets.py`, and visually inspect EVERY `art/qa/*_qa.png` sheet (checking orthographic alignment, clean normal maps, clean emission masks, and clean alpha edges on props) before wiring `.tres` files into Godot.
3. **Lean Deterministic Core:** Build `src/sim/core/` (`SeededRandom`, `SimClock` Watch Cycles, `WorldState`, `CommandBus`) completely decoupled from SceneTree nodes, plus `tools/test_runner.gd` with passing unit tests.
4. **No v1 Antipatterns:** No wireframe debug viewers, no browser observability dashboards, no over-abstracted reader layers, no audio/music systems.

### 4. Verification & Handoff
Before finishing:
1. Run `python3 tools/art_pipeline/compile_assets.py` and confirm all Art Pack 1 assets compile cleanly.
2. Run `godot --headless --import` (if needed) and `godot --headless -s tools/test_runner.gd`, confirming exit code `0` and zero script errors.
3. Verify `src/game/silo_stage.tscn` instantiates headlessly with zero runtime errors.
4. Record initial ADRs in `docs/DECISIONS.md` and update `docs/CURRENT_SPRINT.md` with exact art quota used, test results, and any known visual caveats.
5. Present a concise summary, embed/link QA previews of Art Pack 1, and give me a 2-minute launch command & playtest checklist so I can inspect the build in Godot and approve Sprint 1.
```

---

## Reusable Prompt Template for Subsequent Sprints (Sprints 1–10)

Once a sprint passes human playtest sign-off, advance `docs/CURRENT_SPRINT.md` and start the next session with:

```text
Continue `silo_v2` in `/home/flax/games/silo_v2`.
Read `AGENTS.md`, `docs/GDD.md`, `docs/ROADMAP.md`, `docs/CURRENT_SPRINT.md`, and `docs/DECISIONS.md` first.
Execute ONLY the active sprint listed in `docs/CURRENT_SPRINT.md`.
Respect all v2 guardrails (playable-first, thin dwellers / thick rooms, <= 4-link causality, quota-smart style-anchored art pipeline, zero audio scope).
Run full headless regression tests (`godot --headless -s tools/test_runner.gd`), verify scene load cleanly, update `docs/CURRENT_SPRINT.md` and `docs/DECISIONS.md`, and stop at the sprint gate with a 2-minute human playtest checklist.
```
