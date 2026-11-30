# CURRENT_SPRINT.md — Active Sprint Tracker

```text
ACTIVE SPRINT: Sprint 2 — Shadows, Succession & Covert Informant Network
STATUS:        COMPLETED & HUMAN-PLAYTEST APPROVED (UAT PASSED)
PREVIOUS:      Sprint 1 — Playable Core Loop (LOCKED, UAT PASSED, PR #3 OPEN)
ART QUOTA:     Sprint 2 spent 1 / 2 generations (`portraits_crowd_agitators_sheet` 3x3 -> 9 Style-A portraits)
TESTS:         119 passed, 0 failed across 6 suites (0 errors, 0 warnings, 0 memory leaks)
PERF:          1,000-dweller full WorldState.step() avg = 2.045 ms
```

---

## Active Sprint: Sprint 2 — Shadows, Succession & Covert Informant Network

### Player-Facing Goal
Pick and train your own **IT Shadow** from the real 800-dweller population (and step into their shoes via **Generational Succession Handover**), meddle in **Rival Department Heads' Shadow shortlists** via Aptitude Record Rigging, recruit regular dwellers across strata into a **Covert Informant Network**, and handle **Emergent Agitators & Whistleblowers** promoted organically from neglected floors or high IT Suspicion.

### Deliverables Checklist
- [x] **Sprint 2 Style-A Art Pack Addition (`1 / 2` quota spent):** Generated, compiled, and visually QAed `portraits_crowd_agitators_sheet` (`3×3` → 9 new `256×256` portraits in `assets/portraits/`), expanding total dossier portrait pool to **18 Style-A portraits**.
- [x] **Flat Aptitude & Covert-Role Population Columns (`src/sim/people/dweller_store.gd`, `data/balance_config.json`):** Added compact 1-byte `tech_skill`, `discretion`, `ambition`, and `role_flags` (`ROLE_INFORMANT`, `ROLE_IT_SHADOW`, `ROLE_RIVAL_SHADOW`, `ROLE_AGITATOR`) columns plus real-population Shadow/Department candidate filters and annual Silo aging (every 12 Watch Cycles).
- [x] **IT Shadow & Player Succession Handover (`src/sim/people/shadow_network.gd`, `src/ui/shadow_tab_view.gd`):**
  - Filter real 800+ citizens by `ALL / TECH / DISC / TRUST`, designate 1 IT Shadow (`14 CMP`), physically reassigning them into `l03_it_core`.
  - Assign live shadowing tasks (`IDLE`, `TELEMETRY`, `VAULT`, `FIELD`) and grant **Legacy Vault Access** (`16 CMP · +3.5 Susp`) to build Readiness & Trust.
  - Full **Generational Succession Handover** (voluntary at `>= 50%` Readiness, automatic at Director retirement age `62`, or **Emergency Vault Handover** rescue during an IT Purge at `>= 60%` Readiness + Vault Access): you become your Shadow (`Gen 2+`), inherit their portrait/traits, reset IT Suspicion cleanly, and record the handover in the Legacy Vault Archive!
- [x] **Rival Department Head Shadows & Aptitude Record Rigging (`src/sim/people/department_heads.gd`, `src/ui/inspector_panel.gd`):**
  - All 5 Department Heads maintain real 2-candidate Shadow shortlists (**Hardliner** frontrunner vs. **Pliant** runner-up) drawn from real department workers.
  - `+RIG` / `-SINK` Aptitude Ledger controls flip which Shadow leads (with a **40% Compute & Suspicion discount** when an Informant is tailing that Head!).
  - Annual aging & retirement promote each Head's active Shadow into actual department leadership with their portrait and IT affinity.
- [x] **Covert Shadow Faction — Informant Network (`src/sim/people/shadow_network.gd`, `src/ui/network_tab_view.gd`):**
  - Recruit up to 8 regular dwellers straight from any Citizen Dossier (`INSPECT` tab) via **Ration Perk** (`14 CMP`), **Career Favor** (`18 CMP`), or **Badge Leverage** (`12 CMP`).
  - Active informant orders: passive **Watch** (`-0.35 Susp/Cycle`), **Covert Counter-Rumor Whisper** (`10 CMP`, calms stratum unrest), **Tail Rival Head** (`12 CMP`, unlocks `-40%` rigging discount), or **Dismiss**.
- [x] **Emergent Agitators & Whistleblowers (`src/sim/people/shadow_network.gd`, `src/ui/network_tab_view.gd`):**
  - High-grievance citizens (`>= 68%`) organically promote into named **Emergent Agitators** (`+Unrest/Cycle`); low-trust citizens under elevated IT Suspicion (`>= 42%`) promote into named **Whistleblowers** (`+Suspicion/Cycle`) — each with a portrait, dynamic agenda, camera locate button, and counterplay (**Discredit**, **Co-opt**, or **Revoke Badge**).
- [x] **Cutaway Crowd Visual Tells & Modular 5-Tab HUD (`src/game/crowd_renderer.gd`, `src/ui/inspector_panel.gd`, `src/ui/tactical_hud.gd`):**
  - Distinct MultiMesh tints + floating overhead diamond markers for your **IT Shadow** (emerald), **Informants** (phosphor-cyan), and **Emergent Flashpoints** (pulsing crimson-gold) — zero extra citizen scene nodes.
  - 5-tab console (`INSPECT [I]` | `OPS [O]` | `SHADOW [U]` | `NET [N]` | `HEADS [H]`), jump-to-citizen reticle tracking, top-bar Gen/Shadow/Informant/Flashpoint counter, live `SHADOW*`/`SHADOW✓`/`NET(N!)` tab badges, styled dark-industrial helper tooltips on every button & telemetry chip, upright `QuadMesh` citizen/Porter silhouettes (legs flush on concrete floors), and **Legacy Vault Succession Handover Modal**.
- [x] **Automated Headless Verification:**
  - `godot --headless --import --quit`: `0` errors, `0` warnings.
  - `godot --headless -s tools/test_runner.gd`: **119 passed, 0 failed across 6 suites**, `0` ObjectDB leaks, upright silhouette pixel assertion, tooltip coverage assertions, bit-exact Sprint 2 determinism replay.
- [x] **Human Desktop Playtest Gate:** Passed user UAT after upright dweller silhouette fix, full styled helper tooltips, tab badges, and Guided Tutorial Missions roadmap update; approved to advance to Sprint 3.

---

## Next Logical Step (Upon Sprint 2 Gate Approval)
Commit/PR Sprint 2 and advance `docs/CURRENT_SPRINT.md` to **Sprint 3 — Smoke-and-Mirrors Event Chains, Blackmail Vault, Contraband Relics & Riots/Rebellions**.
