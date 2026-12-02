# ART_PIPELINE.md — SILO v2 Quota-Smart AI Art Pipeline

This pipeline produces cohesive, dynamically-lit **Style-A** cutaway assets for Godot 4 while keeping AI image generations strictly budgeted (**~15–25 total generations for 80–110+ production assets**).

---

## 1. Visual Standard (Style A)

- **Look:** Gritty hand-inked painterly subterranean industrial cutaway (*This War of Mine* × *Barotrauma* × *Alien* retro-industrial tech).
- **Framing Rule:** Strictly orthographic side-on elevation — horizontal floor slab at bottom, horizontal ceiling bulkhead at top, vertical left/right walls. Zero isometric tilt. Zero baked characters, UI, or text.
- **Grid Sizes (64px tile unit):**
  - Standard Room Bay: `1024 × 576` (`16 × 9` tiles — native 16:9 ratio, zero vertical crop!)
  - Monumental Spine Segment: `768 × 576` (`12 × 9` tiles — double-helix stairs & wide landing platforms, zero lifts)
  - Narrow Utility Bay: `512 × 576` (`8 × 9` tiles)
  - Dossier Portraits: `256 × 256`

---

## 2. How the Multiplier Works

| Asset Class | Generation Strategy | Assets Produced per 1 Gen |
|---|---|---|
| Room Backdrops | 1 wide 16:9 orthographic cutaway anchored to `room_deep_pump_station.png` | 1 base room shell (reusable across tiers via lighting + props!) |
| Props & Machines | `3×2` sheet on flat `#FF00FF` chroma-key backdrop | **6 isolated transparent props** + normal + emission + `.tres` |
| Dossier Portraits | `3×3` square head-and-shoulders contact sheet | **9 high-res portraits** |
| Crowd Dwellers | Clean stylized silhouette / department jumpsuit sprite strip (tinted in shader) | **500–1,200 animated dwellers** in 1 `MultiMeshInstance2D` draw call |

---

## 3. End-to-End Workflow

### Step 1: Register in `art/manifest.json`
Add your asset entry (type `room_backdrop`, `prop_sheet`, `prop`, or `portrait_sheet`) with its `raw_path`, `out_dir`, `target_size`, and `prompt_subject` / `prompt_items` / `prompt_subjects`.

### Step 2: Print the Style-Locked Prompt
```bash
python3 tools/art_pipeline/compile_assets.py --print-prompt <asset_id>
```

### Step 3: Generate via Antigravity `image-generator` (Style-Anchored!)
Pass the printed prompt **plus** an approved Style-A reference image (e.g. `assets/rooms/deep_mechanical/room_deep_pump_station.png`) to Antigravity's `image-generator` subagent so brushwork, line weight, and grime stay locked across every asset. Save the raw output into `art/raw/<asset_id>_raw.png`.

### Step 4: Compile Into Godot 4 Assets
```bash
python3 tools/art_pipeline/compile_assets.py --id <asset_id>
# Or compile everything in manifest.json:
python3 tools/art_pipeline/compile_assets.py
```

The compiler automatically performs:
1. Grid slicing (for `prop_sheet` / `portrait_sheet`).
2. Chroma-key alpha extraction & magenta spill suppression (for props).
3. Exact grid scaling (`1024×576`, `256×256`, etc.).
4. **Style-Bible Palette Harmonization** (nudges shadows/highlights into the shared concrete/steel/sodium grade while protecting cool cyan/green CRT hues).
5. **Multi-Scale Sobel Normal Map (`_n.png`)** blending fine texture detail with coarse structural bevels.
6. **Emission Mask (`_e.png`)** isolating self-lit amber lamps, CRT screens, and LEDs.
7. **Godot 4 `CanvasTexture` (`.tres`)** bundling diffuse + normal map.
8. **2×2 QA Preview (`art/qa/<id>_qa.png`)** including a simulated Godot 2D dynamic lighting test!

### Step 5: Inspect QA Sheet Before Wiring
Open `art/qa/<id>_qa.png` and verify:
- Straight orthographic floor/ceiling/walls (no perspective drift).
- Clean normal map relief without noisy static.
- Emission mask illuminates *only* bulbs/screens/LEDs (walls stay black).
- Clean transparent edges on sliced props (zero magenta fringe).

---

