# ROADMAP.md — SILO v2 Master Development Roadmap (Sprints 0–9 Historical + Approved v3.0 Pivot `V3-0`–`V3-8`)

> **Core Discipline:** Every sprint ends in a **launchable, visually upgraded, human-playable Godot 4 build** (gameplay and/or authoring together). Headless unit/soak tests support gameplay — they never replace a fun playable build or waive **Human Fun Gates**.  
> **Audio Exclusion (`DEC-10`):** Music and SFX remain deferred through Human Fun Gate #1 (`V3-2`); re-evaluated explicitly via owner ADR at `V3-4`/`V3-6`.  
> **Art Quota Discipline:** Historical Sprints 0–9 completed within Style-A sheet budgets; Pivot Phases `P0–P5` (`V3-0`–`V3-6`) are budgeted to strictly **`2–4` additional generations** (`1` `3×2` sheet for the P1–P2 Vertical Slice).

---

## High-Level Phase Overview

```text
LEGACY IT FOUNDATION (COMPLETED & LOCKED AT v0.9.0-sprint9 / baseline/pre-pivot-legacy-it)
  PHASE I   — Sprint 0–1: Cutaway Foundation, Art Pack 1, 800-Dweller Crowd & Core Shadow-Ops
  PHASE II  — Sprint 2–3: Shadows & Succession, Informants, Agitators, Chains, Vault & Riots
  PHASE III — Sprint 4–5: "First Watch" 30-Cycle Campaign, Save/Load, Contested Parts Slice
  PHASE IV  — Sprint 5B–6: Multi-Front Day Job, Breakers, Generational Memory & Coalitions
  PHASE V   — Sprint 7A–8: Android Touch >=48px, Brightness, Pictograms, Monitor, Lenses, Art Pack 2
  PHASE VI  — Sprint 9: Determinism Hardening, 50-Year 10-Seed Soak & 1,200-Dweller Profiling (LOCKED)
              (Original IT-only Sprint 10 superseded by v3.0 Pivot Roadmap below — ADR-028..038)

APPROVED V3.0 SYSTEMIC CUTAWAY PIVOT (COMPLETE V3-0..V3-8 ON feat/pivot-v3-systemic-silo -> PR #16/#17)
  PHASE P0  — V3-0: Baseline Lock-In (v0.9.0-sprint9 + recovery tag) & Canonical Doc Reconciliation (DONE)
  PHASE P1  — V3-1: Blueprint Schema, Runtime SiloWorkbench & Live Power/Air Graph Prototype (DONE, PR #14)
  PHASE P2  — V3-2: Asymmetric Two-Role Vertical Slice (IT World-Trace + Chief Engineer) -> FUN GATE #1 (DONE, PR #15)
  PHASE P3  — V3-3: Discrete Parts Logistics, Spine Hauls, Belief-Driven AI & SaveManager v2 (DONE, PR #15)
  PHASE P4  — V3-4–V3-5: Canonical SILO-09 Systemic Migration, Component Art QA & Full Agent CLI (DONE, PR #15)
  PHASE P5  — V3-6: Silo Architect Mode & Observer Survival Lab (Snapshot Role Forking) -> FUN GATE #2 (DONE, PR #15)
  PHASE P6  — V3-7–V3-8: Water/Thermal Networks, Quartermaster Role #3, 50-Yr Multi-Role Soak & Release (DONE, PR #16 + V3-8 PR)
```

---

## Phase I — Foundation & Playable Vertical Slice

### Sprint 0 — Project Foundation, Cutaway Stage & Art Pack 1 *(COMPLETED & HUMAN-PLAYTEST APPROVED)*
- **Player-Facing Goal:** Launch `silo_v2` in Godot 4 and smoothly pan/zoom a gorgeous, dynamically-lit 8-level subterranean cutaway with a central Spine shaft, glowing CRT consoles, and flickering warm sodium lamps.
- **Deliverables:**
  - Clean Godot 4.4+ project setup (`project.godot`, `src/sim/`, `src/game/`, `src/ui/`, `data/`, `tests/`).
  - Lightweight deterministic simulation kernel (`SimClock` Watch Cycles, `SeededRandom`, `WorldState`, headless test runner).
  - **Art Pack 1 (Budget: ~7–8 generations, anchored to `room_deep_pump_station`):**
    1. `room_crown_civic` (Upper tier council/civic bay)
    2. `room_mid_residential` (Mid-deck quarters/apartments)
    3. `room_mid_hydroponics` (Hydroponics/canteen bay)
    4. `room_it_vault` (IT Core + hidden Legacy Vault aesthetic)
    5. `spine_shaft_segment` (`768×576` — Monumental double-helix spiral staircase shaft with wide landing platforms & deep cylindrical cavern depth; zero lifts)
    6. `props_machines_sheet` (`3×2` sheet → 6 props: generator, air scrubber, blast door, freight cage prop [unused on Spine], server rack, warning beacon)
    7. `portraits_heads_sheet` (`3×3` sheet → 9 dossier portraits for Department Heads & initial Shadows)
  - All raw assets compiled via `tools/art_pipeline/compile_assets.py` (diffuse, normal map, emission mask, `.tres`).
  - Interactive 2D cutaway camera (`WASD`/drag pan, cursor-centered smooth zoom, level snap) + Godot `CanvasModulate` + `PointLight2D` lighting rig with live brownout flicker toggle.
