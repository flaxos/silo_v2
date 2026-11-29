# SILO v2

> **Playable core loop first. Atmosphere and visual readability first. Simulation depth only where the player can see it, feel it, and exploit it.**

`silo_v2` is a subterranean institutional thriller and cutaway survival management game built in **Godot 4.4+**. You run an aging vertical underground habitat housing **500–1,200 persistent dwellers** from the shadows as **Head of Information Systems (IT)** — wielding telemetry spoofing, framing, algorithmic bias, surveillance, covert informants, and generational **Shadow succession** against **Habitat Integrity**, **Civil Unrest**, and **IT Suspicion**.

---

## Documentation Index

- **[Game Design Document (`docs/GDD.md`)](docs/GDD.md)** — Core pillars, Watch Cycles time model, The Spine & Legacy Vault lore, Thin People / Thick Rooms architecture, Shadow-Ops playbook, and anti-v1 guardrails.
- **[Master Roadmap (`docs/ROADMAP.md`)](docs/ROADMAP.md)** — Full 11-sprint plan (Sprints 0–10) from Playable Vertical Slice → Feature Complete → Deep Features → QoL → Visual Polish → Hardening & Release.
- **[Active Sprint (`docs/CURRENT_SPRINT.md`)](docs/CURRENT_SPRINT.md)** — Current Sprint 0 deliverables, Art Pack 1 quota budget, and playtest acceptance gate.
- **[Agent Guardrails (`AGENTS.md`)](AGENTS.md)** — Operating model and rules for Antigravity sessions.
- **[AI Art Pipeline (`docs/ART_PIPELINE.md`)](docs/ART_PIPELINE.md)** — Style-A art bible, sheet-first quota multiplier, and Godot 4 normal/emission map compiler.
- **[Antigravity Bootstrap Prompt (`docs/BOOTSTRAP_PROMPT.md`)](docs/BOOTSTRAP_PROMPT.md)** — Copy-paste kickoff prompt to launch Sprint 0 and subsequent sprints.

---

## AI Art Asset Compiler

Compile raw Style-A assets from `art/raw/` into Godot-ready diffuse, multi-scale Sobel normal maps (`_n.png`), emission masks (`_e.png`), `CanvasTexture` (`.tres`), and 2×2 dynamic-light QA sheets (`art/qa/`):

```bash
python3 tools/art_pipeline/compile_assets.py
```
