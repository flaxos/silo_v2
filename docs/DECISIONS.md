# DECISIONS.md — Architecture Decision Records (ADRs)

Non-trivial architectural and technical decisions for `silo_v2`. Every ADR captures context, decision, and trade-offs so future sessions preserve design intent without rediscovering v1 traps.

---

## ADR-001: Watch Cycles Time Model (1 Cycle = 1 Compressed Silo Month)
- **Date:** Sprint 0
- **Status:** Accepted
- **Context:** `silo_v2` blends *Frostpunk*-style crisis tension with multi-generational **Shadow succession** (grooming an IT Shadow and playing as them when you die or retire). At v1's 10-minute-tick real-day pacing (~45 real minutes per year), players rarely lived long enough to experience generational succession.
- **Decision:** Base simulation time on **Watch Cycles**, where `1 Cycle = 1 compressed Silo Month` (`12 Cycles = 1 Silo Year`, default `100.0` sim seconds per Cycle at `1×` speed, with `Pause`, `0.5×`, `1×`, `2×`, and `4×` speed multipliers). Each Cycle sweeps `phase` from `0.0` to `1.0` to drive an atmospheric Work Shift → Evening Rush → Night Maintenance lighting rhythm.
- **Consequences:** A 30-Cycle First Watch campaign spans 2.5 Silo Years (~50 real minutes at `1×`, faster at `2×`/`4×`), while Endless Mode flows organically across decades and multiple Shadow generations.

## ADR-002: Thin People, Thick Rooms, Emergent Heroes (`DwellerStore`)
- **Date:** Sprint 0
- **Status:** Accepted
- **Context:** v1 simulated 1,200 full OOP `Person` objects with Mendelian ABO/Rh genetics, bilateral romance graphs, and SEIR contact tracing, costing ~12–32 ms per tick and 22 sprints of invisible backend work.
- **Decision:** Store all 500–1,200 persistent citizens in flat, cache-friendly Structure-of-Arrays (`DwellerStore`, ~12–16 lightweight fields per dweller, target `< 1 ms` per tick). Keep infrastructure causality at `<= 4` links. Promote aggrieved/notable dwellers organically into ~15–25 named Hero/Agitator/Shadow figures.
- **Consequences:** Full population persistence (searchable in IT terminals, real badge logs, rumor spread, informant recruitment) with minimal CPU overhead and zero biological/sociological bloat.

## ADR-003: Single-Draw-Call Crowd Rendering via `MultiMeshInstance2D`
- **Date:** Sprint 0
- **Status:** Accepted
- **Context:** Instantiating 500–1,200 individual Godot `Node2D`/`Sprite2D` citizen nodes degrades frame time and clutters the scene tree.
- **Decision:** Render all commuting and room-dwelling citizens via batched `MultiMeshInstance2D` instances updated from `WorldState` snapshots, with per-instance custom color/data encoding department jumpsuit color and state tells.
- **Consequences:** Smooth 60–120+ FPS at full 1,200-dweller scale while reserving scene tree nodes strictly for rooms, lights, props, and interactive UI.

## ADR-004: Style-A `1024×576` Orthographic Grid & Automated Normal/Emission Pipeline
- **Date:** Sprint 0
- **Status:** Accepted
- **Context:** Raw AI images from Antigravity's `image-generator` render natively at `1376×768` (16:9). Cropping to `1024×512` (2:1) clipped top/bottom bulkheads slightly. Flat PNG rooms also lack depth under dynamic lights.
- **Decision:** Lock standard room bays to `1024×576` (`16×9` 64px tiles) and central Spine segments to `512×576` (`8×9` tiles) for zero vertical crop and exact modular stacking. Compile every raw asset via `tools/art_pipeline/compile_assets.py` into Style-Bible-harmonized diffuse PNGs, multi-scale Sobel Normal Maps (`_n.png`), self-lit Emission Masks (`_e.png`), and Godot 4 `CanvasTexture` (`.tres`) resources. Wire rooms with `CanvasModulate` + `PointLight2D` + unshaded additive emission overlays.
- **Consequences:** Every room and prop responds volumetrically to live `PointLight2D` lamps, flickers dramatically during brownouts, and retains glowing CRT/emergency LEDs during blackouts while keeping total AI image quota under strict sprint caps.

## ADR-005: Pragmatic CommandBus + WorldState Separation
- **Date:** Sprint 0
- **Status:** Accepted
- **Context:** UI mutating simulation state directly breaks determinism and save/load; conversely, v1 created 15+ boilerplate read-model adapter scripts that slowed iteration.
- **Decision:** `src/sim/` remains 100% SceneTree-independent and owns `WorldState`, `SimClock`, `SeededRandom`, and `CommandBus`. Scenes in `src/game/` and `src/ui/` read `WorldState` directly via clean read methods and submit every mutation as a typed command via `WorldState.enqueue_command(type, payload)`.
- **Consequences:** Deterministic, headlessly testable simulation with minimal boilerplate.

## ADR-006: Chroma-Excess Despill, Auto-Gutter Slicing & `art/.gdignore`
- **Date:** Sprint 0
- **Status:** Accepted
- **Context:** Image generation outputs `.jpg` sheets, introducing subtle JPEG magenta fringe around `#FF00FF` chroma-keyed prop silhouettes and slight vertical offset variance across `3×2` prop rows (causing rigid `H/2` slicing to clip tall props). Importing `art/raw/` and `art/qa/` into Godot also cluttered the project with unneeded `.import` sidecars.
- **Decision:** Upgraded `tools/art_pipeline/compile_assets.py` to key `#FF00FF` via magenta chroma-excess (`min(R, B) - G`) with global magenta spill suppression (preserving pure crimson lights, copper, amber, and steel), auto-detect empty gutter splits (`find_grid_splits`) for `prop_sheet`, support `cell_inset_px` for `portrait_sheet`, and placed `art/.gdignore` so Godot imports only compiled production textures in `assets/`.
- **Consequences:** Crisp transparent prop cutouts (including open wire-mesh elevator grilles) with zero pink halos, zero clipped sprites, and fast warning-free Godot imports.

## ADR-007: Monumental Double-Helix Spine (`768×576`) & Zero Lifts (Porter Logistics)
- **Date:** Sprint 0 (Human Playtest Revision)
- **Status:** Accepted
- **Context:** During Sprint 0 playtest review, the initial `512×576` Spine with a single stair flight and a mechanical freight lift broke core subterranean lore and felt too narrow for convincing architectural depth.
- **Decision:** Expanded the central Spine segment to `768×576` (`12×9` tiles) featuring massive intertwined double-helix spiral staircases, generous cantilevered left/right tier landing platforms, and deep curved cylindrical cavern walls receding into shadow. Permanently banned elevators and goods lifts from the Silo; all vertical goods, parts, rations, and physical messages are carried on foot by **Porters** (implemented in Sprint 1+).
- **Consequences:** Dramatic architectural depth at the center of the cutaway, authentic vertical friction that makes IT's instant digital network uniquely dominant, and richer Porter-dispatch / landing-checkpoint Shadow-Ops gameplay.

## ADR-008: Hybrid Seamless Chasm + Continuous Parametric Double-Helix Spine & 10-Level Multi-Bay Blueprint
- **Date:** Sprint 0 (Human Playtest Revision 2)
- **Status:** Accepted
- **Context:** Tiling an AI-painted spiral staircase PNG vertically created visual seam breaks where stair flights didn't connect across floors and placed landings mid-wall instead of flush with room floors. Additionally, a uniform 2-room-per-floor layout felt too much like a flat grid and lacked local tier neighborhoods (living + eating + working near home) and iconic multi-story specialty rooms.
- **Decision:**
  1. Split The Spine into a **seamless vertically-tileable painted cylindrical chasm backdrop** (`spine_chasm_backdrop`, brightness-equalized & edge-crossfaded) behind a **mathematically continuous 3D-projected Double-Helix staircase & broad floor-aligned cantilevered landings** (`SpineShaftView`), exposing exact `sample_helix_point()` / `get_landing_span()` walkable coordinates for Sprint 1 `MultiMesh2D` dwellers & Porters.
  2. Upgraded `data/silo_layout.json`, `WorldState`, `RoomBayView`, and `SiloStage` to a flexible multi-bay, multi-story **10-Level Stratified Blueprint (31 rooms)** featuring inner/outer neighborhood bays (local housing + canteens + workplaces per stratum), staggered 2-story specialty bays (Hydroponics Agro-Farm Atrium, Water Reservoir Tanks), Security Jail, Crown Cafeteria w/ Topside Viewscreen, tucked-away Legacy Vault Annex, and a colossal bottom **Main Generator Cavern**.
- **Consequences:** Zero Spine seams, exact physical walkability from room floor → landing → front/back helix flights, and unmistakably authentic subterranean Silo scale and zoning before Sprint 1 builds population simulation on top of the map.

## ADR-009: Flat SoA `DwellerStore`, 4-Batch Front/Back `MultiMesh2D` Spine Sorting & Non-Cyclic Command Handlers
- **Date:** Sprint 1
- **Status:** Accepted
- **Context:** Sprint 1 introduces 800–1,000 persistent dwellers & pack-carrying Porters traversing rooms, side-on doorways, the Rear Circular Gallery, and the 3D-projected Double-Helix Spine while keeping simulation ticks fast and memory leak-free.
- **Decision:**
  1. Implemented `DwellerStore` using hoisted flat `Packed*Array` columns (`1.73 ms` full `WorldState.step()` average at 1,000 dwellers in headless GDScript — >6× faster than v1).
  2. Split `CrowdRenderer` into 4 `MultiMeshInstance2D` batches (`BackCitizens`, `BackPorters` at global `z = 3` behind Spine truss core `z = 4`; `FrontCitizens`, `FrontPorters` at global `z = 7` in front of rooms, landings & front stairs) with `z_as_relative = false` so citizens genuinely wrap behind the central column on back stair flights and when crossing the Rear Circular Gallery.
  3. Registered named method Callables (not closures capturing `self`) on `CommandBus` with explicit `WorldState.dispose()` cleanup, eliminating RefCounted exit leaks cleanly.