- **Definition of Done / Human Playtest Gate:** Launch Godot window, zoom from full 8-level Silo overview down into individual rooms, toggle room power on/off to watch lights dim while CRT emission masks stay glowing at 60 FPS.
- **Exclusions:** No dwellers, no economy, no events, no save/load yet.

### Sprint 1 — Playable Core Loop (The Vertical Slice!) *(COMPLETED & HUMAN-PLAYTEST APPROVED)*
- **Player-Facing Goal:** Play a genuinely tense, fun 15-minute session keeping an 8–10 level Silo alive while pulling off your first sneaky IT deflections without getting caught!
- **Deliverables:**
  - **Thin Dweller Engine (`DwellerStore`):** 500–1,000 persistent citizens (`id, name, age, home_level, work_room, role, shift, current_room, health, morale, grievance, trust_in_it, rumor_id, badge_flags`). Updates in `< 1ms`.
  - **Visible Living Crowd:** `MultiMeshInstance2D` rendering commuting dwellers and **Porter Brigades** hauling cargo packs up and down **The Spine**'s massive double stairs and wide landing platforms, colored by department jumpsuit. Click any dweller or room to open a crisp IT Dossier.
  - **Core 5-Resource & 3-Pressure Loop:** Power, Water/Air, Rations, Spare Parts, IT Compute feeding **Habitat Integrity**, **Civil Unrest**, and **IT Suspicion**. Short 3–4 link causality (machine wear → output drop → tier shortage → grievance).
  - **5 Department Heads** (Engineering, Security, Medical, Council, Deep Labor) with basic Loyalty/Suspicion states and automated crew behavior.
  - **First 4 Shadow-Ops Levers:**
    1. *Telemetry Spoof* (mask a real fault or fake a hazard alert on a floor to clear/move crews)
    2. *Frame / Spin Report* (redirect blame for an active shortage onto a rival Department)
    3. *Algorithmic Bias* (skew ration, Porter dispatch, or maintenance priority across tiers)
    4. *Hard Override* (lock blast doors / cut floor power / revoke badge — instant effect, high Suspicion)
  - **Diegetic Industrial HUD:** Top telemetry bar (Cycle clock, speed controls `Pause/0.5×/1×/2×/4×`, 3 Pressure gauges, 5 Resource chips), compact right-side Inspector/Operations Console, crisp 2-line alert feed.
- **Definition of Done / Human Playtest Gate:** Play 10 Watch Cycles from scratch. Experience a real pump/generator brownout, spoof or frame your way out of an unrest spike, see Suspicion rise when using Hard Overrides, and verify real cause-and-effect in the cutaway.
- **Exclusions:** No Shadow succession yet, no informant recruitment, no multi-step campaign script.

---

## Phase II — Shadows, Covert Networks & Smoke-and-Mirrors

### Sprint 2 — Shadows, Succession & Covert Informant Network *(COMPLETED & HUMAN-PLAYTEST APPROVED)*
- **Player-Facing Goal:** Pick and train your own IT Shadow, meddle in rival Department Heads' succession choices, recruit ordinary citizens as secret operatives, and watch aggrieved dwellers organically rise into named Agitators.
- **Deliverables:**
  - **IT Shadow System:** Candidate browser filtering the real 1,000-dweller population by Technical Skill, Discretion, Loyalty, and Ambition. Designate 1 IT Shadow; assign shadowing tasks & Legacy Vault access; track Trust & Readiness.
  - **Player Succession Handover:** When the Head of IT ages out, dies, or steps aside cleanly, transition into playing **as your Shadow** (carrying forward traits, reputation, and the Legacy Vault).
  - **Rival Department Head Shadows:** All 5 Department Heads select and train Shadows from their departments. Add **Aptitude/Record Rigging** so IT can quietly boost a pliant candidate or sink a hostile rival's frontrunner.
  - **Covert Shadow Faction (Informant Network):** Recruit regular dwellers from the crowd (using favors, ration perks, or leverage) to act as eyes in unmonitored rooms, seed rumors, or report rival Head movements.
  - **Emergent Agitators & Whistleblowers:** Regular citizens whose grievance or suspicion spikes get promoted into named Flashpoint Characters with portraits (pulled from portrait pool) and active agendas.
  - **Art Budget:** 1–2 generations (`portraits_crowd_agitators_sheet` `3×3` + optional `props_ops_sheet` `3×2`).
