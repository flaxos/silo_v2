# 03 — Simulation & Physics Architecture

> **Design Objective:** Deliver physically intelligible, deterministic, visually verifiable systemic causality (`Power`, `Air`, `Data`, `Logistics`, `People`, `Knowledge`) while keeping the full `1,200`-dweller `5 Hz` simulation tick strictly **`< 2.5 ms`** on Desktop and Android mobile — with **zero SceneTree dependencies** inside `src/sim/`.

---

## 1. Authoritative Dataflow Architecture

```mermaid
flowchart TD
    BP["Blueprint JSON v1.0 + Equipment Catalog + Scenario Seed"]
    VAL["BlueprintValidator + TopologyValidator"]
    WS["WorldState (Single Authoritative Truth, 5 Hz Fixed-Step)"]
    EQ["EquipmentStore (Instances, Component Slots, Wear, Faults)"]
    PWR["PowerNetworkSim (O(V+E) Directed Supply/Breaker Graph)"]
    AIR["RoomAtmosphereSim (Room-Zone Air Quality & Vent Exchange)"]
    DAT["DataNetworkSim (IT Core -> Trunk -> Sensor/CCTV/Lock Graph)"]
    LOG["LogisticsSim (Discrete Inventory Slots & WorkJob Queue)"]
    DWL["DwellerStore (500-1,200 Flat SoA Citizens + Porters)"]
    EVT["CausalEventLog (Bounded Ring Buffer, causal_id Provenance)"]
    KNW["KnowledgeStore (Per-Role Observation & Report Projections)"]
    AI["DeptAIControllers (Belief-Driven Autonomous Heads)"]
    UI["Cutaway & Role UI (Reads get_role_view() Only)"]
    BUS["Authority-Checked CommandBus (actor_role + permissions + costs)"]

    BP --> VAL --> WS
    WS --> EQ --> PWR --> AIR
    EQ --> DAT
    EQ --> LOG --> DWL
    PWR --> EVT
    AIR --> EVT
    DAT --> EVT
    LOG --> EVT
    EVT --> KNW
    DAT --> KNW
    DWL --> KNW
    KNW --> AI --> BUS
    KNW --> UI --> BUS
    BUS --> WS
```

### Non-Negotiable Architectural Rules
1. **Single Authoritative Truth:** Physical state lives ONLY inside `WorldState`'s simulation stores (`EquipmentStore`, `PowerNetworkSim`, `RoomAtmosphereSim`, `DataNetworkSim`, `LogisticsSim`, `DwellerStore`, `HabitatSim` rollups). Never duplicate state across subsystems or UI nodes.
2. **Zero SceneTree / Physics Engine Coupling in `src/sim/`:** Godot's 2D physics server is used ONLY for optional UI/cutaway hit-testing and visual particle FX in `src/game/` — NEVER for authoritative power flow, air transfer, inventory conservation, or citizen pathing.
3. **Deterministic Fixed-Step Execution (`0.20 s` / `5 Hz`):** Every simulation step executes in exact canonical order (Section 2), uses strictly `WorldState.rng` (`SeededRandom`), and iterates stable ordered IDs (`room_order`, `equipment_order`, `edge_order`, `job_order`) — never relying on hash-randomized `Dictionary` iteration where order affects RNG or tie-breaking.

---

## 2. Exact Fixed-Step Tick Order & Performance Budget (`1,200` Dwellers)

Baseline measured on `v0.9.0-sprint9`: `WorldState.step_fixed(0.20)` averages **`1.594–1.619 ms`** at `1,200` dwellers (`DwellerStore` = `~1.0–1.5 ms`, `HabitatSim` = `0.14 ms`, `Ops+Telemetry+Campaign` = `0.33 ms`).

