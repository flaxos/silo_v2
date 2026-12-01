# SILO V2 — Systemic Simulation, Departmental Gameplay & Authoring Platform

**Status:** Owner-directed pivot investigation and planning brief; not authorisation for wholesale implementation.  
**Repository:** https://github.com/flaxos/silo_v2  
**Repository review:** 2 December 2026  
**Audience:** Claude Code, Codex or another repository-aware development agent acting as principal game designer, Godot technical director, simulation engineer and tooling architect.

## 0. Mission and operating instructions

I want to pivot the current SILO V2 game, preserving its existing work, into a systemic, tactile, visually engaging subterranean survival simulation with multiple playable departmental leadership roles. The Head of IT and its information control, surveillance, shadowcraft and succession mechanics remain central, but should become one perspective on a world that exists and operates independently of the player.

The current experience has meaningful decisions but too often feels like working through a simulated IT service desk. I want a game I enjoy interacting with, not a technically sophisticated administrative website. I want the depth, physical intelligibility and visual feedback of Oxygen Not Included and Fallout Shelter, with SILO's own institutional thriller identity.

**Begin with an evidence-based repository audit and proposed revised GDD, architecture, tooling strategy and roadmap. Do not begin a large implementation, merge branches, rewrite history, generate speculative art or delete existing systems.** Inspect the local checkout, branch history, working tree, tags, releases, documentation and actual implementations. If the working tree contains uncommitted work, preserve it. Report what can be verified and what cannot. Return a plan and decision points for my approval before major changes.

Read `AGENTS.md` and the current documentation first. This brief proposes changes to several existing design constraints; it does not silently override accepted ADRs or authorise work outside the active sprint. Explicitly propose the changes to those documents and the sprint gate. Keep every approved implementation increment playable.

## 1. Repository-specific starting point

### 1.1 Critical branch discrepancy

The remote repository review found `main` at `f733e2c54ec12552efa7c84de621a378a7608674`, containing the Sprint 0 cutaway foundation. The most advanced sprint branch identified is `feat/sprint-8-art-pack-2-cutaway-atmosphere` at `19c706907c87397a5a12e63a0280ccecf5255633`. It contains the later gameplay systems and Sprint 8's visual polish. Intermediate branches include Sprint 1–4, Sprint 5 contested parts, Sprint 5B day-job logistics/breakers, Sprint 6 generational memory/coalitions, Sprint 7A visual/touch/monitor and Sprint 7B lenses/search/saves.

Do NOT assume `main` is the current playable game. Verify the actual current working branch, commit ancestry, release tags, divergence, local changes and latest approved playable build. Do not assume all feature branches are merged into one another merely because of their names. Sprint 8 is a candidate baseline, not a confirmed instruction to switch branches. Recommend a dedicated pivot branch/worktree from the verified most complete approved baseline; prefer this to a separate repository unless there is a concrete reason to fork. Propose a baseline tag or equivalent recovery point, but do not create it without approval. Retain a runnable legacy IT experience throughout the migration where practical.

Sprint 8's `docs/CURRENT_SPRINT.md` reports 439 passing headless tests across 14 suites, 83 passing live-scene UAT checks, a 2.843 ms average full simulation step at 1,000 dwellers, fixed 5 Hz simulation and 60 FPS crowd interpolation. It records user playtest sign-off and an Android APK `v0.8.0-sprint8`. These are repository-reported results, not independently rerun results from this review. Re-establish the baseline on the actual checkout before modifying code. The previous next sprint was Sprint 9 determinism hardening; propose how to preserve or integrate that work into the pivot.

### 1.2 Existing capabilities and migration hypotheses

The following observations are based on remote source/doc inspection, primarily at the Sprint 8 commit. Validate them against the actual checkout. A file existing does not prove that its behaviour is complete or enjoyable.