- **Definition of Done / Human Playtest Gate:** Recruit an IT Shadow, rig Engineering's Shadow selection, recruit 2 Deep-tier informants, and trigger an emergent Agitator from a neglected level.

### Sprint 3 — Smoke-and-Mirrors Event Chains, Blackmail & Rebellions *(COMPLETED & CONDITIONALLY UAT-APPROVED — ANDROID APK RELEASED)*
- **Player-Facing Goal:** Execute multi-step indirect manipulation sequences where IT orchestrates misdirection, blackmail, and faction infighting — or pushes too hard and ignites a multi-tier riot or Security raid.
- **Deliverables:**
  - **Chainable Incident & Misdirection Engine:** Systemic multi-stage event chains where one action feeds another (e.g., *Wiretap → Uncover Hoarding → Conflate with Water Shortage → Redirect Crowd Anger to Council → Quietly Fix Pump Unnoticed*).
  - **The Legacy Vault UI & Blackmail Dossiers:** Dedicated secure vault view storing uncovered secrets (skimming, negligence, secret alliances, contraband relics), allowing IT to **Coerce** a Head, **Leak** as a distraction, or **Bury** for later generations.
  - **Contraband Relics (Light Systemic Layer):** Occasional pre-Silo items appear in black-market/inspection logs — usable to plant on targets, barter with informants, or suppress.
  - **Topside Feed (Surface Lens) Dilemmas:** Periodic external camera/sensor anomalies creating Silo-wide existential rumor waves that IT must filter, spin, or censor.
  - **Strikes, Riots & Security Purges:** Visual crowd gatherings, room work-stoppages, sector barricades, and full IT-Core Audit/Raid escalation when IT Suspicion breaches 85%.
- **Definition of Done / Human Playtest Gate:** Pull off at least 3 distinct multi-step "smoke and mirrors" plays cleanly with low IT Suspicion, AND deliberately push Suspicion > 85% to play through a Security crackdown / crisis climax.

---

## Phase III — Campaign Prototype, Save/Load Hardening & Core Dual-Duty Loop (Alpha 1.0)

### Sprint 4 — "First Watch" 30-Cycle Campaign Prototype, Save/Load Hardening & Deterministic Release Gate *(IN PROGRESS — CORRECTNESS & PACING HARDENING)*
- **Player-Facing Goal:** Establish a rock-solid, replayable 30-Cycle **First Watch campaign prototype** with progressive **Legacy Vault Shadowcraft Discovery/Unlocking**, 5 distinct endings, seamless Multi-Generational Endless Mode handoff, transactional Save/Load, frame-rate/speed-invariant fixed-timestep simulation, and a clean-commit Android APK release pipeline.
- **Deliverables:**
  - **30-Cycle "First Watch" Escalation Director:** Data-driven 3-Act pacing curve (Act I Inherited Decay → Act II Faction Fracture & Rival Succession → Act III Compounding Deep Failure + Political Reckoning) validated by fresh-start passive-vs-active multi-seed simulation runs driven strictly through ordinary commands and fixed-step elapsed time.
  - **Campaign Shadowcraft Discovery & Vault Decryption Tree:** Progressive 3-layer Vault protocol unlocking (`unlock_all_protocols: false` in Campaign Mode; `true` in Automated UAT & Endless/Sandbox).
  - **5 Distinct Campaign Endings & Purge-Recovery Safety:** *The Unseen Hand*, *The Glass Silo*, *Iron Spine*, *Purged From the Vault*, and *Dark Silo* — ensuring Emergency Purge Succession clears stale defeat state so Cycle 30 Victory remains reachable.
  - **Multi-Generational Endless Mode:** Seamless "Continue Into Next Generation" handoff after Victory + standalone Endless start, in-place generational aging replacement keeping population stable at 800.
  - **Hardened Transactional Save / Load Foundation:** Atomic `.tmp → .bak → slot` JSON snapshot writes preserving complete `SimClock` calendar (`year`, `cycle_in_year`, `phase`, `sim_elapsed_seconds`), lossless 64-bit RNG state, and all 25 `DwellerStore` packed arrays; strict pre-apply validation rejecting damaged/incomplete snapshots with zero live-world mutation.
  - **Deterministic Fixed-Timestep Engine & Clean Android Release Gate:** Fixed `0.20 s` simulation step (frame-rate & speed invariant, per-frame crowd interpolation) and single clean-commit publishing path signed with a persistent keystore (no CI ephemeral-key tag clobbering).
- **Definition of Done / Human Playtest Gate:** Pass all automated regression/soak tests (including fresh-start passive-decay vs. ordinary-command victory, year-boundary save/load, damaged-save rejection, and purge-recovery victory), verify clean-commit Android APK install/upgrade on a real device, and track automated checks separately from human sign-off.