| Step | Subsystem | Algorithmic Complexity | Target Budget (1,200 pop) | Vertical Slice / Phase |
|---|---|---|---:|---|
| 1 | `CommandBus.process_all()` (Authority-Checked FIFO) | `O(cmds)` | `< 0.03 ms` | P1 (Base), P2 (Roles) |
| 2 | `EquipmentStore.step()` (Wear, component degradation, operational state) | `O(E)` (~20–90 machines) | `< 0.06 ms` | P1 |
| 3 | `PowerNetworkSim.solve()` (Generator supply → breaker/edge capacity → room power) | `O(V_p + E_p)` (~40–150 nodes) | `< 0.08 ms` | P1 |
| 4 | `RoomAtmosphereSim.step()` (Scrubber production, occupant demand, open-door exchange) | `O(R + D)` (~31 rooms, ~45 doors) | `< 0.05 ms` | P1 (Air) → P6 (Heat/O2) |
| 5 | `DataNetworkSim.solve()` (IT Core reachability, CCTV/sensor/lock online status, noise) | `O(V_d + E_d)` (~40–120 nodes) | `< 0.06 ms` | P2 |
| 6 | `LogisticsSim.step()` (Job generation, worker assignment, pickup/dropoff, repair progress) | `O(J + W)` (active jobs ~10–40) | `< 0.08 ms` | P3 |
| 7 | `DwellerStore.step_simulation()` (5 Hz movement + 4-cohort wellbeing + job travel) | `O(N)` (1,200 SoA citizens) | `~1.45 ms` | Preserved (Sprint 9) |
| 8 | `HabitatSim.step_rollups()` (Derived global resources, 3 pressures, failure gates) | `O(R)` | `~0.10 ms` | P1–P3 Incremental |
| 9 | `KnowledgeStore.step()` (Sensor sampling, crew visual updates, stale decay, discrepancy checks) | `O(E + active_roles)` | `< 0.08 ms` | P2 |
| 10 | `DeptAIControllers.step()` (Autonomous Head decisions from `KnowledgeStore` beliefs) | `O(depts)` (cadenced `0.5s`) | `< 0.05 ms` | P2–P3 |
| 11 | `ShadowNetwork` / `Vault` / `ITOperations` / `Dynasty` / `Telemetry` / `AutoPause` / `Campaign` | Existing Sprint 9 | `~0.33 ms` | Preserved + Adapted |
| **TOTAL** | **Full `WorldState.step_fixed(0.20)`** | **Deterministic `5 Hz`** | **`~2.37 ms` (`< 2.5 ms` gate)** | **Desktop & Android Safe** |

> **Fast-Forward Safety (`4×` / `8×` / `20×` Survival Lab):** In live rendering, `step_fixed()` clamps max catch-up ticks per frame (`MAX_STEPS_PER_FRAME = 8` at `1×–4×`; `40` in Accelerated Survival Lab with interpolated crowd skipping), guaranteeing **zero silently discarded sim time** and identical `compute_state_signature()` across `30/60/120 FPS` and `1×–4×` speeds.

---

## 3. Domain Simulation Abstractions (And What We Explicitly Reject)

### 3.1 Equipment & Component Model (`EquipmentStore` — P1)
Separates immutable **Definition** (`data/equipment_catalog.json`) from mutable **Instance** (`WorldState.equipment.instances[inst_id]`):
- Every equipment instance lives inside a `room_id` at a normalized `local_pos` and owns **2–4 Component Slots** (e.g., `deep_water_pump`: `impeller_seal`, `motor_winding`, `power_contactor`, `pressure_sensor`).
- Each component tracks `health: float (0..100)`, `wear_rate`, `fault_state` (`nominal | degraded | failed`), and a concrete **physical symptom profile**:
  - `impeller_seal` failed → `flow_mult = 0.25`, `power_draw_mult = 1.25`, `vibration_high = true` (audible/visual steam burst).
  - `power_contactor` failed → `flow_mult = 0.0`, `power_draw_mult = 0.0`, `breaker_arc = true`.
  - `pressure_sensor` failed → `flow_mult = 1.0` (machine actually works!), `sensor_noise = ±45%` or `stuck_low` (creates false alarm — diagnostic skill check!).
