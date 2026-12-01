# ONBOARDING_LESSONS.md — Sprint 5 Fresh-Player UAT & Onboarding Takeaways

Synthesis of fresh-player UAT findings and UI/UX solutions validated during the Sprint 5 vertical slice (*"The Contested Spare-Parts Shipment"*), establishing concrete design rules for **Sprint 7** (Progressive Disclosure, Lenses & UX Flow) and **Sprint 10** (Guided Watch Missions / UAT-as-Tutorial).

---

## 1. Core Lessons From Sprint 5 Fresh-Player UAT

### Lesson 1: Cycle-1 Role Grounding & Immediate Stakes
- **Problem observed:** Opening alerts and prompts that jump straight into internal jargon (*"L06 sensor drift"*, *"Hold window"*) leave first-time players unsure who they are in the Silo or why they hold leverage.
- **What worked (`data/it_incidents.json`, `src/ui/hud_overlays.gd`):**
  - Grounding the player's identity in one plain sentence (*"You run SILO-09's cables, cameras, and official logs"*) establishes IT's mediation role immediately.
  - Naming the concrete conflict (`8.0 Spare-Parts` held by Chief Engineer Vance while `L06 CCTV is offline`) and providing a single highlighted action (`OPEN TICKET DESK [T]`) inside an auto-sizing non-clipping banner gets players straight into their first meaningful choice.

### Lesson 2: Plain-Language Channel Explanations (*What*, *Who/When*, *Why*)
- **Problem observed:** Players saw three evidence actions without grasping why checking more than sensors mattered.
- **What worked (`data/it_incidents.json`, `src/ui/desk_tab_view.gd`):**
  - **Sensor Telemetry (`NOISY ~±18%`):** Explicitly states why gauge drift is *not proof* for Engineering.
  - **CCTV & Badge Logs (`OFFLINE` -> `VERIFIED`):** Plainly explains what a dark camera hides (*piston wear & crew door swipes*) and the two ways around it (*Repair `10C` or post an Informant in L06*).
  - **Deep Word / Informants (`UNCHECKED` -> `VERIFIED`):** Plainly explains what querying Deep contacts checks (*why shifts slowed*) and its concrete payoff (*forewarns stewards, cutting Labor backlash by `>50%` on an Honest filing*).
  - Adding a 1-line orientation intro at the top of each of the 7 console tabs (`INSP`, `OPS`, `VAULT`, `SHAD`, `NET`, `HEADS`, `DESK`) eliminates mystery over where any system lives.

### Lesson 3: Semantic Visual Hierarchy & High-Contrast `CCTV OFFLINE`
- **Problem observed:** Amber `CCTV OFFLINE` indicators blended into amber section headers and `POWERED` labels, while prose and live variables shared identical monochrome styling.
- **What worked (`src/ui/silo_ui_theme.gd`, `src/game/room_bay_view.gd`):**
  - Rendering cutaway `CCTV OFFLINE · SENSOR` borders, brackets, and chips on an unshaded `DiegeticOverlay` in high-contrast crimson (`#FF3B36`) ensures blind spots pop out regardless of shift lighting, while `HUMAN EYES · INF` reads distinctly in cyan (`#4BC8D6`).
  - Locking one strict semantic palette across all tabs (`#FF4D4A` Critical/Offline/Redacted/Falsified, `#F2B449` Warning/Unverified/Drift, `#45D68A` Powered/Online/Verified/Nominal, `#4BC8D6` Intel/Informant/Compute, `#D6E2E8` Prose, `#8FA4B0` Muted labels) lets players tell narrative text apart from live state at a glance.

### Lesson 4: Live Stat Provenance (Distinguishing Room, Dept & Global Metrics)
- **Problem observed:** Players referenced `Pump Wear`, `Spare Parts`, `Compute`, and `Engineering Loyalty` inside Ticket #01 without knowing whether a metric lived on the top bar, inside a specific room, or inside `HEADS [H]`.
- **What worked (`src/ui/desk_tab_view.gd`):**
  - A compact `2×2` **Live Telemetry & Stat Provenance** grid explicitly prefixes every metric by source: `[ROOM L06]`, `[ROOM L09]`, `[TOP BAR · GLOBAL]`, and `[DEPT · HEADS [H]]`.
  - Pre-check `[UNVERIFIED · ~±18%]` updates live to exact `66%` + `[CCTV LIVE]` the moment evidence is verified, visually proving cause and effect without extra tutorials.

### Lesson 5: Side-by-Side Decision Framing Without Hover-Only Trade-Offs
- **Problem observed:** Stacking options vertically or hiding costs/consequences inside hover tooltips forced players to memorize numbers between cards (and fails completely on touch/Android).
- **What worked (`src/ui/desk_tab_view.gd`):**
  - Widening the console (`436px -> 560px`) allows a true 3-column `HBoxContainer` (`FILE HONESTLY`, `ALTER REPORT`, `HOLD & STALL`) where Compute cost, parts destination (`PARTS → L06` vs `L09`), `CASE FOR`, and `RISKS` sit side by side above/at the fold without relying on hover tooltips.