### Sprint 5 — Vertical Slice: "The Contested Spare-Parts Shipment" & Mediated Evidence *(NEXT — ALPHA 1.0 CORE LOOP GATE)*
- **Player-Facing Goal:** Prove SILO's defining **information-mediation loop** (*deciding what Engineering, Deep Labor, and the Council learn, when they learn it, and what evidence they can act on*) within the **first five minutes** of play — validated by a fresh player before expanding into a wider ticket queue or extra logistics layers.
- **Narrowed Vertical-Slice Deliverables:**
  1. **One Contested Three-Faction Incident (*Failing `L06` Deep Pump + Engineering Ticket + Contested Spare-Parts Shipment*):**
     - **Engineering** wants an accurate reading before redirecting the spare-parts shipment to `L06`.
     - **Deep Labor** wants to know whether water rationing is coming.
     - **The Council** wants breathing room before any public shortage announcement.
  2. **Three Defensible Choices (Real Trade-Offs Beyond Compute):** **File Honestly** (parts go to `L06` & water stabilizes, *but* exposes the shortfall immediately → Labor ration anxiety + Council irritation), **Alter the Report** (buys one shift of calm & Council cover, *but* leaves `L06` vulnerable under a falsified IT signature), or **Hold While Checking Evidence** (cross-check specific channels while the shipment clock ticks).
  3. **Specific Multi-Channel Evidence & Readable Blind Spots:** Keep the cutaway orienting and readable while splitting uncertainty across distinct channels — **sensor pressure trend** (what), **CCTV / badge logs** (who entered & when; redacted when camera offline), and **human Informant intel** (why the crew slowed/walked out).
  4. **Concrete 5-Minute Behavioral Payoff & Problem-First Vault Hook:** Within five minutes, visibly show **who got the spare parts**, **what happened to water service**, and **who now trusts IT less (and why)** — with one short Cycle-1 opening prompt and Legacy Vault decryption framed as unlocking an answer to a problem the player already understands.
- **Definition of Done / Fresh-Player Playtest Gate:** Hand a fresh player the build with zero external explanation and ask: **(1) What did you think would happen? (2) What actually happened? (3) What would you try next time?** If players can explain the chain of consequences AND disagree about the best choice, SILO's core loop is proven — use that session directly to scope Sprint 5B expansion. Post-UAT UI/typography/semantic/copy overhaul and onboarding takeaways are captured in `docs/DECISIONS.md` (`ADR-020`) and `docs/ONBOARDING_LESSONS.md`.
- **Milestone Reached Upon Gate:** **ALPHA 1.0 CORE LOOP PROVEN** — Information-mediation Dual-Duty IT + Mediated Evidence + Campaign prototype live and player-validated!

---

## Phase IV — Deep Features Expansion (Scoped From Sprint 5 Playtest Findings)

### Sprint 5B / 6A — Multi-Front Routine Ticket Desk, Spine Logistics, Power Breakers & Counter-Espionage
- **Player-Facing Goal:** Expand the proven Sprint 5 vertical slice into a full multi-department information-mediation queue and deeper operational levers, right-sized from Sprint 5 playtest findings.
- **Candidate Deliverables (prioritized after Sprint 5 fresh-player gate):**
  - **Behavior-Driven Multi-Front Consequences:** Framing/altering reports visibly shifts departmental actions (Labor redirects demands, Engineering reroutes crews, Council remembers & audits IT signatures) rather than only nudging summary meters.
  - **Spine Bottlenecks & Porter Brigade Dispatch:** Real travel-time exhaustion and limited Porter carrying capacity across the monumental double stairs (zero lifts).
  - **Sub-Sector Power Breakers & Load Shedding:** Interactive breaker schematic per tier.
  - **Rival Counter-Espionage:** Informant hunts, canary leaks, and audits of predecessor/current falsified IT filings when IT Suspicion > 50%.

### Sprint 6 — Generational Memory, Non-Reset Succession Baggage, Faction Coalitions & Advanced Shadowcraft
- **Player-Facing Goal:** Long Endless runs feel alive across 3–5+ generations where succession is **never a clean reset button** — new directors inherit physical shortfalls, owed informant favors, and signed falsified reports alongside deep emergent politics.
- **Deliverables:**
  - **Succession Institutional Baggage & Generational Memory:** Stepping into your IT Shadow lowers *personal* Suspicion, but carries forward short-staffed departments, promised informant favors, and **predecessor-signed falsified filings & buried Legacy Vault secrets** that whistleblowers or rivals can unearth decades later!
  - **Department Coalitions & Soft Coups:** Rival Heads form alliances (e.g., Security + Council vs. Engineering + Deep Labor), enabling multi-faction political crises and shadow broker deals.
  - **Deep Shadow Mentorship & Betrayal:** Specialized Shadow perks/traits inherited via training choices — plus the danger of a **Disloyal Shadow** quietly building their own faction against you if neglected or mistreated!
  - **Double Agents & Mole Hunting:** Informants can be flipped by Security; cross-reference badge logs and comms anomalies to unmask moles in your own network.
  - **Scenario Presets & Custom Silo Seeds:** Selectable difficulty tiers (*Archivist / Director / Puppetmaster*), Silo size presets (`500 / 800 / 1,200` dwellers), and shareable world seeds.
