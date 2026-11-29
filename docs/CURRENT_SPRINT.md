# CURRENT_SPRINT.md — Active Sprint Tracker

```text
ACTIVE SPRINT: Sprint 0 — Project Foundation, Cutaway Stage & Art Pack 1
STATUS:        READY TO START (Pre-sprint art pipeline proof completed)
ART QUOTA:     1 / 9 generations used (room_deep_pump_station proven & compiled)
```

---

## Sprint 0 Objective

Build a clean, launchable Godot 4.4+ project foundation for `silo_v2` featuring a **gorgeous, dynamically-lit 8-level subterranean cutaway stage with a central Spine shaft**, smooth pan/zoom camera, live room power/brownout lighting toggles, Art Pack 1 compiled through our pipeline, and a minimal deterministic simulation kernel with a passing headless test runner.

**Human Playtest Goal:** Launch `silo_v2` in Godot, smoothly navigate across all 8 vertical tiers + The Spine from full-silo overview down into individual rooms, and toggle room power/brownout states to verify normal-mapped `PointLight2D` dynamic lighting + unshaded CRT emission glow at 60+ FPS.

---

## Deliverables Checklist

### 1. Project & Core Kernel Foundation
- [ ] Create `project.godot` (Godot 4.4+, `1920×1080` / `1440×900` stretch mode `canvas_items`, dark subterranean clear color, crisp 2D filter settings).
- [ ] Create clean directory scaffold (`src/sim/core/`, `src/sim/world/`, `src/sim/people/`, `src/sim/ops/`, `src/game/`, `src/ui/`, `data/`, `tests/`, `tools/`).
- [ ] Create `docs/DECISIONS.md` with initial ADRs (Watch Cycles time model, Thin-Dweller `DwellerStore`, `MultiMesh2D` crowd plan, Style-A `1024×576` cutaway grid).
- [ ] Implement lean deterministic core in `src/sim/core/`:
  - `seeded_random.gd` (reproducible PRNG stream)
  - `sim_clock.gd` (Watch Cycles: 1 Cycle = 1 compressed month, 12 Cycles = 1 year, phase progress `0.0..1.0` for lighting rhythm)
  - `world_state.gd` & `command_bus.gd` (minimal authoritative state container & command queue)
- [ ] Implement `tools/test_runner.gd` and unit tests verifying `SeededRandom` determinism and `SimClock` Watch Cycle math.

### 2. Art Pack 1 (Quota Budget: ≤ 8 New Generations — Total ≤ 9 Including Proof)
All generations must style-anchor to `assets/rooms/deep_mechanical/room_deep_pump_station.png`, register in `art/manifest.json`, compile via `tools/art_pipeline/compile_assets.py`, and pass visual QA in `art/qa/`:
- [x] `room_deep_pump_station` (Style Anchor #1 — proven; recompile at `1024×576`!)
- [ ] `room_crown_civic` (`1024×576` — Upper-tier austere civic/council hall with large reinforced gallery/monitors)
- [ ] `room_mid_residential` (`1024×576` — Mid-deck lived-in stacked concrete quarters & corridor railing)
- [ ] `room_mid_hydroponics` (`1024×576` — Tiered hydroponic grow-racks under muted grow lamps & irrigation pipes)
- [ ] `room_it_vault` (`1024×576` — IT Core server racks, thick cable trays, green/cyan CRT terminals & heavy Vault door)
- [ ] `spine_shaft_segment` (`512×576` — Tileable central vertical Spine shaft with steel spiral stair flights & freight lift guide rails)
- [ ] `props_machines_sheet` (`3×2` chroma-key sheet → 6 isolated props: deep generator, air scrubber, blast door, freight lift car, server rack unit, crimson alert beacon)
- [ ] `portraits_heads_sheet` (`3×3` portrait sheet → 9 moody dossier portraits for the 5 Department Heads + IT Director + initial Shadows)

### 3. Launchable Cutaway Stage & Dynamic Lighting Rig
- [ ] Define initial 8-level Silo cutaway layout in `data/silo_layout.json` (Crown levels 1–2, Mid-Decks 3–5 including IT Core, Deep levels 6–8, bisected vertically by **The Spine**).
- [ ] Build `src/game/silo_stage.tscn` + `silo_stage.gd` rendering all 8 tiers, surrounding bedrock/bulkhead framing, central Spine shaft with animated demo freight lift car, and layered props.
- [ ] Wire `CanvasModulate` + per-room `PointLight2D` sodium/CRT lights + unshaded additive `_e.png` emission overlays.
- [ ] Build smooth cutaway camera (`src/game/cutaway_camera.gd`): `WASD`/middle-or-right-drag pan, smooth cursor-centered zoom (full-silo overview ↔ close-up room view), clamped world bounds, number-key quick jump to tiers.
- [ ] Add a minimal Sprint 0 **Stage Control Bar** (Pause/Play Cycle lighting sweep, click any room to toggle `Powered / Brownout Flicker / Blackout / Emergency Red` to visually prove lighting reactivity, FPS counter).

---

## Acceptance Gate (Required Before Sprint 1)

1. `godot --headless -s tools/test_runner.gd` passes with `0` failures and `0` script errors.
2. `python3 tools/art_pipeline/compile_assets.py` compiles all Art Pack 1 assets cleanly; every `art/qa/*_qa.png` visually passes alignment/normal/emission checks.
3. Main scene (`src/game/silo_stage.tscn`) loads cleanly in Godot 4.4.1 with zero runtime errors.
4. **Human Playtest Sign-Off:** User launches the Godot build, verifies smooth pan/zoom, inspects Art Pack 1 quality across all 8 levels, and confirms brownout/blackout dynamic lighting looks mint at 60+ FPS.

---

## Explicit Exclusions (Do NOT Build in Sprint 0)
- No dweller population (`DwellerStore` / `MultiMesh2D`) — Sprint 1.
- No resource simulation, unrest, suspicion, or Shadow-Ops gameplay — Sprint 1.
- No Department Head AI or Shadow succession — Sprint 1–2.
- No Save/Load — Sprint 4.
- No audio or music — deferred past Sprint 10.