### Lesson 6: Typography, Containment & Cutaway Label Floor
- **Problem observed:** `9–12px` fallback fonts, right-edge top-bar clipping at `1600×900`, `460px` room title truncation (`[POWE`), and `0.44` over-zoom on `3×2` rooms broke visual legibility.
- **What worked (`assets/fonts/`, `src/ui/tactical_hud.gd`, `src/game/room_bay_view.gd`, `src/game/silo_stage.gd`):**
  - Bundling `DejaVuSans` / `DejaVuSansMono` with a strict `>= 12px` UI floor and `>= 14px` framed section headers (`SiloUITheme`).
  - Reflowing the top bar into 2 crisp rows (`80px`), sizing room bay tags dynamically to available bay width (shortening only room names so `[POWERED]`/`[BROWNOUT]` never clips), and using `0.34` focus zoom for `>2400px` mega-chambers (`L09`).

---

## 2. Concrete Recommendations for Future Sprints

### For Sprint 7 — Progressive Disclosure, Lenses & UX Flow Audit
1. **Apply `SiloUITheme` & `2×2` Provenance Pattern Across New QoL Views:** Keep the Command Palette (`Ctrl+K`) and Causality Timeline strictly on `>= 12px` typography and the unified red/amber/green/cyan semantic palette so causal cover-ups (`[FALSIFIED]` vs `[VERIFIED]`) match `DESK` and `VAULT` visually.
2. **CCTV & Informant Strategic Lens (`Hotkeys 1–6`):** Reuse the crimson `#FF3B36` (`CCTV OFFLINE`) vs cyan `#4BC8D6` (`HUMAN EYES · INF`) vs green `#45D68A` (`CCTV LIVE`) visual language in Lens #5 (*CCTV Coverage & Blind Spots*) so players immediately recognize cutaway signals learned in Cycle 1.
3. **Preserve Non-Hover Decision Clarity (Desktop + Android):** Never place critical cost, destination, or backlash consequences exclusively inside `tooltip_text`; keep tooltips as secondary flavor/shortcut hints while displaying primary trade-offs inline in side-by-side cards.

### For Sprint 10 — Diegetic "Vault Handover" Onboarding & Guided Watch Missions
1. **Use Ticket #01 as Guided Watch Mission #1 ("Your IT Day Job & Mediated Evidence"):** Build directly on Cycle 1's opening prompt and `DESK [T]` flow instead of inventing a disconnected tutorial screen—let Mission #1 guide the player through reading noisy sensors -> repairing `L06` CCTV (or posting an Informant) -> checking Deep Word -> comparing Honest vs Alter side-by-side.
2. **Keep Mission Prompts Role-Grounded & Plain-Language:** Follow the Sprint 5 copy standard across Missions #2–#6: state *what* the tool is in world terms, *why* the player uses it, and *who* reacts differently, with a `SKIP` / `DISMISS` option matching `HUDOverlays`.
3. **Enforce Automated UI Regression Gates in `uat_runner.gd`:** Carry forward Sprint 5's automated assertions (font-size floor, `1600×900` top-bar containment, semantic color separation, side-by-side card geometry, and live provenance updates) whenever new tabs, modals, or tutorial overlays are added.

---

## 3. Sprint 6 Android UAT Findings (Look, Feel, Touch & Visual Language)

Android hardware playtesting of `v0.6.0-sprint6` surfaced critical UX and visual barriers that supersede adding more simulation mechanics until Phase V resolves look, feel, and mobile usability (**ADR-023**):

1. **Android Touch Scaling & Hit-Target Floor (Sprint 7A):** A `1600×900` desktop `canvas_items` layout with `26–36px` buttons and `12px` metadata is too small for thumb navigation on phones. Mobile/touch viewports require adaptive UI scaling (`100%–160%`), a strict `>= 48px` touch button height, and a collapsible Console drawer so the cutaway stays playable.
2. **Cutaway Brightness Floor & Mobile Calibration (Sprint 7A):** `data/sim_config.json` shift ambient values (`0.11–0.24`) leave the subterranean rooms unreadable on mobile displays without cranking phone screen brightness to `100%`. Raise ambient luminance floors cleanly and expose an in-game **Brightness / Contrast slider**.
3. **Pictogram Icons & Zero Cryptic Abbreviations (Sprint 7A):** Text shorthands (`PWR`, `H2O/AIR`, `RAT`, `CMP`, `SUSP`, `CYC`, `INF`, `FLASH`, `8C·2R`) force players to decode jargon before playing. Every resource, meter, cost, and currency needs a consistent visual pictogram paired with clear plain-language labels and a compact tap-to-inspect legend.
4. **Dedicated IT Systems Monitor & Live Logs (Sprint 7A):** Monitoring Silo power, water, compute, unrest, and suspicion requires its own diagnostic view showing real-time fluctuation curves/sparklines, production vs. drain breakdown, root-cause links (`GO TO ROOM`), and chronological IT logs.
5. **Freeze Mechanics & Stage Concept Introductions (Sprint 7A -> 7B -> 10):** Lock in look, feel, terminal vibe, and progressive UI disclosure before expanding mechanics further, then structure Sprint 10's Guided Tutorial Missions to introduce icons, currencies, and the IT Systems Monitor one concept at a time.