- **Definition of Done / Verification Status:** Automated suite verified (`328/328` headless tests, `65/65` live-scene UAT); **Android UAT feedback paused further mechanics expansion here and drove the Sprint 7A Look, Feel, Touch, Brightness, Icon & Systems-Monitor overhaul before locking the Phase V visual baseline.**

---

## Phase V — Look, Feel, Android Touch & Operational QoL

### Sprint 7A — Look & Feel Lock-In: Android Touch, Cutaway Brightness, Pictogram Icons & IT Systems Monitor *(NEXT — MECHANICS FEATURE FREEZE)*
> **Principle:** Freeze new simulation mechanics until the visual vibe, mobile/touch ergonomics, readable ambient lighting, icon-first clarity, and core IT diagnostic screen feel cohesive and settled on both Android and Desktop.

- **Player-Facing Goal:** Pick up SILO v2 on an Android phone at normal ~50% screen brightness (or desktop) and read the cutaway effortlessly, tap cleanly with thumbs (`>= 48px` targets), recognize every resource/currency at a glance via icons instead of cryptic text shorthands (`PWR`, `CMP`, `SUSP`, `CYC`), and inspect real-time Silo telemetry inside a dedicated **IT Systems Monitor**.
- **Deliverables:**
  - **Cutaway Lighting & Android Brightness Calibration (`data/sim_config.json`, `src/game/silo_stage.gd`, `src/game/room_bay_view.gd`):**
    - Raise overly dark shift ambient floors (currently `[0.11..0.24]` `CanvasModulate`, requiring max phone brightness) while preserving warm sodium vs. cold IT CRT mood lighting.
    - Add mobile/Android luminance boost + an in-game **Brightness & Ambient Contrast slider** accessible from the quick settings bar.
  - **Responsive Android Touch & Display Scaling (`project.godot`, `src/ui/`, `src/game/silo_stage.gd`):**
    - Auto-detect touch/narrow mobile viewports plus explicit **UI Scale (`100%–160%`)** & **Touch Layout** toggle so HUD panels never shrink to desktop density on phones.
    - Enforce `>= 48px` minimum touch hit targets on all buttons, top-bar pills, tab strips, and room selectors; refine pinch-to-zoom, two-finger/drag camera pan, and a collapsible mobile Console drawer so the cutaway stays unobstructed.
  - **Pictogram Icon System & Zero-Jargon De-Abbreviation (Art Budget: `1–2` curated icon sheets -> `assets/icons/` + `SiloUITheme`):**
    - Replace unexplained text abbreviations (`PWR`, `H2O/AIR`, `RAT`, `CMP`, `SUSP`, `CYC`, `INF`, `FLASH`, `LOY`, `8C·2R`) across the Top Bar, Desk, Ops, Heads, and Network tabs with crisp themed pictograms (⚡ Power MW, 💧 Water & Air, 🥫 Rations, ⚙️ Spare Parts, 🖥️ Compute, 🛡️ Habitat Integrity, 🔥 Civil Unrest, 👁️ IT Suspicion, 🕒 Watch Cycle, 🕵️ Informants, 👥 Population) paired with full plain-language labels and tap-friendly inline legends.
  - **Dedicated IT Systems Monitor & Telemetry Diagnostics Panel (`src/ui/telemetry_monitor_view.gd` + rolling history ring buffer in `src/sim/`):**
    - Clicking/tapping any Top-Bar system pill (or opening Monitor) drills into a real-time **IT Systems Monitor** displaying rolling fluctuation sparklines, live **Production vs. Drain** breakdowns (Power MW, Water/Air, Compute, Unrest, Suspicion), root-cause alerts with 1-tap `GO TO ROOM`, and a filterable chronological **IT System Log** (absorbing the Causality Timeline natively into the IT workstation).
  - **Core Diegetic Retro-Industrial Terminal Vibe (pulled forward from Sprint 8):**
    - Replace flat prototype HUD boxes with riveted gunmetal bezels, recessed CRT phosphor headers, and physical toggle/switch styling so the look and feel of the core loop lock in during Sprint 7A.
- **Definition of Done / Human Playtest Gate:** Launch on Android at ~50% screen brightness + Desktop; tap all Top-Bar metrics, open the IT Systems Monitor to trace a live fluctuation to a specific room, operate ticket cards comfortably by thumb, and verify zero unexplained shorthands remain visible.

