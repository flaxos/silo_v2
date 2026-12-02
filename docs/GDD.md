# SILO v2 — Game Design Document (GDD)

> **Working Title:** `silo_v2` *(Systemic Subterranean Simulation & Institutional Thriller — v3.0 Approved Pivot Revision)*  
> **Engine:** Godot 4.4+ (2D/2.5D Stylized Orthographic Cutaway, Vulkan Forward+ Desktop & Vulkan Mobile Android)  
> **Genre:** Living Cutaway Systemic Survival Simulation × Subterranean Institutional Thriller  
> **Inspirations:** *Oxygen Not Included* (readable physical networks & practical engineering) × *Fallout Shelter / This War of Mine* (moody side-on cutaway & living inhabitants) × *Papers, Please / Frostpunk* (information asymmetry, institutional power, moral trade-offs & generational survival).  
> **Approved Pivot Specification Suite:** Detailed architecture, departmental gameplay, runtime authoring workbench, equipment catalog, and sprint acceptance criteria live in [`docs/pivot_plan/`](pivot_plan/00_EXECUTIVE_SUMMARY_AND_AUDIT.md) (`ADR-029`–`ADR-038`).

---

## 0. Approved v3.0 Pivot Addendum — The Living Systemic Cutaway (`ADR-029`–`ADR-038`)

> **Revised Product Thesis:** **A living, physically interconnected subterranean silo is the primary game. Your departmental seat determines what you can see, what you can touch, and how you bend the machine — or the people running it — to survive.**

Sprints 0–9 (`v0.9.0-sprint9` / `baseline/pre-pivot-legacy-it`) proved SILO's subterranean cutaway atmosphere, 500–1,200 dweller `MultiMeshInstance2D` crowd (`91+ FPS`), Shadow-Ops politics, generational succession, and Android touch ergonomics. The approved v3.0 Pivot evolves SILO without discarding any of that foundation:

1. **Autonomous Living World:** The silo runs continuously whether the player clicks a button or not. Generators push real megawatts across switchgear and power edges (`PowerNetworkSim`); scrubbers maintain local room air quality (`RoomAtmosphereSim`); porters and technicians physically haul discrete spare parts (`6` operational item types) up and down the zero-lift double-helix Spine (`LogisticsSim`); sensors report over real data trunks (`DataNetworkSim`); and non-player Department Heads act autonomously from their own fallible **`KnowledgeStore`** beliefs (`DeptAIController`).
2. **Cutaway-First Interaction (Anti-Service-Desk):** Faults announce themselves physically on the cutaway first (flickering bays, sparking breakers, stalled scrubbers, air haze, stalled Spine porters, dead cable pulses). Clicking equipment, cables, rooms, or citizens acts directly in the world; recurring canned IT service-ticket timers are retired in favor of world-derived `CausalEvent` chains (`causal_id`).
3. **Asymmetric Playable Roles (2 Roles Committed Through Fun Gate #1; 3-Role Cap):**
   - **Head of IT (`"it"`):** Sees via cables, CCTV, badge logs, and informants; cannot physically tighten bolts or flip mechanical breakers; traces severed data trunks, verifies/alters disclosures, rigs rival successions, and steers autonomous Departments by controlling *who learns what and when*.
   - **Chief Engineer (`"engineering"` — Combined Engineering + Maintenance, `ADR-030`):** Sees live circuits, loads, machine wear, and component faults; cannot wiretap or falsify audit ledgers; flips isolation breakers, reroutes power, diagnoses failed internal components inside the touch-safe (`>= 48px`) **Equipment Cutaway Workbench** (*Safe Lockout vs. Risky Hot-Swap*), dispatches physical crews, and unlocks **Standing Maintenance Policies** to avoid late-game click chores (`ADR-033`).
   - **Silo Architect & Observer Survival Lab (`V3-6`):** Reuses the shared runtime `SiloWorkbench` (`ADR-031`) to design, wire, validate (`3–12` levels, modular grid, zero lifts by default), autonomously stress-test at up to `20×`, and fork directly into any playable role (`ENTER SILO AS [ROLE]`, `DEC-07`).
4. **Single-Clock Dual-Horizon Time (`ADR-029`):** Retains ONE deterministic `5 Hz` (`0.20s`) `SimClock`. Physical hauls, trips, and repairs run in **sim-seconds** (`10–30s` at `1×`), while institutional aging, audits, and succession run on **Watch Cycles** (`120.0s` default in Systemic mode; `96.0s` preserved in Legacy IT mode). Opening an Equipment Workbench engages optional `0.25×` Tactical Slow-Mo (or Pause on Touch).
5. **Hard Role Authority & Epistemic Separation (`ADR-034`):** Every `CommandBus` action enforces `{actor_id, role_id, authority}`, and every gameplay UI / AI controller reads strictly through `WorldState.get_role_view(role_id, entity_id)` — zero ground-truth leakage across severed cables or blind spots.
6. **Updated Anti-v1 Guardrails:** Preserves all original Section 9 prohibitions and adds hard bans on per-tile fluid CFD / SPICE circuit solvers, 8 upfront playable departments, and unrestricted dev fault-injection inside Campaign UI (full revised GDD in [`docs/pivot_plan/01_REVISED_GDD.md`](pivot_plan/01_REVISED_GDD.md)).

---

## 1. Original Core Thesis, Lore & Head of IT Foundation (Preserved From Sprints 0–9)

**Playable core loop first. Atmosphere and visual readability first. Simulation depth only where the player can see it, feel it, and exploit it.**

In `silo_v2`, you do not build a utopia from empty dirt, and you are not an omniscient mayor with a god cursor. You inherit an aging, vertically stratified underground industrial habitat housing **500–1,200 persistent dwellers** — and you run it from the shadows as the **Head of Information Systems (IT)**.

Engineering holds the wrenches. Security holds the batons. Medical holds the clinics. The Council holds the gavel. **You hold the cables, sensors, door locks, dispatch algorithms, surveillance feeds, and the truth.**

> **Master Feature Litmus Test:** You run a habitat you can influence, **whose departments answer to other people**. Engineering decides what to repair. Deep Labor decides whether to keep working. The Council decides what to tell the public. **Your leverage comes from deciding what each of them learns, when they learn it, and what evidence they can act on.** Every major feature in `silo_v2` must pass this test — changing *who acts differently and why*, never collapsing into pushing three summary meters.

### Design Pillars
1. **Shadow Power Over Brute Force:** You rarely solve a problem cleanly by brute authority. Your sharpest tools are deflection, conflation, telemetry spoofing, algorithmic bias, blackmail, and covert operatives — orchestrating chain reactions where rivals take the blame while IT keeps its hands clean.
2. **The Spine Rules Space; IT Rules Speed:** A colossal central double-helix spiral staircase with broad tier landing platforms (**The Spine**) physically separates the Silo's tiers. There are **no elevators or goods lifts** — every citizen, crate, spare part, and dispatch moves up and down on foot via **Porter Brigades**. Climbing between Deep Mechanical and the Crown takes hours; IT signals cross the entire habitat in milliseconds.
3. **Thin People, Thick Rooms, Emergent Heroes:** Every dweller in the Silo is a persistent simulated entity — searchable in IT terminals, trackable via badge swipes, capable of believing rumors, striking, or being recruited — without drowning the codebase in invisible biology or over-engineered micro-simulation.
4. **Generational Succession ("Shadows"):** Power passes from mentor to apprentice. You choose, train, and test your own **IT Shadow** — and when you die, retire, or are forced out, **you become your Shadow**. Rival Department Heads pick their Shadows too, turning succession planning into a multi-generational chess game.
5. **Gameplay Truth (3–4 Link Causality):** Crises emerge from real, readable infrastructure and social chains (`Pump Wear → Water Pressure Drop → Lower-Tier Rationing → Unrest & Agitators`), never arbitrary magic stat drops — and never 10-step metallurgical spreadsheets.
6. **The Day Job Keeps Your Cover (Actions & Neglect Have Consequences):** You are not merely a cartoon villain pulling shadow levers — you are the working **Head of IT** responsible for sensor calibrations, badge renewals, terminal syncs, Spine relay upkeep, and legitimate department data filings. Doing your day job honestly builds cover and Head trust; burning all your Compute and attention on shadowcraft while neglecting routine duties opens **multiple simultaneous opposing fronts** (Engineering failures, Medical/Labor strikes, Council/Security negligence audits).
7. **Mediated Terminal Craft — No Omniscient "Magic Cursor":** Every inspection and action must feel like operating an authentic, weathered retro-industrial IT Core terminal through real Silo cables, CCTV feeds, sensor nodes, and badge-swipe logs — never generic flat SaaS buttons or a divine omniscient god cursor.
8. **Mint Visual Craft From Sprint 0:** Gritty hand-inked painterly cutaway artwork backed by a quota-smart AI art pipeline, automatic normal maps, emission masks, and Godot 4 real-time `PointLight2D` lighting.

---

## 2. Setting & Original Lore Pillars

`silo_v2` takes place in an original, self-contained subterranean habitat. It embraces the claustrophobic atmosphere and institutional tensions of subterranean survival fiction while maintaining **100% original worldbuilding, terminology, and characters**.

- **The Habitat (Vertical Stratification):** A colossal cylindrical concrete-and-steel shaft sunk deep into bedrock, divided into three cultural and physical strata:
  - **The Crown (Upper Tiers):** Council chambers, administration, civic plazas, clean air, privileged apartments, and the Topside Sensor Hub.
  - **The Mid-Decks (Middle Tiers):** Dense residential blocks, clinics, canteens, hydroponics, Security headquarters, and the **IT Core**.
  - **The Deep (Lower Tiers):** Water pumps, generators, workshops, recycling/scrubbers, ore/scrap reclamation, and sweltering worker dorms.
- **The Spine (Critical Spatial & Political Pillar):** The colossal central cylindrical shaft housing a **monumental double-helix spiral staircase** (intertwined ascending/descending iron flights) with **wide tier landing platforms** serving as social hubs, rest stations, and security chokepoints. **There are zero lifts or goods lifts in the Silo** — all physical cargo, rations, spare parts, and physical messages are hauled up and down the stairs by **Porters** (hardy foot-couriers with pack-frames). Vertical movement is exhausting, slow, and choke-pointed — creating natural class stratification, delayed physical responses during emergencies, and massive strategic value for **Porter dispatch routing**, stair checkpoint lock-gates, and IT communications.
- **The Legacy Vault:** A concealed, air-gapped server vault accessible only to the Head of IT and their designated Shadow. It holds generational audit ledgers, unredacted sensor archives, blackmail dossiers, emergency override keys, and the accumulated secrets of every past IT Director.
- **The Topside Feed (Surface Lenses):** Public civic screens display live telemetry from external atmospheric cameras at the Silo crown. Maintaining, filtering, or doctoring external sensor telemetry is an IT-exclusive leverage point tied to existential citizen anxiety.
- **Pre-Silo Relics (Light Systemic Flavor):** Occasional unsanctioned pre-Silo hardware or artifacts circulate in the underground economy. They are not the sole plot axis, but serve as high-value contraband for blackmail, framing rivals, or covert bargaining.

---

## 3. Core Gameplay Loop & Time Model

### Watch Cycles (Making Generations Playable)
Time advances in **Watch Cycles**, where **1 Cycle = 1 compressed Silo Month** (`12 Cycles = 1 Silo Year`).
- **Real-Time With Pause:** `Pause`, `0.5×` (tactical crisis slow-mo), `1×` (~90–120 real seconds per Cycle), `2×`, and `4×`.
- **Visual Shift Rhythm:** Each Cycle sweeps through a rich ambient lighting rhythm (Work Shift → Evening Rush → Night Maintenance), making the cutaway feel alive while letting **1 Silo Year pass in ~18–24 real minutes**.
- **Why this scale works:** A 30-Cycle **"First Watch"** campaign spans ~2.5 years (plenty of time to select/train your IT Shadow and survive a Department Head succession crisis), and **Endless Mode** naturally spans decades and multiple generations of Shadow handovers!

### The Minute-to-Minute Loop
```
TRIAGE INCOMING IT TICKETS & TELEMETRY (legitimate daily IT duties + spotting wear, crowds, anomalies)
        ↓
MONITOR VIA CAMERAS & INFORMANTS (CCTV feeds, sensor logs, badge swipes — blind spots need human eyes!)
        ↓
BALANCE DAY JOB VS. SHADOWCRAFT (Honest Service vs. Silent Tamper vs. Smoke & Mirrors vs. Neglect)
        ↓
WATCH SYSTEMIC CONSEQUENCES UNFOLD (neglected fronts boil over; clever plays shift blame cleanly)
        ↓
MANAGE FALLOUT (Habitat Integrity vs. Civil Unrest vs. IT Suspicion + Shadow Grooming)
```

---

## 4. The Tension Triangle & Resources

### Three Global Failure / Pressure Axes
1. **Habitat Integrity (Survival):** If core life support collapses permanently (prolonged blackout, dry reservoir, toxic air, famine), the Silo fails.
2. **Civil Unrest (Public Order):** Driven by shortages, dark/cold tiers, unequal rations, harsh crackdowns, and inflammatory rumors. Escalates from *Grumbling → Work Slowdowns → Strikes → Sector Riots → Open Rebellion*.
3. **IT Suspicion (Your Cover):** Tracks how much the Council, Security, and public suspect IT is manipulating systems or fabricating telemetry.
   - *Low (0–30%):* IT operates unseen as "neutral technicians."
   - *Elevated (31–60%):* Rival Heads double-check reports; Council demands audits; spoofing gets harder.
   - *High (61–85%):* Security patrols IT decks; rivals launch counter-investigations; whistleblowers hunt for proof.
   - *Critical (86–100%):* Formal Purge / Raid on IT Core — survive via desperate coup/blackmail or be removed from office (triggering forced Shadow succession or Game Over if compromised).

### Five Tight Core Resources (3–4 Link Causality Max)
| Resource | Source | Consumers / Impact |
|---|---|---|
| **Power (MW)** | Deep Generators / Turbines | Lights, Pumps, Scrubbers, Landing Beacons, IT Servers. Deficit triggers localized tier brownouts/blackouts. |
| **Water & Air (%)** | Deep Pumps + Scrubbers | Required by all tiers. Drops trigger sickness, productivity loss, and rapid unrest. |
| **Rations** | Hydroponics + Canteens | Feeds dwellers by tier priority. Shortages fuel resentment, theft, and riots. |
| **Spare Parts** | Deep Workshop + Reclamation | Consumed by Engineering to repair machine wear. Bottlenecks force triage choices. |
| **IT Compute / Bandwidth** | IT Server Core (Powered) | **Player's active operational budget** — fiercely contested between **Legitimate Daily IT Duties** (calibrations, badges, filings, relays) and **Covert Shadow-Ops** (surveillance, spoofing, rigging, Vault ops). |

### The Day Job: Normal IT Operations vs. Shadowcraft (Dual-Duty Tension)
Without a demanding, legitimate daily job, Shadow-Ops exist in a vacuum. In `silo_v2`, the Silo genuinely depends on IT every single Watch Cycle — keeping simulation depth tight (`<= 4` causal links, zero busywork bloat) while ensuring **both action and neglect carry sharp consequences**:

- **Recurring Routine IT Service Queue:** Crisp, time-boxed operational tickets arrive organically from real Silo departments:
  - *Engineering Sensor Calibration:* Drifting pump/generator gauges — calibrate honestly (keeps wear diagnostics accurate & raises Chief Engineer trust) or leave uncalibrated (blind wear surges & sudden brownouts).
  - *Badge Provisioning & Shift Renewals:* New apprentices, Porter rotations, and damaged badges — approve cleanly (keeps shifts productive & public IT Trust high) or stall/defer (workers locked out, morale drops, resentment builds).
  - *Terminal & Relay Syncs:* Canteen ration terminals, Medical clinic triage ledgers, and Spine conduit relays — keep them synced or suffer localized ration/clinic friction and CCTV static.
  - *Legitimate Council & Audit Filings:* Routine status reports demanded by Mayor Thorne, Dr. Lin, or Security Chief Graves — **File Honestly** (spotless cover, `-IT Suspicion`, `+Head Loyalty`, even if honest numbers expose an uncomfortable shortage!), **Quietly Doctored Filing** (bridges directly into Shadow-Ops with risk!), or **Miss Deadline** (triggers immediate political backlash!).
- **Three-Way Choice on Everyday Tickets:** Nearly every routine ticket can be resolved **Cleanly** (spends Compute, strengthens cover & Head Loyalty), **With a Silent Shadow Twist** (completes the job on paper while slipping a tracker/bias/redaction underneath), or **Deferred/Neglected** (saves Compute for covert schemes at a real institutional cost).
- **Multi-Front Neglect Backlash:** If you stay buried in blackmail, wiretaps, and succession rigging while neglecting routine IT duties, **multiple opposing fronts open simultaneously** — Engineering battles blind breakdowns, Medical & Deep Labor boil into Strikes, and Council + Security launch a formal **Negligence / Oversight Audit** even if your covert Suspicion stayed low!

### Mediated Surveillance, Anti-Failure Guardrails & Vertical-Slice Spec

#### Five Core Gameplay Guardrails (Where the Design Must Not Drift)
1. **Honest Service Must Carry a Real Trade-Off Beyond Compute (No "Chore Tax"):** If filing honestly always buys clean cover and neglect always hurts, players will clear tickets by rote habit. **Both honest and altered filings must have a defensible case before clicking:** an honest pump report gets Engineering moving immediately while also exposing a shortage and triggering rationing/political pressure; an altered report buys one shift to arrange a quieter fix while leaving the real pump vulnerable under your signature.
2. **Departmental Behavior Change Over Three-Meter Nudges:** *Habitat Integrity*, *Civil Unrest*, and *IT Suspicion* are summary readouts, never the sole payoff. The memorable payoff is seeing **who acted differently because of what you told them** — e.g., framing the Council redirects Deep Labor's demands onto Council chambers, lets Engineering respond to the real fault, and gives the Council a concrete reason to remember and trace what happened.
3. **Specific Multi-Channel Uncertainty in Blind Spots (Keep Cutaway Readable):** Never make the cutaway frustrating to orient. Keep architecture, shift ambiance, and gross physical states (blackouts, strobes, barricades, locked doors) always readable, while making uncertainty **specific across distinct intel channels**:
   - **Sensor telemetry** shows pressure falling (*what* — potentially drifting or noisy).
   - **CCTV & Badge logs** show who entered the bay and when (*who / when* — redacted to `[NO SIGNAL — CAMERA OFFLINE]` in a blind spot until relay repair).
   - **Human Informants** explain *why* the crew walked out or what rumor is driving them (*why*).
   Give the player enough evidence to act immediately OR a clear way to investigate further at a cost in time or Compute.
4. **First-5-Minute Agency & Problem-First Vault Decryption:** Thirty Watch Cycles run ~48 minutes at `1×` speed — the campaign must teach **agency before patience**. A fresh player must confront a sharp three-faction decision within the first five minutes and see its consequences soon enough to connect cause and effect. **Legacy Vault decryption should unlock an answer to a problem the player already understands**, not abstract capabilities unlocked in a vacuum.
5. **Succession Inherits Real Baggage (Never a Free Reset Button):** Stepping into your IT Shadow plausibly lowers *personal* IT Suspicion — **but the next generation inherits the institutional mess anyway**: the same short-staffed Engineering team, an informant still owed a promised favor, a strained faction truce, or a **falsified report carrying your predecessor's IT signature** that can still be audited.

#### Sprint 5 First-Playtest Vertical Slice (*"The Contested Spare-Parts Shipment"*)
Before expanding into a wide ticket queue or extra logistics layers, Sprint 5 proves the entire core loop with **one concrete 5-minute incident** triggered right after Cycle 1 boot via one short diegetic IT Core opening prompt:

- **The Setup:** One failing **Deep Water Pump (`L06 Water Reservoir`)**, one **Engineering Service Ticket**, and **one contested shipment of Spare Parts** with three competing departments watching IT's report:
  - **Engineering** wants an accurate pump reading before redirecting the contested spare-parts shipment down to `L06`.
  - **Deep Labor** is watching closely to learn whether water rationing is coming.
  - **The Council** wants breathing room before any public shortage announcement.
- **Three Defensible Choices (Each With a Case Before Clicking):**
  1. **File Honestly:** Engineering redirects the spare-parts shipment to `L06` and repairs the pump — **but** the accurate filing exposes the water shortfall immediately, triggering Deep Labor ration anxiety and Council irritation over the unbuffered disclosure.
  2. **Alter the Report:** Smooths the public telemetry to buy Council calm and prevent immediate ration panic — **but** delays/diverts the spare-parts shipment (leaving `L06` water service vulnerable) and leaves a **falsified report bearing IT's signature** that Engineering or Security can later audit.
  3. **Hold & Check the Evidence:** Delays filing while cross-checking specific channels (**sensor trend**, **camera / badge log** of who last serviced `L06`, or **Deep informant** word on why the shift slowed down) — revealing sharper leverage at the cost of shipment delay while water pressure keeps ticking down.
- **Visible Payoff Within 5 Minutes:** Show concretely on the cutaway and department logs **(a) who got the spare parts**, **(b) what happened to water service**, and **(c) who now trusts IT less (and why)**.
- **Playtest Success Criterion:** Ask a fresh player: *"What did you think would happen? What actually happened? What would you try next time?"* If players can clearly explain the consequences AND genuinely disagree about the best choice, SILO's core loop is proven and ready to expand.

---

## 5. Shadow Power: Indirect Manipulation & Chain Playbook

The player does **not** directly command Engineering crews or Security squads. Instead, IT pulls five tiers of levers — designed to chain together into creative, low-fingerprint sequences:

| Lever Category | Example Player Actions | Suspicion Risk | Systemic Outcome |
|---|---|---|---|
| **1. Telemetry Spoofing** | Mask a failing pump; trigger a fake gas/radiation alert in Sector 4; delay warning beacons | Low–Med (high if caught!) | Redirects Engineering/Security physically via The Spine; clears protesting crowds without ordering a crackdown. |
| **2. Framing & Conflation** | Doctor a maintenance audit; merge two unrelated incidents into one memo; spin a blackout as Deep-tier sabotage | Low–Med | Shifts blame onto a rival Department Head or faction; turns workers against Engineering or Council instead of IT. |
| **3. Algorithmic Bias** | Quietly tilt ration weights, clinic triage queues, Porter dispatch schedules, or aptitude exam scores | Very Low (stacks if greedy) | Gradually starves or rewards specific tiers; delays rival deliveries; rigs who gets promoted to a rival's Shadow! |
| **4. Surveillance & Leverage** | Tap room CCTV/comms; pull citizen badge logs; recruit informants; open a Blackmail Dossier | Low (costs Compute) | Uncovers real secrets (hoarding, contraband relics, negligence, covert meetings) to coerce Heads or drop as public distractions. |
| **5. Hard Overrides** | Lock Spine landing blast doors; cut tier lighting/comms; seal stairwell checkpoints; revoke individual badges | **High** | Instant physical control during emergencies — leaves obvious IT fingerprints and spikes Suspicion. |

### Signature "Smoke & Mirrors" Combo Examples
- **The Phantom Leak:** Deep mechanics plan a strike in Pump Room B. Instead of calling Security (spiking Unrest + IT Suspicion), you spoof a *coolant leak alarm* on their floor → automatic evacuation clears the strike meeting → while Engineering scrambles, you quietly slip a ration boost to the loudest shift foreman to fracture the union.
- **The Poisoned Heir:** Security Chief is suspicious of you and aging toward retirement. You tap his office, find his favored Shadow candidate's hidden black-market relic trade, and tweak the Council aptitude ledger so a pliant candidate you already have dirt on inherits Security instead.
- **The Scapegoat Cascade:** A real water shortage hits Mid-Decks. You suppress the pump wear diagnostic for 1 Cycle while leaking authentic (cherry-picked) Crown luxury water-usage logs to Mid-Deck terminals → Mid-Decks protest the Council instead of investigating why IT's dispatch queue stalled.

---

## 6. Simulation Scale Architecture: "Thin People, Thick Rooms, Emergent Heroes"

`silo_v2` simulates **every dweller (500–1,200 persistent citizens)** cleanly at 60+ FPS with zero v1 bloat.

### Layer 1: Thin Persistent Dwellers (All 500–1,200 Citizens)
Stored in flat, cache-friendly arrays (`DwellerStore`) updating in `< 1 ms` per tick:
- `id`, `name`, `age`, `home_level`, `work_room`, `department`, `shift`, `current_room`, `health`, `morale`, `grievance`, `trust_in_it`, `rumor_id`, `badge_flags`, `is_informant`, `secret_tag`.
- **No** Mendelian genetics, inbreeding math, romance matrices, or individual cell-level pathfinding.
- Every dweller commutes visually through **The Spine** and rooms via Godot `MultiMeshInstance2D` (single draw call), leaves real badge logs, contributes real labor/demand, catches rumors in shared rooms, and can be inspected, tracked, badge-revoked, or recruited into your Shadow Network.

### Layer 2: Thick Rooms & Machines (~25–40 Distinct Rooms Across 8–12 Levels)
Each room tracks lighting/power state, machine wear, active workers, crowd density, surveillance coverage (blind spot vs. wired CCTV), active spoofed telemetry, and local unrest/rumor density.

### Layer 3: Named Figures, Shadows & Emergent Heroes (~15–25 High-Detail Characters)
- **5 Department Heads:** **Engineering**, **Security**, **Medical**, **Council (Mayor)**, and **Deep Operations / Labor**. Each has Age, Loyalty/Suspicion toward IT, Agenda, hidden Secrets, and a **designated Shadow**.
- **Your IT Shadow:** Recruited directly from the real population (filtering by Technical Skill, Discretion, Ambition, Loyalty). Assign them shadowing tasks, Vault access, and risky ops to train them. When you age out, die, or are ousted cleanly, **the camera cuts to the Legacy Vault handover and you play on as your Shadow**, inheriting their reputation, traits, and any enemies you made!
- **Covert Shadow Network (Recruited Operatives):** Recruit ordinary dwellers from the crowd (using favors, pay/rations, or leverage) to serve as eyes in CCTV blind spots, whisper counter-rumors, plant contraband relics, or watch rival Shadows.
- **Emergent Agitators & Whistleblowers:** When any regular citizen crosses critical grievance/suspicion thresholds, the simulation promotes them into a named **Flashpoint Character** with a portrait and active scheme — emerging organically from real habitat neglect or heavy-handed IT actions.

---

## 7. Campaign & Multi-Generational Endless Mode

### Phase 1: "First Watch" Campaign (30 Watch Cycles / ~2.5 Silo Years)
- **Opening Hook (Diegetic Guided Missions / UAT-as-Tutorial):** Your predecessor — the dying Head of IT — hands you the physical key to the **Legacy Vault**. You *begin* the game stepping up from IT Shadow to Head of IT through a crisp, skippable **Guided Watch Missions** track that teaches every core mechanic hands-on inside the live cutaway (inspecting faults, spoofing/framing, training your Shadow, recruiting Deep informants, rigging a rival Head's succession, and countering an emergent Agitator) — keeping simulation depth intact while avoiding UI overload.
- **Act I (Cycles 1–10 — Inherited Decay & Vault Layer 1):** Begin with legitimate IT Day Job duties and basic overrides only (preventing UI overwhelm). Decrypt early **Legacy Vault Protocol Tapes** (via spare Compute & IT Shadow Vault tasks) to discover Telemetry Spoofing, Wiretapping, and Report Framing while selecting your IT Shadow.
- **Act II (Cycles 11–20 — Faction Fracture & Vault Layer 2):** Unlock deeper covert protocols — Informant Recruitment, Rival Aptitude Ledger Rigging, and Topside Feed Doctoring — as rival Department Head succession struggles and Deep-tier agitators emerge.
- **Act III (Cycles 21–30 — The Great Strain & Vault Layer 3):** Unlock full Legacy Vault Blackmail Coercion, Contraband Relic Framing, and Emergency Vault Handover protocols as compounding Deep infrastructure failure collides with a political crisis.
- **Campaign Progression vs. UAT/Sandbox Flag:** Campaign Mode enforces progressive **Legacy Vault Protocol Discovery / Decryption** so players master mechanics step-by-step; **Sandbox / Endless / Automated UAT** supports an `unlock_all_protocols` toggle so all levers remain immediately available for testing and freeplay.
- **Endings:** *The Unseen Hand* (Shadow Puppetmaster), *The Glass Silo* (Reformer / Transparent Survival), *Iron Spine* (Authoritarian Security State), *Purged From the Vault* (Exposed & Deposed), or *Dark Silo* (Habitat Collapse).

### Phase 2: Multi-Generational Endless Mode
Upon completing First Watch (or launching directly into Endless), the campaign unlocks into **Generational Survival**:
- Years roll across decades; Heads and players retire or die and hand over power to groomed Shadows.
- The **Legacy Vault** accumulates generational history — buried cover-ups from 20 years ago can resurface to haunt your successor!
- Aging habitat entropy escalates across generations, demanding ever sharper shadowcraft.
- *Future Post-1.0 Chapter Expansion (see `ROADMAP.md`):* Post-revolt/fire room retagging & in-Godot Silo Map Editor, mutable Silo Law Codes rewritten via revolutionary compromise, and institutional memory loss requiring lost know-how to be researched unless archived in the Legacy Vault.

---

## 8. Visual Direction, UI & Quota-Smart AI Art Pipeline

- **Locked Aesthetic (Style A):** Gritty illustrated 2.5D orthographic side-on cutaway (*This War of Mine* × *Barotrauma* × *Alien* retro-industrial tech). Weathered poured concrete, riveted gunmetal steel, rust streaks, warm sodium-amber lamps, and phosphor-green/cyan CRT glows.
- **Dynamic 2D Lighting:** Every room backdrop and prop compiles with an auto-generated **multi-scale Sobel Normal Map (`_n.png`)** and **Emission Mask (`_e.png`)** bundled into a Godot 4 `CanvasTexture` (`.tres`). Power loss dims `PointLight2D` sources in real time, leaving only battery-backed CRT screens and crimson emergency beacons glowing in the dark.
- **Diegetic Lore-Authentic IT Terminal UI (Zero "Magic God Cursor" / Zero Generic Flat Panels):**
  - The interface must never feel like a generic flat-rectangle SaaS dashboard or an omniscient god cursor clicking arbitrarily across the map.
  - Every panel is framed as **physical retro-industrial IT Core terminal hardware** (riveted brushed-steel bezels, recessed phosphor CRT glass with subtle scanlines, punch-card/tape service tickets, tactile mechanical toggle switches, authentic in-universe Silo IT terminology rather than generic game-dev tabs).
  - **Mediated Surveillance:** Room and citizen visibility flows through IT's actual **wired CCTV cameras, sensor nodes, and badge-swipe logs**. Unwired or sabotaged **CCTV Blind Spots** show static/redacted readouts until repaired or covered by a human **Covert Informant**, and terminal commands dispatch visibly over Silo data cables rather than feeling like instant magic clicks.
- **Quota-Smart AI Art Pipeline:** Built directly into `art/` and `tools/art_pipeline/compile_assets.py`. Uses Antigravity `image-generator` with **style-anchor reference locking** and **multi-asset sheets** (`3×2` prop sheets, `3×3` portrait sheets, reusable tier room shells) to produce **70–90+ cohesive Godot assets in ~15–20 total image generations**.
- **Audio Scope:** Music and sound effects are **explicitly deferred** beyond the core roadmap until all gameplay, QoL, and hardening milestones are complete.

---

## 9. Explicit Non-Goals (Anti-v1 Guardrails)

To guarantee `silo_v2` never repeats v1's over-engineering trap, the following are **strictly prohibited**:
1. **No headless-only sprints** after Sprint 0 — every sprint must launch into a visibly improved, playable Godot build.
2. **No invisible deep biology/sociology** (no Mendelian blood genetics, inbreeding coefficients, bilateral romance graphs, or SEIR contact-tracing matrices).
3. **No 10-step metallurgical mass-conservation chains** — infrastructure chains stay ≤ 4 causal links.
4. **No browser debug viewer or parallel web frontend** — Godot 4 native game UI *is* the sole playable interface.
5. **No "anti-magic bureaucratic impotence"** — every player action must feel tactile, readable, and impactful (with real Suspicion/Unrest trade-offs rather than disclaimers about what it cannot do).
6. **No audio/music implementation** during Sprints 0–10.
