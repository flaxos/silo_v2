# 01 — Revised Game Design Document (SILO v2 → v3.0 Pivot Draft)

> **Status:** Proposed Revision to `docs/GDD.md` — **Awaiting Owner Approval** (preserves all Sprint 0–9 lore, aesthetic, and Shadowcraft pillars while expanding the core thesis).  
> **Working Title:** `SILO v2` (Systemic Subterranean Simulation & Institutional Thriller)  
> **Engine:** Godot 4.4+ (2D/2.5D Stylized Orthographic Cutaway, Vulkan Forward+ Desktop & Vulkan Mobile Android)  
> **Target Audience Experience:** *Oxygen Not Included* (readable physical networks & practical engineering) × *Fallout Shelter* (tactile side-on subterranean world & living inhabitants) × *Papers, Please / Frostpunk* (information asymmetry, institutional power, moral trade-offs & generational survival).

---

## 1. Revised Product Thesis

> **A living, physically interconnected subterranean silo is the primary game. Your departmental seat determines what you can see, what you can touch, and how you bend the machine — or the people running it — to survive.**

In SILO v2's original IT-only prototype, the player ran SILO-09 strictly through an IT operations console and service tickets. The decisions were sharp, but too much of the game happened in prose cards instead of on the cutaway itself.

In the pivoted design, **the silo runs autonomously whether you click a single button or not.** Generators push real megawatts through real switchgear and power trunks; scrubbers clear stale air inside real rooms; porters haul physical spare parts and crates on foot up and down the monumental double-helix Spine (still **zero lifts** in canonical SILO-09); sensors transmit measurements over actual data cables to `L03 IT Core`; and every Department Head makes autonomous decisions based on **what they believe to be true** from reports, crew walkthroughs, and rumors.

When something breaks, stalls, or boils over, **every playable role experiences the exact same physical catastrophe through a genuinely different lens and toolset:**
- **As Head of IT**, you see through cables, CCTV, badge logs, and informants. You cannot tighten a bolt — you trace severed trunks, patch cameras, expose or doctor telemetry, rig successions, and steer rival Departments by controlling **who learns what and when**.
- **As Chief Engineer (Engineering & Maintenance)**, you see circuits, loads, machine wear, and component faults. You cannot wiretap the Mayor or falsify audit ledgers — you isolate circuits, reroute power around blown breakers, inspect failed pumps, swap physical components, dispatch maintenance crews, and lobby Supply/Council for scarce parts.
- **As Silo Architect (Sandbox Builder)**, you design, wire, populate, stress-test, and enter your own subterranean habitat — discovering firsthand whether your clever blueprint survives 50 years of wear, congestion, and politics.

---

## 2. Core Design Pillars (Preserved & Evolved)