### Sprint 7B — Operational QoL, Strategic Cutaway Lenses & Progressive Disclosure
- **Player-Facing Goal:** With look, feel, icons, and touch scaling locked in Sprint 7A, layer power-user navigation, visual Lenses, staged system disclosure, and flexible save slots without cluttering new players.
- **Deliverables:**
  - **Strategic Cutaway Lenses (Hotkeys `1–6` + Touch Lens Bar):** Toggleable cutaway overlays reusing Sprint 7A pictograms and semantic colors (*Normal*, *Power & Breakers*, *Water & Air*, *Unrest & Rumors*, *CCTV Blind Spots*, *Suspicion & Informants*).
  - **Progressive Disclosure & Terminal Flow:** Stage advanced tabs/indicators cleanly across early Campaign Cycles (e.g., unlock/highlight `VAULT`, `SHADOW`, `NET`, `HEADS` progressively as the player encounters their first conflict) while keeping Endless open from Cycle 1, applying `docs/ONBOARDING_LESSONS.md`.
  - **Unified Command & Search Palette (`Ctrl+K` / Search Button):** Instant fuzzy jump to any dweller, room, Head, Shadow, rumor, or dossier.
  - **Smart Auto-Pause & Robust Save Slots:** Player-configurable auto-pause triggers, named manual save slots, rolling 3-slot Cycle autosaves, and optional **Ironman Mode**.
- **Definition of Done / Human Playtest Gate:** Navigate the Silo effortlessly with lenses + search on desktop and touch bar on Android, save/reload into named slots, and verify Campaign early cycles stay clean and scannable.

### Sprint 8 — Visual Richness & Environmental Storytelling (Art Pack 2 & Reactive Cutaway — No Audio)
- **Player-Facing Goal:** Elevate the cutaway rooms and subterranean shaft to screenshot-worthy environmental polish with rich tier room variety, reactive damage states, particles, and crowd visual tells.
- **Deliverables:**
  - **Art Pack 2 (Budget: `~6–8` curated generations, style-locked to Art Pack 1):**
    - Distinct tier room variants (Clinic, Security Post, Deep Workshop, Mine Reclamation, Council Chamber, Topside Sensor Dome)
    - Expanded `3×3` portrait diversity sheet (18–27 total portraits across ages/tiers)
    - Damaged / riot-graffiti / emergency-barricade prop decal sheet (`3×2`)
  - **Reactive Environmental States:** Flickering fluorescent tubes during brownouts, rising steam/sparks from worn pumps (`GPUParticles2D`), red emergency strobes during lockdowns, darkening grime/graffiti in neglected Deep decks, and visible cable-signal pulses from `L03 IT Core` to target rooms so every action reads physically on the cutaway.
  - **Atmospheric Cutaway Shaders & Enhanced Crowd Silhouettes:** Soft shaft depth haze, CRT static flicker on blind spots, subtle shockwave/camera shake on blast-door slams, and crowd tells (protest placards during strikes, flashlight cones during blackouts, hurried gait during alarms).
- **Definition of Done / Human Playtest Gate:** Side-by-side comparison of healthy Silo vs. brownout vs. riot lockdown looks atmospheric, legible at all zoom levels (desktop & Android), and stays locked at 60 FPS.

---

## Phase VI — Hardening, Balance & Release Readiness

### Sprint 9 — Simulation Hardening, Determinism & Desktop/Android Performance Profiling *(COMPLETED & LOCKED — `v0.9.0-sprint9` / `baseline/pre-pivot-legacy-it`, PR `#13`)*
- **Player-Facing Goal:** Rock-solid stability — zero softlocks, zero crashes, bit-exact save/load, and smooth frame pacing at 1,200 dwellers across 50 simulated years on both Desktop and Android mobile renderers.
- **Deliverables:**
  - **Automated 50-Year Generational Soak Suite:** Headless CI/CLI tests simulating 600 Watch Cycles (50 years) across 10 seeds — asserting zero NaN/null crashes, population stability, unbroken Shadow succession chains, and bounded logs/archives.
  - **Save/Load Roundtrip Verification & Extreme Edge-Case Hardening:** Mid-crisis save -> load parity, simultaneous Head deaths, missing Shadow interim succession, `0%` power recovery, `100%` unrest recovery/defeat, informant arrest mid-op.
  - **Desktop & Android 1,200-Dweller Performance Audit:** Profile sim tick (`< 2 ms`) plus Vulkan desktop and Android mobile 2D lighting/MultiMesh frame budgets.
- **Definition of Done / Gate:** **LOCKED (`01efbc8`)** — `470/470` headless tests (`1.594 ms` at 1,200 dwellers), `89/89` live-scene UAT, `10/10` 50-year soak seeds (`159.0s`), `91.0 FPS` Desktop / `93.1 FPS` Android Touch `1.4×`, and verified `v0.9.0-sprint9` signed Android APK published to GitHub Releases.