- **Consequences:** Smooth 60+ FPS rendering of 800–1,000 animated dwellers & Porters with authentic 3D Spine occlusion, bit-exact deterministic replay, and zero ObjectDB leaks.

## ADR-010: Real-Population Linked Shadows/Informants/Agitators & Conflict-Free Tab Hotkeys
- **Date:** Sprint 2
- **Status:** Accepted
- **Context:** Sprint 2 introduces IT Shadows, Rival Department Head Shadows, Covert Informants, and Emergent Agitators/Whistleblowers. Spawning detached synthetic NPCs for these roles would break the "Thin People, Emergent Heroes" contract and detach politics from the visible 800-dweller cutaway.
- **Decision:**
  1. Extended `DwellerStore` with four 1-byte `PackedByteArray` columns (`tech_skill`, `discretion`, `ambition`, `role_flags`), keeping full 1,000-dweller ticks at `~1.56 ms`. Every IT Shadow, Rival Shadow candidate, Informant, and Emergent Agitator/Whistleblower is a real indexed citizen physically commuting on the cutaway and highlighted via `CrowdRenderer` tinting and diamond markers in zero extra citizen SceneTree nodes.
  2. Split the new `SHADOW` and `NET` console tabs into modular `ShadowTabView` and `NetworkTabView` controls to prevent `InspectorPanel` from becoming a monolithic god script.
  3. Bound the Shadow tab hotkey to `U` (`I / O / U / N / H`) instead of `S` so `WASD` camera panning in `CutawayCamera` remains completely unobstructed.
- **Consequences:** Seamless zoom-to-citizen inspection from any candidate, informant, or agitator card; authentic multi-generational succession where you literally step into a groomed citizen's shoes; and clean modular UI architecture.

## ADR-011: Upright `MultiMesh2D` QuadMesh Orientation, Universal Helper Tooltips & Guided Missions (UAT-as-Tutorial)
- **Date:** Sprint 2 (Human Playtest Revision)
- **Status:** Accepted
- **Context:** During Sprint 2 human desktop UAT, two high-impact UX findings surfaced: (1) Godot 4 `QuadMesh` inside `MultiMeshInstance2D` maps UV `v=0` to `+Y` (screen bottom) and `v=1` to `-Y` (screen top), rendering procedurally drawn dweller silhouettes upside down; and (2) while the underlying simulation depth landed well, players need immediate self-explanatory hover tooltips and a clean, non-bloated way to learn multi-step mechanics natively without reading external checklists.
- **Decision:**
  1. Vertically flip generated silhouette images (`img.flip_y()`) in `CrowdRenderer._build_silhouette_texture()` and unify Porter/Citizen sprite heights (`46px`) so all 800–1,200 dwellers stand feet-first flush on painted room floors, locked by a regression pixel test in `test_stage_smoke.gd`.
  2. Apply a styled dark-industrial `TooltipPanel` theme on `TacticalHUD` and mandate concise helper `tooltip_text` on every interactive button, tab, pressure gauge, and resource chip (`MOUSE_FILTER_PASS` on HUD labels), plus subtle tab attention badges (`SHADOW*`, `SHADOW✓`, `NET(N!)`).
  3. Planned a skippable **Guided Watch Missions** track in Sprint 10 (supported by Sprint 7 progressive disclosure) that turns core UAT scenarios directly into playable hands-on tutorial missions — teaching deep mechanics natively without dumbing down the sim or over-complicating the UI.
- **Consequences:** Crisp right-side-up crowd visuals, self-documenting HUD controls at hover, and a clear onboarding roadmap for release readiness.

## ADR-012: Systemic Action-Triggered Smoke & Mirrors Chains & 85% Security Raid Escalation Window
- **Date:** Sprint 3
- **Status:** Accepted
- **Context:** Sprint 3 requires multi-step Smoke & Mirrors manipulation chains, a dedicated Legacy Vault Blackmail & Contraband Relic system, Topside Feed dilemmas, and a Security Raid escalation when IT Suspicion breaches 85%. Implementing event chains as passive multiple-choice modal popups would disconnect manipulation from the live cutaway.
- **Decision:**
  1. Built `VaultAndCrises` (`src/sim/ops/vault_and_crises.gd`) driven by `data/event_chains.json` so multi-step chains emerge directly from real player actions across cutaway rooms and the Legacy Vault (`Wiretap Room → Uncover Dossier → Leak` = *Scapegoat Cascade*; `Strike/High-Grievance Room → Fake Hazard Alarm` = *Phantom Leak*; `Plant Contraband Relic → Coerce/Leak` = *Contraband Frame-Up*), awarding a tangible `Smoke Cover` window (2× Suspicion decay).
  2. Added an interactive **85% → 100% IT-Core Security Audit Raid** escalation window before `OUTCOME_PURGED`, giving players tactical crisis counterplay (coercing Security Chief Graves with a Vault dossier aborts the raid outright; sealing IT Core doors or faking a gas alarm stalls it by 65%; leaking a dossier slashes progress by 35%).
  3. Kept all cutaway crisis feedback (Wiretap blinking LEDs, Strike caution barricades, Riot cross-barricades, and agitated center crowd clustering) inside existing `RoomBayView` and `CrowdRenderer` draw paths with zero extra SceneTree nodes and zero AI art quota spent.
- **Consequences:** Multi-step covert plays feel tactile, readable, and directly linked to real cutaway state while keeping 1,000-dweller ticks under `2 ms`.

## ADR-013: Automated Live-Scene UAT Harness & Per-Sprint Signed Android APK Release Pipeline
- **Date:** Sprint 3 (Release Automation)
- **Status:** Accepted
- **Context:** To enable away-from-PC playtesting on Android devices and catch real UI/UX/state regressions before human UAT (such as the Raid door-seal instant-purge trap and upside-down `QuadMesh` silhouettes), unit tests alone are insufficient and manual Android exports slow down sprint handoffs.
- **Decision:**
  1. Added `tools/uat_runner.gd`, an automated end-to-end live-scene UAT harness that instantiates `silo_stage.tscn` and drives every sprint's player workflows through real HUD signals, tabs, modals, and `_process()` ticks, outputting a timestamped verification report (`builds/uat_report_<tag>.txt`).
  2. Configured Android Vulkan `mobile` rendering (`rendering_method.mobile="mobile"`, ETC2/ASTC VRAM compression, landscape orientation, touch mouse emulation, 1-finger drag pan + 2-finger pinch zoom in `CutawayCamera`) and `export_presets.cfg` excluding dev-only folders (`art/*, tests/*, builds/*, docs/*, tools/*`).
  3. Added `tools/release_sprint.sh` (and `.github/workflows/sprint-release-apk.yml`) to automate `import → test_runner → uat_runner → Godot Android APK export → apksigner/aapt2 verification → GitHub Release upload` with every sprint release.
- **Consequences:** Every sprint release automatically ships a verified, installable Android APK (`arm64-v8a` + `armeabi-v7a`) alongside a full automated UAT report on GitHub Releases.

## ADR-014: Dual-Duty Core Loop ("IT Day Job" vs. Shadowcraft) & Diegetic Non-Magic-Cursor UI Overhaul
- **Date:** Sprint 3 (Post-UAT GDD Revision)
- **Status:** Accepted
- **Context:** Sprint 3 UAT confirmed the shadowcraft loop (Shadows, Informants, Relics, Vault, Chains, Strikes/Raids) plays well, but surfaced two major gaps in core feel and immersion: (1) there is no demanding "normal IT Operations day job" competing for player Compute/attention, so actions lack the day-job-vs-covert-duty tension where neglecting normal responsibilities opens multiple opposing fronts; and (2) the prototype HUD currently relies on flat generic rectangles and direct map clicking ("magic god cursor") that feels synthetic/AI-built rather than a lore-authentic retro-industrial IT Core terminal mediated through real Silo cameras and cables.
- **Decision:**
  1. **GDD Redesign — Dual-Duty IT Operations (Scheduled for Sprint 5):** Introduce a crisp, non-bloated recurring **Routine IT Service Ticket Queue** (sensor calibrations, badge provisioning/renewals, terminal/relay syncs, legitimate department audit filings) sharing the same IT Compute and attention budget as Shadow-Ops. Each ticket supports *Honest Service* (builds cover & loyalty), *Silent Shadow Twist*, or *Neglect/Defer* — with sustained neglect opening simultaneous Engineering, Medical/Labor, and Council/Security opposing fronts.
  2. **Mediated Surveillance — Zero "Magic God Cursor" (Scheduled for Sprint 5):** Gate room telemetry, citizen tracking, and remote overrides behind real CCTV/sensor trunks and fiber health; blind spots show static/redacted readouts until repaired or staffed with a human Covert Informant.
  3. **Full Diegetic Lore-Authentic Terminal UI Overhaul (Scheduled for Sprints 7–8):** Replace prototype flat `StyleBoxFlat` panels with bespoke Style-A riveted brushed-steel terminal bezels, recessed phosphor CRT glass, punch-card/tape service tickets, tactile mechanical switches, authentic in-universe Silo IT terminology, and visible cable-signal dispatch feedback from `L03 IT Core` to target rooms.
- **Consequences:** Preserves tight 3–4 link causality (zero v1 over-sim bloat) while grounding every covert scheme inside the authentic tension and tactile feel of being the Silo's working Head of IT.

