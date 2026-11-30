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

PHASE V   — QUALITY OF LIFE (QoL) & VISUAL CRAFT
  Sprint 7: Player QoL Suite — Command Palette, Strategic Lenses, Causality Replay & Save System
  Sprint 8: Art Pack 2, Room Damage/Riot Visual States, Particles & Diegetic CRT Polish

PHASE VI  — HARDENING, BALANCE & RELEASE READINESS
  Sprint 9: Determinism Hardening, 50-Year Generational Soak Tests & 1,200-Dweller 60 FPS Profiling
  Sprint 10: Economy/Suspicion Tuning, Diegetic Shadow-Handover Onboarding & Export Readiness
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
- **Definition of Done / Human Playtest Gate:** Run a 2-generation Endless session where a buried Act I secret resurfaces in Generation 2 and a faction coalition forms.

---

## Phase V — Quality of Life (QoL) & Visual/UX Craft

### Sprint 7 — Comprehensive Player QoL & Operational Clarity Suite
- **Player-Facing Goal:** Managing 1,000+ dwellers, 10+ levels, shadows, rumors, and active schemes feels effortless, snappy, and crystal clear — zero friction or hunt-and-peck UI.
- **Deliverables:**
  - **Unified Command & Search Palette (`Ctrl+K`):** Instant fuzzy jump to any dweller, room, Department Head, Shadow, active rumor, or Vault dossier — smoothly flying the camera to their exact Spine location.
  - **Strategic Cutaway Lenses (Hotkeys `1–6`):** Toggleable shader/overlay views directly over the live cutaway:
    1. *Normal Atmospheric View*
    2. *Power & Breaker Load*
    3. *Water & Air Pressure*
    4. *Unrest & Rumor Heatmap*
    5. *CCTV Coverage & Blind Spots*
    6. *IT Suspicion & Informant Network*
  - **Causality Timeline ("How Did This Happen?"):** Clean, visual backward-trace log on every major crisis or riot showing the exact 3–4 causal steps (including your own cover-ups!).
  - **Smart Auto-Pause & Alert Triage:** Player-configurable auto-pause triggers (Pump Critical, Agitator Emerged, Suspicion Threshold, Head Aging/Succession), pinnable alert cards, and snooze/archive filters.
  - **Progressive Disclosure, Lore-Native UX Flow & Diegetic Tooltips Audit:** Rework navigation so players interact through an intuitive, lore-grounded **IT Core Terminal workflow** (incoming Ticket Desk → Camera Feed Inspection → Dispatch/Vault Actions) rather than flat generic tabs — preserving deep simulation without over-complicating the UI, and applying the Sprint 5 UI/semantic/provenance standards documented in `docs/ONBOARDING_LESSONS.md`.
  - **Robust Save System & Accessibility:** Named manual save slots, rolling 3-slot Cycle autosaves, optional **Ironman Mode**, UI scaling (`90%–130%`), and remappable hotkeys.
- **Definition of Done / Human Playtest Gate:** Navigate the entire Silo comfortably with keyboard + mouse alone, trace a riot back to its root cause via the Causality Timeline, and save/reload mid-crisis with 100% state fidelity.

### Sprint 8 — Visual & Diegetic Polish (Art Pack 2 & Atmosphere — No Audio)
- **Player-Facing Goal:** Elevate the cutaway from "looks great" to "screenshot-worthy indie release" with rich environmental storytelling, reactive damage states, and tactile CRT polish.
- **Deliverables:**
  - **Art Pack 2 (Budget: ~6–8 curated generations, style-locked to Art Pack 1):**
    - Additional distinct tier room variants (Clinic, Security Post, Deep Workshop, Mine Reclamation, Council Chamber, Topside Sensor Dome)
    - Expanded `3×3` portrait diversity sheet (18–27 total portraits across ages/tiers)
    - Damaged / riot-graffiti / emergency-barricade prop decal sheet (`3×2`)
  - **Reactive Environmental States:** Rooms visually shift with habitat health — flickering fluorescent tubes during brownouts, rising steam/sparks from worn pumps (`GPUParticles2D`), dim red emergency strobes during lockdowns, darkening grime/graffiti in neglected Deep decks.
  - **Full Diegetic Lore-Authentic IT Terminal UI Overhaul (Eradicate Prototype "AI-Built" Flat Panels):** Replace all prototype flat-rectangle HUD boxes with bespoke Style-A illustrated/9-slice retro-industrial terminal bezels (riveted gunmetal frames, recessed CRT phosphor glass with subtle toggleable scanlines, punch-card/tape service ticket cards, physical toggle/breaker switches, authentic in-universe Silo IT terminology, and visible cable-signal dispatch feedback from `L03 IT Core` to target rooms so zero actions feel like a "magic god cursor").
  - **Atmospheric Cutaway Shaders & Camera Feel:** Soft atmospheric dust/depth haze across the subterranean shaft, smooth camera fly-to animations, subtle CRT boot/static flicker on CCTV blind spots, and subtle screen shake on explosions/lockdown slams.
  - **Enhanced Crowd Silhouettes:** Distinct subtle visual tells on the `MultiMesh2D` crowd (protest placards/clusters during strikes, flashlight cones during blackouts, hurried gait during alarms).