### Sprint 10 *(SUPERSEDED BY APPROVED V3.0 SYSTEMIC PIVOT ROADMAP BELOW — SEE `ADR-028`–`ADR-038`)*
- **Historical Status:** The original IT-only Sprint 10 tutorial & balance plan is superseded by the approved **Systemic Cutaway & Multi-Role Pivot (`V3-0`–`V3-8`)**. Its cutaway-first onboarding lessons and fresh-player comprehension checks are absorbed directly into **`V3-2`** and **`V3-8`**.

---

## Approved v3.0 Pivot Roadmap — Systemic Cutaway, Authoring Workbench, Asymmetric Roles & Silo Architect (`V3-0`–`V3-8`)

> **Full Specifications & Acceptance Criteria:** See [`docs/pivot_plan/08_ROADMAP_SPRINTS_AND_ACCEPTANCE.md`](pivot_plan/08_ROADMAP_SPRINTS_AND_ACCEPTANCE.md).  
> **Art Quota Discipline (P0–P5):** Strictly `2–4` total new Style-A generations (`1` `3×2` sheet in `V3-1`, `0` in `V3-2`/`V3-3`/`V3-4`, `1–2` in `V3-5`, `0–1` in `V3-6`).  
> **Audio Guardrail (`DEC-10`):** Zero audio through Human Fun Gate #1 (`V3-2`); re-evaluated explicitly via owner ADR at `V3-4`/`V3-6`.

```text
PHASE P0  — BASELINE LOCK-IN & DOC RECONCILIATION
  V3-0: Lock v0.9.0-sprint9 + baseline/pre-pivot-legacy-it, branch feat/pivot-v3-systemic-silo, reconcile docs (COMPLETED)

PHASE P1  — BLUEPRINT PLATFORM, RUNTIME WORKBENCH & LIVE POWER/AIR GRAPH
  V3-1: CutawayLayoutBuilder, SceneTree-free BlueprintService, Sub-Sector 06 Testbed, SiloWorkbench + Power/Air Graph (NEXT)

PHASE P2  — ASYMMETRIC TWO-ROLE VERTICAL SLICE & FUN PROOF
  V3-2: CommandBus Role Authority, DataNetworkSim, KnowledgeStore, IT World-Trace & Chief Engineer Equipment Workbench
  >>> HUMAN FUN GATE #1 (MANDATORY STOP-AND-EVALUATE ON SEED 6001: IT vs. CHIEF ENGINEER) <<<

PHASE P3  — PHYSICAL PARTS LOGISTICS, SPINE HAULS, BELIEF-DRIVEN AI & SAVE v2
  V3-3: LogisticsSim (6 item types, WorkJobQueue), SoA Porter/Tech Hauls, Belief-Driven DeptAIController & SaveManager v2

PHASE P4  — CANONICAL SILO-09 MIGRATION & AUTHORING MATURITY
  V3-4: Canonical 31-room SILO-09 Blueprint, Retire 183 Hardcoded Room IDs, Standing Maintenance Policies & Convergence
  V3-5: Component Workbench Art QA Composites, Complete tools/blueprint_cli.gd & Zero-Code Content Proof

PHASE P5  — SILO ARCHITECT MODE & OBSERVER SURVIVAL LABORATORY
  V3-6: Player-Facing Silo Architect Mode (3-12 Levels, Validated Grid) + Observer Lab & Snapshot Role Forking
  >>> HUMAN FUN GATE #2 (CUSTOM SILO AUTHORING + AUTONOMOUS SURVIVAL + ROLE ENTRY) <<<

PHASE P6  — DEEPENING, OPTIONAL ROLE #3 EVALUATION & RELEASE HARDENING
  V3-7: FluidNetworkSim (Water Pressure Graph), Optional Room Heat/O2 & Supply/Logistics Role #3 Evaluation
  V3-8: Multi-Role 50-Year 10-Seed Soak, Contextual Onboarding Hints & Desktop/Android Release Readiness
```