| Existing implementation | Proposed treatment |
|---|---|
| `src/sim/core/world_state.gd` | Retain as authoritative orchestration boundary; audit its growing responsibilities (758 lines at Sprint 8) and split only along useful domain boundaries. |
| `src/sim/core/command_bus.gd`, `seeded_random.gd`, `sim_clock.gd` | Preserve command-driven mutations, deterministic randomness and fixed-step behaviour; add actor/role authority checks where needed. |
| `src/sim/world/habitat_sim.gd` | Evolve the existing 5-resource/3-pressure model, machine wear, tier breakers, repair logic, porter fatigue and congestion into meaningful spatial equipment and network simulation. Avoid maintaining contradictory duplicate state. |
| `src/sim/people/dweller_store.gd`, `department_heads.gd` | Preserve thin persistent population, department attitudes and succession; extend job assignment, physical travel, material delivery and player/AI departmental control. |
| `src/sim/ops/it_operations.gd` | Retain evidence mediation, honest/alter/hold decisions, signed reports and neglect consequences; audit recurring timer/cursor-driven incidents and migrate appropriate ones to world-derived events. |
| `shadow_ops.gd`, `shadow_network.gd`, `vault_and_crises.gd`, `counter_espionage.gd`, `dynasty_politics.gd`, `campaign_director.gd` | Preserve institutional intrigue, informants, Shadows, legacy secrets, consequences and campaign pacing. Decouple from IT-only assumptions incrementally. |
| `telemetry_monitor.gd`, `auto_pause_rules.gd`, `save_manager.gd` | Reuse diagnostic history, smart auto-pause, persistence, named slots and rolling saves; extend to world identity, topology, role knowledge and scenario versions. |
| `data/silo_layout.json` | Existing data-driven 31-room, 10-level, multi-bay, multi-storey blueprint. Evolve to a validated editable schema with templates, stable IDs, ports, equipment and routes; provide migration of SILO-09. |
| `src/game/silo_stage.gd`, `room_bay_view.gd`, `spine_shaft_view.gd`, `cutaway_doors_overlay.gd`, `crowd_renderer.gd` | Preserve the attractive cutaway, camera, stairs, landings and batched crowd rendering. Extract reusable geometry/picking/navigation data rather than cloning render logic into a new editor. |
| `room_fx_layer.gd`, `signal_pulse_overlay.gd`, `cutaway_atmosphere.gd` | Preserve reactive lighting, steam, sparks, crowd tells and atmosphere. Audit where signal pulses are presentation rather than actual network routes and connect to topology when appropriate. |
| `src/ui/tactical_hud.gd`, `inspector_panel.gd`, `desk_tab_view.gd`, `monitor_tab_view.gd`, `network_tab_view.gd`, `command_palette.gd`, `silo_ui_theme.gd` | Preserve useful controls, touch accessibility, semantic colours, search and strategic lenses. Move the primary gameplay surface towards the cutaway, equipment and interactive overlays; console is secondary. |
| `art/manifest.json`, `art/style_bible.json`, `tools/art_pipeline/compile_assets.py`, `generate_icons.py` | Extend the existing Style-A asset workflow, not replace it. Add semantic equipment metadata, anchors, state previews and validation. |
| `tests/unit/`, `tests/simulation/`, `tools/test_runner.gd`, `tools/uat_runner.gd`, `tools/capture_uat_screens.gd` | Preserve regression and UAT investment; add authored-world, physical causality, authority, persistence, performance and human gameplay gates. |

The inspected Sprint 8 tree does not show a dedicated Godot world-authoring plugin, visual infrastructure graph editor, general equipment definition/port catalogue or separate scenario authoring platform. Check for equivalent capabilities elsewhere before implementing. `HabitatSim` already has substantive simulation; the gap is not a total absence of an engine. `ITOperations` has actual gameplay and evidence mechanics, but the recurring-ticket path is one candidate for reducing administrative busywork. Do not throw out these systems to recreate them under new names.

### 1.3 Existing design constraints to preserve or explicitly revisit

- Preserve original worldbuilding, subterranean cutaway identity, Crown/Mid-Decks/Deep, Legacy Vault and the distinctive double-helix Spine.
- Preserve **zero lifts and goods lifts** in canonical SILO-09 (ADR-007/008): porters, walking time and stair choke points make IT's digital speed strategically powerful. Old freight-lift art is not permission to add lifts. Alternative sandbox transport is a separate design decision, not a default feature.
- Preserve Style-A orthographic 2D/2.5D art: 64 px unit, standard 1024×576 bays, 768×576 Spine, 512×576 narrow bays; inspect the current schema for exceptions. ADR-007 supersedes older 512 px Spine guidance.
- Preserve **Thin People, Thick Rooms, Emergent Heroes**, the SceneTree-independent simulation boundary, seeded randomness, command-based mutation and batched crowd rendering. Do not repeat v1's 22-sprint invisible simulation trap.
- Revisit the IT-only player thesis, universal no-magic-cursor rule, no-construction non-goal and deferred map editor. Propose replacements in GDD/ADRs rather than ignoring them.
- Preserve readable 3–4-link causal explanations; complex systemic outcomes may arise from combinations of short chains, not opaque spreadsheets.
- Reassess Watch Cycle compression: a 96-second simulated month and a tactile repair task require coherent time semantics. Do not change the clock silently. Consider operational ticks, local work durations, shift presentation and annual succession as separate scales; test fast-forward equivalence.
- Preserve Android touch support, cutaway brightness, progressive disclosure and non-hover decision clarity. Desktop-first authoring is a reasonable proposal; runtime gameplay must remain usable on touch. Existing audio deferral remains until explicitly revisited.

## 2. Revised product thesis

A living, physically interconnected silo is the primary game. Departmental leadership determines what the player can see, do and influence inside it. The simulation produces operational and institutional problems; role-specific interactions allow the player to solve, exploit, conceal or exacerbate them. Authoring tools make the world practical to create, validate and extend, and selected tools become sandbox and gameplay features.

Design inspirations, not instructions to clone other games:

- **Fallout Shelter:** readable side-on world, accessible room planning and visible inhabitants.
- **Oxygen Not Included:** infrastructure networks, interacting environmental systems, resource bottlenecks and satisfying practical solutions.
- **RimWorld / Dwarf Fortress:** persistent inhabitants, autonomous behaviour and emergent stories, without importing unnecessary micro-simulation.
- **Factorio:** spatial logistics, infrastructure, optimisation, automation and observable throughput.
- **Frostpunk:** survival, governance and competing social priorities.
- **Papers, Please / Beholder:** information asymmetry, institutional authority and difficult moral choices.

Retain the unique tension between physical survival and institutional truth. Fun is the acceptance criterion; a technically accurate simulation is not sufficient. The player should have satisfying actions at multiple zoom levels, frequent feedback, strategic trade-offs and longer-term progression. Avoid endless click chores, generic progress bars and identical department dashboards.

## 3. Game modes and authority boundaries

Propose a coherent mode model:

1. **Departmental campaign:** inherit an existing silo and play a specific leader. Preserve the First Watch and multi-generational IT identity; expand only after proving another role.
2. **Departmental sandbox/endless:** operate within a persistent generated or authored silo with configurable starting conditions.
3. **Silo Architect:** unrestricted planning/construction within chosen rules, preview infrastructure, validate, set initial resources and population, save a blueprint and launch the simulation.
4. **Observer / survival laboratory:** pause, step, accelerate, inspect, compare outcomes, and optionally transition into a leadership role. Distinguish developer-only fault injection and unrestricted truth from legitimate player-facing sandbox controls.
5. **Scenario authoring:** reusable challenge setups, objectives, historical conditions, knowledge restrictions and event rules.

Do not implement all modes at once. Separate developer authority, sandbox construction authority, legitimate department authority, physical character interactions and indirect institutional influence. A role is not a UI skin. A department should not edit authoritative world state directly. All mutations use validated commands with actor identity, role, permissions, target, preconditions, costs and results. Unknown/unauthorised commands must fail without mutating state.

Retain no-magic-cursor constraints for IT. IT may investigate and manipulate systems it can legitimately access, but cannot magically repair a mechanical pump. Engineering may propose or authorise infrastructure changes; Maintenance may assign crews and perform appropriately scoped tactile interactions; Supply manages inventory and routes. Architect mode can place rooms and equipment without those role restrictions. Decide whether direct interactions represent hands-on control, delegated worker actions, or a zoomed-in task abstraction. Do not assume that a department head personally teleports to every machine.

## 4. Departmental gameplay expansion

For each candidate department, document role fantasy, primary loop, moment-to-moment actions, physical interaction model, information access, decision authority, tools, resource budgets, progression, failure conditions, institutional relationships, AI counterpart behaviour, delegation/automation and replayability. Define at least one compelling 5-minute loop and a longer 30-minute objective. Explicitly identify which roles are prototypes, committed scope and future candidates.

| Role | Distinct gameplay direction |
|---|---|
| IT | Trace network paths, diagnose telemetry, patch or restore communications, investigate CCTV and badge evidence, manipulate reports, recruit informants, govern access, cultivate Shadows and manage exposure. Keep remote information power; make cutaway/network interaction primary where possible. |
| Engineering | Design and inspect power, pipe and ventilation networks; isolate faults, reroute loads, analyse capacity and approve upgrades. Solve topology and allocation puzzles. |
| Maintenance | Inspect machines, diagnose components, isolate/de-energise equipment, replace parts, tune equipment, verify restoration, dispatch workers and manage preventive maintenance. Prototype tactile repair interactions. |
| Supply | Warehouse slots and inventories, demand forecasting, allocations, porter routes, bottlenecks, rations, competing departmental requests and procurement/reclamation decisions. |
| Agriculture / manufacturing | Production recipes, environmental requirements, crop or machine conditions, output quality, input allocation and waste reuse. |
| Medical | Triage, capacity, supplies, public health risks, staffing and treatment prioritisation. |
| Security / Judicial | Patrols, checkpoints, evidence, investigations, access enforcement, legitimacy and legal consequences. |
| Council / Administration / Deep Labor | Policy, labour allocation, disputes, budgets, competing survival priorities and succession. |

Existing departments are IT plus Engineering, Security, Medical, Council and Deep Labor. Supply and Maintenance may currently be functions under existing departments. Decide whether to make them independent heads, specialisations or delegated operational roles; preserve IDs and migrate data carefully. Do not proliferate departments without distinct gameplay.

For the first additional playable role, compare Maintenance (strong tactile differentiation) with Engineering (strong authoring/tool reuse). Prefer a combined Engineering/Maintenance prototype if organisational separation adds complexity before fun is proven. This is a proposal for evaluation, not an approved change.

## 5. Simulation architecture: visible causal truth

Keep the existing engine and progress incrementally from aggregate values toward spatially meaningful systems. The simulation should function with no player controlling a department. The same event must be observable through different role-specific information channels.

Investigate the following domains, explicitly separating vertical-slice requirements from later scope:

- Electrical generation, loads, storage where useful, circuits, breakers, capacity and connectivity.
- Water production, storage, pumping, distribution, leaks and contamination where useful.
- Ventilation, air quality, oxygen/CO2, flow, temperature and heat transfer at room or zone resolution where appropriate.
- Equipment identity, component health, wear, failure modes, input/output ports, maintenance and repair labour.
- Food production, waste, recycling, material inventory and transport, porter capacity and travel time.
- Population schedules, health, morale, work assignment, path accessibility, department priorities and autonomous decisions.
- Communications, sensors, data networks, observation reliability, access and historical institutional records.
- Structural constraints and failures only where they provide clear gameplay value.

Use appropriate abstractions: graph connectivity/capacity for utility networks, room or zone mass/energy budgets where useful, discrete inventories and jobs for logistics. Do not default to per-pixel fluid dynamics, real-world electrical circuit solvers, individual rigid-body simulation or cellular biology. Godot physics is useful for collision, picking and selected tactile interactions; resource flows and deterministic world simulation need not use the physics engine. Compare approximations against meaningful player decisions, performance, authoring cost and visual readability.

Proposed architecture to validate:

```text
Blueprint / templates / equipment definitions / scenario seed
                     |
         Validation and world instantiation
                     |
         Authoritative simulation state
      equipment | networks | resources | people
                     |
       Domain events and causal provenance
                     |
  Observations / sensors / reports / role knowledge
                     |
      Role tools / player and AI controllers
                     |
        Validated commands back to simulation
                     |
      Cutaway / overlays / equipment interaction
```

Distinguish true physical state, sensor measurement, observation timestamp, confidence, who knows what, and deliberate report manipulation. A spoofed reading should not alter physical truth unless a separate legitimate command causes a physical change. A failed sensor can remove visibility without stopping the equipment. UI must not accidentally leak ground truth into IT or other restricted perspectives. Developer and observer views can inspect truth under explicit authority.

Preserve fixed stepping, seeded RNG, stable ordering, replayability and persistence. Investigate whether fast-forward can run the same ticks without rendering, with safe step budgets and no silently discarded time. Establish measurable budgets using existing 1,000-dweller baseline, representative network sizes, desktop and Android performance. Avoid speculative ECS rewrites or excessive abstraction. Migrate one resource system at a time, retiring or deriving legacy aggregates so there is a single source of truth.

## 6. Authoring tools as first-class development capabilities

I want a visual Godot-based development environment, not manual JSON editing and bespoke scene wiring for every machine, room or scenario. A developer should be able to click, place, connect, inspect, simulate, diagnose and iterate. An AI agent should be able to perform equivalent operations using structured data or headless commands. Build only the authoring capabilities required for the current playable vertical slice, then expand based on demonstrated need.

### 6.1 World / room authoring

Evaluate a Godot `EditorPlugin` with custom dock, a dedicated tool scene, or a hybrid sharing one authoring service. Compare runtime reuse, editor integration, undo/redo, input handling, testing and packaging. Prefer a reusable service plus thin editor/runtime adapters over binding world authoring to an editor-only class.

Required direction: grid-snapped room placement and resizing, multi-bay/multi-storey templates, level creation, room/department zoning, doors and access points, Spine and cross-gallery connections, equipment placement, duplicate/delete, selection, inspector, visual overlays, validation, undo/redo, save/load and deterministic export. Reuse existing cutaway geometry; inspect hardcoded minimum 10-level and canonical generator assumptions and separate them from generic layout rules. Support smaller authored worlds without breaking SILO-09.

Validate overlaps, bounds, unique IDs, orphan links, inaccessible rooms, floor alignment, invalid assets, missing definitions and required life-support access. Return actionable diagnostics with severity, entity ID and location. Save/load/export must round-trip without silently dropping geometry or metadata. Do not require manual scene-file edits for routine room placement.

### 6.2 Infrastructure network editor

Visualise and interactively connect typed equipment ports. Start with a power graph; extend the same authoring vocabulary to water, air, data and logistics only after proving reuse. Support compatible port types, direction, capacity, junctions, switches, circuit isolation, connection placement, routing and network overlays. Show live flow/load, disconnected components, fault locations and blocked routes. The visual line and authoritative edge must refer to the same connection. Detect invalid connections, disconnected critical loads, overloaded paths and dangling edges. Distinguish editor changes to initial topology from runtime actions requiring materials, labour and permission.

### 6.3 Equipment and component catalogue

Define reusable machine/prop templates and instances. Candidate fields: stable definition/instance ID, schema version, visual asset references, footprint, orientation and anchor, room/department ownership, typed ports, capacity and operational requirements, resource recipes, wear and fault profiles, component slots, maintenance/repair job definitions, sensor outputs, access/interaction points, animation/FX references and upgrade rules. Separate immutable definition data from mutable instance state. Use JSON, Godot Resources or a hybrid only after evaluating current project conventions, validation, diff friendliness and AI authoring. Do not invent competing data authorities.

