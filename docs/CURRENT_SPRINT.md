# CURRENT_SPRINT.md — Active Sprint Tracker

```text
ACTIVE SPRINT: Sprint 4 — "First Watch" 30-Cycle Campaign Prototype, Save/Load Hardening & Release Gate (OPEN — HARDENED, AWAITING CLEAN COMMIT & DEVICE SIGN-OFF)
PREVIOUS:      Sprint 3 — Smoke-and-Mirrors Chains, Blackmail & Rebellions (LOCKED, UAT PASSED, APK v0.3.0-sprint3 RELEASED)
ART QUOTA:     Sprint 4 spent 0 / 2 generations
TESTS:         196 passed, 0 failed across 8 suites (incl. 49 Sprint 4 tests & real fresh-start 30-cycle passive-vs-active benchmarks; 0 errors/warnings/leaks)
AUTO UAT:      41 passed, 0 failed across S0-S4 live-scene UAT suites (`builds/uat_report_v0.4.0-sprint4.txt`)
ANDROID APK:   builds/silo_v2_v0.4.0-sprint4.apk (66M, com.flaxos.silov2, versionCode=4, arm64-v8a/armeabi-v7a, signed with persistent cert 49fe466d... — local preview; must rebuild from clean commit for --publish)
PERF:          1,000-dweller full WorldState.step() avg = 1.786 ms | Fixed 5 Hz (0.20 s) sim step + 60 FPS crowd interpolation
```

---

## Active Sprint: Sprint 4 — "First Watch" Campaign Prototype & Hardening *(OPEN — ALL P0/P1 REVIEW GAPS CLOSED, READY FOR CLEAN-COMMIT RELEASE & DEVICE GATE)*

### Completed Deliverables & Closed Review Findings (ADR-016, ADR-017)
- [x] **30-Cycle "First Watch" 3-Act Campaign Prototype (`data/campaign_config.json`, `src/sim/ops/campaign_director.gd`):** 3-Act escalation curve (Act I Inherited Decay → Act II Faction Fracture → Act III Great Strain), 6 decryptable Legacy Vault protocols across 3 layers (`-35%` Shadow Vault Study discount; `unlock_all_protocols: false` in Campaign vs. `true` in Endless/UAT), 5 distinct endings, and seamless Multi-Generational Endless Mode handoff.
- [x] **[P0 Closed] Purge-Recovery Succession Transition (`src/sim/ops/campaign_director.gd`, `src/sim/people/shadow_network.gd`):** Added `CampaignDirector.clear_ending_on_recovery()` + unpause inside `execute_player_succession()` so emergency succession out of `OUTCOME_PURGED` clears `purged_from_vault` and allows Cycle 30 Victory cleanly (verified in both unit tests and live-scene UAT `S4-PurgeRecover`).
- [x] **[P0 Closed] Atomic, Pre-Validated Save/Load + Complete Calendar Fidelity (`src/sim/core/save_manager.gd`, `src/sim/core/world_state.gd`):**
  - Atomic writes (`path.tmp` → rotate prior valid slot to `path.bak` → rename to `path`).
  - Full `SimClock` calendar serialization (`year`, `cycle_in_year`, `cycles_per_year`, `seconds_per_cycle`, `phase`, `sim_elapsed_seconds`, shift thresholds) included in `WorldState.compute_state_signature()`.
  - Strict `SaveManager.validate_snapshot()` checks every section, all 25 `DwellerStore` packed array lengths, and room-index bounds BEFORE touching live state — rejecting incomplete/damaged version-1 saves with zero out-of-bounds errors and zero live-world mutation.
