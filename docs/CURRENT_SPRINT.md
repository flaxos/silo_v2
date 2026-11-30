# CURRENT_SPRINT.md — Active Sprint Tracker

```text
ACTIVE SPRINT: Sprint 4 — "First Watch" 30-Cycle Campaign & Generational Endless Mode (READY TO START)
PREVIOUS:      Sprint 3 — Smoke-and-Mirrors Chains, Blackmail & Rebellions (LOCKED, UAT PASSED, APK v0.3.0-sprint3 RELEASED)
ART QUOTA:     Sprint 3 spent 0 / 2 generations
TESTS:         147 passed, 0 failed across 7 suites (0 errors, 0 warnings, 0 memory leaks)
AUTO UAT:      33 passed, 0 failed across S0-S3 live-scene UAT suites (`tools/uat_runner.gd`)
ANDROID APK:   builds/silo_v2_v0.3.0-sprint3.apk (66M, com.flaxos.silov2, arm64-v8a/armeabi-v7a, signed & verified)
PERF:          1,000-dweller full WorldState.step() avg = 1.823 ms
```

---

## Completed Sprint: Sprint 3 — Smoke-and-Mirrors Event Chains, Blackmail & Rebellions *(LOCKED & RELEASED)*

### Completed Deliverables
- [x] **Data-Driven Chain, Secret, Relic & Dilemma Configs (`data/event_chains.json`, `data/balance_config.json`)**
- [x] **Chainable Incident & Misdirection Engine (`src/sim/ops/vault_and_crises.gd`):** Scapegoat Cascade, Phantom Leak, Contraband Frame-Up + Smoke Cover window.
- [x] **Legacy Vault UI & Blackmail Dossiers (`src/ui/vault_tab_view.gd`, `VAULT [V]`):** Coerce (aborts Security Raid when targeting Graves!), Leak, Bury + Relics Locker + Topside Feed Dilemmas.
- [x] **Cutaway Strikes, Riots & IT-Core Security Raid (`RoomBayView`, `CrowdRenderer`, `VaultAndCrises`):** Interactive 85%+ Raid escalation window, barricades, Wiretap LEDs, agitated crowd clustering.
- [x] **Automated UAT & Android APK Release Automation (`tools/uat_runner.gd`, `tools/release_sprint.sh`, `export_presets.cfg`, `.github/workflows/sprint-release-apk.yml`):** Mobile Vulkan renderer (`mobile`), 1-finger touch pan + 2-finger pinch zoom in `CutawayCamera`, live-scene 33-check UAT harness, and verified signed Android APK published to GitHub Releases.
- [x] **Human UAT & Log Verification:** Latest desktop `godot.log` verified 0 errors/warnings with all Sprint 3 mechanics firing cleanly; conditionally approved by user and locked in. Post-UAT design findings (adding the **Normal IT Operations Day Job** ticket queue + multi-front neglect backlash in Sprint 5, enforcing **Mediated Surveillance / No Magic Cursor** in Sprint 5, and scheduling a **Full Diegetic Lore-Authentic IT Terminal UI Overhaul** in Sprints 7–8) captured in `docs/GDD.md`, `docs/ROADMAP.md`, and `docs/DECISIONS.md` (ADR-014).

---

## Next Active Sprint: Sprint 4 — "First Watch" 30-Cycle Campaign & Generational Endless Mode (Feature Complete!)
- **Deliverables:**
  1. **30-Cycle "First Watch" Escalation Director:** Data-driven 3-Act pacing curve (Act I Inherited Decay → Act II Faction Fracture & Rival Succession → Act III Compounding Deep Failure + Political Reckoning).
  2. **Campaign Shadowcraft Discovery & Legacy Vault Decryption Tree:** Progressive unlocking/research of covert IT protocols across Acts I–III in Campaign Mode (`unlock_all_protocols: false`), while keeping `unlock_all_protocols: true` for Automated UAT & Sandbox/Endless testing.
  3. **5 Distinct Campaign Endings:** *The Unseen Hand*, *The Glass Silo*, *Iron Spine*, *Purged From the Vault*, and *Dark Silo* — with statistical post-mortem & legacy summary.
  4. **Multi-Generational Endless Mode:** Seamless "Continue Into Next Generation" handoff after Victory + standalone Endless start, generational birth replacement keeping population healthy, escalating habitat entropy, and multi-generation Legacy Vault log.
  5. **Save / Load Foundation:** Reliable JSON world snapshot save & load preserving full `DwellerStore`, Shadows, Vault dossiers, unlocked protocols, Relics, active chains, and RNG seed.
  6. **Automated Sprint 4 UAT + Android APK Release (`v0.4.0-sprint4`).**