Build an equipment inspector/preview that can place and wire a generator, breaker and fan/scrubber from data without bespoke code for each instance. Allow inspecting health, ports, flow, live state and permitted commands. Start with one or two component fault types and reusable interaction primitives.

### 6.4 Simulation lab and diagnostics

Pause, step, run at chosen speed, inspect entities, highlight network flows, inspect causal events, trigger a controlled fault (developer/sandbox only), observe recovery, compare seeded runs, report bottlenecks, capture screenshots and export structured diagnostics. Keep dev truth clearly distinct from player knowledge. Support headless run/validate with explicit seeds and bounded simulation duration, deterministic summaries, regression fixtures and nonzero exit status on invalid input. Reuse existing headless/UAT tooling rather than building another framework unless justified.

### 6.5 Scenario authoring

Compose a blueprint, seed, initial population/resources, equipment state, department controllers, scenario objectives, political context, historical records, time/condition-triggered events and role knowledge. Separate authored narrative/tutorial events from naturally arising incidents. Scenario scripts must act through validated world operations and must not secretly bypass the physical simulation. Support import/export, versioning, validation, preview and test execution.

### 6.6 Shared capability vs presentation

| Development capability | Potential player-facing feature |
|---|---|
| World/room editor | Silo Architect / builder |
| Infrastructure graph editor | Engineering planning and rerouting |
| Machine inspector | Maintenance diagnosis and repair |
| Inventory and flow inspection | Supply logistics |
| Data-network viewer | IT network diagnostics and surveillance |
| Scenario editor | Custom campaigns/challenges |
| Simulation lab | Sandbox survival testing and historical observation |
| Fault injection | Optional sandbox challenges/training, never normal role authority |

Do not ship unrestricted developer controls into the normal campaign. Reuse validation, definitions, commands and render primitives; player-facing tools need role-limited presentation, costs, progression and feedback. A dev tool being functional does not mean it is a fun gameplay feature.

## 7. Art and asset production pipeline

Retain the current manifest/style bible/compiler workflow, raw/QA separation, sheet slicing, chroma-key despill, palette harmonisation, Sobel normals, emission masks, CanvasTexture output and dynamic lighting. Existing command examples:

```bash
python3 tools/art_pipeline/compile_assets.py --print-prompt <asset_id>
python3 tools/art_pipeline/compile_assets.py --id <asset_id>
python3 tools/art_pipeline/compile_assets.py
```

Extend the pipeline so art is spatially usable and interactive: consistent modular footprints, stable semantic IDs, placement anchors, interaction hit areas, typed port anchors, equipment layers, component close-ups, state variants (off, operating, degraded, faulted, repaired), accessible icons and overlays. Distinguish decorative baked room art from simulation-owned equipment and connectors. Reuse existing style references and preserve art generation budgets. Investigate previews of equipment against multiple room backdrops and live lighting conditions, automated checks for dimensions, references, missing maps, alpha edges, invalid anchors and visual QA contact sheets. Keep generated textures and data outputs reproducible where possible. No wholesale re-art before the slice proves the required representation.

Define an AI-assisted asset workflow: register definition, produce style-locked prompt, generate raw art, compile, validate, inspect QA, preview in Godot, wire anchors/ports, run scenario tests. Provide structured input/output and documentation so an agent can create assets without editing unrelated code. Use existing art where adequate. Audio feedback is a potential later improvement subject to explicit approval of the current zero-audio guardrail.

## 8. Emergent gameplay and tactile interaction

Replace administrative work as the primary loop with observable problems and actions. The world should produce real faults, shortages, congestion and social consequences. Reports, tickets and alerts become representations of those events, not their substitutes. Preserve authored tutorial, campaign and political events where they add pacing and meaning. Avoid random incident spam and repetitive manual repair loops.

Example flow: a breaker or generator component degrades; power delivery drops; a connected scrubber loses capacity; air quality falls; inhabitants and workers react; a sensor reports incomplete evidence; a repair job requires a part and a porter; departments compete for resources; the player chooses a response; the world visibly recovers or deteriorates. Give each event a causal ID or equivalent provenance that links the original state, measurements, derived effects, jobs and reports. Avoid duplicate incident creation; define deduplication, prioritisation, escalation and resolution conditions. Allow intentional misinformation without inventing physical faults.

Prototype tactile actions with actual consequences: tracing and reconnecting a network, opening a machine inspector, diagnosing a failed component using readings, safe isolation, selecting and replacing a compatible part, tuning or testing equipment, visually routing a delivery and allocating scarce inventory. Engineering and maintenance actions should change topology, equipment state or job execution; they must not simply finish an unrelated minigame and award arbitrary resource points. Include shortcuts, delegation and automation for mastered routine tasks. Time, travel, labour and material constraints remain meaningful even when a player performs a close-up interaction.