- **Safe Isolation State:** Every powered equipment instance has `isolated: bool` (local lockout switch or upstream breaker open). Working on an un-isolated energized machine is a **Hot Swap**: skips service interruption at the cost of arc-fault risk (`crew_injury_chance` + `25%` chance of blowing the upstream breaker!).

### 3.2 Power Network Graph (`PowerNetworkSim` — P1)
- **Model:** Directed supply graph connecting typed ports (`power_out`, `power_bus`, `power_in`) across **Generators**, **Transformers/Junctions**, **Breakers/Switches**, and **Consumers** (equipment + room lighting load).
- **Per-Tick Solve (`O(V + E)`):**
  1. Compute each Generator's available MW (`rated_mw * staff_factor * component_eff`, `0` if isolated/failed).
  2. Partition active edges (excluding open/tripped breakers or severed lines) into connected electrical islands via BFS (`island_id`).
  3. For each island, sum `supply_mw` and `demand_mw`:
     - **Overload Check:** Walk edge/breaker flow from sinks back toward sources (or tree accumulation); if any breaker's downstream load exceeds `trip_rating_mw` for `> 3.0 sim-s`, that breaker **trips (`state = TRIPPED`)**, shedding ONLY its downstream subtree — visibly darkening connected rooms and sparing the rest of the Silo!
     - **Brownout Ratio:** `island_power_ratio = clampf(supply_mw / maxf(demand_mw, 0.01), 0.0, 1.0)`.
     - Rooms receive power from their wired lighting/utility port: `>= 0.92` = `POWERED`, `0.45..0.92` = `BROWNOUT`, `< 0.45` or unpowered island = `BLACKOUT`.
- **Single-Source Conservation Guarantee:** Every megawatt generated on an island is allocated proportionally without double-counting; disconnected islands receive `0.0 MW` even if another island has surplus!
- **Explicitly Rejected:** Full AC phase/impedance or SPICE nodal matrix solvers — zero extra gameplay value at `10×` authoring and debugging cost.

### 3.3 Room-Zone Atmosphere (`RoomAtmosphereSim` — P1 Air → P6 O2/CO2/Heat)
- **P1 Scope (Minimal Vertical Slice):** Each room stores one physical scalar `air_quality_pct (0..100)` plus `vent_sealed: bool` (automatically `true` when `door_locked == true`!).
  - Powered **Air Scrubbers** inject `+scrub_rate * power_ratio * component_eff` into their room (and connected air-duct rooms when air edges exist).
  - Room occupants consume `-occ * breath_drain_per_s`.
  - Adjacent rooms sharing an **unlocked** doorway equalize `air_quality_pct` at `diff * vent_exchange_rate * dt` (`O(doors)`).
  - **Gameplay Payoff:** When `Breaker_L08_A` trips and kills `Scrubber_L08`, local `air_quality_pct` drops visibly in `L08` first (haze tint + warning icon + dweller grievance/coughing), then slowly bleeds into adjacent bays — and locking blast doors traps bad air inside!
