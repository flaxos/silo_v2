# ROADMAP.md — SILO v2 Master Development Roadmap (Sprints 0–10)

> **Core Discipline:** Every sprint ends in a **launchable, visually upgraded, human-playable Godot 4 build**. Headless unit/soak tests support gameplay — they never replace a fun playable build.  
> **Audio Exclusion:** Music and SFX are explicitly deferred past Sprint 10.  
> **Art Quota Discipline:** Total planned AI generations across the entire 11-sprint roadmap stay strictly budgeted (~22–28 curated sheet/anchor calls producing 100+ compiled Godot assets).

---

## High-Level Phase Overview

```
PHASE I   — FOUNDATION & PLAYABLE VERTICAL SLICE
  Sprint 0: Godot 4 Skeleton, Art Pipeline & Art Pack 1 (Atmosphere First!)
  Sprint 1: Playable Core Loop — The Spine, 500–1,000 Thin Dwellers & First 4 Shadow-Ops

PHASE II  — SHADOWS, COVERT NETWORKS & SMOKE-AND-MIRRORS
  Sprint 2: Shadows & Succession (IT + Rival Heads), Covert Informants & Emergent Agitators
  Sprint 3: Creative Chain Events, Blackmail Vault, Contraband Relics & Riots/Rebellions

PHASE III — CAMPAIGN & MULTI-GENERATIONAL ENDLESS MODE
  Sprint 4: "First Watch" 30-Cycle Campaign, Endings & Generational Endless Handoff (Feature Complete)

PHASE IV  — DEEP FEATURES EXPANSION (Post-Feature-Complete Depth)
  Sprint 5: Deep Spine Logistics, Power Topology, CCTV Blind Spots & Counter-Espionage
  Sprint 6: Generational Institutional Memory, Faction Coalitions, Moles & Custom Seeds

PHASE V   — LOOK, FEEL, ANDROID TOUCH & QUALITY OF LIFE
  Sprint 7A: Look & Feel Lock-In — Android Touch/Brightness, Pictogram Icons, Zero-Jargon UI & IT Systems Monitor
  Sprint 7B: Operational QoL — Strategic Cutaway Lenses, Command Palette, Progressive Disclosure & Save Slots
  Sprint 8: Art Pack 2, Reactive Environmental States, Particles & Cutaway Atmosphere

PHASE VI  — HARDENING, BALANCE & RELEASE READINESS
  Sprint 9: Determinism Hardening, 50-Year Soak Tests & Desktop/Android 1,200-Dweller Profiling
  Sprint 10: Economy/Suspicion Tuning, Staged Icon-First Guided Tutorial Missions & Export Readiness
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

### Sprint 9 — Simulation Hardening, Determinism & Desktop/Android Performance Profiling
- **Player-Facing Goal:** Rock-solid stability — zero softlocks, zero crashes, bit-exact save/load, and smooth frame pacing at 1,200 dwellers across 50 simulated years on both Desktop and Android mobile renderers.
- **Deliverables:**
  - **Automated 50-Year Generational Soak Suite:** Headless CI/CLI tests simulating 600 Watch Cycles (50 years) across 10 seeds — asserting zero NaN/null crashes, population stability, unbroken Shadow succession chains, and bounded logs/archives.
  - **Save/Load Roundtrip Verification & Extreme Edge-Case Hardening:** Mid-crisis save -> load parity, simultaneous Head deaths, missing Shadow interim succession, `0%` power recovery, `100%` unrest recovery/defeat, informant arrest mid-op.
  - **Desktop & Android 1,200-Dweller Performance Audit:** Profile sim tick (`< 2 ms`) plus Vulkan desktop and Android mobile 2D lighting/MultiMesh frame budgets.
- **Definition of Done / Gate:** 100% pass across unit, invariant, save/load, and 50-year soak tests; zero Godot console warnings/errors across desktop and Android soak checks.

### Sprint 10 — Balance Pass, Staged Icon-First Guided Tutorial Missions (UAT-as-Tutorial) & Release Packaging
- **Player-Facing Goal:** A brand-new player immediately grasps SILO v2 within 2 minutes as icons, currencies, and systems are introduced one step at a time through hands-on missions, and stays hooked across full 30-cycle runs.
- **Deliverables:**
  - **Staged Icon-First Guided Watch Missions (`UAT-as-Tutorial`):** Interactive, skippable Cycle-1+ missions built directly on the Sprint 7A Icon & IT Systems Monitor UI so concepts never arrive in an overwhelming wall:
    1. *Open Your IT Systems Monitor & Day Job:* Introduce ⚡ Power, 💧 Water, 🖥️ Compute, watch live telemetry fluctuations, repair `L06` CCTV, and file Ticket #01 cleanly.
    2. *Logistics & Labor Pressure:* Introduce 🥫 Rations, ⚙️ Spare Parts, Porter bias, and 🔥 Unrest by resolving a supply squeeze.
    3. *Heat & Covert Assets:* Introduce 👁️ Suspicion and 🕵️ Informants in a blind spot to neutralize a flashpoint.
    4. *Groom Your Heir:* Designate an IT Shadow, track Specialization XP, grant Vault access, and complete a generational handover.
    5. *Coalitions & Smoke-and-Mirrors:* Counter a rival Head or execute a multi-step Blackmail/Misdirection chain cleanly.
  - **Full Economy, Unrest & Suspicion Tuning + Export Packaging:** Calibrate Cycle pacing across Archivist/Director/Puppetmaster, polish all tooltips/labels, verify clean Linux/Windows/Android exports, and complete final human release sign-off.
- **Definition of Done / Human Playtest Gate:** Fresh playtest from Main Menu -> Staged Guided Missions -> 30-Cycle First Watch Victory -> Gen 2 Endless transition with zero unexplained UI terms, legible mobile layout, and crisp pacing.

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

