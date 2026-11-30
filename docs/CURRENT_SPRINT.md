# CURRENT_SPRINT.md — Active Sprint Tracker

```text
ACTIVE SPRINT: Sprint 1 — Playable Core Loop (The Vertical Slice!)
STATUS:        COMPLETED & HUMAN-PLAYTEST APPROVED (UAT PASSED)
PREVIOUS:      Sprint 0 — Project Foundation, Cutaway Stage & Art Pack 1 (LOCKED & PASSED)
ART QUOTA:     Sprint 1 spent 0 / 2 generations (programmatic inked worker & Porter pack silhouettes)
TESTS:         80 passed, 0 failed across 5 suites (0 errors, 0 warnings, 0 memory leaks)
PERF:          1,000-dweller full WorldState.step() avg = 1.565 ms (6.8x faster than v1)
```

---

## Active Sprint: Sprint 1 — Playable Core Loop (The Vertical Slice!)

### Player-Facing Goal
Play a genuinely tense, fun 15-minute session keeping the 10-level Silo alive with **800 persistent dwellers** visibly living, eating, working near their stratum, and climbing the monumental double-helix Spine (with **Porter Brigades** hauling cargo — zero lifts!), while pulling off your first sneaky **Shadow-Ops deflections** against **Habitat Integrity**, **Civil Unrest**, and **IT Suspicion**.

### Deliverables Checklist
- [x] **Named Balance & Department Data (`data/balance_config.json`, `data/departments.json`):** Zero magic numbers; configures population split, machine wear curves, 5 resources, 3 pressures, Shadow-Ops Compute/Suspicion costs, rumor table, and 5 named Department Heads wired to Art Pack 1 portraits.
- [x] **Thin Dweller Engine (`src/sim/people/dweller_store.gd`):** Flat Structure-of-Arrays simulating **800–1,000+ persistent citizens & Porter Brigades** with local Crown/Mids/Deep neighborhood homes, canteens & workplaces, 3-shift staggering, badge swipe logs, rumors, and locked-door/revoked-badge blocking (`1.725 ms` full sim tick at 1,000 dwellers).
- [x] **Visible Living Crowd (`src/game/crowd_renderer.gd`):** 4-batch Front/Back `MultiMeshInstance2D` rendering all 800 dwellers & pack-carrying **Porters** moving smoothly across floors, through side-on cutaway doorways, across the Rear Circular Gallery behind the Spine truss core, and along `SpineShaftView`'s curved 3D double-helix splines with department jumpsuit colors, grievance crimson shift, and tactical citizen click-picking reticle.
- [x] **Core 5-Resource & 3-Pressure Simulation (`src/sim/world/habitat_sim.gd`):** Power (MW) with automatic priority brownout/blackout load-shedding, Water & Air (%), Rations (%), Spare Parts, and IT Compute feeding **Habitat Integrity**, **Civil Unrest**, and **IT Suspicion** (with crisp failure overlays at collapse/rebellion/purge).
- [x] **5 Department Heads (`src/sim/people/department_heads.gd`):** Maren Vance (Engineering), Callum Graves (Security), Dr. Nadia Lin (Medical), Alder Thorne (Council), Tomas Korv (Deep Labor) — autonomous maintenance dispatch (consuming Parts on unmasked worn machines!), loyalty/suspicion shifts, and office jump links.
- [x] **First 4 Shadow-Ops Levers (`src/sim/ops/shadow_ops.gd`):**
  1. **Telemetry Spoof:** Mask Fault (`18 CMP · +5 Susp`) & Fake Hazard Alarm (`22 CMP · +7 Susp`, flashes crimson & evacuates floor!)
  2. **Frame / Spin Report:** Blame Council / Engineering / Security / Deep Labor (`24 CMP · +6 Susp · -11.5 Unrest`, spreads live counter-rumor!)
  3. **Algorithmic Bias:** Ration Ledger / Porter Dispatch / Maintenance Queue 3-way weights (`10 CMP · +2.5 Susp` if skewed)
  4. **Hard Override:** Lock/Unlock Cutaway Blast Doors (visibly slams side-on steel doors shut in crimson!), Kill/Restore Room Breaker, Revoke/Restore Citizen Badge.
- [x] **Diegetic Tactical HUD & Ops Console (`src/ui/tactical_hud.gd`, `src/ui/inspector_panel.gd`):** Top bar with Watch Cycle clock, 3 Pressure gauges, 5 Resource chips, bottom-left clickable 2-line Alert Feed, collapsible right 3-tab Console (`INSPECT` / `SHADOW OPS` / `HEADS`), and `L1–L10` quick-jump rail.
- [x] **Automated Headless Verification & Benchmarks:**
  - `godot --headless --import --quit`: `0` errors, `0` warnings.
  - `godot --headless -s tools/test_runner.gd`: **80 passed, 0 failed** across 5 suites (`test_core_loop_and_shadow_ops.gd`, `test_seeded_random.gd`, `test_sim_clock.gd`, `test_stage_smoke.gd`, `test_world_state.gd`) with **0 ObjectDB leaks**, bit-exact determinism replay, causality verification, all 4 Shadow-Ops verified, and `1.725 ms` 1,000-dweller full-sim step benchmark.
- [x] **Human Desktop Playtest Gate:** Passed user UAT on desktop Godot 4.4.1 build; approved to advance to Sprint 2.

---

## Next Logical Step (Upon Sprint 1 Gate Approval)
Commit/PR Sprint 1 and advance `docs/CURRENT_SPRINT.md` to **Sprint 2 — Shadows, Succession & Covert Informant Network**: recruit & train your IT Shadow (with player succession handover), rival Department Head Shadows + aptitude record rigging, recruit regular dwellers as covert Informants, and promote aggrieved citizens into named Emergent Agitators.
