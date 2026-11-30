# CURRENT_SPRINT.md — Active Sprint Tracker

```text
ACTIVE SPRINT: Sprint 5B — Multi-Front Day-Job Tickets, Spine Logistics, Sub-Sector Breakers & Counter-Espionage (LOCKED — USER APPROVED UAT PASS, READY FOR SPRINT 6)
PREVIOUS:      Sprint 5 — Narrow Vertical Slice ("The Contested Spare-Parts Shipment" & Mediated Evidence, LOCKED — USER APPROVED, APK v0.5.0-sprint5 PUBLISHED)
ART QUOTA:     Sprint 5B spent 0 / 0 generations
TESTS:         277 passed, 0 failed across 10 suites (incl. 36 Sprint 5B tests + 31 Sprint 5 tests + Campaign compatibility; 0 errors/warnings/leaks)
AUTO UAT:      59 passed, 0 failed across S0-S5B live-scene UAT suites (`builds/uat_report_latest.txt`, `builds/uat_report_v0.5.5-sprint5b.txt`)
ANDROID APK:   builds/silo_v2_v0.5.5-sprint5b.apk (com.flaxos.silov2, versionCode=6, arm64-v8a/armeabi-v7a, signed & verified local preview; SHA256 46402b814e355701d3e2dd8bdb2b350aa4f9a1a028147fe4f236549c64ac5776)
PERF:          1,000-dweller full WorldState.step() avg = 2.255 ms | Fixed 5 Hz (0.20 s) sim step + 60 FPS crowd interpolation
```

---

## Active Sprint: Sprint 5B — Routine Ticket Desk, Spine Porter Logistics, Tier Power Breakers & Rival Counter-Espionage *(LOCKED — USER APPROVED)*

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
