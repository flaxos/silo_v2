# CURRENT_SPRINT.md — Active Sprint Tracker

```text
ACTIVE SPRINT: Sprint 5 — Narrow Vertical Slice: "The Contested Spare-Parts Shipment" & Mediated Evidence (LOCKED — USER APPROVED, READY FOR SPRINT 5B)
PREVIOUS:      Sprint 4 — "First Watch" 30-Cycle Campaign Prototype, Save/Load Hardening & Release Gate (LOCKED, #2-#5 PASS, #1 Android Device Deferred/Assumed Good, APK v0.4.0-sprint4 RELEASED)
ART QUOTA:     Sprint 5 spent 0 / 2 generations
TESTS:         241 passed, 0 failed across 9 suites (incl. 31 Sprint 5 vertical-slice tests, Campaign compatibility & 14 M3 UI/typography/semantic/zoom regressions; 0 errors/warnings/leaks)
AUTO UAT:      53 passed, 0 failed across S0-S5 live-scene UAT suites (`builds/uat_report_latest.txt`, `builds/uat_report_v0.5.0-sprint5.txt`)
ANDROID APK:   builds/silo_v2_v0.5.0-sprint5.apk (com.flaxos.silov2, versionCode=5, arm64-v8a/armeabi-v7a, signed & verified)
PERF:          1,000-dweller full WorldState.step() avg = 1.93 ms | Fixed 5 Hz (0.20 s) sim step + 60 FPS crowd interpolation
```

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