## ADR-015: Campaign Shadowcraft Discovery / Legacy Vault Decryption vs. Unlocked UAT/Sandbox Mode
- **Date:** Sprint 3 (Post-UAT Planning Addendum)
- **Status:** Accepted
- **Context:** Exposing every Shadow-Ops lever, Wiretap, Informant order, Rival Rigging control, Relic play, and Blackmail action simultaneously on Cycle 1 overwhelms new players in Campaign Mode and removes the sense of discovering forbidden IT capabilities inside the Legacy Vault. However, Automated UAT and sandbox playtesting still need immediate unrestricted access to all systems.
- **Decision:**
  1. Introduce a data-driven **Legacy Vault Protocol Discovery / Decryption** tree in **Sprint 4** ("First Watch" Campaign): players begin with baseline legitimate IT tools and progressively unlock/decrypt Shadowcraft tiers across Acts I–III using IT Compute, Shadow Vault study, or situational discovery (e.g., encountering a Contraband Relic or Crisis unlocks its corresponding Vault protocol).
  2. Support a clean mode flag (`unlock_all_protocols: bool`) that defaults to `false` in Campaign Mode and `true` in Automated UAT (`tools/uat_runner.gd`) and Sandbox/Endless freeplay presets.
- **Consequences:** Smooth progressive onboarding and reduced Cycle-1 UI complexity in Campaign Mode, deeper narrative purpose for the Legacy Vault and IT Shadow training, and zero slowdown for automated UAT or regression testing.

## ADR-016: Sprint 4 Campaign Director, Lossless 64-Bit RNG Save/Load & In-Place Generational Replacement
- **Date:** Sprint 4
- **Status:** Accepted
- **Context:** Reaching Feature Complete (Alpha 1.0) requires a paced 30-Cycle Campaign with 5 distinct endings, seamless Multi-Generational Endless Mode handoff, and reliable mid-crisis Save/Load that guarantees deterministic replay equivalence across Godot JSON serialization.
- **Decision:**
  1. **`CampaignDirector` (`src/sim/ops/campaign_director.gd`) Driven by `data/campaign_config.json`:** Escalates real simulation pressure via Act I–III wear and unrest multipliers plus organic Act transitions (Act II political divergence, Act III Deep machinery wear surge) without scripting artificial scripted failures. `campaign.step(self)` runs after the active habitat tick inside `WorldState.step()` so defeat outcomes (`OUTCOME_PURGED` / `OUTCOME_COLLAPSE`) always populate their post-mortem stats cleanly, while Victory separates *The Glass Silo* (`plays == 0`, minimal covert footprint, low suspicion), *The Unseen Hand* (Shadow plays/network with low suspicion), and *Iron Spine* (heavy overrides/high suspicion).
  2. **Lossless JSON `SaveManager` (`src/sim/core/save_manager.gd`):** Godot JSON parses all numbers as 64-bit IEEE-754 floats (only 53 bits of exact integer precision), which corrupts `RandomNumberGenerator.state` (`uint64`). `SaveManager` splits `rng.state` losslessly into `[state_lo, state_hi]` 32-bit integers and normalizes integer-keyed dictionaries (`informants`, `agitators`) back from JSON string keys on load, achieving bit-exact `WorldState.compute_state_signature()` parity 25+ ticks after mid-crisis reload.
  3. **In-Place Generational Population Replacement (`DwellerStore.age_one_year`):** Rather than resizing packed arrays or allocating new objects across multi-decade Endless play, retiring unflagged elders (`age >= 72`) are cleanly replaced in-place with young adults (`age 18–22`), preserving fixed `O(N)` flat-array performance (`~1.8 ms` per 1,000-dweller tick) and constant Silo population.
- **Consequences:** Complete replayable Alpha 1.0 loop (Campaign → Vault Decryption → 5 Endings → Endless Gen 2+ Handoff) with deterministic mid-crisis Save/Load and verified Android APK delivery (`v0.4.0-sprint4`).

