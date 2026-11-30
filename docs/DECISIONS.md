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




