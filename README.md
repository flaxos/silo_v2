# SILO v2

> **A living, physically interconnected subterranean silo is the primary game. Your departmental seat determines what you can see, what you can touch, and how you bend the machine — or the people running it — to survive.**

`silo_v2` is a systemic subterranean simulation, cutaway survival management game, and institutional thriller built in **Godot 4.4.1** (Desktop Vulkan Forward+ & Android Vulkan Mobile).

### Development Baseline & Active Pivot (`v0.9.0-sprint9` → `V3` Systemic Cutaway)
- **Locked Legacy IT Golden Baseline (`v0.9.0-sprint9` / `baseline/pre-pivot-legacy-it`):** Complete 10-level, 31-room cutaway (`SILO-09`), zero-lift monumental double-helix Spine, `500–1,200` persistent dwellers in 1 `MultiMeshInstance2D` draw call (`1.59 ms` sim step, `91+ FPS` Desktop / `93+ FPS` Android Touch), IT Shadow-Ops, Legacy Vault, Generational Succession, 30-Cycle First Watch Campaign + 50-Year Endless soak (`10/10` seeds), Android touch ergonomics (`>= 48px`), IT Systems Monitor, Strategic Lenses, `470/470` headless tests, and `89/89` live-scene UAT.
- **Active Evolution (`feat/pivot-v3-systemic-silo`, `V3-0` → `V3-8`):** Expanding SILO into a physically wired systemic cutaway (real Power, Air, Data, and Logistics networks; interactive inspectable equipment; asymmetric **Head of IT** and **Chief Engineer** playable roles; shared runtime **SiloWorkbench** / **Silo Architect Mode**; and belief-driven autonomous Department AI).

---

## Documentation Index

- **[Game Design Document (`docs/GDD.md`)](docs/GDD.md)** — Revised living-cutaway thesis, Dual-Horizon Time, IT & Chief Engineer asymmetric roles, Legacy Vault lore, and anti-v1 guardrails.
- **[Master Roadmap (`docs/ROADMAP.md`)](docs/ROADMAP.md)** — Complete Sprint 0–9 historical record + dependency-aware Pivot Roadmap (`V3-0`–`V3-8`) with Human Fun Gates #1 & #2.
- **[Active Sprint (`docs/CURRENT_SPRINT.md`)](docs/CURRENT_SPRINT.md)** — Live sprint status, test/UAT/profiling metrics, art quota tracker, and next deliverables.
- **[Architecture Decision Records (`docs/DECISIONS.md`)](docs/DECISIONS.md)** — Full architectural ledger (`ADR-001`–`ADR-038`).
- **[Pivot Planning Package (`docs/pivot_plan/`)](docs/pivot_plan/00_EXECUTIVE_SUMMARY_AND_AUDIT.md)** — Approved 10-document architectural specification covering simulation physics, departmental gameplay, authoring workbench, equipment catalog, art pipeline, Silo Architect mode, and sprint acceptance criteria.
- **[Agent Guardrails (`AGENTS.md`)](AGENTS.md)** — Operating model, folder boundaries, epistemic UI boundary, and release verification contract.
- **[AI Art Pipeline (`docs/ART_PIPELINE.md`)](docs/ART_PIPELINE.md)** — Style-A art bible, sheet-first quota multiplier, equipment anchor/port metadata, and Godot 4 normal/emission compiler.
- **[Antigravity Bootstrap Prompt (`docs/BOOTSTRAP_PROMPT.md`)](docs/BOOTSTRAP_PROMPT.md)** — Copy-paste kickoff prompt for executing active sprints cleanly.

---

## Verification & Tooling Commands

For screenshot-backed Linux playthroughs, open this repo in local Codex and invoke
`$silo-desktop-uat` with a Gemini checklist or the active sprint's playtest goals.
The [desktop UAT skill](.agents/skills/silo-desktop-uat/SKILL.md) drives a separate
Godot window and saves the report, screenshots, input trace, and engine log under
`builds/desktop-uat/`. Use these results as AI-assisted QA alongside owner playtesting.

```bash
# Headless regression & performance test suite (15 suites, 470+ tests)
godot --headless -s tools/test_runner.gd

# Automated live-scene End-to-End UAT harness (S0-S9+)
godot --headless -s tools/uat_runner.gd -- --report builds/uat_report_latest.txt

# 10-seed 50-year (600 Watch Cycle) generational soak verifier
godot --headless -s tools/soak_50yr.gd

# Live Vulkan Desktop (1600x900) & Android Touch (1.4x) 1,200-dweller profiler
DISPLAY=:0.0 godot --windowed --resolution 1600x900 -s tools/profile_1200_dwellers.gd

# Clean-commit verification + signed Android APK build (add --publish for GitHub Release)
./tools/release_sprint.sh v0.9.0-sprint9

# Style-A AI Art Asset Compiler (diffuse, Sobel normals _n.png, emission _e.png, .tres, 2x2 QA)
python3 tools/art_pipeline/compile_assets.py
```