1. **The Living Cutaway Is the Primary Game Surface (Anti-Service-Desk Pillar):** Problems announce themselves visually on the cutaway first — flickering sodium lamps, sparking breaker panels, stalling scrubber fans, hazed air, stalled porters on the Spine, dead CCTV static, and colored cable pulses stopping dead at a blown junction. Clicking a machine, cable, room, or citizen acts directly in the world; right-hand panels are contextual drawers, never a mandatory administrative portal.
2. **Physical Survival vs. Institutional Truth:** Physical reality is non-negotiable (`Broken Contactor → Dead Scrubber → Stale Air → Sick/Angry Crew`), while **institutional knowledge is mediated and fallible**. Doctoring a report does not fix a pump — it changes *what another department does next*, buying time or shifting blame at the price of an auditable signature and physical fallout.
3. **The Spine Rules Space; Networks Rule Speed (Preserved — ADR-007/008):** Canonical SILO-09 has **zero lifts or goods lifts**. Every citizen, spare part, and ration crate climbs the double-helix stairs on foot via Porter Brigades. Physical distance creates real response lag, stair congestion, and supply bottlenecks — making Engineering's physical layout choices and IT's millisecond signal speed dramatically asymmetric.
4. **Thin People, Thick Rooms, Interactive Equipment (Evolved — ADR-002):** Retain 500–1,200 persistent flat-array citizens (`DwellerStore`) rendered via batched `MultiMeshInstance2D` (`< 2.5 ms` sim, `60+ FPS`), zero invisible biology/genetics. Upgrade rooms from static backdrops to **interactive equipment bays** housing distinct, wired machines with inspectable component slots and physical work orders.
5. **Role Authority Is Real — No Universal God Cursor:** Every role has hard physical and institutional limits enforced in `CommandBus`. IT cannot telekinetically fix a pump; Engineering cannot silently scrub an audit ledger or lock Council doors; neither can conjure spare parts out of thin air. Sandbox/Architect construction is explicitly separated into Architect Mode or sanctioned Engineering construction projects requiring materials and labor.
6. **Readable 3–4 Link Systemic Causality:** Deep emergent chains arise from clean, legible 3–4 link hops (`Generator Coil Wear → Breaker Overload → Scrubber Power Loss → Deep Dorm Air Drop → Crew Slowdown`), traceable in one tap via causal provenance IDs — never opaque 12-variable spreadsheets.
7. **Generational Continuity & Non-Reset Baggage (Preserved — ADR-022):** Leaders age, retire, or get ousted, handing power to groomed **Shadows** (or emergency interim heirs). Physical machine decay, wired architectural hacks, scarce inventories, rival coalitions, and signed falsified reports persist across generations.
8. **Mint Style-A Visual Craft & Mobile Touch Usability (Preserved — ADR-004/024/026):** Keep the gritty hand-inked *This War of Mine × Barotrauma* orthographic cutaway, Sobel normal maps, dynamic `PointLight2D` lighting, zero-jargon pictograms, mobile brightness calibration, and `>= 48px` Android touch targets.

---

## 3. Worldbuilding & Canonical SILO-09 Identity (Preserved)

All original SILO-09 lore remains intact:
- **Vertical Stratification:** *The Crown* (Council, civic plazas, hospital, Security HQ, Topside Sensor Dome), *The Mid-Decks* (habitation, school, Porter Hub, Supply Warehouse, Agro-Farms, Water Filtration, `L03 IT Core` & hidden `Legacy Vault`), and *The Deep* (Water Reservoir Tanks, Air Scrubbers, Engineering Machine Shop, Foundry & Reclamation, Turbine Control, HV Substation, and the colossal `L09/L10 Main Generator Cavern`).
- **The Monumental Double-Helix Spine:** Continuous 3D-projected intertwined spiral stairs and cantilevered tier landings — no elevators or goods lifts in canonical SILO-09. (Alternative transport rules belong exclusively to optional custom Architect rulesets in P5+, never canonical SILO-09.)
- **The Legacy Vault, Topside Feed & Contraband Relics:** Preserved intact as institutional thriller levers — directly playable by IT and observable as suspicious rumors, power anomalies, or restricted locked doors from other departmental perspectives!

---

## 4. Dual-Horizon Time Semantics (Resolving Watch Cycle vs. Tactile Repair Tension)

> **Why Revised (`ADR-029`):** The original `96s = 1 Silo Month` Watch Cycle makes generational succession playable (~48 min for 30 cycles), but creates an immersion clash if a 15-second tactile equipment repair consumes 4.5 simulated days.

### Unified Single-Clock Architecture
There is still **only ONE deterministic `SimClock`** advancing in exact `0.20 s` fixed steps (`5 Hz`), guaranteeing bit-exact replay across `0.5× / 1× / 2× / 4×` speeds and FPS rates. Time semantics operate cleanly on two synchronized horizons:

| Horizon | Unit & Cadence | What Runs on This Scale | Player Feel |
|---|---|---|---|
| **Operational Horizon (Physical World)** | **Sim-Seconds** (`120.0 s` = 1 Operational Shift Cycle at `1×`; Legacy IT mode preserves `96.0 s`) | Machine wear tick, power/air network physics, Porter physical part haul (`10–25 sim-s` across decks), Technician component swap (`8–18 sim-s`), breaker trips, riot/lockdown timers, signal pulse transit. | Watching a Porter grab an *Impeller Seal* from Supply, climb down the Spine, and hand it to a mechanic takes ~18 real seconds at `1×` (~4.5s at `4×`) — visibly readable and physically believable! |
| **Institutional Horizon (Calendar & Dynasty)** | **Watch Cycles** (`1 Cycle = 1 Shift Cycle` in Standard Campaign; `12 Cycles = 1 Institutional Year`; configurable `2 Shifts = 1 Cycle` in Deep Tactical preset) | Department Head & Director aging, Shadow grooming XP, monthly audit cycles, coalition formation, Cold Case resurfacing, Campaign Act escalation, generational handover. | First Watch remains ~50–60 real minutes at `1×` (faster at `2×`/`4×`), and 50-year Endless runs remain reachable across multiple Shadow generations! |
| **Tactile Focus Auto-Slow** | **Optional `0.25×` Tactical Slow-Mo** (or Auto-Pause toggle on Touch) | Triggered smoothly when zooming into an open **Equipment Cutaway Workbench** (`Chief Engineer`) or **Cable/Node Trace Overlay** (`Head of IT`) — player can always override speed/pause manually. | Gives comfortable time to diagnose symptoms, flip an isolation breaker, and choose a component without the rest of the Silo burning down in 4 days — while using the exact same `step_fixed(0.20)` engine! |

---

## 5. Emergent Core Loops (By Zoom Level)

Rather than one flat "read ticket → click button" loop, gameplay delivers satisfying decisions at **three zoom levels**:

```text
[1. SILO OVERVIEW ZOOM — STRATEGIC & NETWORK]
  Spot flickering bay, haze/warning overlay, overloaded power trunk, dark CCTV zone,
  or congested Spine landing -> switch Lens (Power / Air / Data / Logistics / Unrest)
                         │
                         ▼
[2. ROOM & CORRIDOR ZOOM — TACTICAL & SPATIAL]
  Inspect affected bay & adjacent circuits/cables -> dispatch crew or Porter haul,
  flip sub-sector breaker, reroute backup feeder, repair data junction, or send Informant
                         │
                         ▼
[3. MACHINE / TERMINAL FOCUS — TACTILE & INSTITUTIONAL]
  Chief Engineer: Open Equipment Cutaway -> read live gauges -> Isolate (or risky Hot-Swap)
                  -> pinpoint faulty component -> assign part & oversee/delegate repair
  Head of IT:     Trace live Data Graph -> compare noisy sensor vs. CCTV/badge vs. Informant
                  -> patch relay OR alter/withhold disclosure -> watch rival Head act on belief!
```

### Replacing Ticket Spam With World-Derived Incidents
- **Old Pattern (Retired in Systemic Mode):** `ITOperations._spawn_next_recurring()` spawned a canned ticket every `2.6` cycles from a 3-ticket array even when the Silo was pristine.
- **New Pattern (World-Derived Provenance):** Every operational alert, work order, and departmental report request spawns **from an actual simulated state transition** carrying a shared `causal_id` (e.g., `EVT-0042`):
  1. `Breaker_L08_A` trips or `Pump_L06`'s *Impeller Seal* crosses critical wear (`wear >= 68%`) → emits `DomainEvent(EVT-0042)`.
  2. Downstream `Scrubber_L08` loses power or `WaterReservoir` drops flow → derived `DomainEvent(EVT-0043, parent=EVT-0042)`.
  3. **If playing Chief Engineer:** Equipment flashes fault icon on cutaway + Power/Air overlay highlights the broken edge; clicking opens the Equipment Inspector to diagnose, isolate/reroute, and repair using a real part hauled from Supply. Meanwhile, AI-controlled IT may delay telemetry or ask Engineering for a formal sign-off!
  4. **If playing Head of IT:** `L03 IT Core` receives incomplete/noisy sensor drift (or total loss if the data trunk also browned out); clicking the room/cable traces the outage, lets IT verify via CCTV/Informant, and lets IT decide what Engineering, Deep Labor, and the Council learn — while AI-controlled Engineering genuinely acts on IT's disclosure (or discovers the lie when a mechanic walks in!).
- **Authored Narrative Beats Preserved:** Act transitions, Topside Viewscreen anomalies, Legacy Vault protocol decryptions, and generational Cold Cases remain curated political pacing beats layered *on top of* the physical simulation — never replacing it.

---

## 6. Progression, Endings & Replayability

