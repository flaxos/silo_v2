# 04 — Departmental Gameplay Design

> **Core Rule:** A playable department is **never a UI skin** with renamed buttons. Every playable role owns distinct physical/informational visibility (`KnowledgeStore`), distinct authorized verbs (`CommandBus`), distinct failure pressures, and a genuinely different 5-minute and 30-minute gameplay loop on the exact same living Silo.

---

## 1. Departmental Scope & Commitment Matrix (Anti-Bloat Staged Rollout)

| Dept ID (Canonical) | Status in Pivot | Playable Role Identity | Why This Scope? |
|---|---|---|---|
| `"it"` | **COMMITTED (Existing + Upgraded P2)** | **Head of Information Systems (IT)** | Preserves SILO v2's signature institutional-thriller identity; upgraded from desk-first to cutaway-first cable/CCTV/sensor tracing. |
| `"engineering"` | **COMMITTED (Vertical Slice P1–P2)** | **Chief Engineer (Engineering & Maintenance)** *(merged!)* | Combines network topology/breakers + tactile component diagnosis/repair/crew dispatch into ONE rich *ONI × Fallout Shelter* loop without fragmenting into two thin half-roles (`ADR-030`). |
| `"deep_labor"` *(or `"supply"` sub-role)* | **PHASE 2 CANDIDATE (P4/P6 — After P2 Fun Gate)** | **Quartermaster / Logistics Chief** | Distinct *Factorio*-style warehouse slots, Porter Spine route scheduling, ration/parts triage, and workshop production — built ONLY after IT + Engineering prove fun! |
| `"security"`, `"medical"`, `"council"` | **AUTONOMOUS AI COUNTERPARTIES (P1–P5; Future P6+ Eval)** | **AI Department Heads (`DeptAIController`)** | Drive real political, enforcement, public health, and budget pressure against the player without inflating scope into 8 half-baked UIs. |

> **Canonical ID Stability:** Keeping `"it"`, `"engineering"`, `"security"`, `"medical"`, `"council"`, and `"deep_labor"` in `data/departments.json` preserves 100% compatibility with existing portraits, `DepartmentHeads`, `ShadowNetwork`, and `DynastyPolitics`. If a playable **Supply/Quartermaster** role is promoted in P6, it either runs as a specialization of `"deep_labor"` (which already owns `l04_porter_hub` & `l08_foundry_reclamation`) or adds a 7th department cleanly via data-driven `departments.json` migration.

---

## 2. Committed Role #1: Head of Information Systems (`"it"`)

- **Role Fantasy:** *The unseen hand in the wiring.* You cannot touch a wrench or order a patrol, yet nobody in the Silo can act cleanly without the cables, cameras, badges, and logs flowing through `L03 IT Core`.
- **Information Access (`KnowledgeStore`):**
  - **Live Sees:** Real-time (noisy) sensor telemetry from every device with a powered `DataNetworkSim` path to `L03 IT Core`, live CCTV/badge logs where cameras are online, covert Informant reports, Vault dossiers, and all signed institutional filings.
  - **Blind To:** Physical component wear behind severed data trunks or dead CCTV relays (shows crisp crimson `[NO SIGNAL — TRUNK/CCTV DOWN]`), and private mechanical work done off-network until badges/informants report it.
