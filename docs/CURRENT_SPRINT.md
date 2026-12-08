# CURRENT_SPRINT.md — Active Sprint Tracker

```text
ACTIVE SPRINT: V3-15 — Mobile Touch Ergonomics, Zoom-Aware Hitboxes, Responsive Phone Layouts & v0.22.0 APK (AUTOMATED GATES, APK VERIFY & LIVE VULKAN QA PASSED — PR OPEN)
NEXT SPRINT:   Owner Physical Android Playtest Sign-Off & GitHub Release Publish (`./tools/release_sprint.sh v0.22.0 --publish` on main)
BRANCH:        feat/v3-15-mobile-touch-ergonomics (branched off merged main @ 5c6450e)
RECOVERY TAG:  baseline/pre-pivot-legacy-it -> 01efbc8 (PR #13, GitHub Release v0.9.0-sprint9 PUBLISHED)
ART QUOTA:     V3-15 spent 0 / 0 AI generations (80/80 `--validate-only PASS`, 20/20 `--sync-catalog-anchors PASS`)
TESTS:         1,309 passed, 0 failed across 30 suites (+40 V3-15 tests; 0 script errors)
AUTO UAT:      157 passed, 0 failed across S0-S9 + V3-1..V3-15 live-scene UAT suites (`builds/uat_report_v0.22.0.txt`, 0 script errors)
ANDROID APK:   VERIFIED SIGNED DEBUG APK (`builds/silo_v2_v0.22.0.apk`, 79M, versionCode=22 versionName="0.22.0"; apksigner + aapt2 PASS; `--publish` queued post-PR merge)
PERF:          1,200-dweller step_fixed(0.20) = 0.917 ms (legacy < 2.000 ms) / 1.596 ms (31R systemic < 2.500 ms) in `test_runner.gd`; `profile_1200_dwellers.gd` PASS (`1.068 ms` legacy / `1.606 ms` 31R systemic)
SIGN-OFF:      All Automated V3-0..V3-15 Gates, Signed APK Build & Live Vulkan 1280x720 QA PASSED
```

---

## Completed Sprint: `V3-15` — Mobile Touch Ergonomics, Zoom-Aware Hitboxes, Responsive Scaling & `v0.22.0` APK *(AUTOMATED GATES & APK VERIFY PASSED — PR PENDING)*

### Completed Deliverables
- [x] **Version Bump (`0.22.0`, `versionCode=22`) & Semver Release Check (`project.godot`, `export_presets.cfg`, `tests/simulation/test_v3_8_soak_onboarding_release.gd`):**
  - Bumped `project.godot` (`config/version="0.22.0"`) and `export_presets.cfg` (`version/code=22`, `version/name="0.22.0"`, Windows `0.22.0.0` / `0.22.0`) and generalized the stale hardcoded `0.17.0-` / `0.18.0-` check in `test_v3_8_soak_onboarding_release.gd` to validate semver `>= 0.17.0`.
- [x] **Zoom-Aware Touch Machine Hitboxes & Multi-Touch Camera Gestures (`EquipmentNodeView`, `CutawayCamera`, `VerticalSliceStage`):**
  - Added `EquipmentNodeView.get_world_hitbox(cam_zoom_x, touch_enabled)` expanding touch world hitboxes to maintain at least `56.0 px` (`SiloUITheme.TOUCH_HITBOX_SCREEN_PX`) on-screen target size at any camera zoom, paired with nearest-center tie-breaking in `VerticalSliceStage._pick_equipment_at()`.
  - Updated `CutawayCamera` with `TOUCH_DRAG_THRESHOLD_PX := 20.0`, `_had_multi_touch` latch preventing accidental pinch-lift clicks, null-viewport `_mark_input_handled()` safety, and `DEVICE_ID_EMULATION` (`-1`) mouse filtering so Android touch screens never double-pan; plus `22 px` touch tap tolerance and touch-lift sticky tooltip clearing in `VerticalSliceStage`.
- [x] **Readable Mobile Scaling (`1.25x` Touch / Compact), Ambient Boost, Clip-Free Responsive Layouts & Non-Keyboard Copy (`SiloUITheme`, `TitleStage`, `SiloArchitectStage`, `VerticalSliceStage`, `RoleSlicePanel`, `EquipmentWorkbenchModal`, `ScenarioRolePicker`, `PauseMenuOverlay`, `SystemicOutcomeModal`, `DirectiveCard`, `TutorialOverlay`):**
  - Added `SiloUITheme.MOBILE_UI_SCALE := 1.25`, `MOBILE_AMBIENT_BOOST := 1.18`, `compute_responsive_ui_scale()`, `apply_mobile_display_settings()`, `label_for_input()`, and `adapt_copy_for_input()`, wired across `TitleStage` (scroll-safe column layout), `VerticalSliceStage` (`size_changed` relayout, `360–420 px` responsive `RoleSlicePanel`, 2-column `L01–L10` rail above bottom bar, exact horizontal `HFlowContainer` width calculation so `LensBar` stays 1 crisp row clear of the drawer, dynamic camera drawer offset), `EquipmentWorkbenchModal` (`fit_viewport()` + clipped ellipsis titles + scroll-safe layout), `ScenarioRolePicker`, `PauseMenuOverlay`, `SystemicOutcomeModal`, `DirectiveCard`, `TutorialOverlay`, and `SiloArchitectStage`.
  - Stripped desktop-only keyboard/mouse hints (`[ESC]`, `F1`–`F6`, `Click`) in `touch_mode` (`Tap`, `Zoom`, plain close/action labels).
- [x] **Verification, Live `1280×720` Vulkan QA & Signed `v0.22.0` APK (`tests/simulation/test_v3_15_mobile_touch_ergonomics.gd`, `tools/uat_runner.gd`, `./tools/release_sprint.sh v0.22.0`, `tools/profile_1200_dwellers.gd`):**
  - `1,309/1,309` headless tests across `30` suites (`+40` `V3-15` assertions; `0` failed, `0` script errors), `157/157` live-scene UAT (`builds/uat_report_v0.22.0.txt`), `80/80` art `--validate-only`, `20/20` catalog sync, `4/4` blueprints (`0/0`), `profile_1200_dwellers.gd` `PASS` (`1.068 ms` legacy / `1.606 ms` 31R systemic), `./tools/release_sprint.sh v0.22.0` `PASS` producing signed APK `builds/silo_v2_v0.22.0.apk` (`79M`, `versionCode=22`, `versionName="0.22.0"`), and `1280×720` live Vulkan QA (`builds/desktop-uat/20261207T212016Z-ozelgbti/report.md`: `action-002.png` + `action-003.png` `2/2` checkpoints visually verified).

### Verification Split & Known Issues
- **Automated Tests, UAT, Profiler, Release APK Pipeline & Live Vulkan `1280×720` Desktop QA:** **PASSED** (`1,309/1,309` tests, `157/157` UAT, `builds/silo_v2_v0.22.0.apk` `apksigner`/`aapt2` verified, `0` script errors, `0` audio refs `DEC-10`, `0 / 0` art quota).
- **Physical Android Hardware Touch Playtest & GitHub Release Upload (`--publish`):** **QUEUED FOR OWNER** (APK built and verified locally on `feat/v3-15-mobile-touch-ergonomics`; run `./tools/release_sprint.sh v0.22.0 --publish` on `main` after PR merge to attach the APK to GitHub Releases).

---

## Completed Sprint: `V3-14` — Unified 3-Role `SILO-09` Triangle (`IT <-> Engineering <-> Quartermaster`) *(MERGED INTO `main` @ `5c6450e`)*

### Completed Deliverables
- [x] **Unified 26-Machine Canonical `SILO-09` Blueprint & Playable `Quartermaster` Entry (`data/blueprints/silo_09_canonical.json`, `data/scenarios/silo_09_campaign.json`):**
  - Expanded canonical `SILO-09` from `18 -> 26` simulation-wired machines (reusing existing `V3-5`/`V3-7` Style-A props at `0 / 0` AI art quota, `0` lifts preserved) across Water (`eq_pump_l06 -> eq_cistern_l06 -> eq_valve_l06 -> eq_filter_l05 -> {eq_exchanger_l05, eq_chiller_l10, eq_ration_station_l01}`), Thermal Cooling, powered `Deep Foundry Fabrication Lathe` (`eq_lathe_l08`), and `L04 Cargo Dispatch Desk` (`eq_cargo_desk_l04`) with upgraded generator/breaker capacity (`150 MW` / `135 MW` / `46 MW`) while preserving `L06 Life-Support` breaker trip behavior on Ticket #01.
  - Added `"quartermaster"` alongside `"it"` and `"engineering"` in `silo_09_campaign.json` and validated `4/4` shipped blueprints (`0` errors / `0` warnings via `blueprint_cli.gd`).
- [x] **Interlocking 3-Role Causality & Performance Optimization (`EquipmentStore`, `QuartermasterState`, `FluidNetworkSim`, `DeptAIController`, `SystemicCampaign`, `LogisticsSim`, `WorldState`, `QuartermasterPanelBuilder`):**
  - Wired bay overheating thermal wear escalation in `EquipmentStore.step()` (`temp_c >= 36.0°C` scales wear `1.0 + clamp((temp_c - 34.0) * 0.08, 0.0, 1.4)` with zero perturbation below `36.0°C`).
  - Added `QuartermasterState.get_equipment_status_by_def()` (O(1) cached `eq_id` lookup), Cargo Dispatch Desk `+0.10x` Porter Spine speed bonus across simulation & UI (`get_haul_speed_multiplier`), cycle-normalized potable Ration Bottling vs active-campaign consumption (`-7.2%/cycle` draw offset `+4.6%/cycle` when `eq_def_ration_station` is powered & receives filtered water `>= 35%` pressure / `>= 65%` purity), and `< 35%` famine dismissal oversight for AFK `ROLE_QM` paired with `DeptAIController` Ration Relief auto-dispatch (`< 62%`) for `Observer`/`IT`/`ENG`.
  - Extended `SystemicCampaign` QM objectives (stalled Ration Bottling, low rations, offline Lathe) & Act II/III filtration/chiller/lathe wave stress, fixed `DeptAIController` post-decision `_acted_report_ids` / `_queued_divert_inspections` cap pruning (`<= 64`, caught on Cycle 596 of soak `seed=8009`), and added O(C) cistern trickle integration inside `FluidNetworkSim.solve()` (cutting `1,200`-dweller `SILO-09` fixed step from `2.535 ms` down to `1.523 ms`).
- [x] **Verification, 50-Year Soak, Profiler, Live Vulkan `1600×900` Interactive QA & Release Verify Gate (`tests/simulation/test_v3_14_unified_silo09.gd`, `tools/uat_runner.gd`, `builds/desktop-uat/`):**
  - `1,269/1,269` tests across `29` suites (`+46` `V3-14` checks; updated `test_v3_4` & `uat_runner.gd` machine counts `18 -> 26`), `155/155` UAT (`builds/uat_report_v0.22.0-v3-14.txt`), `./tools/release_sprint.sh v0.22.0-v3-14 --verify-only` PASS (`80/80` art, `20/20` catalog anchors, `4/4` blueprints `0/0`), `profile_1200_dwellers.gd` PASS (`1.193 ms` / `1.523 ms`), `20/20` 600-cycle soak seeds PASS in `803.0s`, and live `1600×900` Vulkan desktop QA passed `4/4` checkpoints (`SILO-09` Picker Quartermaster, `F4 WATER` Bottler/Cargo Desk, `F6 HEAT` gradient, `Deep Foundry Fabrication Lathe` crafting).

### Verification Split & Known Issues
- **Automated Tests, UAT, 20-Seed 50-Year Soak, Profiler, Release `--verify-only` & Live Vulkan Desktop QA:** **PASSED** (`1,269/1,269` tests, `155/155` UAT, `20/20` 600-cycle soak seeds, `0` script errors, `0` audio refs `DEC-10`, `0 / 0` art quota).
- **Android APK:** Skipped per owner preference until requested.
- **Human Playtest Sign-Off:** **QUEUED FOR OWNER PLAYTEST** (`feat/v3-14-unified-three-role-silo09` -> `main`).

---

## Completed Sprint: `V3-13` — IT Epistemic Tension, Cutaway Thriller Levers & Live UX Polish *(MERGED INTO `main`)*