For IT, make the world the interaction surface: select an offline device or cable, trace dependencies, compare sensor history and observations, restore an authorised data link, choose what to disclose, and observe how other departments respond. Keep the desk for reports and signed institutional consequences, not as the mandatory starting point for every action.

For each proposed mechanic document decision, skill, feedback, consequence, repeatability, accessibility, cost of implementation and why it is enjoyable. Establish qualitative playtest criteria (readability, tension, satisfaction, variety) in addition to automated correctness. Do not equate more menus, more metrics or more clicks with depth.

## 9. Architect, builder and player-authored silo seeds

Long-term I want to design my own silo, place departments, rooms and machines, lay out utility networks, initialise population/resources/governance, and run it at accelerated time to see whether it survives. I want to save/share the configuration and enter that same world as a department head, experiencing the consequences of its design.

Distinguish three persistent concepts: **blueprint** (structure, templates and topology), **scenario/seed** (initial state, rules and deterministic generation inputs), and **save snapshot** (actual evolved runtime state, RNG state, clock, jobs, observations and institutional history). A seed alone cannot reproduce arbitrary manually authored layout changes; include blueprint/version/content identity. Evaluate whether to allow role switching during a run versus starting an alternate run from the same snapshot, and prevent knowledge leakage or accidental state reset. Support an autonomous AI-controlled world with no player intervention. Start with validated manual placement and deterministic reloading; procedural generation, sharing, long-term civilisation evolution and unrestricted player-facing construction are subsequent milestones.

## 10. First vertical slice: prove the pivot before scaling

Proposed testbed: a small authored silo or isolated canonical subsystem with generator, switch/breaker, scrubber/fan, residential room, maintenance workshop, supply storage, IT sensor/server and connected walkable routes. Reuse existing art and canonical rooms where feasible. Use a minimal representative population before testing existing full-scale SILO-09.

The smallest end-to-end chain should demonstrate:

1. A developer uses visual placement to add/inspect equipment and connect power ports, saves and validates a blueprint, and runs it without manually patching source code.
2. A deterministic wear/fault condition causes an actual loss of delivered power; ventilation output and a visible local air-quality metric deteriorate as derived consequences.
3. The IT perspective observes incomplete sensor evidence, traces a link or investigates the physical location, and chooses an honest or manipulated report. IT cannot directly fix the mechanical fault.
4. The Engineering/Maintenance perspective sees a different, legitimate diagnostic view, isolates or reroutes supply and assigns or carries out one tactile component repair. A required part moves from inventory via a worker/porter or equivalent explicitly modelled job.
5. The repaired component changes authoritative state and the network recovers. Visual lighting, machine FX and metrics follow actual state. Reports and historical records retain consequences, including any deception.
6. AI controls the non-player departments. Replay the same seed with a different intervention and compare outcomes. Run a no-player baseline and confirm plausible autonomous response or failure.
7. Save/load restores topology, equipment, job state, RNG, clock and role-specific information; rerun deterministic fixtures and regression/UAT checks.

**Human playtest gate:** a 10–15 minute session should allow the player to discover a problem by looking at the world, interact with an equipment/network tool, make a meaningful trade-off and see the outcome without reading a wall of tickets. Play both roles on the same starting scenario. Ask whether the interaction is satisfying and whether it would be worth repeating. Record actual feedback, not presumed approval. If it is not fun, iterate the loop before expanding the engine.

**Technical gate:** blueprint round-trip equivalence, invalid topology rejected, deterministic fault and recovery, resource conservation appropriate to the chosen abstraction, no double-counted power, role permission denial, observation/truth separation, no repair without required inputs, no duplicate jobs/incidents, snapshot fidelity, consistent outcomes across render FPS and speed settings, preserved baseline tests or explicitly justified migrations, measured full-scale performance and desktop/touch smoke checks. Define numeric tolerances and target hardware after measuring the baseline.

## 11. Proposed dependency-aware development roadmap

This is a candidate ordering, not approved sprint numbering. Do not complete a giant simulation engine and then start gameplay. Develop the smallest tool, underlying system and playable interaction together in each increment.

| Phase | Deliverable | Exit condition |
|---|---|---|
| P0 — Pivot review | Correct baseline, preserve legacy, reconcile GDD/ADRs, audit systems, agree vertical slice and risks | Owner approves design and branch approach; baseline runs and results are recorded |
| P1 — Authoring + physical prototype | One reusable layout/equipment schema, placement/inspection, minimal power graph, tiny playable fault/restore loop | Create or modify the testbed visually, validate/export, observe real power failure and recovery |
| P2 — Distinct roles | Role commands/knowledge, IT world interaction and tactile Engineering/Maintenance prototype | Same incident offers two genuinely different playable solutions; human gate passes |
| P3 — Logistics + persistence | Part inventory, jobs, physical transport, autonomous departmental response, versioned blueprint/snapshot and headless replay | Required parts/workers matter; AI can respond; save and replay succeed |
| P4 — Authoring and art maturity | Equipment catalogue, preview, additional templates, network validation, scenario tools and agent-friendly workflow | A new room/equipment scenario can be authored with minimal or no bespoke code |
| P5 — Sandbox / Architect | Blueprint creation, validation, initial conditions, accelerated observation and entry into a playable role | Author a world, run it, save it and enter the same world as a role without losing state |
| P6 — Depth and expansion | Water/air/heat, production, additional departments, institutional campaigns, upgrades and progression | Each addition proves distinct gameplay, performance and regression gates before next scope |
| Continuous | Determinism, profiling, UI/touch accessibility, artwork QA, documentation, playable releases and legacy compatibility | Every increment is usable and independently verified; no long invisible backend-only sprint |