- **Cutaway-First Moment-to-Moment Verbs (No Longer Service-Desk First!):**
  1. **Trace Data & Power Dependencies on the Cutaway:** Toggle the **Data Network Lens** (`F5`); see live cyan cable lines radiating from `L03 IT Core` and spot the exact red sparking junction blocking `L06` or `L08`.
  2. **Click Offline Node / Camera Directly:** Inspect the dead CCTV camera or Trunk Junction right in the room bay — choose *Remote Relay Reset* (costs Compute, works if upstream trunk is powered), *Request Engineering Power Restore* (sends formal dispatch to AI Engineering!), or *Insert Human Informant* in the blind spot.
  3. **Verify vs. Spin Real World Faults:** When a real fault emits a `CausalEvent` (e.g., `Scrubber_L08` losing air or `Pump_L06` seal failing), click the world alert pin to open a compact **Contextual Disclosure Card** comparing:
     - *Transmit Verified Report* (gives Engineering exact fault location so AI crews fix it fast, while exposing any embarrassing shortage to Council/Labor),
     - *Doctor / Suppress Telemetry* (writes a false `ReportRecord` into Engineering/Council's `KnowledgeStore`, deflecting blame or buying calm — while physical wear keeps ticking and leaves an auditable signature!),
     - *Trigger Smoke & Mirrors* (Fake Hazard evacuation, Framing memo, Algorithmic Porter/Ration Bias, Blackmail Coercion).
  4. **Play the Long Game:** Groom an IT Shadow, decrypt Legacy Vault protocols as answers to live crises, audit informants for Security moles, and survive generational handovers.
- **5-Minute Loop:** Spot a dark CCTV blind spot and pressure drop on the cutaway → trace the severed data trunk → restore the relay or pull Informant word → choose whether to send Engineering accurate coordinates or spin the shortfall onto the Council → watch real Engineering crews and Porters change where they walk on the Spine!
- **30-Minute Objective:** Survive Act I–III escalating infrastructure wear and political audits, groom a loyal Gen-2 IT Shadow with specialization perks, and guide the Silo to a chosen institutional ending (*The Unseen Hand*, *The Glass Silo*, or *Iron Spine*).
- **Failure Conditions:** Habitat Collapse (`habitat_integrity <= 12%`), Open Rebellion (`civil_unrest >= 100%`), or Security Purge (`audit_progress >= 100%` without successful purge-escape succession).

---

## 3. Committed Role #2: Chief Engineer (`"engineering"` — Engineering & Maintenance)

- **Role Fantasy:** *The keeper of the iron heart.* You keep the Silo lit, pressurized, and turning with worn machinery, tight breaker margins, finite spare parts, and tired mechanics — while the Council starves your budget and an opaque IT Director rations what telemetry you get to see!
- **Information Access (`KnowledgeStore`):**
  - **Live Sees:** Full local **Power Graph topology** (edges, breaker states, rated vs. actual MW load, tripped circuits), **local room air/equipment gauges** in any room where an Engineering crew is present or recently inspected, active `WorkJob` progress, and Warehouse spare-part counts (`part_seal`, `part_relay`, `part_coil`).
  - **Blind To:** Remote unstaffed room conditions unless IT sends a telemetry report or Engineering sends a technician on foot to inspect! Blind to IT's secret Shadow Network, Legacy Vault dossiers, and private Council politics (sees only their visible directives and budget decrees).
- **Moment-to-Moment Verbs (Across All 3 Zoom Levels):**
  1. **Cutaway Power & Air Lenses (`F2` / `F3`):** Immediately spot overloaded orange trunks (`> 90%` rating), tripped crimson breakers, unpowered dark islands, and yellow/red air-quality bays.
  2. **Circuit Switching & Load Rerouting (Tactile Topology):** Click any **Breaker Switchboard** or **Tie-Breaker** directly in a room bay to *Open / Close / Reset* or reroute an auxiliary feeder around a faulted branch — instantly watching connected rooms flicker back online and seeing real MW load redistribute on every cable edge!
  3. **Tactile Equipment Cutaway Inspector ("Diagnose → Isolate → Repair → Verify"):**
     - Click any machine (`Generator`, `Water Pump`, `Air Scrubber`, `Breaker Panel`) to open its **Equipment Cutaway Workbench** (auto-slows to `0.25×` Tactical Slow-Mo or Pause on Touch; `>= 48px` controls):
       - **Read Live Physical Symptoms:** Shows 3–4 internal component slots alongside real diagnostic meters (Input Voltage/MW, Load Amps, Pressure/Airflow, Vibration/Heat) — **never** a magical "Click to Fix" button that hides what broke!
       - **Diagnostic Choice:** Identify which component is actually failing (e.g., High Amps + Low Flow + Steam = *Impeller Seal*; Zero Amps + Dead Relay LED = *Power Contactor*; Nominal Output + Erratic Gauge = *Pressure Sensor* — replacing the wrong component wastes a scarce part and leaves the fault active!).
       - **Safety vs. Continuity Choice:** Flip the physical **Lockout / Isolation Switch** (`Safe Repair`: zero injury/arc risk, but shuts down output during the swap) **OR** attempt a **Live Hot-Swap** (keeps essential power/air limping at `50%`, risking technician injury or upstream breaker trip!).
       - **Execution Choice (Hands-On vs. Delegate):**
         - *Oversee Swap Directly* (assigns nearest mechanic + Porter part fetch; when part arrives, 1 crisp confirmation/tuning action restores component to `100%` health with `+15%` tuned efficiency bonus), OR
         - *Queue Work Order* (hands off to autonomous Engineering crew).
  4. **Crew Dispatch & Standing Preventive Policies (Anti-Chore Delegation):**
     - Assign crews across shifts (`Diagnostics`, `Emergency Repair`, `Preventive Maintenance`, `Part Fabrication`).
     - Unlock & toggle **Standing Policies** once mastered (e.g., *"Auto-service Seals at >= 65% wear"*, *"Reserve 2 Coils for Main Generator"*, *"Auto-reset tripped non-critical breakers once"*) so late-game play focuses on network upgrades, part shortages, and tough triage!
  5. **Institutional Interactions:** Request extra Spare Parts from Supply/Council, report suspected doctored IT telemetry to Security/Council when a mechanic uncovers a physical-vs-report discrepancy (`DISCREPANCY_DETECTED`!), and groom your own Engineering Shadow!
- **5-Minute Loop:** Notice `L08` lamps flickering and air haze rising → switch to Power Lens (`F2`), spot `Breaker_L08_A` tripped from an overloaded scrubber → click `Scrubber_L08` → diagnose seized *Bearing Seal* vs. healthy *Contactor* → flip *Lockout Switch* safely → dispatch Porter to haul a `part_seal` from `Supply` down the Spine → watch the Porter arrive, swap the seal, close the breaker, and watch `L08` air quality & lights visibly recover!
- **30-Minute Objective:** Keep the Silo's aging grid above blackout collapse across Act I–III wear surges, build/upgrade redundant tie-breakers and spare-part reserves, survive Council austerity & AI IT's occasional spin, and mentor a capable Engineering Shadow.
- **Failure Conditions:** Permanent Grid/Habitat Collapse (`habitat_integrity <= 12%`), Open Rebellion from sustained Deep outages, or Dismissal by Council/Security for catastrophic preventable failure (`engineering_standing <= 0` after 2 ignored critical outages).

---

## 4. Phase 2 Candidate Role #3: Quartermaster / Supply & Logistics (`"deep_labor"` / `"supply"` — Post-P2 Gate Only)

> **Gated Scope:** Do **NOT** implement until P2 proves IT + Chief Engineer pass the human fun gate!

- **Role Fantasy:** *The Spine's lifeline.* Every machine part, meal, and medical crate moves up and down ten floors of iron stairs on human backs. You balance warehouse space, workshop recipes, Porter exhaustion, and competing departmental requisitions.
- **Distinct Mechanics:**
  - Physical warehouse bay slotting (`l04_supply_warehouse`, `l08_foundry_reclamation`, `l05_agro_farm_atrium`) with finite pallet capacity.
  - Visual **Spine Porter Route Planner**: assign Porter squads to prioritized haul corridors (`Foundry → Shop → Generator`, `Hydroponics → Deep Mess`) balancing carry capacity, stair congestion, and crew rest rotations.
  - **Workshop Production Queue:** Convert finite `scrap_stock` + labor into `part_seal` vs. `part_relay` vs. `part_coil` (real opportunity cost when both Engineering and IT want parts!).
  - **Requisition Triage:** Approve, ration, or short-ship formal part/ration requests from Engineering, Medical, Council, and Deep Labor — creating rich black-market & strike pressures.

---

## 5. Autonomous AI Departmental Counterparties (`DeptAIController`)

Every department NOT currently controlled by the player runs a clean, deterministic, **belief-driven** AI controller (`src/sim/people/dept_ai_controller.gd`) reading strictly from `KnowledgeStore.get_role_view(dept_id)` — **never cheating with hidden truth**!

| AI Department | What It Reads (`KnowledgeStore`) | Autonomous Actions (via `CommandBus`) | Player-Visible Behavior on Cutaway |
|---|---|---|---|
| **AI Head of IT** *(when player is Chief Engineer!)* | Live connected sensors, CCTV, own Suspicion, Council pressure | Repairs high-priority CCTV/data trunks, files reports to Engineering/Council — **and under high Council pressure may delay or soften bad readings**, forcing Chief Engineer to send physical walkthroughs to double-check IT! | Cyan cable pulses from `L03`; occasional `[DELAYED TELEMETRY]` or `[IT CLAIMS NOMINAL]` notices that clash with mechanic inspections! |
| **AI Chief Engineer** *(when player is Head of IT!)* | Own crew inspections + IT's filed reports + warehouse parts | Allocates scarce parts & repair jobs based on **what Engineering believes is most critical**! If IT alters a report to claim `L06` is nominal, AI Engineering genuinely sends the crew and parts to `L09` instead — then triggers a real **Audit Probe** when a mechanic later walks into `L06` and discovers the physical discrepancy! | Visible mechanics walking the Spine to the room IT steered them toward; authentic angry directives when deceived! |
| **AI Security Chief** | Patrol sightings, riot/strike rooms, IT Suspicion, discrepancy reports | Dispatches patrols to rioting landings, audits falsified signatures, hunts covert informants, launches IT Core raid at `>= 85%` Suspicion. | Visible patrol shifts & lock-gate responses. |
| **AI Council Mayor** | Public reports, Crown comfort, unrest | Issues austerity/ration decrees, pressures IT to buffer bad news, threatens dismissal if Crown blacks out. | Policy directives & political pressure on Engineering/IT. |
| **AI Medical & Deep Labor** | Room air/water quality, injuries, rations, fatigue | Medical treats injured/sick crews (consuming `kit_medical`); Deep Labor triggers slowdowns/strikes when dorms stay dark or stale-aired. | Clinic crowding, strike placards, work slowdowns. |

---

## 6. Role Authority Matrix (Enforced in `CommandBus`)

| Action Category | Head of IT | Chief Engineer | Supply *(P4+)* | Silo Architect | Dev Sim Lab |
|---|:---:|:---:|:---:|:---:|:---:|
| Trace Data Cables / Inspect CCTV & Badges | ✅ | ❌ | ❌ | 👁️ Preview | ✅ |
| Repair CCTV Relay / Patch Data Node | ✅ (if powered) | ❌ | ❌ | ✅ | ✅ |
| Spoof Telemetry / Alter Report / Wiretap / Vault | ✅ | ❌ | ❌ | ❌ | ✅ (Test) |
| Recruit Informant / Rig Rival Shadow | ✅ | ❌ | ❌ | ❌ | ✅ |
| Inspect Power/Air Topology & Local Load | ⚠️ Noisy/Remote | ✅ Exact | ❌ | ✅ | ✅ |
| Flip Local Circuit Breaker / Isolate Machine | ❌ *(Hard Override only, high Susp)* | ✅ Safe/Normal | ❌ | ✅ | ✅ |
| Diagnose Component / Swap Part / Dispatch Tech | ❌ | ✅ | ❌ | ✅ | ✅ |
| Reroute Power Cable / Upgrade Tie-Breaker | ❌ | ✅ (Parts+Labor) | ❌ | ✅ Free | ✅ Free |
| Set Warehouse Allocation / Porter Squad Routes | ⚠️ Bias Only | ❌ (Request Only) | ✅ | ✅ | ✅ |
| Place/Resize Rooms, Spawn Equipment, Edit Map | ❌ | ❌ | ❌ | ✅ | ✅ |
| Inject Fault / Force Power / Ground Truth Overlay | ❌ | ❌ | ❌ | ❌ *(Lab Toggle)* | ✅ |