### Completed Deliverables
- [x] **Eliminated `Head of IT` AFK Exploit & Added Real Multi-Department Disclosure Trade-Offs (`DeptAIController`, `SystemicOps`, `SystemicCampaign`, `KnowledgeStore`, `DwellerStore`, `WorldState`):**
  - Enforced campaign walkthrough delay (`18.0s` while `eng_trust_in_it >= 40%`, `10.0s` when distrusted; `1.0s` preserved for `Observer`, `ROLE_QM`, and trusted `>= 60%` Veteran Endless runs) + tracked IT Watch Oversight neglect (`it_neglect_s` escalating after `18s` idle / `24s` grace into trust & suspicion pressure; `eng_trust_in_it <= 12%` Dismissed, `it_suspicion >= 92%` Purged; honest quiet watch decays `-1.5%/cycle` suspicion and Verified reports cool `-3.5%` suspicion while critical verified alerts stir `+4.5` bay grievance).
  - Wired real consequences for `ALTER` (`+6%` suspicion, calms target room `-3.5`, diverts AI walkthrough -> audit exposure on discovery) and `SUPPRESS` (`+4%` suspicion, calms bay `-3.0`, suppresses AI walkthrough into target bay for `12.0s`), plus calibrated sustained water collapse (`low_water_collapse_s >= 180s` post-Ticket #01 / Cycle 3 so `SILO-09` Cycle 0 pump failure never instant-fails) and non-fatal Sub-Sector 06 Sandbox collapse warnings.
- [x] **Activated Cutaway Thriller Levers in Systemic Blueprint Mode (`ShadowOps`, `VaultAndCrises`, `RoomBayView`, `VerticalSliceStage`, `RoleSlicePanel`):**
  - Unlocked `CMD_WIRETAP_ROOM`, `CMD_TOGGLE_DOOR_LOCK`, `CMD_SPOOF_MASK_FAULT`, and `CMD_SPOOF_FAKE_HAZARD` in `blueprint_mode` (stepping timers deterministically in `WorldState._advance_live_sim`, uncovering Vault dossiers + `+10 CMP` + room-wide `eq_snapshots` `SIG_INFORMANT` recon in `KnowledgeStore`, clearing strikes via `CRISIS_STRIKE`, and preserving bit-exact Save v2 parity via updated `compute_state_signature()`).
  - Surfaced Covert Bay Overrides inside `IT TELEMETRY INSPECTOR` (`OPS`) and populated the Head of IT `SYSTEMS` tab (`TRUST, AUDIT & SURVEILLANCE` + `SECTOR OVERRIDES & POWER DESK`), while syncing live `wiretapped`, `crisis_state`, room wear, and grievance visuals in `VerticalSliceStage`.
- [x] **Live Desktop UX Fixes (`EquipmentWorkbenchModal`, `ScenarioRolePicker`, `CutawayHudOverlay`, `RoleSlicePanel`):**
  - Kept Workbench `_breaker_btn` permanently mounted (`UPSTREAM BREAKER: NOMINAL` disabled vs `RESET TRIPPED ...`), increased modal height (`-318..+318`) with compact sprite framing so `FIELD SYMPTOM CLUES` never clips during timed swaps, and replaced `DISPATCH PORTER` / `CREW REPAIR` with disabled `TECHNICIAN SWAPPING...` status on the actively swapping card.
  - Enabled full-card left-click selection across scenario and role card containers in `ScenarioRolePicker`, fixed `CutawayHudOverlay._layout_pins()` against `DirectiveCard` (`avoid_rect`), and fixed `RoleSlicePanel` / `SystemicCampaign` blind-spot attribution so `unpowered` or unwired nodes never falsely blame `L06 Reservoir Data Relay`.
- [x] **Verification, Live Vulkan `1600×900` Interactive QA & Release Verify Gate (`tests/simulation/test_v3_13_it_agency_thriller.gd`, `tools/uat_runner.gd`, `builds/desktop-uat/`):**
  - `1,223/1,223` tests across `28` suites (`+44` `V3-13` checks), `152/152` UAT (`builds/uat_report_v0.21.0-v3-13.txt`), `./tools/release_sprint.sh v0.21.0-v3-13 --verify-only` PASS (`80/80` art, `20/20` catalog anchors, `4/4` blueprints `0/0`), `profile_1200_dwellers.gd` PASS (`1.074 ms` / `1.531 ms`), `20/20` 600-cycle soak seeds PASS, and live Xvfb/Vulkan `1600×900` interactive desktop QA passed across `ScenarioRolePicker`, `SILO-09` IT Covert Overrides, and `Chief Engineer` timed Workbench swap.

### Verification Split & Known Issues
- **Automated Tests, UAT, 20-Seed 50-Year Soak, Profiler, Release `--verify-only` & Live Vulkan Desktop QA:** **PASSED** (`1,223/1,223` tests, `152/152` UAT, `20/20` 600-cycle soak seeds, `0` script errors, `0` audio refs `DEC-10`, `0 / 0` art quota).
- **Android APK:** Skipped per owner preference until requested.
- **Next Active Sprint:** **`V3-14`** (`feat/v3-14-unified-three-role-silo09`).

---

## Completed Sprint: `V3-12` — Tactical Engineering Tension, Timed Work & Real Resource Scarcity *(MERGED INTO `main` @ `9c2b312` / `0008ff6`)*

### Completed Deliverables
- [x] **Catalog-Driven Timed Component Swaps & Mid-Swap Save v2 Parity (`EquipmentStore`, `LogisticsSim`, `SystemicOps`, `CommandBus`, `SaveManager v2`):**
  - Replaced instant workbench repairs with catalog `repair_s`-scaled timed swaps (`Safe Lockout`: `clampf(repair_s * 0.50, 3.0, 9.0)` with `0%` arc risk and automatic post-swap un-isolation for 1-click live Lockout swaps vs `Hot-Swap`: `0.60×` duration with `25%` arc risk and `+16%` contactor wear on arc trips; `LogisticsSim.enqueue_repair_job()` uses the same shared formula).
  - Serialized `active_swap` timers and pending `CommandBus` queue entries (`export_queue()` / `import_queue()`) across `SaveManager v2` snapshots plus `snappedf(clock.phase, 0.000001)` signature stabilization for bit-exact mid-swap reload parity.
- [x] **Standing Policy Overtime Fatigue, Breaker Contactor Thermal Lockout & Anti-Ping-Pong Logistics (`StandingPolicies`, `EquipmentStore`, `LogisticsSim`, `DwellerStore`, `DeptAIController`):**
  - Added Crew Overtime Fatigue (`0–100%`, `+7.0` per auto-dispatch, `+2.0` per second simultaneous policy): `>= 65%` triggers **Overtime Strain** (`1.35×` longer swaps + overtime grievance on Engineering, Porters, and Deep strata) and `>= 90%` triggers `10.0s` Shift Cooldown (`RESTING`), defeating hands-off `AFK` Standing Policy exploits (`B_Eng_AFK_AllPolicies` dismissed `Cycle 19` while active tactical Engineer cleared `Cycle 30` with `100%` Standing & `100%` Air).
  - Added Breaker Contactor Fatigue (`MAX_AUTO_RESETS_PER_EPISODE = 2`, `+14%` contactor wear/auto-reset -> `36.0s` **Contactor Thermal Lockout** requiring manual flip reset or cooldown decay) and fixed lockout clearance at `>= 55.0%` (`DEGRADED_HEALTH_THRESHOLD`) plus critical-first sorting in both `StandingPolicies` and `DeptAIController` (`<= 1` reserve gating for non-critical wear) and `_room_needs_part()` anti-ping-pong haul protection in `LogisticsSim`.
- [x] **Scrap-Backed Foundry & Act I–III Failure Pressure Waves (`SystemicCampaign`, `SystemicOps`):**
  - Replaced free Foundry part printing with strictly conserved `scrap_stock` reclamation (`1` reclaimed/cycle + `+1` salvaged per valid component swap, up to `2` spares forged/cycle prioritizing active backlog repairs) that halts cleanly with `foundry_idle_reason` whenever power bays black out.
  - Added escalating Watch wear multipliers (`1.0 / 1.20 / 1.42 / 1.32 / 1.55`) and `5` plain-English Act I–III Pressure Waves (`C06`, `C12`, `C16`, `C22`, `C26`).
- [x] **Tactile Countdown Workbench, Switchboard & Cutaway Feedback (`EquipmentWorkbenchModal`, `RoleSlicePanel`, `EquipmentNodeView`):**
  - Pinned live swap progress bar above Workbench `ScrollContainer`, added dual `SAFE LOCKOUT` vs `HOT-SWAP` action cards, surfaced `SWAPPING` + `HOT LOCKOUT (Xs) · RESET!` + `Crew Fatigue` / `foundry_idle_reason` in `RoleSlicePanel` without ellipsis, added cutaway chip swap progress bars (`SWAPPING`), and renamed `"Supply Bay"` -> `"Silo Reserves"`.
- [x] **Headless Suite, 20-Seed 50-Year Soak, Live-Scene UAT & Live Vulkan `1600×900` Visual QA (`tests/simulation/test_v3_12_engineering_tension_scarcity.gd`, `tools/uat_runner.gd`, `builds/qa_v3_12/*.png`):**
  - Added `50` deterministic `V3-12` tests (`1,179/1,179` across `27` suites, `0` failed, `0` script errors), `2` new live-scene `V3-12` UAT scenarios (`150/150` PASS, `0` script errors), `20/20` 600-cycle soak seeds (`10` Legacy + `10` Multi-Role Systemic across Engineering/IT/QM/Observer), `profile_1200_dwellers.gd` `PASS`, and visually verified `1600×900` Vulkan screenshots (`builds/qa_v3_12/workbench_dual_choice_1600.png`, `workbench_timed_progress_1600.png`, `systems_fatigue_lockout_1600.png`).

### Verification Split & Known Issues
- **Automated Tests, UAT, 20-Seed 50-Year Soak, Profiler, Visual QA & Guardrails:** **PASSED** (`1,179/1,179` tests across `27` suites, `150/150` UAT, `20/20` 600-cycle soak seeds, `1.475 ms` legacy / `1.812 ms` 31R systemic sim step in `test_runner.gd`, `0` audio refs `DEC-10`, `0 / 0` art quota).
- **Android APK:** Skipped per owner preference until requested.
- **Human Playtest Sign-Off:** **QUEUED FOR OWNER PLAYTEST** (PR opened from `feat/v3-12-engineering-tension-scarcity` -> `main`).

---

## Completed Sprint: `V3-11` — Core Bug Sweep, Desktop Controls, Multi-Fault Visibility & Campaign Outcome Closure *(MERGED INTO `main` @ `ccc1eca`)*

### Completed Deliverables
- [x] **Quartermaster Reserve Quota & Knowledge Parity (`BUG-01`, `BUG-08`):**
  - Fixed `"quota"` vs `"qty"` mismatch between `QuartermasterPanelBuilder` and `WorldState._handle_qm_set_reserve_quota`, tracked all 6 reserve quotas inside `RoleSlicePanel._last_refresh_key`, synced `ROLE_QM` views in Observer/QM mode with live `breaker_tripped` / `breaker_closed` / `isolated` flags, updated `DataNetworkSim._last_state_sig` for `COMP_DEGRADED`, expanded Informant intel with thermal/water fields, and calibrated `record_visual_inspection()` audit detection to `< 55%` (`DEGRADED_HEALTH_THRESHOLD`).
- [x] **Systemic Outcome Modal, Endless Continuation & Standing Neglect Failure (`BUG-02`, `BUG-07`):**
  - Built `SystemicOutcomeModal` (`src/ui/systemic_outcome_modal.gd`) mounted in `VerticalSliceStage` on campaign completion (`OUTCOME_VICTORY`, `OUTCOME_COLLAPSE`, `OUTCOME_PURGED`, `OUTCOME_DISMISSED`), displaying Watch Debrief, Survival Grade (`S`–`F` with terminal defeat always scoring `GRADE F` in `SurvivalReport`), `CONTINUE INTO ENDLESS MODE`, `REPLAY SCENARIO`, `SWITCH ROLE`, and `RETURN TO TITLE`.
  - Fixed `WorldState.CMD_CONTINUE_ENDLESS` missing `register_permission()` + `sys_campaign.continue_endless()` routing, added Endless calendar display in the Top Bar & `PauseMenuOverlay`, replaced stale `systemic_campaign.gd` restart copy, and added Engineer unaddressed-outage standing decay + Quartermaster standing dismissal criteria.
- [x] **Desktop Left-Mouse Drag Camera Panning (`BUG-04`):**
  - Enabled Left-Mouse Drag cutaway panning (`>= 12 px` drag threshold with immediate first-swipe delta response and zero conflict with `< 12 px` room/equipment selection clicks) in `CutawayCamera` and `VerticalSliceStage`.
- [x] **Multi-Fault `OPS`/Cutaway Pin Visibility, Recurring IT AI & Causal Provenance (`BUG-03`, `BUG-05`, `BUG-06`):**
  - Added `WorldState.get_prioritized_fault_targets()`, surfaced simultaneous faults (up to `3` grouped machine cards in Chief Engineer & Head of IT `OPS`, and up to `3` live disclosure pins + `2` blind-spot bay pins in `CutawayHudOverlay`) strictly filtered through `get_role_view()`, and restored clean calm nominal status when healthy.
  - Replaced `DeptAIController`'s permanent `it_advisory_sent` lock with per-machine `_it_advised_eq` tracking (pruned on repair >= `70%` and persisted in `Save v2`), and marked prior IT reports `"resolved"` once equipment recovers >= `55%`.
  - Added dynamic `WorldState.find_active_comp_fault_causal_id()` replacing `:impeller_seal` hardcodes and scrubbed raw internal IDs from Informant, hot-swap arc-fault, and power-request alerts.
- [x] **Headless Regression, 50-Year Systemic Soak, Live-Scene UAT & Live Vulkan Visual QA (`tests/simulation/test_v3_11_bugs_controls_closure.gd`, `tools/uat_runner.gd`, `builds/qa_v3_11/*.png`):**
  - Added `38` `V3-11` tests (`1,129/1,129` across `26` suites) + `4` live-scene UAT suites (`148/148` PASS), verified `10/10` systemic 600-cycle (50-year) soak seeds, ran live Vulkan `1,200`-dweller profiler (`PROFILE_RESULT: PASS`), passed `./tools/release_sprint.sh v0.19.0-v3-11 --verify-only`, and visually inspected `builds/qa_v3_11/01..04*.png`.

### Verification Split & Known Issues
- **Automated Regression, 10-Seed 50-Year Systemic Soak, Vulkan `1,200`-Dweller Profiler, Art/Blueprint Validation, Visual QA, `--verify-only` Gate & Live-Scene UAT:** **PASSED** (`1,129/1,129` tests, `148/148` UAT, `10/10` 600-cycle systemic soak seeds, `91.8/90.3 FPS` systemic `1,200` dwellers, `1.723–1.775 ms` systemic sim step, `0` script errors, `0` audio refs `DEC-10`, `0 / 0` art quota).
- **Android APK:** Skipped per owner preference until requested.
- **Human Playtest Sign-Off:** **QUEUED FOR OWNER PLAYTEST** (with next gameplay depth sprints `V3-12`–`V3-15` planned in conversation artifact).

---

## Completed Sprint: `V3-10` — Interactive 3-Act Teaching Tutorial ("First Shift") *(AUTOMATED GATES & LIVE VULKAN QA PASSED — commit `1fc4641`, PR `#19`)*

### Completed Deliverables
- [x] **SceneTree-Free 14-Step, 3-Act `TutorialDirector` (`src/sim/ops/tutorial_director.gd`):**
  - Guides new players hands-on by doing real gameplay actions live on the cutaway across all 3 core roles:
    - **Act I (`Steps 1–9`, Chief Engineer on Sub-Sector 06):** Cutaway camera/focus → Cutaway Lenses (`F3 AIR` / `F2 POWER`) → Zero-Lift Spine Porter haul → Watch live Spine delivery (`2x`/`4x` speed) → Open Diagnostic Workbench (`0.25×` Focus) → Engage Safe Lockout → Swap Impeller Seal → Re-Energize & reset tripped breaker → Auto-Crew Standing Policies (`SYSTEMS` tab).
    - **Act II (`Steps 10–11`, Head of IT on Sub-Sector 06):** Replays the exact same crisis from IT's eyes — restoring the crimson blind spot (`Restore Spine Data Relay` or `Ask Informant`) and making a Truth-vs-Leverage Disclosure choice while watching AI Chief Engineer respond.
    - **Act III (`Steps 12–14`, Quartermaster on Hydro-Thermal Depot 07):** Water Lens & `Parts Express` Spine priority lanes / requisition dispatch → powered Workshop Lathe scrap fabrication (conserved parts) → Graduation with 1-click launch into `SILO-09 Campaign`, `Scenarios & Roles`, or `Keep Playing`.
  - Persists completion in `user://silo_tutorial_prefs.json`, supports `skip_step`, `jump_to_act(1|2|3)`, and strict plain-English copy (`0` raw internal IDs).
- [x] **Non-Blocking `TutorialOverlay` With Live Pulsing UI Spotlights (`src/ui/tutorial_overlay.gd`, `src/ui/cutaway_hud_overlay.gd`):**
  - Draws animated pulsing spotlight frames & corner brackets directly around the exact live HUD or Workbench control (`F3 AIR`, `OPS` action box, `2x/4x` speed bar, Workbench `ENGAGE SAFE LOCKOUT` / `SWAP` bays, `SYSTEMS` tab) without intercepting mouse/touch clicks.
  - Auto-docks as a slim bar cleanly below `EquipmentWorkbenchModal` when open (zero Workbench obstruction or clipping), replaces `DirectiveCard` while active (never two banners at once), prevents cutaway pins from overlapping the card, flashes emerald celebration toasts on step completion, clears stale floaters across Act transitions, and enforces `>= 48px` Touch buttons & `>= 12px` typography.
- [x] **Title Screen & Pause Menu Entry Points (`src/game/title_stage.gd`, `src/ui/pause_menu_overlay.gd`, `src/game/vertical_slice_stage.gd`):**
  - Added prominent **`PLAY GUIDED TUTORIAL (NEW PLAYERS)`** CTA on `TitleStage` (updating to **`REPLAY GUIDED TUTORIAL (5 MIN)`** once completed), plus **`PLAY GUIDED TUTORIAL (5 MIN)`** inside `PauseMenuOverlay`.
- [x] **Headless Unit Suite, Live-Scene UAT & Live Vulkan `1600×900` Visual QA (`tests/simulation/test_v3_10_tutorial.gd`, `tools/uat_runner.gd`):**
  - Added `67` `V3-10` tests (`1,091/1,091` across `25` suites, `0` failed, `0` script errors) + `4` end-to-end live-scene UAT checks (`144/144` PASS, `0` script errors) and visually verified 6 live Vulkan `1600×900` captures (`builds/qa_v3_10/01..06*.png`).

### Verification Split & Known Issues
- **Automated Regression, Live-Scene UAT, Visual QA & Guardrails:** **PASSED** (`1,091/1,091` tests across `25` suites, `144/144` UAT, `1.117 ms` legacy / `1.290 ms` 31R systemic sim at `1,200` dwellers, `0` script errors, `0` audio refs `DEC-10`, `0 / 0` art quota).
- **Android APK:** Skipped per owner preference until requested.
- **Human Playtest Sign-Off:** **QUEUED FOR OWNER PLAYTEST**.

---

## Completed Sprint: `V3-9` — UX, Clarity & Game-Feel Polish Pass *(AUTOMATED GATES & LIVE VULKAN QA PASSED — commit `4fe32dd`, PR `#18`)*

### Completed Deliverables
- [x] **Atmospheric Live-Cutaway Start Screen & Shared Scenario/Role Picker (`src/game/title_stage.{tscn,gd}`, `src/ui/scenario_role_picker.gd`, `project.godot`, `src/tools_runtime/silo_architect_stage.gd`, `silo_workbench.gd`, `src/ui/hud_overlays.gd`):**
  - Updated `project.godot` (`0.18.0-v3-9`) to boot straight into `res://src/game/title_stage.tscn`, rendering the live animated 31-room `SILO-09` Double-Helix Spine cutaway & MultiMesh dwellers behind an atmospheric vignette scrim.
  - Built clear Start Screen hierarchy: auto-detected **CONTINUE SAVED SILO** (peeking v2 snapshot silo/role/cycle), primary **PLAY SILO-09 CAMPAIGN**, **SCENARIOS & ROLES** modal (`Sub-Sector 06 · QUICK INTRO · 5 MIN`, `SILO-09 Campaign · FLAGSHIP · 30 CYCLES`, `Hydro-Thermal Depot 07 · WATER · HEAT · SUPPLY`, `Cold Reserve 09 · 10-CYCLE SURVIVAL` + clean role cards for Chief Engineer, Head of IT, Quartermaster & Observer AI), **SILO ARCHITECT**, and subtle **Classic IT Mode** + Quit.
  - Wired clean `← TITLE` return links from Silo Architect, Dev Workbench, and Classic IT Mode, and relocated developer `DEV LAB` (`SiloWorkbench`) access cleanly into Architect Edit Mode & `Ctrl+Shift+E`.
- [x] **Pure Diegetic Gameplay Top Bar & Pause Operations Menu (`src/ui/pause_menu_overlay.gd`, `src/game/vertical_slice_stage.gd`):**
  - Stripped dev-harness & sandbox clutter (`EDITOR`, `ARCHITECT`, scenario dropdown, destructive mid-run role-reset buttons, `SAVE`/`LOAD`) from the gameplay Top Bar, leaving only `MENU [ESC]`, crisp Scenario & Role badge, compact live vitals strip, Clock + `||/1x/2x/4x`, and `CONSOLE` toggle.
  - Added `PauseMenuOverlay` (`ESC`) auto-pausing cleanly on open, restoring prior pause state on Resume, and housing Save/Load v2 snapshots, Switch Scenario/Role (with reset notice), Contextual Tips toggle, Silo Architect, and Return to Title Screen.
- [x] **Unified Top-Left `DirectiveCard` & Tabbed `OPS / SYSTEMS / LOG` Role Console (`src/ui/directive_card.gd`, `src/ui/role_slice_panel.gd`, `src/ui/quartermaster_panel_builder.gd`):**
  - Eliminated the competing two-banner sandwich by consolidating the top-left Guided Objective Banner and bottom-left Contextual Hint Strip into ONE compact, collapsible top-left `DirectiveCard` (leaving the cutaway above the Bottom Lens Bar 100% unobstructed).
  - Refactored `RoleSlicePanel` into 3 clean tabs (`OPS`, `SYSTEMS`, `LOG`) with live urgent action badge counts, keeping `OPS` laser-focused on active faults/disclosures/requisitions + Selected Bay Inspector while neatly organizing full switchboards, valves, Auto-Crew policies, Lathe crafting, Warehouse quotas, and expanded 12-entry Causal Chains under `SYSTEMS` & `LOG`, and eliminating all button text truncation.
- [x] **Epistemic-Safe Screen-Space Cutaway Alert Pins, Hover Tooltips & Action Feedback (`src/ui/cutaway_hud_overlay.gd`, `src/game/vertical_slice_stage.gd`):**
  - Built zero-allocation pooled `CutawayHudOverlay` projecting sharp, clickable `>= 12px` screen-space Alert Pins (`>= 48px` Touch) with leader lines, vertical de-overlapping, and `DirectiveCard` avoidance at every zoom level (`0.25×` overview through bay close-up).
  - Strictly filtered pins & Hover Tooltips through `WorldState.get_role_view()` (zero ground-truth fault leaks across Head of IT blind spots), added rising tactile confirmation floaters on player commands, expanding target focus reticles, and clean Spine-route camera framing on Porter hauls.
- [x] **Regression Suite, Live-Scene UAT & Live Vulkan `1600×900` Visual QA (`tests/simulation/test_v3_9_ux_polish.gd`, `tools/uat_runner.gd`, `export_presets.cfg`):**
  - Added `38` `V3-9` headless tests (`1,024/1,024` across `24` suites, `0` failed, `0` script errors) + `6` live-scene `V3-9` UAT checks (`140/140` PASS, `0` script errors), synced `export_presets.cfg` to `0.18.0-v3-9`, verified live Vulkan `1,200`-dweller performance (`102.5 / 104.7 FPS` Desktop/Touch `1.4×`, `1.391 ms` systemic sim), and visually inspected 7 live Vulkan `1600×900` captures (`builds/qa_v3_9/01..07*.png`).

### Verification Split & Known Issues
- **Automated Regression, Live-Scene UAT, Vulkan `1,200`-Dweller Profiler, Visual QA & Guardrails:** **PASSED** (`1,024/1,024` tests across `24` suites, `140/140` UAT, `102.5/104.7 FPS` systemic `1,200` dwellers, `1.391 ms` sim step, `0` script errors, `0` audio refs `DEC-10`, `0` bare global `rand*` in `src/sim/`, `0 / 0` art quota).
- **Android APK / Desktop Binaries:** Skipped per owner preference until requested.
- **Human Playtest Sign-Off (Desktop + Android Hardware):** **QUEUED FOR OWNER PLAYTEST**.

---

## Completed Sprint: `V3-8` (Phase P6B) — Multi-Role 50-Year Hardening, Contextual Onboarding & v3.0 Release Readiness *(AUTOMATED GATES PASSED — commit `339029e`, PR `#17`)*

### Completed Deliverables
- [x] **Multi-Role 50-Year (600-Cycle) 20-Seed Soak & Multi-Decade Simulation Hardening (`tools/soak_50yr.gd`, `src/sim/ops/systemic_campaign.gd`, `standing_policies.gd`, `knowledge_store.gd`, `src/sim/people/dept_ai_controller.gd`, `src/sim/world/equipment_store.gd`, `logistics_sim.gd`, `room_atmosphere_sim.gd`, `src/sim/core/world_state.gd`, `systemic_ops.gd`):**
  - Expanded `tools/soak_50yr.gd` (`--mode legacy|systemic|all`, `--cycles`, `--report`) to verify 10 Legacy IT seeds + 10 Multi-Role Systemic seeds (Chief Engineer, Head of IT, Quartermaster, Zero-Player Autonomous Observer) across 600 Watch Cycles (50 years) on `SILO-09` (31R), `Cold Reserve` (12R), and `Hydro-Thermal Depot 07` (10R).
  - Hardened proportional scarcity-first Foundry manufacturing (`LogisticsSim.get_room_total_stored()`), `force_close` automated breaker resets eliminating rare double-toggle open-circuit deadlocks, degraded-overload repair thresholds (`< 59%`), tripped-breaker downstream patrol priority, IT Core Mainframe preventive upkeep, bounded AI/trace archives, and `RoomAtmosphereSim` sub-stepping + high-population ventilation scaling.
  - Verified **`20 / 20` full 50-year (600-cycle) seeds PASSED** (`builds/soak_v3_8_report.txt`: `99.6%–100.0%` air, `100%` H2O, `0` NaNs, `100%` discrete item conservation across `11,906` physical Spine hauls & `11,049` repairs, strictly bounded archives).
- [x] **Skippable Cutaway-First Contextual Onboarding Hints (`src/sim/ops/onboarding_hints.gd`, `src/ui/contextual_hint_strip.gd`, `src/game/vertical_slice_stage.gd`, `src/tools_runtime/silo_architect_stage.gd`):**
  - Built SceneTree-free `OnboardingHints` (`14` plain-English, zero-raw-ID tips across Chief Engineer, Head of IT, Quartermaster, Observer, Silo Architect, and Survival Lab; persistent prefs in `user://silo_onboarding_prefs.json`).
  - Mounted non-blocking `ContextualHintStrip` (`>= 12px` typography, `>= 48px` Touch buttons, 1-click lens actions, `GOT IT`, `SKIP ALL`, and bottom `HINTS: ON / OFF` toggle) cleanly across both `VerticalSliceStage` and `SiloArchitectStage` with zero overlap at `1600×900`.
- [x] **Live Vulkan `1,200`-Dweller Systemic Profiler & Multi-Platform Release Readiness (`tools/profile_1200_dwellers.gd`, `export_presets.cfg`, `tools/release_sprint.sh`, `project.godot`):**
  - Upgraded `tools/profile_1200_dwellers.gd` to profile BOTH Legacy and 31-Room Systemic `SILO-09` at `1,200` dwellers on live Vulkan (`92.8/99.2 FPS` legacy & `96.8/95.2 FPS` 31R systemic Desktop/Touch `1.4×`, `PROFILE_RESULT: PASS`).
  - Configured Android, Linux, and Windows Desktop presets in `export_presets.cfg` (`0.17.0-v3-8`, `version/code=18`), added `--verify-only` and `--desktop` modes to `tools/release_sprint.sh`, and verified `./tools/release_sprint.sh v0.17.0-v3-8 --verify-only` end-to-end.
- [x] **Regression Suite, Live-Scene UAT & Live Vulkan `1600×900` Visual QA (`tests/simulation/test_v3_8_soak_onboarding_release.gd`, `tools/uat_runner.gd`):**
  - Added `48` `V3-8` tests (`986/986` across `23` suites, `0` failed, `0` script errors) + `4` live-scene `V3-8` UAT checks (`134/134` PASS) and visually inspected 3 live Vulkan `1600×900` captures (`builds/qa_v3_8/01..03*.png`).

### Verification Split & Known Issues
- **Automated Regression, 20-Seed 50-Year Soak, Vulkan 1,200-Dweller Profiler, Art/Blueprint Validation, Visual QA, Release Pipeline (`--verify-only`) & Live-Scene UAT:** **PASSED** (`986/986` tests across `23` suites, `134/134` UAT, `20/20` 600-cycle soak seeds, `96.8/95.2 FPS` systemic `1,200` dwellers, `80/80` art `--validate-only`, `20/20` `--sync-catalog-anchors`, all 4 blueprints CLI-validated `0/0`, `0` bare global `rand*`, `0` audio refs, `0` hardcoded SILO-09 IDs, `0 / 0` art quota).
- **Android APK / Desktop Binaries:** Skipped per owner preference until requested; ready via `./tools/release_sprint.sh v0.17.0-v3-8 [--desktop|--publish]`.
- **Human Playtest Sign-Off (Desktop + Android Hardware Final Release Gate):** **QUEUED FOR OWNER MORNING REVIEW** alongside `V3-7` PR `#16`.

---

## Completed Sprint: `V3-7` (Phase P6A) — Water Pressure Graph, Thermal Zones & Playable Role #3 Quartermaster Evaluation *(AUTOMATED GATES PASSED — commit `cc1bbd8`, PR `#16`)*

### Completed Deliverables
- [x] **Style-A Water, Thermal & Workshop Prop Sheet (`1 / 1` Quota, `assets/props/prop_*`, `art/manifest.json`, `tools/art_pipeline/compile_assets.py`, `data/equipment_catalog.json`):**
  - Generated, compiled, validated (`80/80` `--validate-only PASS`, `20/20` `--sync-catalog-anchors PASS`), and visually inspected 6 new Style-A cutaway props (`prop_water_filter_bank`, `prop_heat_exchanger`, `prop_steam_vent_manifold`, `prop_parts_lathe`, `prop_cargo_dispatch_desk`, `prop_ration_dispenser`) anchored to `room_deep_pump_station.png`, added aqua-blue `"water"` port support to `compile_assets.py`, and wired `V3-5` reserve props (`prop_manifold_valve`, `prop_pressure_cistern`, `prop_coolant_unit`) + `prop_water_pump_skid` into `data/equipment_catalog.json` (`20` total equipment definitions).
- [x] **Deterministic `O(V + E)` `FluidNetworkSim` Water Pressure Graph (`src/sim/world/fluid_network_sim.gd`, `equipment_store.gd`, `blueprint_schema.gd`, `topology_validator.gd`, `blueprint_service.gd`):**
  - Implemented directed pipe islands with strict L/min supply conservation, powered pump pressure, pressurized reserve cistern buffer discharge & surplus refill, Dual-Stage filtration purity (`68%` raw -> `98%` filtered / `52%` failed membrane), real failed-seal leaks, and Chief Engineer `CMD_TOGGLE_FLUID_VALVE` branch isolation.
- [x] **Room-Zone Heat (`temp_c`) & O2/CO2 Exchange (`src/sim/world/room_atmosphere_sim.gd`):**
  - Extended packed-array `O(R + D)` `RoomAtmosphereSim` with per-room temperature (`°C`), O2 (`%`), and CO2 (`ppm`) driven by equipment `heat_output_kw`, water-cooled `cooling_kw`, and occupancy, with locked blast doors hermetically isolating heat and gas across bays (zero per-tile CFD).
- [x] **Playable Role #3 — Quartermaster (Supply & Logistics) (`src/sim/ops/quartermaster_ops.gd`, `src/ui/quartermaster_panel_builder.gd`, `role_slice_panel.gd`, `knowledge_store.gd`, `dept_ai_controller.gd`, `logistics_sim.gd`, `world_state.gd`, `save_manager_v2.gd`):**
  - Added `KnowledgeStore.ROLE_QM` with strict `CommandBus` authority isolation (`CMD_QM_SET_RESERVE_QUOTA`, `CMD_QM_ASSIGN_SQUAD`, `CMD_QM_SET_PRIORITY_LANE`, `CMD_QM_CRAFT_ITEM`, `CMD_QM_DISPATCH_RATIONS`, zero state delta on unauthorized cross-role commands), epistemic no-leak protection, powered Workshop Fabrication Lathe crafting (`scrap_stock` -> spare parts with strict discrete item conservation), Spine Porter squads & priority lanes (`Balanced`, `Parts Express`, `Rations Relief`, `Medical Urgent`), Ration Relief dispatches, 3-role AI cooperation, `enter_role_from_observer(ROLE_QM)`, and bit-exact `SaveManager` v2 reload (including `_fill_room_buffers()` fix for mid-blackout reloads).
- [x] **Cutaway Lenses, Architect `WIRE H2O`, Observer Lab Integration & Showcase Scenario (`src/game/network_graph_overlay.gd`, `vertical_slice_stage.gd`, `silo_architect_stage.gd`, `architect_panel.gd`, `observer_lab_panel.gd`, `hud_overlays.gd`, `data/blueprints/hydro_thermal_07.json`, `data/scenarios/hydro_thermal_07.json`):**
  - Added `F4 WATER` pipe/purity/leak cutaway overlay and `F6 HEAT` thermal/O2/CO2 room overlay (with non-overlapping pill stacking in Observer Lab), `WIRE H2O` wiring tool in Silo Architect, Water/Thermal metrics in `SurvivalReport`, `ENTER AS QUARTERMASTER` in Architect & Observer Lab, a direct `MODE [M]` launch button, and the 10-room, 5-level, zero-lift **Hydro-Thermal Depot 07** showcase (`0` errors / `0` warnings, Seed `7070`, `default_role: "quartermaster"`).
- [x] **Regression Tests, Live-Scene UAT & Live Vulkan `1600×900` Visual QA (`tests/simulation/test_v3_7_fluid_thermal_quartermaster.gd`, `tools/uat_runner.gd`):**
  - Added `62` `V3-7` tests (`938/938` across `22` suites, `0` failed, `0` script errors) + `4` live-scene `V3-7` UAT checks (`130/130` PASS) and visually verified 4 live Vulkan `1600×900` captures (`builds/qa_v3_7/01..04*.png`).

### Verification Split & Known Issues
- **Automated Regression, Blueprint CLI Validate, Art Validation/Sync, Vulkan Visual QA & Live-Scene UAT:** **PASSED** (`938/938` tests across `22` suites, `130/130` UAT, `80/80` art `--validate-only`, `20/20` `--sync-catalog-anchors`, all 4 shipped blueprints CLI-validated `0/0`, `1,200`-dweller `0.999 ms` legacy / `1.470 ms` 31-room systemic, `0` bare global `rand*`, `0` audio references, `0` hardcoded SILO-09 room IDs, `1 / 1` AI quota).
- **Android APK:** Skipped per owner preference until requested.
- **Human Playtest Sign-Off (Desktop — QUARTERMASTER ROLE #3 15-MIN FUN GATE):** **QUEUED FOR OWNER MORNING REVIEW** — Committed & PR'd cleanly on stacked branch `feat/v3-7-fluid-thermal-quartermaster` under explicit overnight autonomous `/goal` instruction while preserving separate human fun-gate sign-off.

---

## Completed Sprint: `V3-6` (Phase P5) — Silo Architect Mode & Observer Survival Laboratory *(LOCKED — HUMAN FUN GATE #2 PASSED, commit `2a42dc1`, PR `#15`)*

### Completed Deliverables
- [x] **Style-A Neutral Concrete Bay Shell Art (`1 / 1` Quota, `assets/rooms/shared/room_modular_shell.*`, `art/manifest.json`, `src/sim/blueprint/blueprint_schema.gd`):**
  - Generated, compiled, validated (`74/74` `--validate-only PASS`, `11/11` `--sync-catalog-anchors PASS`), and visually QA'd `room_modular_shell` (`1024×576`) anchored to `room_deep_pump_station.png`, registered first in `BlueprintSchema.ROOM_TEMPLATES` as **"Empty Concrete Bay Shell"** so player-placed machines read crisply without background clutter.
- [x] **`20×` Accelerated `SimClock`, `SurvivalReport` & Checkpoint-Forked `enter_role_from_observer()` (`src/sim/core/sim_clock.gd`, `src/sim/ops/survival_report.gd`, `src/sim/core/world_state.gd`, `src/sim/core/save_manager_v2.gd`, `src/sim/blueprint/blueprint_service.gd`):**
  - Extended `SimClock.set_speed()` clamp to `20.0` (`1×/2×/4×/10×/20×`) with bit-exact `20×` vs `1×` simulation parity.
  - Built SceneTree-free `SurvivalReport` (`sample`, `get_uptime_pct`, `compute_grade` `S`–`F`, plain-English architectural bottleneck diagnostics, `compare_seeds` 3-seed headless stress comparison, full `SaveManager` v2 serialization).
  - Added transactional `BlueprintService.update_equipment_state()` (with Undo/Redo) for tuning breaker `trip_rating_mw` and generator `rated_supply_mw`, and implemented `WorldState.enter_role_from_observer()` to auto-save a full `SaveManager` v2 Observer checkpoint (`user://saves/lab_fork_*.json`) before locking strict departmental `KnowledgeStore`/`CommandBus` role authority (`dev_lab_enabled = false`, speed clamped `<= 4×`).
- [x] **Player-Facing Silo Architect Mode & Observer Survival Laboratory (`src/tools_runtime/silo_architect_stage.{tscn,gd}`, `architect_panel.gd`, `observer_lab_panel.gd`, `src/game/vertical_slice_stage.gd`, `src/game/equipment_node_view.gd`, `src/ui/hud_overlays.gd`, `src/game/silo_stage.gd`):**
  - Exposed **Silo Architect Mode** from `MODE [M]`, `F11`, and the Live Stage top-bar `ARCHITECT` button — featuring starter/clone library (`NEW 4-LEVEL` with Empty Concrete Bay Shells, `CLONE SILO-09`, `CLONE 12-ROOM`), `user://blueprints/*.json` save/load, starting dwellers/seed/warehouse spare-parts stock, breaker/generator tuning, live plain-English Launch Checklist, touch-safe tap-to-place & tap-to-wire (`>= 48px` Touch / `>= 12px` typography), and 1-click top-bar `▶ SURVIVAL LAB`.
  - Built the **Observer Survival Laboratory** running `1×–20×` (up to `40` fixed steps/frame with `15 Hz` crowd visual throttling at `10×/20×`), strict `observer` authority (ZERO dev fault-injection cheats), Survival Report Card (`S`–`F`), word-wrapped architectural bottleneck cards with `FOCUS BAY`, 3-seed comparison, and side-by-side `ENTER AS ENGINEER` / `ENTER AS HEAD OF IT` buttons that auto-fork into `VerticalSliceStage` (showing custom silo names in the scenario picker, supporting role re-forking from the exact Observer checkpoint, and displaying plain-English display names on `EquipmentNodeView` cutaway callouts).
- [x] **Regression Tests, Live-Scene UAT & Live Vulkan `1600×900` Visual QA (`tests/simulation/test_v3_6_architect_observer_lab.gd`, `tools/uat_runner.gd`):**
  - Added `49` `V3-6` tests (`876/876` across `21` suites, `0` failed, `0` script errors) + `5` live-scene `V3-6` UAT checks (`126/126` PASS, including `1600px` right-edge clipping assertions on both `ArchitectPanel` and `ObserverLabPanel`) and visually verified live Vulkan `1600×900` captures across Architect Mode, `20×` Observer Survival Lab, and Checkpoint-Forked Chief Engineer live play.

### Verification Split & Known Issues
- **Automated Regression, Blueprint CLI Validate, Art Validation/Sync, Vulkan Visual QA & Live-Scene UAT:** **PASSED** (`876/876` tests across `21` suites, `126/126` UAT, `74/74` art `--validate-only`, `11/11` `--sync-catalog-anchors`, all 3 shipped blueprints CLI-validated `0/0`, `1,200`-dweller `1.076 ms` legacy / `1.383 ms` 31-room systemic, `0` bare global `rand*`, `0` audio references, `0` hardcoded SILO-09 room IDs, `1 / 1` AI quota).
- **Android APK:** Skipped per owner preference until requested.
- **Human Playtest Sign-Off (Desktop — HUMAN FUN GATE #2):** **PASSED** — Owner approved Human Fun Gate #2; locking `V3-6` (`0.15.0-v3-6`) on `feat/pivot-v3-systemic-silo` (PR `#15`) and advancing to **`V3-7` (Water Pressure Graph, Thermal/O2 Zones & Quartermaster Role #3)**.

---

## Completed Sprint: `V3-5` (Phase P4B) — Authoring Maturity, Component Art QA & Complete AI Agent CLI *(LOCKED — OWNER APPROVED, commit `2d90768`, PR `#15`)*

### Completed Deliverables
- [x] **Style-A Component Workbench Artwork, Reserve Infrastructure Sheet & Lit Composite QA (`2 / 2` Quota, `art/manifest.json` v0.4.0, `tools/art_pipeline/compile_assets.py`, `src/ui/equipment_workbench_modal.gd`):**
  - Generated 2 Style-A `3×2` chroma-key sheets anchored to `room_deep_pump_station.png`: `props_components_workbench_sheet` (`6` close-up component modules compiled to `assets/components/` with `_n.png`, `_e.png`, `.tres`) and `props_pipes_tanks_sheet` (`6` cutaway infrastructure props with full `equipment_meta` anchors & ports).
  - Upgraded `compile_assets.py` with Godot-2D-lit multi-backdrop composite QA (`art/qa/*_composite_qa.png`) with non-overlapping directional port callouts, workbench component dark-card QA (`art/qa/props_components_workbench_sheet_composite_qa.png`), `--sync-catalog-anchors` (`11/11` PASS), and strict catalog/component art cross-validation inside `--validate-only` (`73/73` PASS).
  - Wired compiled Style-A component artwork cleanly into `EquipmentWorkbenchModal` (both left cutaway assembly strip `SEAL`/`WINDING`/`GAUGE` with zero fault spoiling and right component swap cards, `>= 12px` typography).
- [x] **Complete `tools/blueprint_cli.gd` (`validate`, `mutate`, `simulate`, `compare`, `preview`) & `ScenarioSchema` (`src/sim/blueprint/scenario_schema.gd`, `blueprint_service.gd`, `tools/blueprint_cli.gd`, `tools/blueprint_preview_renderer.gd`):**
  - Built SceneTree-free `ScenarioSchema` (normalization, positive/negative validation, deterministic sorted-key JSON export, `res://data/` + `user://` discovery) and extended `BlueprintService` with `create_blank_blueprint()`, `set_metadata()`, `set_initial_inventory()`, optional equipment `label`, and bit-exact save -> reload SHA-256 hash parity.
  - Completed all 5 CLI subcommands: `validate` (`--blueprint` & `--scenario`), `mutate` (`--blueprint` or `--new-blueprint`), `simulate` (`--role`, hauls/repairs/conservation), `compare` (3-way default counterfactual AND explicit `--script-a` / `--script-b` JSON scripts), and `preview` (real Vulkan GPU cutaway PNG capture + pure-CPU headless schematic PNG fallback).
- [x] **Runtime `ScenarioEditor` Drawer in `SiloWorkbench` & Data-Driven Live Stage Scenario Discovery (`src/tools_runtime/scenario_editor_drawer.gd`, `silo_workbench.gd`, `workbench_toolbar.gd`, `src/game/vertical_slice_stage.gd`, `addons/silo_author/plugin.gd`):**
  - Added `SWITCH BP` and `SCENARIO` buttons to `WorkbenchToolbar`, opening `ScenarioEditorDrawer` (load/create/edit metadata, seed, dwellers, cycles, default role, component wear overrides, primary target dropdowns, live validation, canonical save to `user://scenarios/`, 1-click `▶ TEST IN SIM LAB`, and `PLAY LIVE STAGE`).
  - Replaced hardcoded scenario buttons in `VerticalSliceStage` with a data-driven scenario dropdown scanning `res://data/scenarios/` and `user://scenarios/` automatically (zero hardcoded scenario IDs!).
- [x] **12-Room Zero-Code Content Proof: *"Sub-Sector 09 Cold Reserve"* (`data/equipment_catalog.json`, `data/blueprints/cold_reserve_09.json`, `data/scenarios/cold_reserve_09.json`, `src/sim/world/power_network_sim.gd`):**
  - Added 2 brand-new data-driven equipment variants (`eq_def_cold_reserve_scrubber` -> `prop_reserve_scrubber`, `eq_def_aux_capacitor_bank` -> `prop_aux_capacitor_bank`) and authored the 12-room, 6-level, zero-lift **Sub-Sector 09 Cold Reserve** blueprint purely via `blueprint_cli.gd -- mutate` (`0` errors, `0` warnings, `140` dwellers, `68.0 MW` dual-generator grid, balanced parallel-generator feeder flow conservation).
  - Verified end-to-end playability across **Chief Engineer**, **Head of IT** (blind spot -> relay repair -> verified vs. altered counterfactual audit), and **Autonomous Observer AI** (`100%` part conservation, bit-exact determinism) with zero GDScript edits per content item!
- [x] **Regression Tests, Live-Scene UAT & Live Vulkan `1600×900` Visual QA (`tests/simulation/test_v3_5_authoring_content_proof.gd`, `tools/uat_runner.gd`):**
  - Added `97` `V3-5` tests (`827/827` across `20` suites, `0` failed, `0` script errors) + `5` live-scene `V3-5` UAT checks (`121/121` PASS) and visually inspected live Vulkan `1600×900` screenshots of Cryo-Reserve Workbench component art, `ScenarioEditorDrawer`, Cold Reserve Chief Engineer, and Cold Reserve Head of IT Disclosure.

### Verification Split & Known Issues
- **Automated Regression, All 5 CLI Subcommands, Art Validation/Sync, Vulkan Visual QA & Live-Scene UAT:** **PASSED** (`827/827` tests across `20` suites, `121/121` UAT, `73/73` art `--validate-only`, `11/11` `--sync-catalog-anchors`, `blueprint_cli.gd` `validate`/`mutate`/`simulate`/`compare` default & scripted/`preview` GPU & headless PASS, `0` bare global `rand*`, `0` audio references, `0` hardcoded SILO-09 room IDs, `2 / 2` AI quota).
- **Android APK:** Skipped per owner preference until requested.
- **Human Playtest Sign-Off (Desktop):** **PASSED** — Owner approved `V3-5`; locking `V3-5` (`0.14.0-v3-5`) on `feat/pivot-v3-systemic-silo` (PR `#15`) and advancing to **`V3-6` (Silo Architect Mode & Observer Survival Laboratory — Human Fun Gate #2)**.

---

## Completed Sprint: `V3-4` (Phase P4A) — Full Canonical SILO-09 Systemic Migration & Engine Convergence *(LOCKED — OWNER PLAYTEST PASSED, commit `cba4401`, PR `#15`)*

### Completed Deliverables
- [x] **Canonical 31-Room `SILO-09` Blueprint & 30-Cycle Campaign Scenario (`data/blueprints/silo_09_canonical.json`, `data/scenarios/silo_09_campaign.json`):**
  - Authored full 31-room, 10-level, zero-lift canonical `SILO-09` (`tools/blueprint_cli.gd -- validate`: `0` errors, `0` warnings) with `18` wired machines, `13` power edges across `5` tiered breakers (`eq_breaker_hv_main`, `eq_breaker_crown`, `eq_breaker_it_ops`, `eq_breaker_life_l06`, `eq_breaker_agro_deep`), `12` data edges across `3` data trunk relays, dual scrubbers (`eq_scrubber_l08` + `eq_scrubber_l05`), and warehouse spare-parts stock.
  - Bound canonical **Ticket #01 (`L06` Contested Spare-Parts Shipment)** to real physical hardware (`eq_pump_l06.impeller_seal = 12%`, severed `eq_relay_l06.signal_repeater = 5%`, physical `part_seal` stock in `l04_supply_warehouse`) and disabled timer-spam recurring tickets (`ITOperations._spawn_next_recurring()`) in systemic mode.
- [x] **Eliminated All `183` Hardcoded SILO-09 Room IDs Across `src/` (`src/sim/blueprint/`, `src/sim/`, `src/game/`, `src/ui/`):**
  - Upgraded `BlueprintSchema._infer_legacy_tags()` and `O(1)` cached `BlueprintResolver` tag maps; migrated all `18` scripts (`world_state`, `habitat_sim`, `dweller_store`, `shadow_network`, `it_operations`, `telemetry_monitor`, `vault_and_crises`, `dynasty_politics`, `counter_espionage`, `campaign_director`, `auto_pause_rules`, `shadow_ops`, `silo_stage`, `vault_tab_view`, `desk_tab_view`, `command_palette`, `hud_overlays`, `tactical_hud`, plus systemic modules) with `0` hardcoded `l01_*..l10_*` room IDs remaining in `src/` and `100%` legacy Sprint 0–9 parity.
- [x] **Chief Engineer `StandingPolicies`, 30-Cycle `SystemicCampaign` & Epistemic AI Breaker Patrol (`src/sim/ops/standing_policies.gd`, `systemic_campaign.gd`, `src/sim/people/dept_ai_controller.gd`, `src/sim/world/logistics_sim.gd`, `save_manager_v2.gd`):**
  - Implemented authority-checked Chief Engineer **Standing Maintenance Policies** (`auto_dispatch_hauls`, `auto_routine_repairs`, `auto_reset_cleared_breakers`), full 30-Cycle Act I–III campaign victory/collapse/purge/dismissal gates for BOTH roles, per-cycle Foundry physical spare-parts manufacturing (`LogisticsSim.produce_item()` with `100%` strict conservation), `SaveManager` v2 persistence, and epistemic-clean AI Engineering tripped-breaker downstream branch patrols.
- [x] **UX Clarity Overhaul & Unified Systemic Stage (`src/game/vertical_slice_stage.gd`, `src/ui/role_slice_panel.gd`, `src/ui/hud_overlays.gd`, `src/game/silo_stage.gd`):**
  - Unified `vertical_slice_stage.tscn` for BOTH **Full 31-Room `SILO-09` (30-Cycle Campaign, Seed `9001`)** and **7-Room *Sub-Sector 06* (Seed `6001`)** with prominent launch button in `MODE [M]`, top-bar `SILO-09 (31R)` / `SUB-06 (7R)` switcher, left `ALL` + `L01..L10` Floor Jump Rail, and an impossible-to-miss plain-English **"WHAT'S HAPPENING / NEXT STEP" Guided Objective Banner** with 1-click `FOCUS BAY`.
  - Fixed `RoleSlicePanel` button/scroll right-edge clipping at `1600×900`, pending-haul wording (`Assigning Porter for...`), `F9`/`F10` input-handling order in `silo_stage.gd`, and removed all raw internal IDs from player-facing UI and alerts.
- [x] **`1,200`-Dweller Optimization, Regression Tests, Live-Scene UAT & Live Vulkan Visual QA (`tests/simulation/test_v3_4_silo09_convergence.gd`, `tools/uat_runner.gd`):**
  - Optimized `DwellerStore` (dynamic-mover + Porter index with arrival compaction), `PowerNetworkSim`/`DataNetworkSim` dirty-hash skips, packed `RoomAtmosphereSim`, cached `EquipmentStore` worst-health, `LogisticsSim` dirty flags, and zero-alloc `KnowledgeStore` — bringing `1,200`-dweller `step_fixed(0.20)` down to `1.209 ms` (legacy) and `1.359 ms` (31-room systemic `SILO-09`) at `90.1 FPS` Desktop / `85.8 FPS` Touch `1.4×` on live Vulkan.
  - Added `76` `V3-4` convergence/30-cycle/lockout/perf tests (`730/730` across `19` suites) + `7` live-scene `V3-4` UAT checks (`116/116` PASS, including viewport right-edge clipping guard on Head of IT Disclosure and manual Lockout re-energize guard) and visually inspected live Vulkan `1600×900` screenshots across all states.
  - Resolved both defects reported by Linux Desktop UAT (`builds/desktop-uat/20261202T193441Z-hek6dgw3/SILO-09-desktop-UAT.md`): Ticket #01 & Guided Banner now require clearing Safe Lockout (`powered_ratio >= 0.45`) with a 1-click `RE-ENERGIZE (UNLOCK)` prompt; Head of IT `TICKET #01 DISCLOSURE` card & section headers now clip/fit cleanly inside `1600×900`; `SEND PORTER` now frames the Double-Helix Spine haul route midpoint (`L05`).

### Verification Split & Known Issues
- **Automated Regression, CLI Validate/Compare, Vulkan Profiler, Visual QA & Live-Scene UAT:** **PASSED** (`730/730` tests across `19` suites, `116/116` UAT, `blueprint_cli.gd` `validate` `0/0` & `compare` `counterfactual_diverged: true`, live Vulkan `90.1 FPS` Desktop / `85.8 FPS` Touch `1.4×`, `1.359 ms` 31-room 1,200-dweller sim, `61/61` art `--validate-only`, `0` hardcoded SILO-09 room IDs, `0` global `rand*`, `0` audio references, `0 / 0` AI quota).
- **Android APK:** Skipped per owner preference until requested.
- **AI-assisted desktop checklist (Linux Vulkan, 1600×900)** — `9/11` checkpoints passed. The full campaign launched and both the manual Chief Engineer repair and the verified Head of IT report reached Ticket #01 resolution. The manual guide declared stability with the pump still locked out at 0% line power. Releasing Safe Lockout in the Workbench restored operation. Restoring the data relay also reproduced right-edge clipping around the Head of IT disclosure card. The next desktop retest is to verify that the guide leads to a powered pump and the disclosure controls fit the panel.
- **Human Playtest Sign-Off (Desktop):** **PASSED** — Owner approved `V3-4` desktop UAT; locking `V3-4` (`0.13.0-v3-4`) on `feat/pivot-v3-systemic-silo` (PR `#15`) and advancing to **`V3-5` (Authoring Maturity, Component Art QA & Complete AI Agent CLI)**.

---

## Completed Sprint: `V3-3` (Phase P3) — Physical Parts Logistics, Spine Hauls, Belief-Driven AI & Save v2 *(LOCKED — OWNER PLAYTEST PASSED, commit `5c64d81`, PR `#15`)*

### Completed Deliverables
- [x] **Discrete Room Logistics, `WorkJobQueue` & Conservation (`src/sim/world/logistics_sim.gd`, `src/sim/core/systemic_ops.gd`, `src/sim/core/world_state.gd`):**
  - Replaced abstract part totals with discrete per-room inventory containers (`max_slots`, `items`, `reserved`), deduplicated `WorkJobQueue` (`haul_part`, `repair_component`, `inspect_room`), strict `require_local_part` repair verification, and continuous conservation (`stored + carried + consumed_in_repairs == initial_totals`).
  - Added safe recovery on mid-haul badge revocation, locked blast-door timeouts (`> 12s`), and explicit job cancellation — dropping carried cargo into the worker's current room with zero lost parts or orphaned reservations.
- [x] **Visible Zero-Node Spine Cargo Hauls & Procedural Item Icons (`src/sim/people/dweller_store.gd`, `src/game/crowd_renderer.gd`, `tools/art_pipeline/generate_icons.py`):**
  - Added 3 packed SoA columns (`active_job_id`, `carrying_item_code`, `carrying_qty`) to `DwellerStore` (zero legacy RNG impact, `< 1.8 ms` at `1,200` dwellers) and batched floating cargo badges (`SEAL`, `RELAY`, `COIL`, `RAT`, `MED`, `SCRAP`) in `CrowdRenderer` (`0` extra scene nodes).
  - Generated 6 procedural 4x-supersampled `48×48` discrete item pictograms (`assets/icons/icon_item_*.png`, `0 / 0` AI quota).
- [x] **Physical Belief-Driven `DeptAIController`, Dual-AI Observer & CLI Compare (`src/sim/people/dept_ai_controller.gd`, `tools/blueprint_cli.gd`):**
  - Upgraded AI Engineering to dispatch physical Porter Spine hauls, Technician repairs, and physical walkthrough inspections triggering organic `DISCREPANCY_DETECTED` audits upon arrival.
  - Added zero-player autonomous **Observer AI** mode running both IT AI and Engineering AI together, plus `tools/blueprint_cli.gd -- compare` comparing `observer_baseline`, `it_verified`, and `it_altered` trajectories on the same seed.
- [x] **`SaveManager` v2 + `v1 -> v2` Auto-Migration (`src/sim/core/save_manager.gd`, `src/sim/core/save_manager_v2.gd`, `src/sim/world/equipment_store.gd`, `room_atmosphere_sim.gd`, `src/sim/ops/causal_event_log.gd`, `knowledge_store.gd`):**
  - Upgraded `SAVE_VERSION = 2` with `blueprint_id`, `blueprint_hash` tamper checks, `active_role_id`, dweller cargo columns, full systemic subsystem serialization, mid-haul bit-exact `100`-tick replay parity, and automatic `migrate_v1_to_v2()` backward compatibility.
- [x] **Plain-English Slice UI, Live Logistics Card & `SAVE`/`LOAD`/`OBSERVER AI` Controls (`src/ui/equipment_workbench_modal.gd`, `src/ui/role_slice_panel.gd`, `src/game/vertical_slice_stage.gd`, `src/ui/hud_overlays.gd`):**
  - Replaced raw internal IDs on player-facing controls with plain English (`Life-Support Breaker`, `Spine Data Relay`, `Impeller Seal`, `Supply Bay`, `Air Scrubber Bay`), added live **Spine Logistics & Warehouse** status with item pictograms, 1-tap Porter haul / Crew Repair buttons inside the Workbench, and top-bar `OBSERVER AI`, `SAVE`, and `LOAD` controls.
- [x] **Regression Tests, Live-Scene UAT & Live Vulkan Visual QA (`tests/simulation/test_v3_3_logistics_ai_save_v2.gd`, `tools/uat_runner.gd`):**
  - Added `60` `V3-3` tests (`654/654` across `18` suites, `0` failed, `0` script errors) + `5` live-scene `V3-3` UAT checks (`109/109` PASS); visually inspected live Vulkan `1600×900` Porter mid-Spine `SEAL` haul & Plain-English Workbench captures.

### Verification Split & Known Issues
- **Automated Regression, CLI Compare, Vulkan Profiler, Visual QA & Live-Scene UAT:** **PASSED** (`654/654` tests, `109/109` UAT, `blueprint_cli.gd -- compare` `counterfactual_diverged: true` & `item_conservation_ok: true`, `profile_1200_dwellers.gd` `1.677 ms` sim / `82.8 FPS` Desktop / `91.2 FPS` Touch, `61/61` art `--validate-only`, `0` audio references, `0 / 0` AI quota).
- **Android APK:** Skipped per owner instruction until explicitly requested.
- **Human Playtest Sign-Off:** **PASSED** — Owner approved `V3-3` playtest (noting overall game clarity should be improved with UX polish); locking `V3-3` and advancing to **`V3-4` (Full Canonical SILO-09 Systemic Migration & Engine Convergence)**.

### AI-Assisted Linux Desktop Playthrough

- The [SILO desktop UAT skill](../.agents/skills/silo-desktop-uat/SKILL.md) follows a supplied checklist through the visible game and writes evidence to `builds/desktop-uat/`.
- The V3-3 trial confirmed a visible seal haul, mid-haul Save/Load after switching roles, successful scrubber repair, and autonomous Observer AI recovery.
- The trial found three issues. A pending haul says “Unassigned carrying Impeller Seal” before pickup. Loading a Chief Engineer save from Head of IT clips the right drawer and its **Hide** button at 1600×900. **F10** opens Sub-Sector 06 and logs a null-viewport script error in the campaign input handler. Carry these reproduction cases into the next UX pass.
- A 2 December 2026 rerun on the local working tree at `5c64d81` recorded 3 desktop checkpoints passed, 6 failed, and 4 blocked. The breaker trip and Porter dispatch were absent, mid-haul Save/Load was blocked, and Observer AI showed no recovery sequence. The desktop log recorded startup script errors. The working tree changed before the separate automated runs, which also logged compile errors and reported partial counts of 109 passed / 5 failed for regression and 7 passed / 2 failed for live-scene UAT. This QA session used zero art generations. Next check: rerun the three desktop tests after the vertical slice boots without script errors. Local evidence is in `builds/desktop-uat/20261202T084035Z-g88wpmdk/report.md`.

---

## Completed Sprint: `V3-2` (Phase P2) — Asymmetric Two-Role Vertical Slice -> HUMAN FUN GATE #1 *(LOCKED — OWNER APPROVED, commit `9204de3`, PR `#15`, APK `v0.11.0-v3-2` PUBLISHED)*

### Completed Deliverables
- [x] **Authority-Checked `CommandBus` & Dual-Horizon `0.25×` `SimClock` (`src/sim/core/command_bus.gd`, `src/sim/core/sim_clock.gd`, `src/sim/core/world_state.gd`, `src/sim/core/systemic_ops.gd`):**
  - Enforced strict per-command role/authority permissions in systemic `blueprint_mode` (`"it"` rejected on breakers/lockout/repairs; `"engineering"` rejected on data relays/disclosures/informants/wiretaps; both rejected on `CMD_INJECT_COMP_WEAR` outside `dev_lab`/`scenario_init`) returning `error == "unauthorized_role"` with **zero state signature delta**, while keeping legacy `SILO-09` mode (`470/470` tests) 100% untouched.
  - Added `SimClock.set_tactical_slowmo(enabled)` (`0.25×` Tactical Focus speed over exact `0.20 s` fixed steps with bit-exact replay parity against `1.0×`).
- [x] **Directed `DataNetworkSim`, `CausalEventLog` & Epistemic `KnowledgeStore` (`src/sim/world/data_network_sim.gd`, `src/sim/ops/causal_event_log.gd`, `src/sim/ops/knowledge_store.gd`, `src/sim/people/dept_ai_controller.gd`):**
  - Built two-pass `O(V+E)` `DataNetworkSim` tracing live shortest paths from `eq_it_mainframe` through powered relays (`eq_relay_l03`) and pinpointing the exact broken upstream hop (`repeater_failed` / `unpowered`) when offline.
  - Built bounded `CausalEventLog` (`EVT-0001..`, `parent_id` chains, `dedup_key` zero-duplicate enforcement) and `KnowledgeStore` (`WorldState.get_role_view(role_id, entity_id)`) enforcing zero ground-truth leakage across offline data trunks, supporting Informant human-eyes intel (`-6 CMP`), IT `ReportRecord` filings (`verified` / `alter` / `suppress`), and automatic `DISCREPANCY_DETECTED` (`+22%` IT Suspicion) on physical Engineering walkthroughs.
  - Built baseline belief-driven `DeptAIController` for the non-player counterpart on *Sub-Sector 06* (AI Chief Engineer genuinely repairs `eq_scrubber_01` on `verified` reports, diverts to inspect `r_gen_deck` on `alter` reports, and exposes lies during follow-up walkthroughs; AI Head of IT repairs offline data relays and transmits telemetry advisories).
- [x] **Tactile Chief Engineer Equipment Cutaway Workbench & Head of IT World-Surface (`src/sim/world/equipment_store.gd`, `src/ui/equipment_workbench_modal.gd`, `src/ui/role_slice_panel.gd`, `src/game/signal_pulse_overlay.gd`, `src/game/network_graph_overlay.gd`, `src/game/equipment_node_view.gd`, `src/game/vertical_slice_stage.tscn`, `src/game/vertical_slice_stage.gd`, `src/ui/hud_overlays.gd`, `src/game/silo_stage.gd`):**
  - Built symptom-driven **Equipment Cutaway Workbench** (`0.25×` Tactical Slow-Mo auto-focus, live overload/airflow/vibration gauges without spoiling the answer, wrong-component spare-part consumption, **Safe Lockout (`0%` arc)** vs. **Risky Hot-Swap (`25%` arc tripping upstream breaker)**, and `>= 48px` Touch controls).
  - Upgraded `SignalPulseOverlay.emit_traced_pulse()`, `NetworkGraphOverlay`, and `EquipmentNodeView.update_from_role_view()` so **Head of IT** sees crimson `[NO SIGNAL · BLIND SPOT]` overlays and `LINK DOWN` trunks sparking crimson at `eq_relay_l03`, unlocks the 3-choice **Contextual Disclosure Card** upon relay restoration or Informant query, and never sees hidden faults leaked in either cutaway overlays or the Causal Incident Chain.
  - Wired dedicated `vertical_slice_stage.tscn` on `slice_subsector_06_fault.json` (**Seed `6001`**) with 1-tap same-seed Role Fork switching (`CHIEF ENGINEER (SEED 6001)` vs. `HEAD OF IT (SEED 6001)`), Strategic Lens Bar (`F1`/`F2`/`F3`/`F5`), and 1-tap launch inside `MODE [M]` + `F10`.
- [x] **Regression Tests, Live-Scene UAT, Live Vulkan Visual QA & Local Preview APK (`tests/simulation/test_v3_2_two_role_epistemic.gd`, `tools/uat_runner.gd`):**
  - Added `74` `V3-2` authority, epistemic no-leak, data-trace, slow-mo parity, workbench, and counterfactual AI tests (`594/594` across `17` suites, `0` failed, `0` script errors) + `8` live-scene `V3-2` UAT scenarios (`104/104` UAT PASS).
  - Visually inspected live Vulkan `1600×900` captures of Chief Engineer Workbench, Head of IT Blind Spot, and Head of IT Disclosure states; verified `builds/silo_v2_v0.11.0-v3-2.apk` (`76M`, `versionCode=13`, signed & verified; NOT published pending Human Fun Gate #1).

### Verification Split & Known Issues
- **Automated Regression, CLI, Vulkan Profiler, Visual QA & Live-Scene UAT:** **PASSED** (`594/594` headless tests across `17` suites, `104/104` live-scene UAT across `S0–S9 + V3-1 + V3-2`, `tools/blueprint_cli.gd` valid=`0`, `profile_1200_dwellers.gd` `1.762 ms` sim / `88.3 FPS` Desktop / `90.2 FPS` Touch, `61/61` art `--validate-only` PASS, `0` global `rand*`, `0` audio references, `0 / 0` art quota).
- **Android APK (Release Artifact):** `builds/silo_v2_v0.11.0-v3-2.apk` (`76M`, `versionCode=13`, signed & verified via `apksigner`/`aapt2`).
- **Human Fun Gate #1 Sign-Off (Desktop + Android):** **PASSED** — Owner approved Human Fun Gate #1 (noting UAT instructions should use plain everyday English with zero internal IDs); publishing `v0.11.0-v3-2` and advancing to **`V3-3` (Physical Parts Logistics, Spine Hauls, Belief-Driven AI & Save v2)**.

---

## Completed Sprint: `V3-1` (Phase P1) — Blueprint Schema, Visual Workbench & Live Power/Air Graph Prototype *(LOCKED — USER UAT APPROVED, commit `81e1db6`, PR `#14`, APK `v0.10.0-v3-1` PUBLISHED)*

### Completed Deliverables
- [x] **Style-A Interactive Equipment Sheet & Art Pipeline Validation (`1 / 1` Quota Used, `art/manifest.json` v0.3.0, `tools/art_pipeline/compile_assets.py`):**
  - Generated 1 Style-A `3×2` chroma-key sheet (`props_pivot_equipment_sheet`) producing 6 normal-mapped interactive machines (`prop_breaker_panel`, `prop_data_relay`, `prop_water_pump_skid`, `prop_supply_rack`, `prop_maint_workbench`, `prop_cctv_camera_node`) + added `equipment_meta` anchors/hitboxes/ports to both `props_pivot_equipment_sheet` and existing `props_machines_sheet`.
  - Added `--validate` / `--validate-only` (verifying sizes, `_n.png`/`_e.png`/`.tres`, magenta edge fringe `<= 0.5%`, port bounds `[-0.5, 0.5]`, and `equipment_catalog.json` cross-refs — `61/61` PASS) and multi-backdrop composite QA previews (`art/qa/*_composite_qa.png`), visually inspected.
- [x] **SceneTree-Free Blueprint Platform (`src/sim/blueprint/`, `data/equipment_catalog.json`, `data/blueprints/testbed_subsector_06.json`, `data/scenarios/slice_subsector_06_fault.json`):**
  - Built `EquipmentCatalog` (6 discrete items + 9 equipment defs), `BlueprintSchema` (canonical `v1.0.0`, sorted-key deterministic JSON, SHA-256 hash), `BlueprintResolver` (semantic tag lookup & door/grid geometry for 3–12 levels), `TopologyValidator` (8 error/warning rules), and transactional `BlueprintService` (64-step Undo/Redo + atomic `apply_ops_batch` rollback).
  - Authored the 7-room, 4-level, 48-dweller **Sub-Sector 06 Testbed** (`0` errors, `0` warnings, zero lifts) with real wired Power & Data trunks and calibrated overload trip threshold (`19.5 MW` nominal / `23.0 MW` seized seal vs. `21.0 MW` `eq_breaker_life` trip rating).
- [x] **Authoritative Systemic Equipment, Power & Air Simulation (`src/sim/world/equipment_store.gd`, `power_network_sim.gd`, `room_atmosphere_sim.gd`, `src/sim/core/world_state.gd`, `src/sim/people/dweller_store.gd`):**
  - Implemented `EquipmentStore` (component wear, symptom profiles, 5 compositional operational states), `PowerNetworkSim` (`O(V+E)` directed supply/breaker islands, strict single-source MW conservation, `3.0 sim-s` sustained overload trips shedding only the downstream subtree), and `RoomAtmosphereSim` (`O(R+D)` room-zone air quality, Spine plenum distribution, and blast-door `vent_sealed` isolation).
  - Integrated `WorldState.load_blueprint()` + semantic `DwellerStore` fallback while preserving `legacy_it` mode 100% untouched (`470/470` legacy tests green, `0` perf regression).
- [x] **Shared Cutaway Refactor & Interactive Equipment Views (`src/game/cutaway_layout_builder.gd`, `equipment_node_view.gd`, `network_graph_overlay.gd`, `room_bay_view.gd`, `spine_shaft_view.gd`, `silo_backdrop_frame.gd`, `silo_stage.gd`):**
  - Extracted `CutawayLayoutBuilder` (shrinking `silo_stage.gd` by `-233` lines and removing the hardcoded 10-level floor) and generalized `SpineShaftView` (`has_generator_gantry`) & `SiloBackdropFrame` for arbitrary 3–12 level silos.
  - Wired floor-anchored normal-mapped `EquipmentNodeView` sprites (5 compositional states, clickable hitboxes, port sockets, overview-legible fault/trip chips) and `NetworkGraphOverlay` (orthogonal Spine-routed conduits, live MW flow beads/pills, room `AIR %` haze/badges, and authoring drag-wire previews).
- [x] **Runtime `SiloWorkbench`, Thin Godot `EditorPlugin` & Headless CLI (`src/tools_runtime/`, `addons/silo_author/`, `tools/blueprint_cli.gd`, `src/ui/hud_overlays.gd`):**
  - Built runtime `silo_workbench.tscn` (`SiloWorkbench`, `WorkbenchToolbar`, `WorkbenchPanel`, `GridSnapOverlay`) with Edit Mode (Select, `+Room`, `+Equip`, `Wire Pwr`, `Wire Data`, `Del`, Undo/Redo, live `TopologyValidator` jumps, Save) and 1-click **`▶ TEST RUN`** Sim Lab (Pause/Step/`1×`/`4×`/`10×`, `Inject Scrubber Seal Fault`, live breaker Reset/Open, Lockout, Component Swap, Blast-Door Air Isolation, and `STOP -> EDIT`).
  - Added 1-tap `OPEN SILO WORKBENCH · SUB-SECTOR 06 (V3 TESTBED)` inside `MODE [M]` (plus `F9` hotkey) and updated `export_presets.cfg` to bundle `data/blueprints/*.json` and `data/scenarios/*.json` in Android APKs.
  - Shipped thin 49-line `addons/silo_author/plugin.gd` Editor toolbar launcher and headless `tools/blueprint_cli.gd` (`validate`, `mutate`, `simulate` with exit codes `0`/`2`/`1` and `--json`).
- [x] **Regression Tests, Live-Scene UAT, Vulkan Visual QA & Local Preview APK (`tests/simulation/test_v3_1_blueprint_power_air.gd`, `tools/uat_runner.gd`):**
  - Added `50` `V3-1` unit/invariant/determinism tests + `7` live-scene `V3-1` UAT scenarios (`520/520` tests, `96/96` UAT PASS, `0` script errors, `0` global `rand*` in `src/sim/`, `0` audio references).
  - Visually inspected live Vulkan `1600×900` Edit Mode & Fault Cascade captures and verified `builds/silo_v2_v0.10.0-v3-1.apk` (`76M`, signed & verified; NOT published yet pending human playtest sign-off).

### Verification Split & Known Issues
- **Automated Regression, CLI, Vulkan Profiler & Live-Scene UAT:** **PASSED** (`520/520` headless tests across `16` suites, `96/96` live-scene UAT across `S0–S9 + V3-1`, `tools/blueprint_cli.gd` valid=`0` / invalid=`2`, `profile_1200_dwellers.gd` `1.625 ms` sim / `93.1 FPS` Desktop / `99.4 FPS` Touch, `61/61` art `--validate-only` PASS).
- **Android APK (Release Artifact):** `builds/silo_v2_v0.10.0-v3-1.apk` (`76M`, signed & verified with `apksigner`/`aapt2`, includes `data/blueprints/testbed_subsector_06.json`).
- **Human Playtest Sign-Off:** **PASSED** — User approved `V3-1` playtest gate; publishing `v0.10.0-v3-1` and advancing to **`V3-2` (Asymmetric Two-Role Vertical Slice -> Human Fun Gate #1)**.

---

## Completed Milestone: `V3-0` (Phase P0) — Baseline Lock-In & Canonical Doc Reconciliation *(COMPLETED — commit `15fa693`)*

### Completed Deliverables
- [x] **Owner Pivot Package & Decisions Sign-Off (`DEC-01`–`DEC-10`):** Complete 10-document planning package restored in `docs/pivot_plan/` (`00`–`09`) alongside archived strategic brief `docs/PIVOT_BOOTSTRAP.md`.
- [x] **Clean Sprint 9 Baseline Committed & Published:** Committed pure Sprint 9 deliverables on `feat/sprint-9-determinism-50yr-soak-profiling` (`01efbc8`), opened stacked **PR `#13`**, verified `./tools/release_sprint.sh v0.9.0-sprint9 --publish` (`470/470` tests, `1.594 ms` 1,200-dweller step, `89/89` UAT, `75M` signed APK), and published GitHub Release **`v0.9.0-sprint9`**.
- [x] **Recovery Tag & Pivot Branch Created:** Created & pushed annotated tag **`baseline/pre-pivot-legacy-it`** (`01efbc8`) and branched **`feat/pivot-v3-systemic-silo`** directly off it with zero destructive Git operations.
- [x] **Canonical Documentation Reconciled (History Preserved Verbatim):** Updated `AGENTS.md`, `README.md`, `docs/GDD.md`, `docs/ROADMAP.md`, `docs/CURRENT_SPRINT.md`, `docs/DECISIONS.md` (`ADR-028` Superseded + `ADR-029`–`ADR-038` Accepted), `docs/ART_PIPELINE.md`, and `docs/BOOTSTRAP_PROMPT.md` while keeping all Sprint 0–9 history and `ADR-001`–`ADR-027` intact.
- [x] **Zero-Regression Verification on Pivot Branch:** Re-ran headless regression (`470/470`) and automated live-scene UAT (`89/89`) on `feat/pivot-v3-systemic-silo` before committing `V3-0`.

---

## Completed Sprint: Sprint 9 — Determinism Hardening, 50-Year Bounded-Archive Soak & 1,200-Dweller Profiling *(LOCKED — OWNER APPROVED LEGACY IT BASELINE, APK `v0.9.0-sprint9` PUBLISHED, commit `01efbc8`, PR `#13`, tag `baseline/pre-pivot-legacy-it`)*

### Completed Deliverables
- [x] **1,200-Dweller Sim & Crowd Render Optimization (`src/sim/people/dweller_store.gd`, `src/sim/core/save_manager.gd`, `src/game/crowd_renderer.gd`, `src/game/room_fx_layer.gd`, `src/sim/ops/telemetry_monitor.gd`, `src/ui/monitor_tab_view.gd`):** Implemented exact `5.0 Hz` movement + 4-cohort staggered wellbeing (`1.25 Hz`/citizen, persisted via `wellbeing_parity` in `SaveManager`) plus zero-allocation `CrowdRenderer.update_crowd()` room caching & inline double-helix math, driving `1,200`-dweller `WorldState.step_fixed(0.20)` down to `1.594-1.619 ms` (`1,000` dwellers `1.469 ms`) and live Vulkan rendering to `91.0 FPS` Desktop (`10.98 ms`) / `93.1 FPS` Android Touch `1.4x` (`10.74 ms`).
- [x] **Multi-Decade Bounded Archives & Endless Calibration (`src/sim/people/shadow_network.gd`, `it_operations.gd`, `dynasty_politics.gd`, `vault_and_crises.gd`, `data/campaign_config.json`, `src/sim/ops/campaign_director.gd`):** Added hard caps across all 6 multi-decade archives (`MAX_HANDOVER_LOG = 32`, `MAX_COMPLETED_INCIDENTS = 40`, `MAX_SIGNED_REPORTS = 40`, `MAX_BURIED_ARCHIVE = 32`, `MAX_DOSSIERS = 24`, `MAX_COMPLETED_PLAYS = 32`) and tuned Endless wear scaling (`0.004`/cycle over 30, capped `1.35x`; Campaign Acts 1–3 untouched).
- [x] **Edge-Case & Staffing Hardening (`src/sim/people/department_heads.gd`, `shadow_network.gd`, `dweller_store.gd`, `shadow_ops.gd`, `world_state.gd`):** Hardened simultaneous 5-Head retirements, shortlist duplicate/role cleanup & depleted-pool fallback, missing-Shadow `execute_interim_succession()`, mid-op informant badge-revocation `arrest_informant()`, monotonic `alert_seq`, per-room 3-shift crew balancing, and the zero-RNG post-loop 33-worker Main Generator floor fixing unlucky 800-pop Cycle-1 brownout soft-locks.
- [x] **10-Seed 50-Year Soak, Vulkan Profiler, Test Suite & S9 UAT (`tools/soak_50yr.gd`, `tools/profile_1200_dwellers.gd`, `tests/simulation/test_sprint9_hardening_soak_perf.gd`, `tools/uat_runner.gd`):** Added 31 Sprint 9 hardening/save-parity/soak/perf tests, standalone 10-seed 600-cycle soak CLI, live Vulkan GPU/sim profiler (`1,200` dwellers Desktop + Touch), and 6 live-scene S9 UAT scenarios.

### Verification Split & Known Issues
- **Automated Regression, 50-Year Soak & Live Vulkan Profiler:** **PASSED** (`470/470` headless tests across 15 suites, `10/10` 50-year soak seeds in `159.0s`, `1,200`-dweller `step_fixed(0.20)` avg `1.594 ms` in test runner / `1.619 ms` in live profiler, Desktop `91.0 FPS` / Touch `93.1 FPS`, `0` global `rand*` outside `SeededRandom`, `0` audio references, `0 / 0` AI art quota spent).
- **Automated Live-Scene UAT (`tools/uat_runner.gd`):** **PASSED** (`89/89` checks across `S0–S9`, `0 failed`, `0` script errors; archived at `builds/uat_report_v0.9.0-sprint9.txt`).
- **Android APK (Release Artifact):** `builds/silo_v2_v0.9.0-sprint9.apk` (`75M`, signed & verified with `apksigner` and `aapt2`).
- **Owner Baseline Sign-Off:** **APPROVED (`DEC-01`)** — Locked as `v0.9.0-sprint9` and recovery tag `baseline/pre-pivot-legacy-it` prior to branching `feat/pivot-v3-systemic-silo`.

---

## Completed Sprint: Sprint 8 — Visual Richness & Environmental Storytelling *(LOCKED — USER APPROVED, APK `v0.8.0-sprint8` PUBLISHED, commit `19c7069`, PR `#12`)*

### Completed Deliverables
- [x] **Style-Locked Art Pack 2 (`8 / 8` Quota Used, `art/manifest.json`, `tools/art_pipeline/compile_assets.py`):**
  - 6 new tier room backdrops compiled with Sobel normals & emission masks and wired into `data/silo_layout.json` while keeping `room_it_vault.tres` unique: `room_crown_clinic` (`l02_medical_hospital`), `room_security_post` (`l02_security_hq`), `room_crown_council_chamber` (`l01_council_gallery`), `room_topside_sensor_dome` (`l01_topside_airlock`), `room_deep_workshop` (`l08_engineering_shop`, `l09_turbine_control`, `l09_hv_substation`), and `room_deep_foundry` (`l08_foundry_reclamation`, `l10_sealed_bedrock_vault`).
  - 1 expanded `3×3` diversity portrait sheet (`portraits_diversity_sheet` -> `9` new portraits reaching `27` total across `ShadowNetwork` & `DepartmentHeads` pools).
  - 1 `3×2` chroma-key decal prop sheet (`decal_grime_stain`, `decal_riot_graffiti`, `decal_barricade_scrap`, `decal_spark_conduit`, `decal_warning_hazard`, `decal_steam_vent`).
- [x] **Reactive Room Environmental States & CRT Static (`src/game/room_fx_layer.gd`, `src/game/shaders/crt_static.gdshader`, `src/game/room_bay_view.gd`):** Added per-room `GPUParticles2D` steam (`wear >= 40%`), electrical sparks (`wear >= 65%` / brownout / emergency), stuttering ceiling fluorescent tubes, sweeping crimson emergency strobe cones on lockdowns/riots, conditional grime/graffiti/barricade decals, and unshaded blind-spot CRT static overlay.
- [x] **Cable-Signal Telemetry Pulses (`src/game/signal_pulse_overlay.gd`, `src/game/silo_stage.gd`):** HUD-dispatched IT commands trace color-coded orthogonal packets from `l03_it_core` down Spine risers to target rooms with an arrival ping ring.
- [x] **Cutaway Shaft Depth Haze & Blast-Door Impact (`src/game/cutaway_atmosphere.gd`, `src/game/shaders/shaft_haze.gdshader`, `src/game/cutaway_camera.gd`, `src/game/cutaway_doors_overlay.gd`):** Added drifting translucent subterranean shaft haze (`alpha <= 0.16`) plus damped camera shake trauma and doorway shockwave arcs on blast-door locks.
- [x] **Zero-Node Crowd Visual Tells (`src/game/crowd_renderer.gd`):** Added forward flashlight cones in blackout/brownout rooms, protest placards during strikes/riots, and hurried leaning gait during alarms/lockdowns across the batched `MultiMeshInstance2D` crowd.
- [x] **Headless Tests, Live-Scene UAT & Rendered Verification (`tests/simulation/test_sprint8_art_pack2_atmosphere.gd`, `tools/uat_runner.gd`):** Added 23 Sprint 8 tests + 6 live-scene UAT scenarios (`S8-ArtPack2Assets`, `S8-ReactiveRoomFX`, `S8-CableSignalPulses`, `S8-DoorSlamShakeShockwave`, `S8-AtmosphereShader`, `S8-CrowdVisualTells`) + live Vulkan `1600×900` render inspection.

### Verification Split & Known Issues
- **Automated Regression & Live-Scene UAT:** **PASSED** (`439/439` headless tests across 14 suites, `83/83` live-scene UAT checks across S0–S8, `1,000-dweller` tick `2.843 ms`, `0` global `rand*` in `src/sim/` outside `SeededRandom`, `0` audio references, all new FX scripts `<= 321` lines and `room_bay_view.gd = 473` / `crowd_renderer.gd = 454` lines).
- **Android APK (Release Artifact):** `builds/silo_v2_v0.8.0-sprint8.apk` built, signed, and verified with `apksigner` and `aapt2`.
- **Human Playtest Sign-Off:** **PASSED** — User approved Sprint 8; published `v0.8.0-sprint8` (commit `19c7069`, PR `#12`) and advanced to **Sprint 9 (Determinism Hardening, 50-Year Soaks & Profiling)**.

---

## Completed Sprint: Sprint 7B — Operational QoL, Strategic Lenses, Command Palette, Progressive Tabs, Auto-Pause & Named/Rolling Saves *(LOCKED — USER APPROVED, APK `v0.7.5-sprint7b` PUBLISHED)*

### Completed Deliverables
- [x] **Strategic Cutaway Lenses (`src/game/room_bay_view.gd`, `src/game/silo_stage.gd`, `src/ui/tactical_hud.gd`):** Added 6 live cutaway overlay modes (*Normal*, *Power & Breakers*, *Machinery Wear & Water*, *Civil Unrest Heatmap*, *CCTV Coverage & Blind Spots*, *Suspicion, Wiretaps & Locks*) controlled via the icon-tagged bottom Lens Bar (auto-scaled `>= 48px` in Touch Mode) or `F1–F6` hotkeys.
- [x] **Unified Command & Search Palette (`src/ui/command_palette.gd`, `src/ui/tactical_hud.gd`, `src/game/silo_stage.gd`):** Added fuzzy search (`Ctrl+K` or `FIND` button) spanning all 31 rooms, 5 Department Heads, IT Shadow, Agitators, 800–1,200 dwellers, Vault dossiers, Cold Cases, and Strategic Lenses with instant Enter/tap jump.
- [x] **Progressive Disclosure (`src/sim/ops/campaign_director.gd`, `src/ui/inspector_panel.gd`, `src/ui/save_slots_panel.gd`):** Stages advanced Campaign tabs (`VAULT` & `HEADS` Cycle 2, `SHAD` Cycle 3, `NET` Cycle 4 — or immediately when an item/crisis unlocks) while keeping all 8 tabs clickable anytime and offering a `GUIDED TABS: ON / ALL` toggle.
- [x] **Smart Auto-Pause Engine (`src/sim/ops/auto_pause_rules.gd`, `src/sim/core/world_state.gd`, `src/ui/save_slots_panel.gd`):** Edge-triggered auto-pause watches *Pump/Generator/Scrubber Wear `>= 70%`*, *Emergent Agitator*, *IT Suspicion `>= 75%`*, and *Shadow Succession Ready* without re-pausing on manual resume or stalling headless soaks.
- [x] **Named Save Slots, Rolling 3-Slot Cycle Autosaves & Ironman Mode (`src/sim/core/save_manager.gd`, `src/ui/save_slots_panel.gd`, `src/ui/hud_overlays.gd`):** Added `sanitize_slot_name`, `list_save_slots()`, rolling `autosave_1..3.json` rotation on live Watch Cycle rollovers, dedicated single-slot `ironman_active.json` mode, and full `SaveManager` state fidelity.
- [x] **Headless Tests & Automated Live-Scene UAT (`tests/simulation/test_sprint7b_qol_lenses_autopause_saves.gd`, `tools/uat_runner.gd`):** Added 28 Sprint 7B tests + 6 live-scene UAT scenarios (`S7B-CutawayLenses`, `S7B-CommandPalette`, `S7B-ProgressiveTabs`, `S7B-SmartAutoPause`, `S7B-NamedRollingSaves`, `S7B-TouchAndFonts`).

### Verification Split & Known Issues
- **Automated Regression & Live-Scene UAT:** **PASSED** (`416/416` headless tests across 13 suites, `77/77` live-scene UAT checks across S0–S7B, `1,000-dweller` tick `2.667 ms`, `0` global `rand*` in `src/sim/` outside `SeededRandom`, `0` audio references, all UI scripts `<= 497` lines and `room_bay_view.gd = 456` / `auto_pause_rules.gd = 124` lines).
- **Android APK (Release Artifact):** `builds/silo_v2_v0.7.5-sprint7b.apk` built, signed, and verified with `apksigner` and `aapt2`.
- **Human Playtest Sign-Off:** **PASSED** — User approved Sprint 7B; publishing `v0.7.5-sprint7b` and advancing to **Sprint 8 (Art Pack 2 & Reactive Cutaway Atmosphere)**.

---

## Completed Sprint: Sprint 7A — Look & Feel Lock-In, Android Touch Ergonomics, Cutaway Brightness, Pictogram Icons & IT Systems Monitor *(LOCKED — USER APPROVED)*

### Completed Deliverables
- [x] **Deterministic Pictogram Icon System (`tools/art_pipeline/generate_icons.py`, `assets/icons/icon_*.png`, `src/ui/silo_ui_theme.gd`):** Generated 14 crisp 4x-supersampled `48×48` white-on-transparent industrial pictograms (`power`, `water`, `rations`, `parts`, `compute`, `habitat`, `unrest`, `suspicion`, `clock`, `population`, `informant`, `shadow`, `vault`, `monitor`), cached via `SiloUITheme.icon()` and tinted cleanly by semantic health colors.
- [x] **Cutaway Lighting Calibration & Mobile Brightness Control (`data/sim_config.json`, `src/game/silo_stage.gd`, `src/ui/hud_overlays.gd`):** Lifted shift ambient floors (`[0.44, 0.48, 0.54]` work / `[0.28, 0.32, 0.39]` night + `mobile_ambient_boost: 0.14`) and wired live **Cutaway Brightness (`85%–160%`)** controls in `MODE [M]` so rooms remain legible on phones at normal ~50% brightness.
- [x] **Responsive Android Touch Layout & Camera Gesture Guard (`src/game/silo_stage.gd`, `src/game/cutaway_camera.gd`, `src/ui/tactical_hud.gd`, `src/ui/inspector_panel.gd`, `src/ui/hud_overlays.gd`):** Auto-detects mobile/Android (`1.18` brightness, `1.40` UI scale, Touch Layout), enforces `>= 48px` touch targets across Row 1 controls, 8 Top-Bar metric pills, 10 Level Rail buttons, and 8 Console tabs (`4×2` responsive grid), provides a `CLOSE` drawer header + auto-collapsed initial drawer on touch, adds `UI 100%–160%` scaling + `ScrollContainer` modal support, and switches room picking to release-only (`< 16px` travel & not pinching/dragging).
- [x] **Dedicated IT Systems Monitor & Telemetry Engine (`src/sim/ops/telemetry_monitor.gd`, `src/sim/world/habitat_sim.gd`, `src/sim/core/world_state.gd`, `src/sim/core/save_manager.gd`, `src/ui/sparkline_graph.gd`, `src/ui/monitor_tab_view.gd`):** Added rolling `0.25`-cycle ring-buffer history (`48` samples / 12-cycle window), live Production vs. Drain driver breakdowns, clickable root-cause diagnostics (`GO L09`, `GO L06`, etc.), and a filterable chronological IT System Log accessible via `MON [M]` or tapping any Top-Bar metric pill, with full determinism and `SaveManager` persistence.
- [x] **Zero-Jargon De-Abbreviation & Diegetic Terminal Framing (`src/ui/tactical_hud.gd`, `src/ui/silo_ui_theme.gd`, `src/ui/*_tab_view.gd`):** Replaced unexplained Top-Bar/tab shorthands (`PWR`, `H2O/AIR`, `RAT`, `CMP`, `HAB`, `IT SUSP`, `14C`, `CYC`) with clickable icon pills and plain words (`Compute`, `Rations`, `Suspicion`, `Loyalty`, `Cycles`) framed in double-bevel metallic panels.
- [x] **Headless Tests & Automated Live-Scene UAT (`tests/simulation/test_sprint7a_telemetry_icons_lighting.gd`, `tests/unit/test_stage_smoke.gd`, `tools/uat_runner.gd`):** Added 60 Sprint 7A assertions + 6 live-scene UAT scenarios (`S7A-IconsLoaded`, `S7A-BrightnessLift`, `S7A-SystemsMonitor`, `S7A-TouchLayout`, `S7A-DeAbbreviated`, `S7A-SaveLoadTelemetry`).

### Verification Split & Known Issues
- **Automated Regression & Live-Scene UAT:** **PASSED** (`388/388` headless tests across 12 suites, `71/71` live-scene UAT checks across S0–S7A, `1,000-dweller` tick `2.518 ms`, `0` global `rand*` in `src/sim/` outside `SeededRandom`, `0` audio references, all UI scripts `<= 481` lines and `telemetry_monitor.gd = 423` lines).
- **Android APK (Local Preview Artifact):** `builds/silo_v2_v0.7.0-sprint7a.apk` built, signed, and verified with `apksigner` and `aapt2` (NOT committed or published yet).
- **Human Playtest Sign-Off:** **PASSED** — User approved Sprint 7A Android & Desktop playtest gate; publishing `v0.7.0-sprint7a` and advancing to Sprint 7B.

---

## Completed Sprint: Sprint 6 — Generational Memory, Succession Baggage, Faction Coalitions & Advanced Shadowcraft *(LOCKED — PHASE IV SIM-COMPLETE)*

### Completed Deliverables
- [x] **Data-Driven Sprint 6 Configs (`data/balance_config.json`, `project.godot`, `export_presets.cfg`):** Added `"sprint6"` block (`difficulty_presets` `archivist`/`director`/`puppetmaster`, `population_presets` `500`/`800`/`1200`, `shadow_perks`, `shadow_betrayal`, `generational_memory`, `informants_s6`, and `coalitions` blocs `order_bloc`, `deep_compact`, `civic_front`); bumped version to `0.6.0-sprint6` (`version/code=7`).
- [x] **Generational Memory & Non-Reset Succession Baggage (`src/sim/ops/dynasty_politics.gd`, `src/sim/ops/vault_and_crises.gd`, `src/sim/people/shadow_network.gd`, `src/ui/hud_overlays.gd`, `src/ui/desk_tab_view.gd`):**
  - Buried Vault dossiers and falsified IT reports persist across generational handovers (`buried_archive` + `inherited_baggage`), summarized inside the Legacy Vault Handover modal (`Inherited Perk` & `Inherited Baggage`) rather than wiping the slate clean.
  - Past-generation secrets resurface as `active_cold_case` crises (`DESK!`) resolvable via `RE-BURY` (`CASE_SUPPRESS`), `DISOWN` (`CASE_DISOWN`), or `OWN IT` (`CASE_OWN`).
- [x] **Shadow Specialization Perks & Disloyalty / Defection (`src/sim/people/shadow_network.gd`, `src/sim/ops/dynasty_politics.gd`, `src/ui/shadow_tab_view.gd`, `src/ui/inspector_panel.gd`):**
  - Shadow task focus unlocks inheritable Gen 2+ Director Perks (`Ghost Archivist`, `Field Handler`, `Systems Architect`) shown in `SHADOW [U]` and Handover modals.
  - Alienated or idle high-ambition IT Shadows build `betrayal_risk`; crossing `40%` flashes `SHAD!` with `REASSURE` or `PURGE SHADOW` actions, and hitting `100%` flips the heir into an emergent Whistleblower Agitator.
- [x] **Informant Owed Favors & Security Mole Hunting (`src/sim/ops/dynasty_politics.gd`, `src/sim/people/shadow_network.gd`, `src/ui/network_tab_view.gd`):**
  - Informants surface periodic `owed_favor` demands (`PAY FAVOR`) before doubling Security Mole flip risk; compromised moles leak Suspicion and halve `ORDER_COUNTER_RUMOR` relief until uncovered via `AUDIT (8C)` and countered via `STING MOLE (14C)`.
- [x] **Department Coalitions (`src/sim/ops/dynasty_politics.gd`, `src/ui/heads_tab_view.gd`, `src/ui/inspector_panel.gd`):**
  - Disgruntled or suspicious Department Heads form `ORDER & SECURITY BLOC`, `DEEP GUILD COMPACT`, or `CIVIC WELFARE FRONT` alliances (`HEADS!`) resolvable via `BROKER`, `SPLINTER`, or `CONCEDE`.
- [x] **Difficulty Presets, Population Scaling & Deterministic Seeds (`src/sim/ops/campaign_director.gd`, `src/sim/people/dweller_store.gd`, `src/sim/core/world_state.gd`, `src/sim/core/save_manager.gd`, `src/ui/hud_overlays.gd`, `src/ui/tactical_hud.gd`, `src/game/silo_stage.gd`):**
  - Added `MODE [M]` scenario setup (`ARCHIVIST` / `DIRECTOR` / `PUPPETMASTER`, `500` / `800` / `1200` dwellers, deterministic seed input + `RND SEED`), displayed on the top bar (`SEED #...`), persisted via `SaveManager`, and validated for bit-exact determinism and 30-cycle `Director` Campaign victory.
- [x] **Headless Regression & Automated Live-Scene UAT (`tests/simulation/test_sprint6_generational_memory_coalitions.gd`, `tools/uat_runner.gd`):** Added 51 Sprint 6 unit/sim/balance assertions and 6 live-scene UAT scenarios (`S6-ScenarioSetup`, `S6-ShadowPerkBetrayal`, `S6-BaggageColdCase`, `S6-CoalitionBroker`, `S6-MoleHuntSting`, `S6-SaveLoadDynasty`), including `>= 12px` typography audit.

### Verification Split & Known Issues
- **Automated Regression & Live-Scene UAT:** **PASSED** (`328/328` headless tests across 11 suites, `65/65` live-scene UAT checks across S0–S6, `1,000-dweller` tick `2.203 ms`, `0` global `rand*` calls in `src/sim/` outside `SeededRandom`, `0` audio references, all UI scripts `<= 481` lines).
- **Android APK (Local Preview Artifact):** `builds/silo_v2_v0.6.0-sprint6.apk` built, signed, and verified with `apksigner` and `aapt2` (NOT committed or published yet).
- **Human Playtest Sign-Off:** Android hardware UAT (`v0.6.0-sprint6`) validated simulation depth and pivoted Phase V immediately to **Sprint 7A** (Android touch scaling `>= 48px`, cutaway ambient brightness & calibration slider, pictogram icon system replacing text abbreviations, and dedicated IT Systems Monitor; see **ADR-023**). Sprint 6 locked as Phase IV Sim-Complete without public release; moving to `feat/sprint-7a-visual-touch-icons-monitor`.

---

## Completed Sprint: Sprint 5B — Multi-Front Day-Job Tickets, Spine Logistics, Tier Power Breakers & Rival Counter-Espionage *(LOCKED — USER APPROVED)*

### Completed Deliverables
- [x] **Data-Driven Sprint 5B Configs (`data/it_incidents.json`, `data/balance_config.json`):** Added recurring IT tickets (`badge_ration_sync`, `council_compliance_audit`, `pump_sensor_recal`, `recurring_cadence_cycles: 2.6`), Multi-Front Oversight Neglect thresholds/penalties (`neglect_front_threshold: 2`), Rival Counter-Espionage parameters (`counter_espionage`), Spine Logistics fatigue/congestion tuning (`spine_logistics`), Sub-Sector Tier Breakers (`tier_breakers`: `crown_nonessential`, `mid_hab`, `deep_dorms`, `mw_shed_per_tier: 6.5`), and IT Core Overclock (`it_overclock`: `min_surplus_mw: 6.0`, `compute_regen_mult: 1.35`, `it_core_wear_mult: 1.85`).
- [x] **Multi-Front Day-Job Engine (`src/sim/ops/it_operations.gd`, `src/ui/desk_tab_view.gd`, `src/ui/inspector_panel.gd`):** After Ticket #01 resolves, routine cross-departmental IT tickets spawn on cadence; ignoring `>= 2` departments opens `neglect_fronts` and escalates Suspicion/Unrest (`⚠ MULTI-FRONT OVERSIGHT PRESSURE`), cleared (`-1 front`) via transparent Honest filings, with `DESK!` badge surfacing active tickets, probes, and multi-front pressure.
- [x] **Spine Congestion, Porter Fatigue & Stand-Down (`src/sim/people/dweller_store.gd`, `src/sim/world/habitat_sim.gd`, `src/sim/ops/shadow_ops.gd`, `src/ui/ops_tab_view.gd`):** Tracks cross-floor `spine_commuters` into `spine_congestion_pct` and `porter_fatigue_pct`, throttles Porter ration/parts deliveries by `-35%` at `>= 65%` fatigue, and adds `BIAS_REST` (`REST ROTATE`) with `0` upfront or ongoing Suspicion penalty to recover fatigue rapidly.
- [x] **Sub-Sector Tier Breakers & IT Core Overclock (`src/sim/world/habitat_sim.gd`, `src/sim/core/world_state.gd`, `src/ui/ops_tab_view.gd`):** Added `CMD_TOGGLE_TIER_BREAKER` (dropping tier MW load, blacking out non-essential dorm/cafeteria bays, and draining target Head loyalty) coupled with `CMD_TOGGLE_IT_OVERCLOCK` (`>= 6.0 MW` grid surplus activates `+35%` Compute regen at `1.85x` `l03_it_core` wear and `+1.8` Suspicion/Cycle).
- [x] **Rival Counter-Espionage (`src/sim/ops/counter_espionage.gd`, `src/sim/core/save_manager.gd`, `src/ui/desk_tab_view.gd`, `src/ui/inspect_tab_view.gd`):** Added Signature Audit Probes triggered on falsified IT signatures (`>= 32%` Suspicion) or high heat (`>= 50%`) with `SCRUB` (`PROTO_SPOOF`), `DEFLECT` (`PROTO_WIRETAP`), and `ADMIT` responses, plus Canary Wiretap Traps (`>= 55%` Suspicion) with `CMD_CANCEL_WIRETAP` (`PULL WIRETAP SAFELY (2 CMP)`) in `INSP [I]`, atomic Save/Load & `compute_state_signature()` parity.
- [x] **Headless & Live-Scene UAT Verification (`tests/simulation/test_sprint5b_day_job_logistics_breakers.gd`, `tools/uat_runner.gd`):** 36 new Sprint 5B assertions + 6 live-scene UAT checks (`S5B-TierBreakers`, `S5B-Overclock`, `S5B-PorterRest`, `S5B-RecurringDesk`, `S5B-AuditProbe`, `S5B-CanaryWiretap`) passing.

### Verification Split & Known Issues
- **Automated Regression & Live-Scene UAT:** PASSED (`277/277` headless unit/sim/soak tests across 10 suites, `59/59` live-scene UAT checks across S0–S5B, `0` errors/warnings/leaks, `0` global `rand*` calls in `src/sim/`, `0` audio references).
- **Android APK (Release Artifact):** `builds/silo_v2_v0.5.5-sprint5b.apk` built, signed, and verified with `apksigner` and `aapt2`.
- **Human Playtest Sign-Off:** **PASSED** — User approved Sprint 5B desktop/Android playtest gate; advancing to Sprint 6.

---

## Completed Sprint: Sprint 4 — "First Watch" Campaign Prototype & Release Gate *(LOCKED)*
- User sign-off recorded: `#2` (Campaign lock & Vault decryption) **PASS**, `#3` (Fixed-timestep & Act I pacing) **PASS**, `#4` (Atomic Save/Load calendar & state) **PASS**, `#5` (Mode Switcher -> Endless) **PASS**, `#1` (Android APK in-place upgrade over `v0.3.0-sprint3`) **deferred / assumed good**.
- Clean commit `ec836c1` published with verified APK + UAT report (`v0.4.0-sprint4`, PR `#6`).

---

## Completed Sprint: Sprint 5 — Vertical Slice: "The Contested Spare-Parts Shipment" & Mediated Evidence *(LOCKED — USER APPROVED)*

### Completed Deliverables
- [x] **Data-Driven Incident & Multi-Channel Balance Config (`data/it_incidents.json`):** Zero magic numbers; defines `contested_parts_shipment` on `l06_water_reservoir_tanks` vs. `l09_main_generator_cavern` (`deadline_cycles: 1.65`, `hold_extension_cycles: 0.55`, stakeholder stances, plain-language Cycle-1 prompt and Channel 1–3 briefs explaining `CCTV`, `Badge Logs`, and `Deep Word`, Honest / Alter / Expire trade-offs, and problem-first Vault hook).
- [x] **Mediated IT Operations & Repair-Hold Engine (`src/sim/ops/it_operations.gd`, `src/sim/core/world_state.gd`, `src/sim/world/habitat_sim.gd`, `src/sim/core/save_manager.gd`, `src/sim/people/shadow_network.gd`):**
  - `L06` begins in a CCTV blind spot with an active `repair_hold_cycles` window so Engineering genuinely waits for IT's verification rather than bypassing the choice.
  - Multi-channel evidence model: **Sensor Trend** (falling pressure ±18% unverified), **CCTV & Badge Logs** (`CMD_REPAIR_CCTV_RELAY` / 10 CMP restores camera & badge swipes; an Informant physically in the blind room provides free `HUMAN EYES · INF` feed), and **Deep Informant Word** (0 CMP with a Deep Informant or 8 CMP contact query, cutting Labor ration-panic grievance by >50% when filing honestly).
  - Three defensible filings (**File Honestly**, **Alter Report**, **Hold / Stall**), full atomic Save/Load & `WorldState.compute_state_signature()` parity, plus `ShadowNetwork.acknowledge_handover()` dictionary-aliasing fix preserving `vault_handover_log`.
- [x] **M1/M2A/M2B Game-UI Hierarchy, Bundled Typography & Semantic Palette (`assets/fonts/*`, `src/ui/silo_ui_theme.gd`, `src/ui/hud_overlays.gd`, `src/ui/tactical_hud.gd`, `src/ui/inspector_panel.gd`, `src/ui/*_tab_view.gd`):**
  - Bundled open-source `DejaVuSans` & `DejaVuSansMono` TTFs (`assets/fonts/`) with strict `>= 12px` body/meta floor and `>= 14px` framed section headers (`SiloUITheme`), 2-row non-clipping `80px` top bar, auto-sizing Cycle-1 banner (`HUDOverlays`), and widened `560px` right console.
  - Modularized all 7 console tabs (`InspectTabView`, `OpsTabView`, `VaultTabView`, `ShadowTabView`, `NetworkTabView`, `HeadsTabView`, `DeskTabView`, all `< 450` lines) with 1-line plain-language intros, unified red/amber/green/cyan semantic highlighting, and synchronous `remove_child()` cleanup.
  - Upgraded `DeskTabView` (`DESK [T]`) with `2×2` live Room/Dept/Global provenance (`[ROOM L06]`, `[ROOM L09]`, `[TOP BAR · GLOBAL]`, `[DEPT · HEADS [H]]`), side-by-side 3-column filing cards (`FILE HONESTLY`, `ALTER REPORT`, `HOLD & STALL`) with `CASE FOR` / `RISKS` visible without hover, Visible Consequences Briefing, and Signed IT Reports Ledger.
- [x] **M1–M3 Cutaway Blind-Spot Polish (`src/game/room_bay_view.gd`, `src/game/silo_stage.gd`):**
  - High-contrast unshaded crimson `CCTV OFFLINE · SENSOR` (`#FF3B36`) & cyan `HUMAN EYES · INF` (`#4BC8D6`) cutaway chips, non-truncating room bay title tags (`[POWERED]` preserved cleanly across `1×1` & `2×2` rooms), and `0.34` focus zoom on `l09_main_generator_cavern`.
- [x] **M3 Onboarding Documentation, Extended Automated Tests, Rendered Screenshots & Local APK (`docs/DECISIONS.md`, `docs/ONBOARDING_LESSONS.md`, `docs/ROADMAP.md`, `tests/unit/test_stage_smoke.gd`, `tools/uat_runner.gd`, `tools/capture_uat_screens.gd`):**
  - Added **ADR-020** (`docs/DECISIONS.md`), synthesized Sprint 5 UI/copy takeaways in `docs/ONBOARDING_LESSONS.md`, and linked lessons into Sprint 5, Sprint 7, and Sprint 10 of `docs/ROADMAP.md`.
  - Extended unit tests (`241/241` across 9 suites) and live-scene UAT (`53/53` across S0–S5, incl. `S4-HandoverLog`, `S5-Typography`, `S5-SemanticColors`, `S5-DeskComparison`, `S5-Provenance`, `S5-PlainCopy`), plus `1600×900` Vulkan screenshot harness `tools/capture_uat_screens.gd` and verified local APK `builds/silo_v2_v0.5.1-sprint5.apk`.

### Verification Split & Known Issues
- **Automated Regression & Live-Scene UAT:** PASSED (`241/241` headless unit/sim/soak tests across 9 suites, `53/53` live-scene UAT checks across S0–S5, `10/10` rendered `1600×900` Vulkan screenshots verified, `0` errors/warnings/leaks, `0` global `rand*` calls in `src/sim/`, `0` audio references).
- **Known Issues:** None blocking.
- **User Playtest & Lock-In:** Sprint 5 locked after desktop UAT + M1–M3 game-UI, semantic color, plain-language copy, and side-by-side Ticket #01 overhaul; advancing to Sprint 5B.