### Milestone Summaries (`V3-0`–`V3-8`)
- **`V3-0` (P0 — Completed):** Committed Sprint 9 cleanly (`01efbc8`, PR `#13`), published `v0.9.0-sprint9` signed APK, pushed annotated tag `baseline/pre-pivot-legacy-it`, branched `feat/pivot-v3-systemic-silo`, and reconciled all canonical docs with `ADR-028`–`ADR-038`.
- **`V3-1` (P1 — Next Active Sprint | Art Quota: `1` `3×2` sheet):** Extract `CutawayLayoutBuilder` (`3–12` levels); build SceneTree-free `src/sim/blueprint/` (`BlueprintSchema`, `BlueprintResolver`, `BlueprintService`, `TopologyValidator`, `EquipmentCatalog`); author 7-room, 4-level `data/blueprints/testbed_subsector_06.json`; implement `EquipmentStore`, `PowerNetworkSim`, and `RoomAtmosphereSim`; build runtime `src/tools_runtime/silo_workbench.tscn`, thin 40-line `addons/silo_author/plugin.gd`, and `tools/blueprint_cli.gd` (`validate`/`simulate`); wire clickable `EquipmentNodeView` + live Power/Air overlay in `RoomBayView`.
- **`V3-2` (P2 — Human Fun Gate #1 | Art Quota: `0`):** Authority-checked `CommandBus`, `DataNetworkSim` + shortest-path `SignalPulseOverlay`, `KnowledgeStore` + `get_role_view()`, `CausalEventLog`, Chief Engineer HUD + touch-safe (`>= 48px`) Equipment Cutaway Workbench (`0.25×` slow-mo), IT world-first cable/camera trace + Contextual Disclosure Card, baseline `DeptAIController`, and Dual-Horizon `SimClock`. **Mandatory human Desktop & Android playtest of seed `6001` as both roles before `V3-3`.**
- **`V3-3` (P3 | Art Quota: `0`):** Discrete `LogisticsSim` (`6` item types, room containers, `WorkJobQueue`, safe drop on block/arrest), 3 packed `DwellerStore` job/carry columns, belief-driven `DeptAIController` + Visual Discrepancy Audits, `SaveManager` v2 + `migrate_v1_to_v2()`, and `blueprint_cli.gd -- compare`.
- **`V3-4` (P4A | Art Quota: `0`):** Full 31-room `data/blueprints/silo_09_canonical.json`, retire all `183` hardcoded room IDs via `BlueprintResolver`, bind Ticket #01 to real `eq_pump_l06`/`eq_relay_l06`/`part_seal`, retire recurring ticket timer spam, add Chief Engineer Standing Maintenance Policies, re-verify `1,200`-dweller `< 2.5 ms` / `60+ FPS`.
- **`V3-5` (P4B | Art Quota: `1–2` sheets):** Style-A component workbench art + `compile_assets.py` composite backdrop QA sheets, full `tools/blueprint_cli.gd` (`validate/mutate/simulate/compare/preview`), `ScenarioEditor` drawer, and **Zero-Code Content Proof** (12-room scenario + equipment variant with zero GDScript edits).
- **`V3-6` (P5 — Human Fun Gate #2 | Art Quota: `0–1`):** Player-facing **Silo Architect Mode** (`user://blueprints/*.json`, clone `SILO-09`, touch-safe tap-to-place/wire) and **Observer Survival Lab** (`1×–20×`, Survival Report Card, `ENTER SILO AS [ROLE]` snapshot fork).
- **`V3-7` (P6A | Art Quota: `1`):** Gated behind Fun Gate #2 — `FluidNetworkSim` water graph, optional `RoomAtmosphereSim` thermal/O2 extension, and Supply/Logistics Role #3 prototype + dedicated 15-minute fun gate.
- **`V3-8` (P6B | Art Quota: `0`):** Multi-role 50-year 10-seed soak (`IT`, `Chief Engineer`, `Observer`), skippable cutaway-first contextual hints, and full Linux/Windows/Android release verification.

---

## Future Horizons — Post-1.0 Expansion Ideas (Parked Cleanly Out of Sprints 0–10)

Great long-term systems captured early so our data-driven architecture (`data/silo_layout.json`, `Legacy Vault`, generational history) naturally supports them without causing scope creep during Sprints 1–10:

1. **In-Godot Silo Map Editor & Post-Crisis Room Reconstruction:**
   - Dedicated in-engine visual Silo Layout Editor for crafting bespoke multi-tier cutaway maps (`silo_layout.json` export/import), custom room placements, and community scenarios.
   - **Dynamic In-Campaign Reconstruction ("New Chapter"):** When a catastrophic fire, revolt, or structural failure destroys a wing, players can clear wreckage, **retag/repurpose ruined rooms into new functions**, and kick off a new chapter of Silo history in the rebuilt habitat.
2. **Mutable Silo Law Code ("The Protocols / Articles") Across Revolutions:**
   - Original, modular set of binding Silo laws governing systemic rules (e.g., *Zero-Lift Vertical Transit Mandate*, *Ration & Birth Quotas*, *Network Censorship*, *Detention Powers*, *Contraband Tech Restrictions*).
   - Unlike a fixed static doctrine, **revolts, compromise treaties, or New Chapter transitions allow the laws themselves to be rewritten** — trading ideological control for survival, or dramatically changing how the Silo operates in subsequent generations.
3. **Institutional Amnesia, Purges & Lost Know-How Research:**
   - Violent revolutions, fires, or deliberate IT memory wipes can destroy historical archives and technical know-how — causing future generations to **forget past engineering, medical, or IT capabilities** (unless preserved inside the **Legacy Vault**!).
   - Survivors in a New Chapter must **relearn and research lost technologies/processes**, turning the Legacy Vault into a true multi-generational ark of hidden knowledge.

