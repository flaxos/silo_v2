# CURRENT_SPRINT.md — Active Sprint Tracker

```text
ACTIVE SPRINT: Sprint 1 — Playable Core Loop (The Vertical Slice!)
STATUS:        READY TO START (Sprint 0 Completed & Human Playtest Approved!)
PREVIOUS:      Sprint 0 — Project Foundation, Cutaway Stage & Art Pack 1 (LOCKED & PASSED)
ART QUOTA:     Sprint 0 spent 13/13 (25 compiled assets); Sprint 1 budget: <= 2 gens (modular dweller/porter silhouette sheet if needed)
TESTS:         60 passed, 0 failed across 4 suites (0 errors, 0 import warnings)
```

---

## Active Sprint: Sprint 1 — Playable Core Loop (The Vertical Slice!)

### Player-Facing Goal
Play a genuinely tense, fun 15-minute session keeping the 10-level Silo alive with **500–1,000 thin persistent dwellers** visibly living, eating, working near their stratum, and climbing the monumental double-helix Spine (with **Porter Brigades** hauling cargo — zero lifts!), while pulling off your first sneaky **Shadow-Ops deflections** against **Habitat Integrity**, **Civil Unrest**, and **IT Suspicion**.

### Deliverables Checklist
- [ ] **Thin Dweller Engine (`src/sim/people/dweller_store.gd`):**
  - Flat Structure-of-Arrays storing **500–1,000 persistent citizens** (`id, name, age, stratum, home_room, canteen_room, work_room, department, shift, current_room, travel_state, health, morale, grievance, trust_in_it, rumor_id, badge_flags, is_porter`).
  - Deterministic population generator assigning residents to **neighborhood-local homes, canteens, and workplaces** across Crown, Mids, and Deep Mechanical (so citizens live, eat, and work near their tier; Porters traverse the full Spine hauling supplies!).
  - `< 1 ms` tick budget; zero genetics/romance bloat.
- [ ] **Visible Living Crowd (`src/game/crowd_renderer.gd`):**
  - Single-draw-call `MultiMeshInstance2D` rendering all commuting citizens & pack-carrying **Porters** moving smoothly across room floors, through side-on cutaway doorways, across the Rear Circular Gallery, up/down `SpineShaftView`'s curved double-helix math (sorting cleanly behind/in front of the central truss core!), and down into the `L09/L10` Engineering Generator Cavern.
  - Department jumpsuit color-coding + clickable citizen/room picking pulling up a crisp **IT Citizen Dossier** (name, home, job, shift, morale/grievance, badge logs, active rumor).
- [ ] **Core 5-Resource & 3-Pressure Simulation (`src/sim/world/`):**
  - **5 Resources:** Power (MW), Water & Air (%), Rations, Spare Parts, and IT Compute/Bandwidth.
  - **3 Global Pressures:** Habitat Integrity, Civil Unrest, and IT Suspicion (0–100%).
  - **<= 4-Link Causality:** Machine wear in Generator/Pumps/Scrubbers → output drop → localized tier brownouts/shortages (visibly triggering `RoomBayView` flicker/blackout!) → dweller grievance → unrest spikes.
- [ ] **5 Department Heads (`src/sim/people/department_heads.gd`):**
  - Engineering, Security, Medical, Council, and Deep Labor — wired with their compiled Art Pack 1 portraits, Loyalty & Suspicion meters, and autonomous crew dispatch behavior (engineers repairing worn machines using Parts hauled by Porters; security responding to unrest).
- [ ] **First 4 Shadow-Ops Levers (`src/sim/ops/shadow_ops.gd`):**
  1. **Telemetry Spoof** (mask a failing pump/generator or fake a sector hazard alarm to clear/redirect crews via The Spine)
  2. **Frame / Spin Report** (redirect blame for an active shortage onto a rival Department, shifting Unrest away from IT)
  3. **Algorithmic Bias** (quietly tilt ration, Porter dispatch, or maintenance priorities across Crown/Mids/Deep)
  4. **Hard Override** (slam cutaway blast doors shut in crimson lockdown, cut floor power, or revoke a citizen's badge — instant effect, high IT Suspicion!)
- [ ] **Diegetic Tactical HUD (`src/ui/`):**
  - Replace Sprint 0's lighting demo bar with the real tactical HUD: Watch Cycle clock & speed controls, 3 Pressure gauges (Habitat / Unrest / Suspicion), 5 Resource chips, crisp 2-line live Alert Feed with click-to-locate camera fly-to, and compact right-side **Room / Citizen Inspector & Shadow-Ops Console**.
- [ ] **Headless Tests & Performance Gate:**
  - Determinism replay (`Run A == Run B` across 50 Watch Cycles), `< 1 ms` `DwellerStore` tick benchmark at 1,000 dwellers, resource causality invariants, Shadow-Ops command tests, and main scene smoke test.

### Explicit Sprint 1 Exclusions
- No Shadow recruitment / succession handover yet (Sprint 2).
- No covert informant recruitment or emergent named Agitator promotion yet (Sprint 2).
- No multi-stage blackmail chains or Legacy Vault UI yet (Sprint 3).
- No Save/Load (Sprint 4) or Audio (deferred past Sprint 10).

---

## Completed Previous Sprint: Sprint 0 — Project Foundation, Cutaway Stage & Art Pack 1 (LOCKED & APPROVED)

- [x] Godot 4.4.1 project foundation (`project.godot`, `src/sim/core/` with `SeededRandom`, `SimClock` Watch Cycles, `CommandBus`, `WorldState`, headless `tools/test_runner.gd`).
- [x] Quota-smart Style-A AI Art Pipeline (`art/style_bible.json`, `art/manifest.json`, `tools/art_pipeline/compile_assets.py` with chroma-excess `#FF00FF` despill, auto-gutter sheet slicing, palette harmonization, multi-scale Sobel normal maps, emission masks, Godot `.tres` bundler, 2×2 dynamic-light QA previews, and `art/.gdignore`).
- [x] Compiled **25 production assets** from **13 generations** (5 core rooms + 4 specialty rooms: seamless Spine chasm, Crown Cafeteria w/ Topside Screen, Security HQ & Jail, Colossal Generator Cavern + 6 isolated props + 9 character portraits).
- [x] 10-Level Multi-Bay Stratified Silo Cutaway (`data/silo_layout.json` — **31 rooms** including staggered 2-story Agro-Farm Atrium & Water Reservoir Tanks, unique Legacy Vault Annex, local tier neighborhoods, and Colossal Bottom Main Generator Cavern).
- [x] Continuous walkable **Curved Double-Helix Spine** (`src/game/spine_shaft_view.gd`) at realistic ~28°–30° slope with Rear Circular Cross-Gallery, floor-flush cantilevered landings (`48px` measured inset), L09 full-width Generator Gantry + twin L09→L10 descent stairs, 2-story mezzanine stairs, and zero lifts.
- [x] Full-bulkhead-width floor-flush **Side-On Cutaway Bulkhead Doorways** (`src/game/cutaway_doors_overlay.gd`).
- [x] **Automated Verification:** `godot --headless --import --quit` (`0` errors/warnings); `godot --headless -s tools/test_runner.gd` (**60 passed, 0 failed** across 4 suites).
- [x] **Human Desktop Playtest Gate:** Approved by user on desktop RTX 3060 build (Rev 4 final polish).