- **Departmental Campaign (First Watch — 30 Cycles):**
  - **IT Campaign (Preserved & Upgraded):** Existing 3-Act Legacy Vault decryption arc + 5 endings (*The Unseen Hand*, *The Glass Silo*, *Iron Spine*, *Purged From the Vault*, *Dark Silo*), upgraded to run on the real equipment/data graph so IT actions visibly trace cables and mislead or empower real Engineering crews.
  - **Chief Engineer Campaign (*Keep the Deep Breathing* — P2/P4):** Inherit an aging, patch-wired SILO-09 with worn seals, tight breaker margins, and political pressure from Crown vs. Deep. Unlock preventive maintenance policies, redundant tie-breakers, high-efficiency coils, and diagnostic probes while surviving Council austerity and an opaque AI IT Director! Endings: *Master of the Deep* (resilient redundant grid), *Patchwork Miracle* (survived via hot-swaps & triage), *Blackout Cascade* (grid collapse), *Removed for Negligence* (Council/Security ouster).
- **Departmental Endless / Sandbox:** Multi-generational survival across decades with Shadow handovers, inherited wear/architectural hacks, and custom seeds/difficulties (`Archivist` / `Director` / `Puppetmaster`).
- **Silo Architect & Survival Lab:** Build custom blueprints, test autonomous AI survival at accelerated speed, save/share blueprints, and step into any playable role inside your own creation (full specification in `07_ARCHITECT_SANDBOX_AND_MODES.md`).

---

## 7. Qualitative "Fun First" Acceptance Criteria

Automated simulation accuracy is necessary, **never sufficient**. Every playable increment is judged against five experiential questions:
1. **Cutaway Pull (Zero-Wall-of-Text Discovery):** Can a player spot *what is wrong and where* within 15 seconds just by looking at the cutaway and one lens — without opening a text ledger?
2. **Tactile Satisfaction:** Does flipping a breaker, tracing a severed cable, diagnosing a seized seal from symptoms, and watching a Porter deliver the replacement feel physically rewarding — not like filling out a form?
3. **Genuine Role Asymmetry:** Replaying the *exact same seed and fault* as Head of IT vs. Chief Engineer must feel like two distinct games (information leverage vs. physical engineering), not the same buttons with renamed icons.
4. **Meaningful Trade-Offs (No Dominant Strategy):** Are players torn between safe shutdown vs. risky hot-swap, honest disclosure vs. buying political time, or saving parts for the Generator vs. the Scrubber?
5. **Respect for Player Time (Zero Click-Chores):** Once a player masters a routine task, can they delegate/automate it cleanly so attention stays on interesting crises, optimizations, and politics?

---

## 8. Explicit Non-Goals (Updated Anti-v1 Guardrails)

| Guardrail | Status | Rationale |
|---|---|---|
| **No invisible headless-only sprints** | **PRESERVED** | Every pivot sprint ends in a launchable, visually improved Godot 4 build with a human playtest gate. |
| **No deep biology/genetics/sociology** | **PRESERVED** | Zero Mendelian genetics, romance graphs, or cellular disease sims. |
| **No per-tile CFD fluid or real-world SPICE circuit solvers** | **NEW (HARD)** | Use graph-capacity networks (`O(V+E)`) and room-zone scalars; keep full sim `< 2.5 ms` at 1,200 dwellers. |
| **No 40-alloy metallurgical chains** | **PRESERVED** | Cap discrete inventory items at `5–6` clear operational types (e.g., *Seals/Gaskets*, *Relays/Breakers*, *Heavy Coils*, *Ration Crates*, *Medical Kits*, *Scrap*). |
| **No lifts/elevators in canonical SILO-09** | **PRESERVED** | Double-helix Spine + Porter Brigades remain canonical (optional non-canonical transport is deferred to P5+ Architect rulesets). |
| **No 8 playable departments upfront** | **NEW (HARD)** | Prove IT + Chief Engineer in the Vertical Slice first; add Supply only after P2 human fun gate passes. |
| **No browser debug viewer or web dashboard** | **PRESERVED** | Godot 4 native cutaway + runtime `SiloWorkbench` only. |
| **No audio/music implementation** | **PRESERVED (DEFERRED)** | Remains excluded until explicitly lifted by owner ADR after core pivot fun gates pass. |
| **No unrestricted dev tools inside Campaign UI** | **NEW (HARD)** | Fault injection & ground-truth inspection stay strictly inside Dev Sim Lab / Observer authority. |