- **P6 Expansion (Only After P1–P5 Prove Fun):** Split `air_quality_pct` into `o2_pct`, `co2_ppm`, and `temp_c` on the exact same room-zone graph (`O(R + D)`).
- **Explicitly Rejected:** Per-tile gas diffusion / CFD cellular grids (Oxygen Not Included's hardest perf/UX trap on 1,200-dweller mobile cutaways).

### 3.4 Data & Surveillance Network (`DataNetworkSim` — P2)
- **Model:** Graph connecting `IT Core Mainframe` (`data_root`) → `Spine Trunk Junctions` (`data_bus`, requires local power or 1-cycle battery backup) → `Room Sensors`, `CCTV Cameras`, `Badge Readers`, and `Remote Door/Breaker Actuators` (`data_leaf`).
- **Gameplay Payoff:**
  - If a trunk junction loses power or faults, EVERY downstream room's CCTV goes `[NO SIGNAL]`, remote locks/spoofs cannot reach that subnet, and `SignalPulseOverlay` animates the cyan packet traveling down the actual cable and **sparking out at the broken node**!
  - IT can trace which relay failed, dispatch/request an Engineering power fix, splice a redundant data link (P4+), or insert a **Human Informant** in the blind spot.

### 3.5 Discrete Inventory & Physical Job Logistics (`LogisticsSim` — P3)
- **Controlled Item Vocabulary (`6` items max — Anti-v1 Guardrail):**
  1. `part_seal` (*Pump/Scrubber Seals & Gaskets*)
  2. `part_relay` (*Breakers, Contactors & Data Relays*)
  3. `part_coil` (*Heavy Generator & Motor Windings*)
  4. `crate_rations` (*Bulk Canteen Ration Crates*)
  5. `kit_medical` (*Clinic Trauma & Filter Supplies*)
  6. `scrap_stock` (*Reclaimed Metal Stock for Workshop/Foundry*)
- **Room Inventory Containers:** Storage racks (`supply_warehouse`, `engineering_shop`, `porter_hub`, `agro_farm`, `clinic`) hold integer quantities with hard capacity caps (`sum(items) <= max_slots`). Conservation invariant: parts are NEVER conjured or destroyed silently — they transfer `source_container → worker_carry → target_equipment/container`!
- **`WorkJob` Lifecycle:**
  `PENDING → CLAIMED(worker_id) → FETCHING_PART(src_room) → HAULING_TO_TARGET(dst_room) → WORKING(duration_s) → COMPLETED | CANCELLED | BLOCKED(reason)`
  - Porters (`is_porter == 1`) prioritize `HAUL_CARGO` / `FETCH_PART` across floors via the zero-lift Double-Helix Spine (`DwellerStore` sets `target_room_idx = job_waypoint`!).
  - Maintenance Technicians (`department == engineering`) claim `REPAIR_COMPONENT` / `ISOLATE_CIRCUIT` / `CALIBRATE_SENSOR`.
  - **Cancellation & Recovery Safety:** If a claimed worker is arrested, badge-revoked, locked behind a sealed door (`blocked_timer > 15s`), or dies/retires, any carried item drops safely in `current_room` container (or returns to reservation pool) and the job cleanly reverts to `PENDING` — zero ghost reservations or duplicate jobs!

---

## 4. Epistemic Truth Separation (`KnowledgeStore` & `RoleViewProjection`)

> **Core Guarantee:** A spoofed telemetry reading or doctored report **never mutates physical truth**; it writes a falsified `ReportRecord` into target roles' `KnowledgeStore`. UI widgets for playable roles **never read raw physical state** when an observation boundary exists.

### Data Model (`src/sim/core/knowledge_store.gd`)
Each role (`"it"`, `"engineering"`, `"deep_labor"`, `"security"`, `"council"`, `"medical"`) owns a bounded dictionary of known beliefs (`entity_id -> BeliefEntry`):
```json
{
  "entity_id": "eq_pump_l06",
  "metric": "component_wear",
  "observed_value": 28.0,
  "uncertainty_band": 18.0,
  "observed_at_sim_s": 144.0,
  "channel": "report",
  "source_role": "it",
  "report_id": 1,
  "confidence": "reported_nominal"
}
```
### How Each Channel Updates Beliefs
| Channel | Who Receives It | Accuracy & Latency | How It Can Fail or Be Exploited |
|---|---|---|---|
| `sensor` | **IT** (live if `DataNetworkSim` path is up!) | Continuous, `±12–18%` drift unless calibrated (`±2%`). | Cut data trunk = stale/offline; IT can **Spoof** downstream readouts. |
| `cctv_badge` | **IT** (and **Security** if shared) | Exact wear category + exact badge swipes while camera & trunk live. | Blind spot when CCTV offline or unpowered; requires relay repair or Informant. |
| `visual_crew` | **Owner Department** (e.g., Engineering when a tech physically enters the room!) | **100% Ground Truth** snapshot on arrival (`observed_at_sim_s` freezes once crew leaves!). | Slow! Requires walking the Spine — and if a mechanic walks in and sees `82%` wear after IT reported `28%`, `KnowledgeStore` automatically emits `CausalEvent(DISCREPANCY_DETECTED)` → **organic Engineering audit & trust crash!** |
| `informant` | **IT** (via recruited citizen in room) | Exact room conditions + social motive (*why* shift slowed). | Exposed/flipped Security Mole feeds poisoned readings! |
| `report` | **Target Department(s)** named in a signed filing | Carries the filing role's chosen value + permanent `report_id` & `director_name` signature. | Enables authentic deception, whistleblowing, and multi-generational Cold Cases! |

### UI Anti-Leakage Enforcement
- All role HUD panels call `ws.get_role_view(active_role_id, room_id / eq_id)`.
- An automated regression test (`test_knowledge_no_leak.gd`) verifies that changing physical wear on a room with severed CCTV/data trunk produces **zero change** in `get_role_view("it", eq_id)` until the link is repaired or a human agent enters, while `get_role_view("observer", eq_id)` immediately shows ground truth.

---

## 5. Authority-Checked `CommandBus` & Causal Provenance

### Command Envelope & Authority Guard
```gdscript
ws.enqueue_command(cmd_type, payload, {
    "actor_id": "player" | "ai_engineering" | "scenario_script",
    "role_id": "it" | "engineering" | "supply" | "architect" | "dev_lab",
    "authority": "department" | "architect" | "developer",
})
```
Every registered command declares an explicit **Permission Spec**:
- `CMD_TOGGLE_BREAKER_LOCAL`, `CMD_REPAIR_COMPONENT`, `CMD_DISPATCH_WORK_ORDER`, `CMD_REROUTE_POWER_EDGE` → allowed for `["engineering", "architect", "dev_lab"]` (rejected for `"it"` with `error = "unauthorized_role"`!).
- `CMD_SPOOF_MASK_FAULT`, `CMD_WIRETAP_ROOM`, `CMD_FILE_IT_REPORT`, `CMD_RECRUIT_INFORMANT` → allowed for `["it", "dev_lab"]` (rejected for `"engineering"`!).
- `CMD_INJECT_FAULT`, `CMD_TELEPORT_PART`, `CMD_SET_ROOM_POWER` → allowed **ONLY** for `["dev_lab"]` (strictly refused in Campaign/Sandbox/Architect!).
- `CMD_PLACE_ROOM`, `CMD_PLACE_EQUIPMENT`, `CMD_CONNECT_PORT` → allowed for `["architect", "dev_lab"]` (or `"engineering"` only when routed through `CMD_PROPOSE_ENGINEERING_WORK` requiring parts + labor in P5+!).

### Causal Provenance (`CausalEventLog`)
Every significant transition pushes a lightweight immutable record into a bounded ring buffer (`MAX_CAUSAL_EVENTS := 64`, persisted in `SaveManager` v2):
```json
{
  "causal_id": "EVT-0042",
  "parent_id": "EVT-0041",
  "sim_s": 182.4,
  "kind": "breaker_tripped",
  "entity_id": "eq_breaker_l08",
  "room_id": "l08_air_scrubbers",
  "summary": "Breaker L08 tripped at 118% rated load (29.5 / 25.0 MW) due to seized Scrubber bearing.",
  "dedup_key": "breaker_tripped:eq_breaker_l08"
}
```
- **Deduplication Rule:** Active alerts/incidents/work-orders key on `dedup_key`, preventing duplicate incident creation or job spam while letting both IT Monitor and Engineering Diagnostics render an instant **3–4 link causal chain** (`EVT-0041 → EVT-0042 → EVT-0043`)!