## 4. Godot 4 Dynamic Lighting Wiring Pattern

For every room bay node in `src/game/`:
- **`Sprite2D` (Base):** Assign `res://assets/rooms/.../<id>.tres` (`CanvasTexture` with diffuse + normal map). Affected by scene `CanvasModulate` (dark subterranean ambient) and room `PointLight2D` nodes.
- **`Sprite2D` (Emission Overlay):** Child node using `res://assets/rooms/.../<id>_e.png` with a `CanvasItemMaterial` set to `light_mode = Unshaded` and `blend_mode = Add`. Modulate its alpha/color directly by room backup/power state so CRT screens stay eerily lit during blackouts!
- **`PointLight2D` (Room Lamps):** Warm sodium-amber (`#E8A24A`) overhead lights whose energy animates smoothly with room power state, brownout flicker, and emergency crimson alert states.

---

## 5. Interactive Equipment Metadata, Anchors, Port Offsets & Compositional Operational States (`ADR-036`)

To support physically interactive equipment across rooms (`V3-1`+) without re-painting all 13 existing backdrops or burning 5× AI art quota on per-state machine variants:

### 5.1 Three-Layer Room Composition
1. **Layer A — Architectural Shell:** Existing normal-mapped Style-A room backdrops serve as structural bays (concrete arches, recessed fixtures, depth shading).
2. **Layer B — Simulation-Owned Equipment (`EquipmentNodeView`):** Clickable normal-mapped machine sprites anchored to floor slabs (`anchor: "floor_center"`) or bulkheads (`anchor: "wall_mount"`) with normalized hitboxes and typed network port sockets (`power`, `data`, `air`, `fluid`).
3. **Layer C — Compositional Operational States (1 Sprite → 5 Live States):**
   - `OFF / ISOLATED`: Emission alpha `0.05`, desaturated steel modulate, lockout tag badge.
   - `OPERATING`: Emission alpha `1.0` subtle pulse, active status indicator, subtle operating shimmer.
   - `DEGRADED` (`component_health < 60%`): Flickering amber emission + `decal_grime_stain` + light steam particles.
   - `FAULTED` (`component_health == 0%` or `TRIPPED`): Pulsing crimson emission + `decal_spark_conduit` + electrical arcs + unshaded fault badge.
   - `REPAIRED / TUNED`: Brief phosphor-cyan pulse ring + restored steady emission glow.

### 5.2 Backward-Compatible `art/manifest.json` `equipment_meta` Extension
Prop sheets and props may carry an optional `equipment_meta` dictionary keyed by sliced asset ID:

```json
"equipment_meta": {
  "prop_breaker_panel": {
    "footprint_tiles": [2, 3],
    "anchor": "floor_center",
    "floor_y_trim_px": 4,
    "hitbox_norm": [-0.36, -0.44, 0.72, 0.88],
    "ports": [
      { "id": "pwr_in", "type": "power", "dir": "in", "norm": [0.0, -0.44] },
      { "id": "pwr_out_a", "type": "power", "dir": "out", "norm": [-0.34, 0.34] },
      { "id": "data_tap", "type": "data", "dir": "in", "norm": [0.38, -0.28] }
    ]
  }
}
```

### 5.3 Compiler Validation & Composite QA Gates (`V3-1` / `V3-5`)
- **`--validate`:** Fails nonzero on wrong dimensions, missing `_n.png` / `_e.png` / `.tres`, residual magenta edge fringe (`> 0.5%`), out-of-bounds normalized ports (`outside [-0.5, 0.5]`), or broken `data/equipment_catalog.json` cross-references.
- **Composite Lighting & Port QA (`art/qa/<id>_composite_qa.png`):** Composites each compiled equipment sprite onto real Style-A backdrops under simulated warm sodium lighting with colored port-socket crosshairs and hitbox overlays for instant visual verification before wiring into Godot.
- **Pivot Art Quota Budget (`V3-0`–`V3-6`):** Strictly budgeted to **`2–4` total generations** (`1` `3×2` sheet `props_pivot_equipment_sheet` in `V3-1`, `0` in `V3-2`/`V3-3`/`V3-4`, `1–2` component/pipe sheets in `V3-5`, `0–1` neutral shell in `V3-6`). See `docs/pivot_plan/06_ART_PIPELINE_AND_AI_CONTENT.md` for full details.