- **Definition of Done / Human Playtest Gate:** Side-by-side comparison of healthy Silo vs. brownout vs. riot lockdown looks atmospheric, legible at all zoom levels, and stays locked at 60+ FPS.

---

## Phase VI — Hardening, Balance & Release Readiness

### Sprint 9 — Simulation Hardening, Determinism & Performance Profiling
- **Player-Facing Goal:** Rock-solid stability — zero softlocks, zero crashes, bit-exact save/load, and silky 60+ FPS even at 1,200 dwellers across 50 simulated years.
- **Deliverables:**
  - **Automated 50-Year Generational Soak Suite:** Headless CI/CLI tests simulating 600 Watch Cycles (50 years) across 10 seeds — asserting zero NaN/null crashes, population stability (no accidental extinction or unbounded memory growth), unbroken Shadow succession chains, and bounded archive/event lists.
  - **Save/Load Roundtrip Verification:** Automated tests asserting mid-crisis save → load matches uninterrupted simulation state cleanly.
  - **Extreme Edge-Case Hardening:** Simultaneous death of multiple Heads, player dying without a designated Shadow (emergency interim succession), 0% power recovery path, 100% unrest recovery or crisp defeat transition, informant arrested mid-operation.
  - **1,200-Dweller Performance Audit:** Profile Godot render + sim frame times on RTX 3060 and software/integrated bounds; verify `DwellerStore` tick `< 2 ms` and render frame `< 10 ms` (100+ FPS headroom).
- **Definition of Done / Gate:** 100% pass across unit, invariant, save/load, and 50-year soak tests; zero Godot console warnings/errors during 30-minute manual stress play.

### Sprint 10 — Balance Pass, Guided Tutorial Missions (UAT-as-Tutorial) & Release Polish
- **Player-Facing Goal:** A cohesive, well-paced, deeply replayable game that a brand-new player immediately understands in 2 minutes through hands-on missions — never a cluttered UI wall — and stays hooked on for hours.
- **Deliverables:**
  - **Diegetic "Vault Handover" Onboarding & Guided Tutorial Missions (UAT-as-Tutorial):** Interactive, skippable hands-on mission chain that doubles as both **player onboarding** and **release UAT**, applying the Cycle-1 plain-language framing, semantic highlighting, and side-by-side decision clarity principles from `docs/ONBOARDING_LESSONS.md` to guide players natively inside the live cutaway without dumbing down the sim:
    1. *Your IT Day Job:* Clear a legitimate calibration/badge service ticket to build cover — and see what happens when routine duties are neglected.
    2. *Inspect & Triage:* Monitor a worn Deep Pump through wired CCTV, read telemetry, and trigger your first Telemetry Spoof or Maintenance Bias.
    3. *Deflect & Spin:* Use a Frame / Algorithmic Bias play to absorb an Unrest spike without tripping Security.
    4. *Groom Your Heir:* Browse citizens in `SHADOW [U]`, appoint an IT Shadow, grant Legacy Vault access, and complete a generational handover.
    5. *Eyes in the Deep:* Recruit a Covert Informant into a CCTV blind spot, run a Whisper counter-rumor, and Tail a rival Head to rig their Shadow ledger at a discount.
    6. *Contain a Flashpoint & Smoke-and-Mirrors Chain:* Neutralize an Emergent Agitator and execute a multi-step Blackmail/Misdirection chain cleanly with low Suspicion.
  - **Full Economy, Unrest & Suspicion Tuning:** Calibrate Cycle pacing, Compute scarcity, Shadow training rates, and Suspicion decay/spikes across all 3 difficulty presets using soak telemetry + live human playtesting.
  - **UI Clarity, Tooltip & Copy Pass:** Scrub all raw debug strings, verify zero cluttered nested menus, enforce `SiloUITheme` legibility & non-hover decision clarity per `docs/ONBOARDING_LESSONS.md`, and sharpen dossier & hover-tooltip copy so every action clearly states expected effects & Suspicion risk.
  - **Release Packaging:** Clean Godot 4 export presets (Linux & Windows), version stamping, reproducible build script, and final human release sign-off checklist (validated directly by playing through the Guided Tutorial Missions).
- **Definition of Done / Human Playtest Gate:** Fresh playtest from Main Menu → Guided Tutorial Missions (full UAT pass) → 30-Cycle First Watch Victory → Generation 2 Endless transition with zero confusion, zero bugs, and genuine "one more Cycle" addiction.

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