Review Sprint 9 hardening and Sprint 10 tutorial work for necessary dependencies rather than discarding them or blindly continuing the old roadmap. Propose a small parallel hardening effort only where needed by the vertical slice. Preserve human playtest approval gates.

## 12. AI-assisted development and validation workflow

A human and an AI agent should be able to perform equivalent authoring operations through the same validated services. Investigate a structured CLI/headless interface for creating/updating blueprints, registering definitions, placing equipment, connecting ports, validating, simulating, exporting diagnostics and capturing a visual preview. Use a versioned schema, documented command contract, stable IDs and useful errors. Do not require the agent to guess scene tree paths or alter handwritten scenes for routine content creation. Do not expose developer commands in normal campaign UI. Provide example fixtures, reproducible invocations and clear test outputs. Propose actual executable command signatures only after repository audit; do not claim proposed commands already exist.

Current documented test commands to revalidate against the selected checkout:

```bash
godot --headless --import --quit
godot --headless -s tools/test_runner.gd
```

Inspect `tools/uat_runner.gd` for its correct invocation and supported scenarios before running it. Capture baseline results, test counts and performance context. Keep simulation logic free of SceneTree dependencies, use seeded randomness, avoid per-citizen scene nodes, avoid magic balance constants and limit unnecessary large scripts. Automated tests cannot replace a human gameplay test. For every approved implementation phase, include tests, a runnable build, change summary, precise reproduction steps, screenshot/visual QA where relevant and a concise human playtest checklist.

## 13. Required initial audit and deliverables

Before implementation, produce the following, grounded in actual file paths and observed behaviour:

1. **Baseline and branch report:** current checkout, dirty state, commit graph, release/tag relationship, recommended safe pivot branch/worktree and rollback plan. Do not touch unrelated work.
2. **Capability inventory:** implemented vs partial vs planned; existing tests; which functions actually implement resource flows, jobs, recurring incident generation, observation, permissions and save/load; candidate reusable systems, gaps and technical debt. Identify hardcoded layout, department and campaign assumptions.
3. **Game design proposal:** revised product thesis, core pillars, role comparison, gameplay loops, interaction model, progression, authority, sandbox modes, time model and non-goals. Evaluate fun first. Preserve original lore and signature Shadow gameplay.
4. **Technical design:** minimum simulation abstractions, data/state ownership, command/knowledge/event boundaries, persistence/migration, determinism and performance approach. Compare incremental migration against a rewrite and explicitly reject unnecessary complexity.
5. **Tooling proposal:** Godot editor/runtime authoring approach, minimum interfaces, layout/network/equipment schema, validation, undo/redo, debugging and headless parity; identify what already exists to reuse.
6. **Art pipeline proposal:** extend the current compiler and style bible with modular semantic assets, equipment interaction, anchors and previews; art scope and budget for the slice.
7. **Vertical slice specification:** scenario, two role loops, implementation order, test cases, acceptance criteria, human playtest gate and out-of-scope features.
8. **Roadmap and backlog:** dependency-aware increments, effort/uncertainty estimates, technical and gameplay risks, migration steps, milestone deliverables and owner approval gates.
9. **Documentation changes:** propose edits to the existing source of truth, preserving historical decisions and approved results. Do not generate many overlapping contradictory documents.
10. **Decision register:** unresolved decisions and recommended defaults with rationale, especially time compression, role control, simulation fidelity, baseline branch, scope of builder mode, canonical layout flexibility and how to preserve Android usability.

Read the existing `docs/GDD.md`, `docs/ROADMAP.md`, `docs/CURRENT_SPRINT.md`, `docs/DECISIONS.md`, `docs/ART_PIPELINE.md`, `docs/ONBOARDING_LESSONS.md`, `docs/BOOTSTRAP_PROMPT.md`, `README.md` and `AGENTS.md`. Propose changes to GDD, roadmap, active sprint, guardrails, bootstrap prompt, ADRs and art docs in their existing structure. Introduce dedicated simulation/tooling specifications only if necessary and link them from the canonical docs. Mark existing, accepted, proposed, experimental, deferred and superseded decisions distinctly. Keep historical Sprint 0–8 records intact. Ask for approval on the plan before editing the authoritative design or commencing major code changes. A report and draft documentation changes may be prepared without committing them.

## 14. Non-negotiable guardrails