## ADR-017: Sprint 4 Hardening (Purge Recovery, Atomic Save/Load, Fixed Timestep, Clean-Commit Release Gate) & Narrowed Sprint 5 Vertical Slice
- **Date:** Sprint 4 (Independent Code Review Hardening)
- **Status:** Accepted
- **Context:** An independent review of the Sprint 4 working tree uncovered four concrete correctness and process gaps beyond the existing assertions: (1) Emergency Purge Succession resumed `OUTCOME_ACTIVE` without clearing `campaign.ending_id`, making Cycle 30 Victory permanently unreachable; (2) `SaveManager` dropped `SimClock` calendar fields (`year`, `cycle_in_year`), mutated live `WorldState` before validating incomplete saves, and overwrote the sole save slot non-atomically; (3) variable render `delta` caused frame-rate/speed RNG divergence while a Cycle-1 shift-staffing power deficit caused premature Act I rebellions on passive and active fresh runs; and (4) `release_sprint.sh` permitted dirty-tree publishes and raced with a tag-triggered CI workflow using ephemeral debug signing keys. Strategically, declaring Sprint 4 "Alpha 1.0 Feature Complete" before the defining Dual-Duty IT Day Job + Mediated Surveillance loop exists risks building wide before validating the core trade-off.
- **Decision:**
  1. **Purge-Recovery State Reset:** Added `CampaignDirector.clear_ending_on_recovery()` invoked by `ShadowNetwork.execute_player_succession()` alongside unpausing `SimClock` so emergency recovery cleanly re-enables Cycle 30 Victory.
  2. **Atomic, Pre-Validated Save/Load + Complete Calendar:** Upgraded `SaveManager` to write atomically (`path.tmp` → rotate prior slot to `path.bak` → rename to `path`), serialize/restore the complete `SimClock` calendar (`year`, `cycle_in_year`, `cycles_per_year`, `seconds_per_cycle`, shift thresholds), include calendar fields in `WorldState.compute_state_signature()`, and run strict pre-apply `validate_snapshot()` checks on every section, all 25 packed array lengths, and room index bounds before mutating any live state.
  3. **Fixed-Timestep Determinism (`0.20 s` / 5 Hz + Frame Interpolation) & Fresh-Start Economy Calibration:** Added `WorldState.step_fixed()` consuming `real_delta * speed_multiplier` in exact `0.20 s` simulated increments (with smooth per-frame commuter interpolation in `CrowdRenderer`), guaranteeing bit-exact RNG & state parity across 30/60/120 FPS and `1x–4x` speeds. Calibrated `data/balance_config.json` 3-shift `staff_needed`, power headroom, Engineering repair cadence, and unresolved Topside grievance drift so passive seeds survive Act I cleanly then decay in Act II–III (`Dark Silo`), while active ordinary-command strategies reliably reach Cycle 30 Victory (*The Glass Silo* / *The Unseen Hand*).
  4. **Clean-Commit Single-Path Android Release Gate:** Hard-failed `./tools/release_sprint.sh --publish` on dirty working trees or mismatched tags, logged full Git commit SHA + APK SHA-256 + separate human sign-off notice into the UAT report, and removed automatic tag-push release clobbering from `.github/workflows/sprint-release-apk.yml` (requiring an explicit `ANDROID_KEYSTORE_BASE64` secret for any CI publish).
  5. **Sprint 4 Prototype Framing & Narrowed Sprint 5 Vertical Slice:** Re-framed Sprint 4 as the **First Watch Campaign Prototype** and narrowed Sprint 5 to **one playable IT incident** (*Drifting Deep Pump Sensor — Engineering Ticket #01*, CCTV verification & blind-spot redaction rules, Honest / Falsify / Defer choices, and one short Cycle-1 opening prompt) validated by a fresh player before expanding into broader logistics/counter-espionage systems.
- **Consequences:** Closes all P0/P1 Sprint 4 defects with empirical fresh-start and multi-FPS verification, guarantees upgrade-safe signed Android APKs matching clean Git commits 1:1, and front-loads real player validation of the core IT Day Job trade-off into Sprint 5.

## ADR-018: The Information-Mediation Design Litmus Test, Behavior-First Payoffs & "The Contested Spare-Parts Shipment" Vertical Slice
- **Date:** Sprint 4 (Gameplay Design Refinement)
- **Status:** Accepted
- **Context:** While tightening Sprint 4 and narrowing Sprint 5, gameplay design review identified five structural risks if the Dual-Duty and Surveillance systems are built naively: (1) Honest routine tickets turning into a mechanical "chore tax" if honesty has no genuine downside beyond Compute; (2) Shadowcraft collapsing into nudging three summary meters (*Habitat*, *Unrest*, *Suspicion*) instead of visibly altering departmental behavior; (3) CCTV blind spots obscuring cutaway orientation rather than creating specific investigative uncertainty; (4) a 30-cycle (~48-minute) campaign teaching patience before agency; and (5) Shadow succession acting as a clean reset button instead of inheriting predecessor baggage.
- **Decision:**
  1. **Adopt the Master Feature Litmus Test (`docs/GDD.md`):** Engineering decides what to repair, Deep Labor decides whether to keep working, and the Council decides what to tell the public — IT's leverage comes strictly from deciding **what each learns, when they learn it, and what evidence they can act on**.
  2. **Enforce Five Anti-Failure Design Guardrails:** Every routine filing must have a defensible case for both honesty and alteration before clicking; consequences must show *who acted differently and why* beyond meter changes; blind spots keep the cutaway readable while splitting evidence across **sensors** (what), **CCTV/badge logs** (who/when), and **Informants** (why); Vault decryption unlocks answers to problems the player already understands within the first 5 minutes; and Sprint 6 succession inherits institutional baggage (short-staffed crews, owed informant favors, predecessor-signed falsified reports).
  3. **Anchor Sprint 5 on One 5-Minute Vertical-Slice Incident (*"The Contested Spare-Parts Shipment"*):** One failing `L06` Deep Pump, one Engineering ticket, and one contested Spare-Parts shipment watched by Engineering, Deep Labor, and the Council — offering **File Honestly**, **Alter the Report**, or **Hold While Checking Evidence**, with visible 5-minute consequences (*who got the parts*, *what happened to water service*, *who trusts IT less*) tested against a fresh player before expanding into broader Sprint 5B systems.
- **Consequences:** Ensures every future Sprint 5–10 system reinforces SILO's unique institutional-thriller identity rather than generic resource/meter management, and establishes an objective player-disagreement validation gate before scaling up.

## ADR-019: Sprint 5 Mediated Evidence, Repair Holds & Signed IT Reports Audit Ledger
- **Date:** Sprint 5
- **Status:** Accepted
- **Context:** Implementing the narrowed Sprint 5 vertical slice (*"The Contested Spare-Parts Shipment"*) required two concrete structural guarantees inside the simulation: (1) Engineering's autonomous repair loop must not silently fix `L06` before the player chooses whether to verify, honestly report, alter, or hold the ticket; and (2) altered filings must leave a permanent institutional record carrying the signing Director's name and generation so Sprint 6 succession inherits auditable liabilities rather than resetting cleanly.
- **Decision:**
  1. **Added `ITOperations` (`src/sim/ops/it_operations.gd`) + `data/it_incidents.json`:** Keeps all Ticket #01 thresholds, compute costs, fallout timers, stakeholder stances, and behavioral directives purely data-driven (`<= 4` causal links, `0` SceneTree dependencies, full JSON `SaveManager` persistence).
  2. **Added Per-Room `repair_hold_cycles` in `HabitatSim`:** Autonomous Engineering repairs pause on any room awaiting IT verification (`repair_hold_cycles > 0.0`) or carrying a smoothed "nominal" report until the hold clears or fallout exposes the fault.
  3. **Split Evidence Channels & Readable Blind Spots:** `RoomBayView` keeps painted room bays, shift lighting, and crisis silhouettes orienting during CCTV outages while showing a non-destructive `"CCTV OFFLINE · SENSOR"` / `"HUMAN EYES · INF"` chip; `InspectorPanel` displays sensor trends and badge-swipe logs while redacting live wear/crowd rumors unless CCTV is repaired (`10 CMP`) or a Covert Informant is physically inside the room.
  4. **Introduced `signed_reports` Audit Ledger:** Both Honest and Altered filings record `id`, `cycle`, `generation`, `director_name`, `room_id`, `kind`, and `falsified` in `WorldState`, surfacing directly in `DeskTabView` and laying the deterministic foundation for Sprint 6 predecessor audits.
- **Consequences:** Delivers a crisp 5-minute playable information-mediation test inside the first two Watch Cycles of Campaign Mode without breaking S0–S4 regression parity (`227/227` unit tests, `47/47` live-scene UAT checks).

## ADR-020: Sprint 5 Game-UI Hierarchy, Semantic Status Palette, Side-by-Side Desk Comparison & Plain-Language Onboarding
- **Date:** Sprint 5 (Post-UAT UI/UX & Copy Redesign)
- **Status:** Accepted
- **Context:** Fresh-player UAT on the initial Sprint 5 prototype surfaced four usability barriers despite sound underlying simulation mechanics: (1) small fallback typography (`9–12px`) and flat text walls across HUD and console tabs made scanning difficult; (2) amber `CCTV OFFLINE` chips blended into `POWERED` labels and neutral prose, obscuring critical blind spots; (3) Ticket #01 filing trade-offs required hunting through hover tooltips and lacked clear distinction between room-level metrics (`L06`/`L09` wear), department loyalties (`HEADS`), and top-bar globals; and (4) Cycle-1 prompt and evidence copy assumed familiarity with `CCTV`, `Badge Logs`, and `Deep Word` without explaining what each channel verifies or why it matters.
- **Decision:**
  1. **Unified `SiloUITheme` (`src/ui/silo_ui_theme.gd`) & Bundled Open-Source Fonts (`assets/fonts/`):** Bundled `DejaVuSans` and `DejaVuSansMono` (Regular & Bold) with a strict `>= 12px` typography floor (`FS_META = 12`, `FS_BODY = 13`, `FS_CARD = 14`, `FS_H2 >= 14` section headers, `FS_TITLE = 17`), framed section headers with icons, and modular HUD/tab decomposition (`HUDOverlays`, `InspectTabView`, `OpsTabView`, `HeadsTabView`, `VaultTabView`, `ShadowTabView`, `NetworkTabView`, `DeskTabView`, all `< 450` lines) paired with a 2-row non-clipping `80px` top bar and `560px` console.
  2. **High-Contrast Semantic Status Palette & Red Cutaway `CCTV OFFLINE`:** Standardized semantic color tokens across UI and BBCode (`#FF4D4A` Critical/Offline/Redacted/Falsified, `#F2B449` Warning/Unverified/Drift, `#45D68A` Powered/Online/Verified/Nominal, `#4BC8D6` Informant/Intel/Compute, `#D6E2E8` Neutral Prose, `#8FA4B0` Muted Labels) and switched unshaded `RoomBayView` `CCTV OFFLINE · SENSOR` overlays to high-contrast crimson (`#FF3B36`) while preserving cyan `HUMAN EYES · INF` (`#4BC8D6`).
  3. **Side-by-Side 3-Column `DESK` Options & `2×2` Live Stat Provenance:** Presented `FILE HONESTLY`, `ALTER REPORT`, and `HOLD & STALL` as side-by-side cards inside an `HBoxContainer` with `CASE FOR`, `RISKS`, compute cost, and parts destination directly visible without hover reliance, accompanied by a `2×2` live provenance grid (`[ROOM L06]`, `[ROOM L09]`, `[TOP BAR · GLOBAL]`, `[DEPT · HEADS [H]]`).
  4. **Plain-Language Role Grounding & Evidence Explanations (`data/it_incidents.json`):** Rewrote the Cycle-1 opening prompt and Ticket #01 channel descriptions to introduce the `Head of IT` role, explain `CCTV`, `Badge Logs`, and `Deep Word` in plain language without altering simulation math, and documented takeaways in `docs/ONBOARDING_LESSONS.md`.
- **Consequences:** Immediate visual separation of critical blind spots, healthy systems, and narrative prose across the HUD, cutaway, and all 7 console tabs; zero hover-only decision traps on Ticket #01; and a reusable `SiloUITheme` + onboarding foundation for Sprint 7 UX/Lens work and Sprint 10 Guided Watch Missions.

## ADR-021: Sprint 5B Multi-Front Day Job, Spine Logistics Fatigue, Coupled Tier Breakers / Overclock & Rival Counter-Espionage
- **Date:** Sprint 5B
- **Status:** Accepted
- **Context:** With the Sprint 5 *"Contested Spare-Parts Shipment"* slice validated, First Watch needed ongoing tactical loops between Act I and Act III so IT ops, physical Spine traversal, power rationing, and covert suspicion create interlocking trade-offs without drifting into uninteractive meter-watching or unbeatable punishment spirals. Live simulation profiling also revealed that healthy Generation-1 generator staffing (`~9–11` of `12` workers in `l09_main_generator_cavern`) yields `~101–113 MW` against `108.55 MW` full-Silo demand, leaving insufficient MW margin unless sub-sector tier breakers shed shared sub-sector utility load alongside room bays.
- **Decision:**
  1. **Recurring Multi-Front Day-Job Tickets (`src/sim/ops/it_operations.gd`, `data/it_incidents.json`):** After Ticket #01 settles, recurring departmental tickets (`badge_ration_sync`, `council_compliance_audit`, `pump_sensor_recal`) spawn on `recurring_cadence_cycles: 2.6`. Neglecting `>= 2` departments builds `neglect_fronts` (`⚠ MULTI-FRONT OVERSIGHT PRESSURE`, `+1.6` Susp/Cycle & `+1.4` Unrest/Cycle) until cleared one front at a time by Honest filings; Altering buys short-term relief at permanent `signed_reports` audit liability.
  2. **Spine Congestion, Porter Fatigue & Zero-Suspicion `BIAS_REST` (`src/sim/people/dweller_store.gd`, `src/sim/world/habitat_sim.gd`, `src/sim/ops/shadow_ops.gd`):** Cross-floor dweller travel drives `spine_congestion_pct` and `porter_fatigue_pct`. Running biased hauls (`BIAS_A` Parts or `BIAS_B` Rations) accumulates fatigue; crossing `65%` throttles Porter delivery bonuses by `-35%`. Added 4th Porter mode `BIAS_REST` (`REST ROTATE`), explicitly exempt from both upfront `+2.5` and ongoing `+1.1/cycle` algorithmic-bias Suspicion.
  3. **Coupled Tier Load Shedding & IT Core Overclock (`src/sim/world/habitat_sim.gd`, `data/balance_config.json`):** Sub-sector tier breakers (`crown_nonessential`, `mid_hab`, `deep_dorms`) remove member room bay demand AND shed `mw_shed_per_tier: 6.5 MW` (shared HVAC/lighting load) at `4 CMP` (`+2%` initial Suspicion) plus ongoing target Head Loyalty drain — kept distinct from single-room Hard Override `breaker_cut` continuous Suspicion heat. Cutting 1–2 tiers raises grid surplus above `it_overclock.min_surplus_mw: 6.0 MW`, letting `CMD_TOGGLE_IT_OVERCLOCK` convert idle Silo headroom into `+35%` Compute regeneration while accelerating `l03_it_core` wear (`1.85x`) and adding `+1.8` Suspicion/Cycle.
  4. **Interactive Rival Counter-Espionage (`src/sim/ops/counter_espionage.gd`, `src/sim/core/save_manager.gd`):** Introduced two active defense loops: (a) **Signature Audit Probes** triggered on unaudited `falsified` `signed_reports` (`>= 32%` Suspicion) or high baseline suspicion (`>= 50%`), counterable in `DESK [T]` via `SCRUB` (`PROTO_SPOOF`), `DEFLECT` (`PROTO_WIRETAP`), or `ADMIT`; and (b) **Canary Wiretap Traps** escalating decoy exposure risk on active wiretaps when Suspicion `>= 55%`, with `CMD_CANCEL_WIRETAP` (`PULL WIRETAP SAFELY`, `2 CMP`) in `INSP [I]` to extract compromised taps before `+8.5%` trip fallout. Full state persists deterministically via `SaveManager` and `WorldState.compute_state_signature()`.
- **Consequences:** Creates a connected 4-system tactical loop (`DESK <-> OPS <-> Spine <-> INSP`) with deterministic `0` RNG violations, `2.255 ms` average tick cost across 1,000 dwellers, full `SaveManager` round-trip parity, and `277/277` headless + `59/59` live-scene UAT pass rates while maintaining Cycle-30 Campaign winnability for active play and failure on pure passive neglect.

## ADR-022: Sprint 6 Generational Memory (`DynastyPolitics`), Non-Reset Succession Baggage, Faction Coalitions & Scenario Presets
- **Date:** Sprint 6
- **Status:** Accepted
- **Context:** Feedback highlighted that multigenerational succession risked feeling like a consequence-free reset button if dropping personal IT Suspicion wiped away a predecessor's falsified filings, buried Vault dossiers, owed informant favors, and worn machinery. At the same time, multi-generational Endless play needed active political escalation (cross-department coalitions, heir disloyalty, double-agent informants) and configurable campaign difficulty/population/seed replayability without splitting `WorldState` determinism.
- **Decision:**
  1. **Isolated Generational Politics Engine (`src/sim/ops/dynasty_politics.gd`, `data/balance_config.json` `"sprint6"`):** Centralized all Sprint 6 tunables in `balance_config.json` and implemented `DynastyPolitics` (`<= 556` lines, zero SceneTree dependencies, routed strictly through `WorldState.rng`) plus 6 typed `CommandBus` handlers (`CMD_RESOLVE_COLD_CASE`, `CMD_RESOLVE_COALITION`, `CMD_MANAGE_SHADOW_LOYALTY`, `CMD_FULFILL_INFORMANT_FAVOR`, `CMD_AUDIT_INFORMANT`, `CMD_STING_MOLE`).
  2. **Non-Reset Succession Baggage & Resurfacing Cold Cases (`src/sim/people/shadow_network.gd`, `src/sim/ops/vault_and_crises.gd`, `src/ui/hud_overlays.gd`, `src/ui/desk_tab_view.gd`):** Vault dossier burials push to `buried_archive`; `execute_player_succession()` marks falsified `signed_reports` as `inherited`, builds an explicit `inherited_baggage` summary displayed in the Handover Modal, and in Generation 2+ resurfaces buried secrets and falsified signatures as timed `active_cold_case` crises (`DESK!`) resolvable via `RE-BURY` (`CASE_SUPPRESS`), `DISOWN` (`CASE_DISOWN`), or `OWN IT` (`CASE_OWN`).
  3. **Shadow Specialization Perks & Disloyalty / Defection (`src/sim/people/shadow_network.gd`, `src/ui/shadow_tab_view.gd`, `src/ui/inspector_panel.gd`):** Grooming an IT Shadow accrues task XP unlocking inheritable Director Perks (`ghost_archivist` `-25%` Vault/scrub costs, `field_handler` `-25%` informant ops & `-35%` mole flip rate, `systems_architect` `+12%` Compute regen & `-15%` IT Core wear). Alienated or idle high-ambition heirs build `betrayal_risk`, surfacing `SHAD!` at `>= 40%` (`REASSURE` or `PURGE SHADOW`) and defecting into emergent Whistleblower Agitators at `100%`.
  4. **Informant Favors, Security Moles & Department Coalitions (`src/ui/network_tab_view.gd`, `src/ui/heads_tab_view.gd`):** Informants periodically demand `owed_favor` (`PAY FAVOR`), doubling mole flip risk if ignored; Security-compromised moles passively leak Suspicion and halve `ORDER_COUNTER_RUMOR` relief until identified via `AUDIT (8C)` and purged with a `STING MOLE (14C)` disinfo play. Alienated/suspicious Heads form `ORDER_BLOC`, `DEEP_COMPACT`, or `CIVIC_FRONT` coalitions (`HEADS!`), countered via `BROKER`, `SPLINTER`, or `CONCEDE`.
  5. **Deterministic Difficulty, Population & Custom Seed Setup (`src/sim/core/world_state.gd`, `src/sim/core/save_manager.gd`, `src/ui/hud_overlays.gd`, `src/game/silo_stage.gd`):** Extended `MODE [M]` and `WorldState.load_configs()` with `archivist` / `director` / `puppetmaster` presets, `500` / `800` / `1200` dweller population targets, and explicit `scenario_seed` selection, persisted across `SaveManager` atomic snapshots and `compute_state_signature()`.
- **Consequences:** Converts succession from a soft reset into genuine multi-generational political drama while keeping `1,000`-dweller ticks at `2.203 ms`, `328/328` headless tests (incl. 30-cycle `Director` campaign winnability & bit-exact seed determinism), and `65/65` live-scene UAT checks green before Sprint 6 Human Playtest sign-off.

## ADR-023: Phase V Re-Sequencing — Sprint 7A Look/Feel, Android Touch & Brightness, Pictogram Icon Language & IT Systems Monitor
- **Date:** Sprint 6 -> Sprint 7 Planning
- **Status:** Accepted
- **Context:** Android device UAT on `v0.6.0-sprint6` exposed four structural presentation bottlenecks before adding further simulation mechanics: (1) `project.godot`'s `1600×900` desktop `canvas_items` layout renders `26–36px` buttons too small for comfortable thumb taps on phones; (2) `data/sim_config.json` ambient light values (`[0.11..0.24]` across shifts) make the cutaway too dark on mobile screens unless phone brightness is maxed; (3) the HUD relies heavily on text abbreviations (`PWR`, `H2O/AIR`, `RAT`, `CMP`, `SUSP`, `CYC`, `INF`, `FLASH`, `8C·2R`) instead of immediately readable pictogram icons paired with progressive onboarding; and (4) players lack a dedicated real-time **IT Systems Monitor** to drill into metric fluctuations, production/drain drivers, root causes, and system logs.
- **Decision:**
  1. **Freeze New Sim Mechanics & Split Sprint 7 into `7A` and `7B` (`docs/ROADMAP.md`, `docs/ONBOARDING_LESSONS.md`):**
     - **Sprint 7A (Look, Feel, Android Touch, Icons & IT Systems Monitor — NEXT):** Raise cutaway ambient floors + add an in-game Brightness/Contrast slider; add responsive touch scaling (`>= 48px` tap targets, collapsible mobile Console drawer, `100%–160%` UI Scale); replace unexplained HUD abbreviations with a curated **Pictogram Icon System** (`⚡ Power`, `💧 Water/Air`, `🥫 Rations`, `⚙️ Parts`, `🖥️ Compute`, `🛡️ Habitat`, `🔥 Unrest`, `👁️ Suspicion`, `🕒 Cycle`, `🕵️ Informants`, `👥 Pop`); ship the **IT Systems Monitor** deep-dive diagnostic panel (live sparklines, production vs. drain breakdown, root-cause `GO TO ROOM`, chronological log absorbing the Causality Timeline); and pull forward the core retro-industrial terminal bezel vibe from Sprint 8 so look and feel settle before more features land.
     - **Sprint 7B (Operational QoL & Progressive Disclosure):** Carries Strategic Cutaway Lenses (`1–6` + touch lens bar), `Ctrl+K` Search Palette, staged Campaign tab/icon **Progressive Disclosure** (preventing early-cycle overwhelm), Smart Auto-Pause, and named/rolling save slots.
     - **Sprint 8 (World Art & Cutaway Atmosphere):** Focuses cleanly on Art Pack 2 (`6–8` generations), reactive damage/brownout/lockdown particles & lights, cable pulses from `L03 IT Core`, atmospheric shaft haze, and crowd tells.
     - **Sprint 9 & Sprint 10:** Add Android mobile GPU/2D-lighting profiling to Sprint 9, and structure Sprint 10's Guided Tutorial Missions to introduce icons, currencies, and the IT Systems Monitor one concept at a time (`UAT-as-Tutorial`).
- **Consequences:** Establishes a disciplined "settle look, feel, lighting, touch ergonomics, icons, and telemetry clarity first" milestone in Sprint 7A without discarding any Phase I–IV simulation depth, directly addressing Android hardware UAT feedback before final visual polish and onboarding.

## ADR-024: Sprint 7A Procedural Pictogram Compiler, Mobile Ambient Calibration, Touch >=48px Layout & IT Systems Monitor
- **Date:** Sprint 7A
- **Status:** Accepted
- **Context:** Implementing ADR-023's Sprint 7A look/feel, Android touch, cutaway brightness, icon readability, and real-time telemetry goals required zero-bloat UI/render upgrades that preserve all existing Desktop `1600×900` ergonomics, simulation determinism, and headless test/UAT parity.
- **Decision:**
  1. **Procedural 4x-Supersampled Icon Pipeline (`tools/art_pipeline/generate_icons.py`, `assets/icons/icon_*.png`, `src/ui/silo_ui_theme.gd`):** Generated 14 crisp `48×48` white-on-transparent RGBA industrial icons (`power`, `water`, `rations`, `parts`, `compute`, `habitat`, `unrest`, `suspicion`, `clock`, `population`, `informant`, `shadow`, `vault`, `monitor`) cached via `SiloUITheme.icon()` and tinted at runtime with Godot `icon_normal_color` semantic status hues (`0` AI image quota spent).
  2. **Raised Shift Ambient Floors, Mobile Boost & Live Calibration (`data/sim_config.json`, `src/game/silo_stage.gd`, `src/ui/hud_overlays.gd`):** Raised baseline ambient modulate levels from `[0.11..0.24]` to `[0.28..0.54]` with an extra `mobile_ambient_boost: 0.14` and live `brightness_scale` presets (`85%–160%`) inside `MODE [M]`.
  3. **Responsive Touch Mode (`>= 48px`), Scale Factor & Gesture-Safe Picking (`src/game/silo_stage.gd`, `src/game/cutaway_camera.gd`, `src/ui/tactical_hud.gd`, `src/ui/inspector_panel.gd`):** On Android/mobile (or manual Toggle inside `MODE [M]`), sets `content_scale_factor` (`1.0–1.6`), switches Console tabs to a `4×2` grid with `>= 48px` button height, adds a drawer `CLOSE` button, auto-collapses the initial mobile drawer so players open onto the cutaway, and defers left-click/tap room picking to pointer release (`< 16px` travel and not pinching/panning).
  4. **Deterministic IT Systems Monitor (`src/sim/ops/telemetry_monitor.gd`, `src/ui/sparkline_graph.gd`, `src/ui/monitor_tab_view.gd`, `src/sim/core/save_manager.gd`):** Added `TelemetryMonitor` (`0` SceneTree deps, `0` RNG calls) recording `0.25`-cycle samples (`48`-point 12-cycle history), live Production vs. Drain driver breakdowns, actionable room-linked root causes, and categorized chronological logs persisted in `SaveManager`, surfaced via a new 8th tab `MON [M]` and clickable Top-Bar icon Metric Pills.
- **Consequences:** All `388/388` headless tests (`2.518 ms` 1,000-dweller tick), `71/71` live-scene UAT assertions, zero-RNG/zero-audio guardrails, `< 500`-line module caps, and signed Android APK export/verification (`v0.7.0-sprint7a`) pass cleanly prior to Android/Desktop human playtest review.

## ADR-025: Sprint 7B Strategic Cutaway Lenses, Fuzzy Search Palette, Staged Disclosure, Smart Auto-Pause & Multi-Slot Saves
- **Date:** Sprint 7B
- **Status:** Accepted
- **Context:** With Sprint 7A locking in Android touch scaling, cutaway brightness, pictogram icons, and the IT Systems Monitor, players still needed rapid navigation across 31 rooms and 800–1,200 dwellers, whole-Silo visual diagnosis overlays, progressive onboarding clarity during Act I, edge-triggered tactical auto-pauses, and safe multi-slot / rolling / Ironman persistence.
- **Decision:**
  1. **6 Strategic Cutaway Lenses (`src/game/room_bay_view.gd`, `src/game/silo_stage.gd`, `src/ui/tactical_hud.gd`):** Extended `RoomBayView._draw_overlays_on()` with uniform tint + border + bottom-left status badges (`LENS_NORMAL`..`LENS_INTEL`), selectable from a compact touch-responsive bottom Lens Bar or `F1–F6` hotkeys so power bottlenecks, machine wear, unrest clusters, CCTV blind spots, and wiretaps/locks read across all 10 levels in one glance.
  2. **Unified Fuzzy Command & Search Palette (`src/ui/command_palette.gd`):** Added a modal palette (`Ctrl+K` / `FIND` button) indexing all rooms, Department Heads, IT Shadow, Agitators, citizens, Vault dossiers, Cold Cases, and Strategic Lenses using data-driven activation entries cleanly decoupled from `WorldState`.
  3. **Campaign Progressive Tab Disclosure (`src/sim/ops/campaign_director.gd`, `src/ui/inspector_panel.gd`):** Introduces core ops (`INSP`, `OPS`, `DESK`, `MON`) immediately on Cycle 1 while softly dimming unintroduced Campaign tabs (`VAULT`, `HEADS` Cycle 2; `SHAD` Cycle 3; `NET` Cycle 4 or upon urgent signal) without ever locking players out, toggleable via `GUIDED TABS: ON / ALL`.
  4. **Edge-Triggered Smart Auto-Pause (`src/sim/ops/auto_pause_rules.gd`, `src/sim/core/world_state.gd`):** Evaluates four latched tactical triggers (`pump_critical`, `agitator_emerged`, `suspicion_high`, `succession_ready`) — defaulting `enabled = false` in headless `WorldState` tests so 30-cycle soak runs never stall, and persisting rule state via `SaveManager`.
  5. **Named Manual Slots, 3-Slot Cycle Autosaves & Ironman Mode (`src/sim/core/save_manager.gd`, `src/ui/save_slots_panel.gd`):** Generalized `SaveManager` to manage sanitized named JSON slots (`user://saves/*.json`), automatic rolling `autosave_1..3.json` rotation on live Watch Cycle boundaries, and single-slot `ironman_active.json` persistence without breaking existing `slot_1.json` fixtures.
- **Consequences:** Delivers complete Sprint 7B operational QoL across both Desktop and `>= 48px` Touch layouts (`416/416` headless tests, `77/77` live-scene UAT, `2.667 ms` 1,000-dweller tick) ready for human playtest verification prior to Sprint 8 (Art Pack 2 & environmental storytelling).

## ADR-026: Sprint 8 Art Pack 2, Reactive Room FX, Cable Signal Pulses, Shaft Haze & Crowd Visual Tells
- **Date:** Sprint 8
- **Status:** Accepted
- **Context:** Locking Sprint 7A look/feel/icons and Sprint 7B lenses/search/saves completed Phase V operational usability. Phase V closes with Sprint 8 elevating cutaway environmental storytelling: replacing repeated tier backdrops with dedicated room art, surfacing machine wear and unrest physically inside room bays, visualizing IT intervention paths from `L03 IT Core`, adding subterranean shaft depth haze, giving Hard Override door locks tactile impact, and adding crisis/blackout tells to the 800–1,200 MultiMesh crowd.
- **Decision:**
  1. **Style-Locked Art Pack 2 (`8 / 8` Curated Generations via `tools/art_pipeline/compile_assets.py`):** Generated and visually QA'd 6 distinct tier room backdrops (`room_crown_clinic`, `room_security_post`, `room_deep_workshop`, `room_deep_foundry`, `room_crown_council_chamber`, `room_topside_sensor_dome`), 1 expanded `3×3` citizen diversity portrait sheet (`9` new portraits reaching `27` total across `ShadowNetwork` & `DepartmentHeads` pools), and 1 `3×2` chroma-key decal sheet (`decal_grime_stain`, `decal_riot_graffiti`, `decal_barricade_scrap`, `decal_spark_conduit`, `decal_warning_hazard`, `decal_steam_vent`), while keeping `room_it_vault.tres` unique to `l03_legacy_vault`.
  2. **Per-Room `RoomFXLayer` & `crt_static.gdshader` (`src/game/room_fx_layer.gd`, `src/game/shaders/crt_static.gdshader`, `src/game/room_bay_view.gd`):** Renders wear-scaled `GPUParticles2D` steam (`wear >= 40%`), electrical sparks (`wear >= 65%` / brownout / emergency), sputtering overhead fluorescent tubes, sweeping crimson emergency strobe cones on lockdowns/riots, grime & riot decals, and an unshaded low-alpha CRT static shader on CCTV blind spots.
  3. **Cable-Signal Pulses (`src/game/signal_pulse_overlay.gd`, `src/game/silo_stage.gd`):** HUD-dispatched IT commands trace color-coded orthogonal conduit pulses from `l03_it_core` down Spine risers to target rooms with an arrival ping ring.
  4. **Cutaway Depth Haze & Slam Impact (`src/game/cutaway_atmosphere.gd`, `src/game/shaders/shaft_haze.gdshader`, `src/game/cutaway_camera.gd`, `src/game/cutaway_doors_overlay.gd`):** Adds subtle drifting subterranean shaft haze (`alpha <= 0.16` preserving mobile readability) plus damped camera shake trauma and doorway metallic shockwaves whenever blast doors slam locked.
  5. **Zero-Node Crowd Visual Tells (`src/game/crowd_renderer.gd`):** Extends the batched unshaded crowd overlay and MultiMesh transforms with forward flashlight cones in blackout/brownout rooms, protest placards during strikes/riots, and leaned hurried gait during alarms/lockdowns.
- **Consequences:** All `439/439` headless tests, `83/83` live-scene UAT assertions (S0–S8), zero-RNG/zero-audio guardrails, `< 500`-line new FX module caps, and signed Android APK export (`v0.8.0-sprint8`) pass prior to human Desktop/Android playtest gate.

## ADR-027: Sprint 9 Determinism Hardening, 50-Year Bounded-Archive Soak & 1,200-Dweller Performance Architecture
- **Date:** Sprint 9
- **Status:** Accepted
- **Context:** Before closing SILO v2 at v1.0 polish, multi-generational Endless play (`600` Watch Cycles = `50` in-game years at `800–1,200` dwellers) and full-capacity rendering on Desktop (`1600×900`) & Android Touch needed deterministic hardening against multi-decade state growth, rare RNG soft-locks, save/load parity drift, and per-frame hot-loop bottlenecks.
- **Decision:**
  1. **Exact 5.0 Hz Movement + 4-Cohort Staggered Wellbeing (`src/sim/people/dweller_store.gd`, `src/sim/core/save_manager.gd`):** Kept commuting/schedule transitions at an exact `5.0 Hz` cadence while staggering per-citizen wellbeing, grievance/loyalty accumulation, and agitation detection across 4 deterministic cohorts (`(i & 3) == cohort`, `dt4 = cycle_dt * 4.0`, `1.25 Hz`/citizen) using reusable room-stress buffers (`_room_stress_buf`, `_coh_h/m/t`), persisted via `"wellbeing_parity"` (`& 3`) in `SaveManager` for bit-exact mid-crisis save/load replay.
  2. **Per-Room 3-Shift Crew Balancing & Post-Loop Generator Floor (`src/sim/people/dweller_store.gd`):** Assigned `shift_group[i] = room_shift_cursor[w_idx] % 3` per workplace (preventing global-index skew from leaving generator shifts under-crewed) and added a zero-RNG post-generation minimum floor of `33` workers (`11/shift` vs `staff_needed=12`) on `l09_main_generator_cavern` borrowed from auxiliary monitoring bays when needed, eliminating unlucky 800-pop Cycle-1 brownout soft-locks (`seed=9005`) while preserving 100% of existing seeded RNG draws and Campaign/Sprint 4–5 balance behavior.
  3. **Bounded Multi-Decade Archives & Edge-Case Hardening (`src/sim/people/shadow_network.gd`, `department_heads.gd`, `it_operations.gd`, `dynasty_politics.gd`, `vault_and_crises.gd`, `data/campaign_config.json`):** Capped all 6 archival collections (`MAX_HANDOVER_LOG := 32`, `MAX_COMPLETED_INCIDENTS := 40`, `MAX_SIGNED_REPORTS := 40`, `MAX_BURIED_ARCHIVE := 32`, `MAX_DOSSIERS := 24`, `MAX_COMPLETED_PLAYS := 32`); hardened `execute_interim_succession()` for missing-Shadow retirements, `arrest_informant()` mid-op badge revocations, and depleted-pool/shortlist duplicate cleanup on simultaneous 5-Head retirements; and tuned Endless wear multiplier scaling (`0.004`/cycle over 30, capped `1.35x`, leaving Campaign Acts 1–3 untouched) so max repair throughput outpaces 50-year wear.
  4. **Data-Oriented `CrowdRenderer.update_crowd()` Hot-Loop Optimization (`src/game/crowd_renderer.gd`, `src/game/room_fx_layer.gd`, `src/sim/ops/telemetry_monitor.gd`, `src/ui/monitor_tab_view.gd`):** Pre-cached room states once per frame in `PackedByteArray`s (`O(31)`), precomputed room geometry bounds in `PackedFloat32Array`s, hoisted `DwellerStore` packed arrays, and inlined double-helix stair math with zero per-frame `Dictionary`/`String` allocations — cutting render-side crowd update time by `~10 ms/frame`.
- **Consequences:** All `470/470` headless tests across `15` suites, `89/89` live-scene UAT assertions (`S0–S9`), `10/10` 50-year soak seeds (`tools/soak_50yr.gd`, `600` cycles, `gen=3`, `unrest=0.0%–0.1%` in `159.0s`), `1,200`-dweller sim (`1.594–1.619 ms` `< 2.000 ms`) & live Vulkan Forward+ profiling (`10.98 ms / 91.0 FPS` Desktop `1600×900`, `10.74 ms / 93.1 FPS` Android Touch `1.4×`), zero-RNG/zero-audio audits, and signed Android APK (`v0.9.0-sprint9`) pass cleanly ahead of human playtest sign-off.

---

## ADR-028: Sprint 10 IT-Only Opening Decision Flow & Guided Tutorial Plan *(Historical Draft — Superseded)*
- **Date:** Pre-Pivot Draft (between Sprint 9 and V3-0)
- **Status:** Superseded by ADR-029 & ADR-030 (Approved `DEC-02`)
- **Context:** An initial uncommitted Sprint 10 planning draft proposed spending Sprint 10 polishing an IT-only Cycle-1 opening prompt, guided mission cards, and IT-service-desk economy calibration. Before implementation began, the project pivoted to the Systemic Cutaway & Multi-Role Silo Simulation direction (`docs/PIVOT_BOOTSTRAP.md`, `docs/pivot_plan/`).
- **Decision:** Keep the `v0.9.0-sprint9` Legacy IT baseline clean without partial Sprint 10 IT-only tutorial promises. Absorb its strongest UX lessons (cutaway-first entry, plain-language stakes, skippable contextual hints, and fresh-player comprehension timing checks) directly into **`V3-2`** and **`V3-8`**.
- **Consequences:** Preserves Sprint 9 cleanly as `baseline/pre-pivot-legacy-it` while avoiding throwaway tutorial work on the retired recurring IT ticket loop.

## ADR-029: Single-Clock Dual-Horizon Time Semantics & Tactile Focus Slow-Mo
- **Date:** V3-0 (Pivot Approval — `DEC-04`)
- **Status:** Accepted (Revises `ADR-001`)
- **Context:** `96s = 1 Silo Month` makes multi-generational Shadow succession playable (~48 min for 30 cycles) but turns a 15-second physical component repair or Porter haul into 4.5 simulated days.
- **Decision:** Keep ONE deterministic `5 Hz` (`0.20s`) `SimClock`. Calibrate physical travel, Porter hauls, breaker trips, and component repairs in **sim-seconds** (`10–30s` at `1×`), while institutional aging/cycles trigger every `seconds_per_cycle` (`120.0s` default in Systemic mode; `96.0s` preserved in Legacy IT mode; configurable `shifts_per_cycle = 1 or 2`). Opening a tactile Equipment Cutaway Workbench smoothly engages `0.25×` Tactical Slow-Mo (or Pause on Touch) via `CommandBus`.
- **Consequences:** Physical repairs and Spine hauls feel responsive and legible while preserving multi-generational Endless play and bit-exact `1×/2×/4×` replay.

## ADR-030: Combined Chief Engineer (Engineering + Maintenance) Second Playable Role & 3-Role Cap
- **Date:** V3-0 (Pivot Approval — `DEC-03`, `DEC-05`, `DEC-07`)
- **Status:** Accepted (Evolves `ADR-014`)
- **Context:** Splitting Engineering (topology) and Maintenance (machine repair) before proving systemic fun risks two thin half-loops; attempting 6–8 playable departments upfront risks SILO v1 bloat.
- **Decision:** Merge Engineering & Maintenance into ONE second playable role (`"engineering"`, *Chief Engineer*), retaining canonical department IDs. Commit strictly to **2 roles (`"it"` + `"engineering"`)** through `V3-5`, evaluate **Supply/Logistics** as Role #3 only after Human Fun Gates #1 & #2 pass, and keep Security/Medical/Council/Deep Labor as belief-driven AI counterparties until P6+. Direct interaction uses **Diagnostic/Switch Authority + Dispatched Physical Crew** (no head teleporting), and Campaign runs commit to one role while Sandbox / Survival Lab supports Snapshot Forking (`ENTER SILO AS [ROLE]`).
- **Consequences:** Delivers stark asymmetry (*Information & Cables* vs. *Power, Air & Wrenches*) with disciplined scope and zero teleport breaks.

## ADR-031: Runtime-First Shared Authoring Platform (`BlueprintService` + `SiloWorkbench` + Thin `EditorPlugin`)
- **Date:** V3-0 (Pivot Approval — `DEC-06`)
- **Status:** Accepted
- **Context:** A pure Godot `EditorPlugin` cannot ship inside Silo Architect Mode (Desktop/Android), duplicates cutaway rendering code, and breaks headless CI/AI tooling.
- **Decision:** Place all schema, undo/redo, and topology validation logic in SceneTree-free `src/sim/blueprint/` (`BlueprintSchema`, `BlueprintResolver`, `BlueprintService`, `TopologyValidator`, `EquipmentCatalog`); build one runtime Godot 2D visual workbench (`src/tools_runtime/silo_workbench.tscn`) reusing `CutawayLayoutBuilder`, `RoomBayView`, and `SpineShaftView`; expose a thin ~40-line `addons/silo_author/plugin.gd` Editor launcher and a headless `tools/blueprint_cli.gd` CLI sharing the identical service.
- **Consequences:** One tested codebase powers Dev Authoring, AI Agent CLI, Silo Architect Sandbox (Desktop & Android), and Engineering Planning overlays.

## ADR-032: Staged Graph & Room-Zone Simulation Architecture (`< 2.5 ms` Budget)
- **Date:** V3-0 (Pivot Approval)
- **Status:** Accepted
- **Context:** Full per-tile fluid CFD and Kirchhoff/SPICE circuit solvers threaten Android mobile frame budgets (`1,200` dwellers) and risk repeating SILO v1's 22-sprint backend sinkhole.
- **Decision:** Implement four lightweight, deterministic abstractions staged across sprints: (1) `PowerNetworkSim` (`O(V+E)` directed supply/breaker islands, `V3-1`), (2) `RoomAtmosphereSim` (room-zone scalar air quality + door exchange, `V3-1`; heat/O2 gated to `V3-7`), (3) `DataNetworkSim` (IT trunk reachability graph, `V3-2`), and (4) `LogisticsSim` (`6` discrete item types + `WorkJobQueue` over real SoA Porters/Techs, `V3-3`). Enforce single-source-of-truth resource migration (retiring legacy scalars as read-only rollups as each layer lands).
- **Consequences:** Real spatial causality (`< 0.35 ms` incremental sim cost) while keeping total `1,200`-dweller fixed tick `< 2.500 ms` (`<= 2.000 ms` in `V3-1`–`V3-3`) and `60+ FPS`.

## ADR-033: Diagnostic Equipment Workbench & "Master → Delegate" Anti-Chore Loop
- **Date:** V3-0 (Pivot Approval — `DEC-05`)
- **Status:** Accepted
- **Context:** Repetitive manual repair minigames degrade replayability and hurt mobile thumb usability.
- **Decision:** Equipment inspection is a **diagnostic & risk-judgment workbench** (`3–4` real internal components, symptom gauges, Safe Lockout vs. Risky Hot-Swap, right-part selection) using `>= 48px` touch tiles with zero arcade dexterity gates. Once mastered, Chief Engineer unlocks Standing Maintenance Policies (`V3-4`) to delegate routine work to autonomous crews.
- **Consequences:** Tactile, rewarding troubleshooting in crises without late-game click fatigue.

## ADR-034: Authority-Checked `CommandBus`, `KnowledgeStore` Projections & `CausalEventLog`
- **Date:** V3-0 (Pivot Approval — `DEC-07`)
- **Status:** Accepted (Extends `ADR-005` & `ADR-014`)
- **Context:** Direct UI reads of `WorldState` leak ground truth across blind spots and roles; unguarded commands allow role boundary violations.
- **Decision:** Wrap all `CommandBus` dispatches with `{actor_id, role_id, authority}` permission checks (rejecting unauthorized mutations with zero state change). Maintain a per-role `KnowledgeStore` of timestamped observations (`sensor`, `cctv_badge`, `visual_crew`, `informant`, `report`) and expose `WorldState.get_role_view(role_id, entity_id)` for all gameplay UI & `DeptAIController` decisions. Link faults, effects, jobs, and reports via bounded `CausalEventLog` (`MAX = 64`, deduplicated by `dedup_key`).
- **Consequences:** Zero truth leakage, genuinely belief-driven AI mistakes/audits when IT alters reports, and clean separation of Dev Sim Lab / Observer tools vs. Campaign UI.

## ADR-035: Versioned JSON Source of Truth & Blueprint/Scenario/Save Tri-Split (`SAVE_VERSION = 2`)
- **Date:** V3-0 (Pivot Approval — `DEC-09`)
- **Status:** Accepted (Extends `ADR-017`)
- **Context:** `.tres` authoring files create Git UID conflicts and security risks for player-shared blueprints; raw seeds cannot recreate manually edited layouts.
- **Decision:** Keep all blueprints, equipment catalogs, and scenarios as schema-validated JSON (`v1.0.0`). Strictly separate **Blueprint** (structure + SHA-256 hash), **Scenario/Seed** (initial state + seed + objectives), and **Save Snapshot** (`SAVE_VERSION = 2`, embedding custom blueprints when needed + lossless 64-bit RNG + `migrate_v1_to_v2()` backward compatibility). Restrict `V3-6` Silo Architect to the validated modular bay grid (`3–12` levels, central double-helix Spine, `allow_lifts: false` default per `DEC-08`/`DEC-09`); defer procedural generation to P6+.
- **Consequences:** Clean Git diffs, safe player blueprint sharing, AI CLI compatibility, and zero regression on Sprint 4–9 save fixtures.

## ADR-036: Compositional Style-A Equipment Pipeline & Anchor Metadata
- **Date:** V3-0 (Pivot Approval)
- **Status:** Accepted (Extends `ADR-004` & `ADR-006`)
- **Context:** Generating 5 separate state sprites per machine would blow the AI art quota and break visual consistency.
- **Decision:** Keep the Style-A `compile_assets.py` workflow, extend `art/manifest.json` with optional `equipment_meta` (footprints, floor/wall anchors, hitboxes, typed port offsets), compose all 5 equipment states (`off/operating/degraded/faulted/repaired`) via emission/modulate/decal overlays, and add `--validate` + multi-backdrop composite QA previews. Budget `1` `3×2` sheet for the entire P1–P2 Vertical Slice (`2–4` total across P0–P5).
- **Consequences:** Interactive, cleanly aligned machines across all rooms at near-zero AI art quota cost.

## ADR-037: Semantic Room Tagging (`BlueprintResolver`) to Retire 183 Hardcoded SILO-09 IDs
- **Date:** V3-0 (Pivot Approval)
- **Status:** Accepted
- **Context:** Repository audit uncovered `183` hardcoded `l01_*..l10_*` room IDs across `18` scripts and a `maxi(levels, 10)` floor in `silo_stage.gd`, blocking smaller testbeds and custom Architect silos.
- **Decision:** Tag every blueprint room with semantic capabilities (`housing`, `power_gen`, `air_scrubber`, `supply_warehouse`, `it_core`, etc.) and resolve all systemic lookups through `BlueprintResolver`, gracefully skipping absent tags (e.g., no `legacy_vault` on the 7-room *Sub-Sector 06* testbed).
- **Consequences:** Arbitrary 3–12 level silos work out of the box while canonical `SILO-09` preserves 100% behavioral fidelity.

## ADR-038: Preserving Sprint 9 as Legacy Baseline (`baseline/pre-pivot-legacy-it`), Single-Repo Pivot & Deferred Audio Gate
- **Date:** V3-0 (Pivot Approval — `DEC-01`, `DEC-08`, `DEC-10`)
- **Status:** Accepted
- **Context:** Sprint 9 achieved verified `470/470` tests, `89/89` UAT, `10/10` 50-year soak, and `91+ FPS` 1,200-dweller profiling, while `origin/main` remained at Sprint 0.
- **Decision:** Do not fork the repo or branch from `main`. Lock Sprint 9 cleanly as `v0.9.0-sprint9` (`01efbc8`, PR `#13`) with annotated recovery tag `baseline/pre-pivot-legacy-it`, branch `feat/pivot-v3-systemic-silo` directly off it, retain a runnable `legacy_it` mode through `V3-1`–`V3-3` to keep all `470` legacy tests green, converge onto unified systemic `SILO-09` in `V3-4`, preserve canonical zero-lift Spine (`DEC-08`), and retain the Zero-Audio guardrail through Fun Gate #1 (`V3-2`) for explicit re-evaluation at `V3-4`/`V3-6` (`DEC-10`).
- **Consequences:** Zero lost Sprint 9 engineering, instant rollback safety, continuous regression coverage, and focused execution through Human Fun Gate #1.

## ADR-039: V3-1 CutawayLayoutBuilder Extraction, Single-Source Power/Air Solver & Runtime SiloWorkbench Implementation
- **Date:** V3-1 (Phase P1)
- **Status:** Accepted
- **Context:** Implementing Phase P1 (`ADR-031`, `ADR-032`, `ADR-035`, `ADR-036`, `ADR-037`) required generalizing SILO's cutaway renderer from a hardcoded 10-level SILO-09 scene to arbitrary 3–12 level authored blueprints while protecting `470/470` legacy Sprint 0–9 tests and `< 2.000 ms` `1,200`-dweller performance.
- **Decision:**
  1. **Shared `CutawayLayoutBuilder` & Generalized `SpineShaftView` (`src/game/cutaway_layout_builder.gd`, `spine_shaft_view.gd`, `silo_backdrop_frame.gd`):** Extracted cutaway mounting and doorway calculation out of `SiloStage` (`-233` lines), added `has_generator_gantry: bool` to `SpineShaftView` so 3–12 level silos terminate cleanly at their bottom floor without out-of-bounds array access while canonical 10-level `SILO-09` renders identically, and scaled concrete cap/bedrock ribs proportionally to `shaft_rect.size.x`.
  2. **Pure `src/sim/blueprint/` Kernel + Dual-Mode `WorldState` (`load_blueprint()`):** Separated canonical JSON serialization (`BlueprintSchema`), semantic tag/door resolution (`BlueprintResolver`), deterministic validation (`TopologyValidator`), and transactional 64-step Undo/Redo + atomic batch rollback (`BlueprintService`) with zero SceneTree coupling. Kept `WorldState.blueprint_mode == false` on the untouched Sprint 9 hot path while executing `EquipmentStore -> PowerNetworkSim -> RoomAtmosphereSim -> DwellerStore -> read-only rollups` when `blueprint_mode == true`.
  3. **Directed Supply Conservation & Spine Air Plenum (`power_network_sim.gd`, `room_atmosphere_sim.gd`):** Enforced directed generator reachability, strict MW conservation (`sum(allocated) <= sum(supply)`), immediate same-tick re-solve upon sustained breaker overload trips (`> 3.0 sim-s`), and Spine air-plenum exchange that automatically seals (`vent_sealed = door_locked`) whenever a room's blast door closes.
  4. **Runtime `SiloWorkbench`, Thin `addons/silo_author` Launcher & Android Blueprint Packaging (`src/tools_runtime/`, `export_presets.cfg`, `tools/blueprint_cli.gd`):** Shared one runtime scene across Dev Authoring, EditorPlugin (`49` lines), and Android/Desktop playtest (`MODE [M]` launcher + `F9`), updating `export_presets.cfg` `include_filter` to explicitly pack `data/blueprints/*.json` and `data/scenarios/*.json` into exported APKs.
- **Consequences:** `520/520` headless tests (`470` legacy + `50` `V3-1`), `96/96` live-scene UAT (`S0–S9 + V3-1`), `61/61` art `--validate-only`, `tools/blueprint_cli.gd`, live Vulkan `1,200`-dweller profiling (`1.625 ms` sim, `93.1 FPS` Desktop, `99.4 FPS` Touch `1.4×`), and signed local preview APK (`v0.10.0-v3-1`, `76M`) all pass with zero regression ahead of human playtest sign-off.