- [x] **[P1 Closed] Fixed-Timestep Simulation Determinism & Fresh-Start Campaign Pacing (`src/sim/core/world_state.gd`, `src/sim/core/sim_clock.gd`, `src/game/crowd_renderer.gd`, `data/balance_config.json`, `src/sim/world/habitat_sim.gd`, `src/sim/ops/vault_and_crises.gd`):**
  - `WorldState.step_fixed()` executes exact `0.20 s` (5 Hz) simulated increments with per-frame commuter interpolation in `CrowdRenderer` — verified bit-exact RNG & state parity across **30 FPS, 60 FPS, `1x`, and `4x` speeds**.
  - Fixed Cycle-1 3-shift staffing power deficit & calibrated Engineering repair cadence + unresolved Topside grievance drift: verified across 3 seeds (`1337`, `2026`, `777`) that **passive baselines** survive Act I cleanly then decay organically into `Dark Silo` in Act II–III (`C15`, `C23`, `C22`), while **fresh-start active strategies using strictly ordinary `CommandBus` actions** reach **Cycle 30 Victory** (*The Glass Silo* / *The Unseen Hand*).
- [x] **[P1 Closed] Clean-Commit Single-Path Android Release Gate (`tools/release_sprint.sh`, `.github/workflows/sprint-release-apk.yml`):**
  - `./tools/release_sprint.sh --publish` hard-fails on dirty Git trees or mismatched tags and logs exact commit SHA, tree state, APK SHA-256, signing cert digest, and separate human sign-off status in every UAT report.
  - Removed automatic tag-push release clobbering and ephemeral-keystore publishing from `.github/workflows/sprint-release-apk.yml`.

### Separate Automated vs. Human Sign-Off Status
- **Automated Verification:** PASSED (`196/196` headless unit/determinism/soak tests, `41/41` live-scene UAT checks across S0–S4, `0` errors/warnings/leaks, dirty-tree `--publish` guard verified).
- **Desktop 2-Min UAT:** PASSED (initial Campaign prototype flow).
- **Clean-Commit Android Release & Real-Device Install/Upgrade Sign-Off:** PENDING — commit Sprint 4 cleanly on `feat/sprint-4-campaign-endless-save`, rebuild/publish `v0.4.0-sprint4` from the clean commit (same persistent signing cert `49fe466d...` as `v0.3.0-sprint3`), and verify install/upgrade + playtest on Android before closing Sprint 4.

---

## Next Sprint (After Sprint 4 Gate): Sprint 5 — Narrow Vertical Slice: "The Contested Spare-Parts Shipment" (Alpha 1.0 Core Loop Gate)
- **Master Design Litmus Test (`docs/GDD.md`, ADR-018):** Engineering decides what to repair, Deep Labor decides whether to keep working, and the Council decides what to tell the public — IT's leverage comes from deciding **what each learns, when they learn it, and what evidence they can act on**.
- **Narrowed 5-Minute Vertical-Slice Deliverables:**
  1. **One Contested Three-Faction Incident:** Failing `L06` Deep Water Pump + Engineering Ticket + one contested Spare-Parts shipment (Engineering wants an accurate reading before redirecting parts; Deep Labor wants to know if rationing is coming; Council wants time before any public announcement).
  2. **Three Defensible Choices (Real Trade-Offs Beyond Compute):** *File Honestly* (parts go to `L06`, *but* exposes shortfall immediately → Labor ration anxiety & Council blowback), *Alter the Report* (buys one shift of calm, *but* delays parts / leaves `L06` vulnerable under an auditable falsified IT signature), or *Hold & Check Evidence* (cross-check sensor trend, CCTV/badge log, or informant word while the shipment clock ticks).
  3. **Specific Multi-Channel Uncertainty & Readable Cutaway:** Architecture stays orienting while uncertainty splits cleanly across **sensors** (what), **CCTV / badge logs** (who/when), and **Informants** (why).
  4. **Concrete 5-Minute Behavioral Payoff & Opening Prompt:** One short Cycle-1 prompt + visible resolution within 5 minutes showing **who got the parts**, **what happened to water service**, and **who now trusts IT less (and why)** — with problem-first Vault decryption hooks.
  5. **Fresh-Player Validation Gate:** Ask a fresh player *"What did you think would happen? What actually happened? What would you try next time?"* If players explain the consequences and disagree on the best choice, expand into Sprint 5B!