- Preserve repository history, existing playable build, assets and regression coverage. No destructive refactor or force push.
- Do not assume the default branch is the right baseline or ignore unpushed work.
- Do not repeat v1's invisible backend-first failure. Do not build six departments, full fluid simulation, a giant editor or procedural generation before proving one playable chain.
- No disconnected web dashboard or permanent developer wireframe as a substitute for a visually satisfying Godot game. Temporary debug overlays are legitimate tools.
- No universal god cursor in departmental play. No hidden role-knowledge leakage; no direct UI mutation of simulation truth.
- Do not equate a developer editor with enjoyable player gameplay. Reuse capabilities while designing distinct role interactions.
- No unnecessary scientific fidelity, monolithic architecture rewrite or duplicated resource authority.
- Respect the canonical zero-lift rule, existing visual style, art budget, touch accessibility and original lore unless an explicit ADR revision is approved.
- Challenge my ideas where a simpler approach gives better gameplay or lower iteration cost. State assumptions, unknowns, blockers and trade-offs.
- Every approved phase must leave a playable, testable and inspectable build, with a human playtest gate before progressing.

## 15. What success looks like

I can visually author a silo, place equipment and connect it, press run, observe a living autonomous world, identify a real problem, enter the world as IT or another department head, interact with the problem using that role's own tools, and see meaningful physical and political consequences. I can return to authoring, improve the design, run another seed and discover different outcomes.

The world produces the problems. The departments provide different ways to experience and solve them. The tools make the world practical to create and test. The game is rewarding to play, not merely impressive to observe.

**Begin now with the repository audit and strategic design proposal. Present findings, recommended architecture, proposed documentation changes, branch/migration strategy and the smallest playable proof of concept before substantial implementation.**

---

## Appendix A — Remote review source references

Reviewed default branch tree and later branch trees, selected source and documentation. Sprint 8 commit-pinned references below are intended as a starting point for the agent's own local audit, not proof of runtime behaviour.

- [Repository and branches](https://github.com/flaxos/silo_v2/branches)
- [Sprint 8 baseline candidate](https://github.com/flaxos/silo_v2/tree/19c706907c87397a5a12e63a0280ccecf5255633)
- [Sprint 8 tracker](https://github.com/flaxos/silo_v2/blob/19c706907c87397a5a12e63a0280ccecf5255633/docs/CURRENT_SPRINT.md)
- [WorldState](https://github.com/flaxos/silo_v2/blob/19c706907c87397a5a12e63a0280ccecf5255633/src/sim/core/world_state.gd)
- [HabitatSim](https://github.com/flaxos/silo_v2/blob/19c706907c87397a5a12e63a0280ccecf5255633/src/sim/world/habitat_sim.gd)
- [ITOperations](https://github.com/flaxos/silo_v2/blob/19c706907c87397a5a12e63a0280ccecf5255633/src/sim/ops/it_operations.gd)
- [DepartmentHeads](https://github.com/flaxos/silo_v2/blob/19c706907c87397a5a12e63a0280ccecf5255633/src/sim/people/department_heads.gd)
- [Tactical HUD](https://github.com/flaxos/silo_v2/blob/19c706907c87397a5a12e63a0280ccecf5255633/src/ui/tactical_hud.gd)
- [Onboarding lessons](https://github.com/flaxos/silo_v2/blob/19c706907c87397a5a12e63a0280ccecf5255633/docs/ONBOARDING_LESSONS.md)
- [Original GDD](https://github.com/flaxos/silo_v2/blob/f733e2c54ec12552efa7c84de621a378a7608674/docs/GDD.md)
- [Original ADRs](https://github.com/flaxos/silo_v2/blob/f733e2c54ec12552efa7c84de621a378a7608674/docs/DECISIONS.md)
- [Original agent guardrails](https://github.com/flaxos/silo_v2/blob/f733e2c54ec12552efa7c84de621a378a7608674/AGENTS.md)
- [Layout](https://github.com/flaxos/silo_v2/blob/f733e2c54ec12552efa7c84de621a378a7608674/data/silo_layout.json)
- [Spine geometry](https://github.com/flaxos/silo_v2/blob/f733e2c54ec12552efa7c84de621a378a7608674/src/game/spine_shaft_view.gd)
- [Art pipeline](https://github.com/flaxos/silo_v2/blob/f733e2c54ec12552efa7c84de621a378a7608674/docs/ART_PIPELINE.md)
- [Art compiler](https://github.com/flaxos/silo_v2/blob/f733e2c54ec12552efa7c84de621a378a7608674/tools/art_pipeline/compile_assets.py)

**Review limitations:** remote source and documentation review only; no local checkout, commit ancestry confirmation, independent execution of Godot, rendered playtest, or examination of unpushed work. Several later files were inspected by declarations and selected excerpts rather than exhaustive line-by-line review. Branch selection, proposed abstractions, departmental structure, roadmap, and vertical slice are recommendations to validate, not approved implementation decisions. No repository files were modified by this review.
