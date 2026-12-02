#!/usr/bin/env python3
"""
SILO v2 — AI Art Asset Compiler & QA Preview Generator
======================================================
Transforms raw AI-generated images (art/raw/) into cohesive, Godot 4-ready assets (assets/):
  - Exact grid scaling / cropping (room backdrops, portraits, prop sheets)
  - Smart auto-gutter sheet slicing for chroma-key prop sheets (zero clipped sprites!)
  - Configurable cell inset trimming for contact portrait sheets
  - Chroma-excess background removal + JPEG halo despill for #FF00FF prop sheets
  - Style-Bible tonal & palette harmonization (kills the "pasted-together" AI look)
  - Multi-scale Sobel Normal Map generation (_n.png) for Godot 2D PointLight2D
  - Emission Mask generation (_e.png) for glowing lamps, CRT screens & LEDs
  - Godot 4 CanvasTexture (.tres) bundling diffuse + normal map
  - Visual QA contact sheet (art/qa/<id>_qa.png) including a simulated dynamic-light test!

Zero external dependencies beyond Python 3 + Pillow + NumPy.
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps

REPO_ROOT = Path(__file__).resolve().parents[2]
STYLE_BIBLE_PATH = REPO_ROOT / "art" / "style_bible.json"
MANIFEST_PATH = REPO_ROOT / "art" / "manifest.json"
QA_DIR = REPO_ROOT / "art" / "qa"


def load_json(path: Path) -> dict[str, Any]:
    with path.open("r", encoding="utf-8") as f:
        return json.load(f)


def hex_to_rgb01(hex_str: str) -> np.ndarray:
    h = hex_str.lstrip("#")
    return np.array([int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)], dtype=np.float32)


def fit_and_crop(img: Image.Image, target_w: int, target_h: int) -> Image.Image:
    """Aspect-preserving center crop + Lanczos resize to exact Godot grid size."""
    return ImageOps.fit(img, (target_w, target_h), method=Image.Resampling.LANCZOS, centering=(0.5, 0.5))


def harmonize_palette(img_rgba: Image.Image, bible: dict[str, Any], strength: float) -> Image.Image:
    """
    Subtly nudges shadow/mid/highlight color temperature toward the Silo v2 Style Bible
    (cool dark gunmetal shadows, restrained mid-saturation, warm sodium highlights) so assets
    generated across different sessions share one unified visual grade.
    """
    if strength <= 0.0:
        return img_rgba

    arr = np.asarray(img_rgba, dtype=np.float32) / 255.0
    rgb = arr[..., :3]
    alpha = arr[..., 3:4]

    pal = bible["palette"]
    shadow_tint = hex_to_rgb01(pal["concrete_shadow"])
    mid_tint = hex_to_rgb01(pal["industrial_mid"])
    warm_tint = hex_to_rgb01(pal["sodium_warm"])

    luma = (0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2])[..., None]

    w_shadow = np.clip(1.0 - luma * 2.2, 0.0, 1.0)
    w_high = np.clip((luma - 0.55) * 2.2, 0.0, 1.0)
    w_mid = np.clip(1.0 - w_shadow - w_high, 0.0, 1.0)

    # Preserve cool CRT cyan/green glows and crimson emergency beacons
    is_cool_glow = np.clip((rgb[..., 1:2] + rgb[..., 2:3]) * 0.5 - rgb[..., 0:1], 0.0, 1.0)
    is_red_glow = np.clip(rgb[..., 0:1] - np.maximum(rgb[..., 1:2], rgb[..., 2:3]), 0.0, 1.0)
    protect = np.clip(np.maximum(is_cool_glow, is_red_glow) * 3.0, 0.0, 1.0)
    effective_strength = strength * (1.0 - 0.75 * protect)

    graded = (
        rgb * (1.0 - effective_strength)
        + (w_shadow * shadow_tint + w_mid * (rgb * 0.65 + mid_tint * 0.35) + w_high * (rgb * 0.7 + warm_tint * 0.3))
        * effective_strength
    )

    graded = np.clip(graded, 0.0, 1.0)
    out = np.concatenate([graded, alpha], axis=-1)
    return Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), mode="RGBA")


def remove_chroma_background(
    img_rgba: Image.Image,
    key_hex: str = "#FF00FF",
    tolerance: float = 0.28,
) -> Image.Image:
    """
    Studio-grade chroma-key extraction for JPEG/PNG sprite sheets.
    For #FF00FF magenta keys, uses chroma-excess (min(R, B) - G) which cleanly
    catches BOTH pure #FF00FF and dark JPEG-blended magenta outlines/mesh gaps
    while preserving pure crimson lights, copper coils, amber lamps, and steel.
    """
    arr = np.asarray(img_rgba, dtype=np.float32) / 255.0
    rgb = arr[..., :3].copy()

    if key_hex.upper() == "#FF00FF":
        r = rgb[..., 0]
        g = rgb[..., 1]
        b = rgb[..., 2]
        # Magenta excess is high wherever BOTH R and B dominate G (pure red has low B -> ~0!)
        m_excess = np.minimum(r, b) - g
        # Also catch very light pink/lavender JPEG artifacts near bright magenta
        low = max(0.06, tolerance * 0.32)
        high = max(low + 0.08, tolerance * 0.85)
        alpha = 1.0 - np.clip((m_excess - low) / (high - low), 0.0, 1.0)

        # Clean stray faint speckles below 8% alpha
        alpha = np.where(alpha < 0.08, 0.0, alpha)

        # Aggressive magenta spill neutralization across ALL pixels (zero pink fringes!)
        spill = np.maximum(0.0, np.minimum(r, b) - g)
        # Neutralize purple/pink tint toward local green/neutral luminance
        rgb[..., 0] = np.clip(r - spill * 0.96, 0.0, 1.0)
        rgb[..., 2] = np.clip(b - spill * 0.96, 0.0, 1.0)
    else:
        key = hex_to_rgb01(key_hex)
        dist = np.linalg.norm(rgb - key[None, None, :], axis=-1)
        low = tolerance * 0.65
        high = tolerance * 1.35
        alpha = np.clip((dist - low) / max(high - low, 1e-5), 0.0, 1.0)

    final_alpha = np.minimum(arr[..., 3], alpha)[..., None]
    # Zero RGB on fully transparent pixels for clean filtering in Godot
    rgb = np.where(final_alpha > 0.01, rgb, 0.0)
    out = np.concatenate([rgb, final_alpha], axis=-1)
    return Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), mode="RGBA")


def find_grid_splits(alpha_mask: np.ndarray, cols: int, rows: int) -> tuple[list[int], list[int]]:
    """
    Finds optimal X and Y gutter split coordinates for an NxM chroma-keyed prop sheet
    by searching around nominal cell boundaries for minimum foreground pixel density.
    Prevents tall props (like lift car pulleys) from being clipped by rigid H/2 cuts.
    """
    h, w = alpha_mask.shape
    fg = (alpha_mask > 0.25).astype(np.float32)

    col_density = fg.mean(axis=0)
    row_density = fg.mean(axis=1)

    xs = [0]
    for c in range(1, cols):
        nominal = int(round(w * c / cols))
        band = int(w * 0.14)
        lo = max(1, nominal - band)
        hi = min(w - 1, nominal + band)
        window = col_density[lo:hi]
        min_val = float(window.min())
        # Pick center of the cleanest empty gutter span
        best_indices = np.where(window <= min_val + 0.002)[0]
        split_x = lo + int(round(float(best_indices.mean())))
        xs.append(split_x)
    xs.append(w)

    ys = [0]
    for r in range(1, rows):
        nominal = int(round(h * r / rows))
        band = int(h * 0.16)
        lo = max(1, nominal - band)
        hi = min(h - 1, nominal + band)
        window = row_density[lo:hi]
        min_val = float(window.min())
        best_indices = np.where(window <= min_val + 0.002)[0]
        split_y = lo + int(round(float(best_indices.mean())))
        ys.append(split_y)
    ys.append(h)

    return xs, ys


def _sobel_gradients(gray: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Compute Sobel dX and dY gradients using pure NumPy edge-padded slices."""
    p = np.pad(gray, 1, mode="edge")
    gx = (
        -p[:-2, :-2] + p[:-2, 2:]
        - 2.0 * p[1:-1, :-2] + 2.0 * p[1:-1, 2:]
        - p[2:, :-2] + p[2:, 2:]
    ) / 8.0
    gy = (
        -p[:-2, :-2] - 2.0 * p[:-2, 1:-1] - p[:-2, 2:]
        + p[2:, :-2] + 2.0 * p[2:, 1:-1] + p[2:, 2:]
    ) / 8.0
    return gx, gy


def generate_normal_map(
    img_rgba: Image.Image,
    strength: float = 2.4,
    fine_weight: float = 0.45,
    coarse_weight: float = 0.55,
) -> Image.Image:
    """
    Generates a multi-scale tangent-space Normal Map blending fine surface grain with
    coarse structural bevels so pipes, beams, and concrete ribs catch Godot 4 PointLight2D
    smoothly. Transparent areas are flattened to neutral normal (0.5, 0.5, 1.0).
    """
    arr = np.asarray(img_rgba, dtype=np.float32) / 255.0
    alpha = arr[..., 3]
    rgb_img = img_rgba.convert("RGB")
    fine_gray = np.asarray(rgb_img.convert("L"), dtype=np.float32) / 255.0
    coarse_gray = np.asarray(rgb_img.convert("L").filter(ImageFilter.GaussianBlur(radius=3.5)), dtype=np.float32) / 255.0

    fx, fy = _sobel_gradients(fine_gray)
    cx, cy = _sobel_gradients(coarse_gray)

    dx = (fx * fine_weight + cx * coarse_weight) * strength * alpha
    dy = (fy * fine_weight + cy * coarse_weight) * strength * alpha
    dz = np.ones_like(dx, dtype=np.float32)

    nx = -dx
    ny = -dy
    nz = dz

    length = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nx /= length
    ny /= length
    nz /= length

    normal_rgb = np.stack([(nx * 0.5 + 0.5), (ny * 0.5 + 0.5), (nz * 0.5 + 0.5)], axis=-1)
    normal_rgb = np.clip(normal_rgb, 0.0, 1.0)
    return Image.fromarray((normal_rgb * 255.0 + 0.5).astype(np.uint8), mode="RGB")


def generate_emission_mask(
    img_rgba: Image.Image,
    threshold: float = 0.70,
    sat_boost: float = 1.25,
) -> Image.Image:
    """
    Extracts self-illuminated elements (caged amber lamps, CRT screens, status LEDs,
    crimson beacons) into an additive emission mask (_e.png).
    """
    arr = np.asarray(img_rgba, dtype=np.float32) / 255.0
    rgb = arr[..., :3]
    alpha = arr[..., 3]

    cmax = np.max(rgb, axis=-1)
    cmin = np.min(rgb, axis=-1)
    sat = np.where(cmax > 1e-5, (cmax - cmin) / np.maximum(cmax, 1e-5), 0.0)
    luma = 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]

    glow_score = np.maximum(luma, cmax * (0.72 + 0.28 * sat))
    mask = np.clip((glow_score - threshold) / max(1.0 - threshold, 0.08), 0.0, 1.0)
    mask = (mask ** 1.35) * alpha

    mean_rgb = luma[..., None]
    boosted = np.clip(mean_rgb + (rgb - mean_rgb) * sat_boost, 0.0, 1.0)
    emissive = np.clip(boosted * mask[..., None], 0.0, 1.0)

    em_img = Image.fromarray((emissive * 255.0 + 0.5).astype(np.uint8), mode="RGB")
    return em_img.filter(ImageFilter.GaussianBlur(radius=0.8))


def composite_on_checkerboard(img_rgba: Image.Image, tile: int = 12) -> Image.Image:
    """Composites RGBA sprite on a dark neutral checkerboard for transparent edge QA."""
    w, h = img_rgba.size
    yy, xx = np.mgrid[0:h, 0:w]
    checker = ((xx // tile) + (yy // tile)) % 2
    bg = np.where(checker[..., None] == 0, 26, 40).astype(np.uint8)
    bg_img = Image.fromarray(np.repeat(bg, 3, axis=-1), mode="RGB").convert("RGBA")
    return Image.alpha_composite(bg_img, img_rgba).convert("RGB")


def simulate_godot_lighting(
    diffuse_rgba: Image.Image,
    normal_rgb: Image.Image,
    emission_rgb: Image.Image,
) -> Image.Image:
    """
    Renders a virtual Godot 2D lighting pass (dark moody ambient + warm sodium PointLight2D
    + cyan/green CRT bounce light + additive emission) for QA preview verification.
    """
    arr_d = np.asarray(diffuse_rgba, dtype=np.float32) / 255.0
    diff = arr_d[..., :3]
    alpha = arr_d[..., 3:4]
    norm = (np.asarray(normal_rgb, dtype=np.float32) / 255.0) * 2.0 - 1.0
    emis = np.asarray(emission_rgb, dtype=np.float32) / 255.0

    h, w, _ = diff.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / max(w - 1, 1)
    v = yy / max(h - 1, 1)

    lit = diff * np.array([0.20, 0.23, 0.27], dtype=np.float32)[None, None, :]

    lights = [
        (0.32, 0.28, 0.22, 0.65, np.array([1.0, 0.72, 0.36], dtype=np.float32), 1.45),
        (0.82, 0.52, 0.20, 0.45, np.array([0.32, 0.92, 0.70], dtype=np.float32), 0.95),
    ]

    for lx, ly, lz, radius, color, energy in lights:
        dx = (lx - u) * (w / float(h))
        dy = ly - v
        dz = np.full_like(dx, lz)
        dist = np.sqrt(dx * dx + dy * dy + dz * dz) + 1e-5
        ldir = np.stack([dx / dist, dy / dist, dz / dist], axis=-1)

        ndotl = np.clip(np.sum(norm * ldir, axis=-1), 0.0, 1.0)
        atten = np.clip(1.0 - (dist / radius), 0.0, 1.0) ** 1.6
        lit += diff * (ndotl * atten * energy)[..., None] * color[None, None, :]

    lit = np.clip((lit + emis * 1.15) * alpha + np.array([0.06, 0.07, 0.08], dtype=np.float32) * (1.0 - alpha), 0.0, 1.0)
    return Image.fromarray((lit * 255.0 + 0.5).astype(np.uint8), mode="RGB")


def write_godot_canvas_texture(out_dir: Path, asset_id: str, has_normal: bool) -> Path:
    """Writes a Godot 4 CanvasTexture .tres pairing diffuse + normal map."""
    rel_dir = out_dir.relative_to(REPO_ROOT).as_posix()
    diffuse_res = f"res://{rel_dir}/{asset_id}.png"
    normal_res = f"res://{rel_dir}/{asset_id}_n.png"

    lines = ['[gd_resource type="CanvasTexture" load_steps=' + ("3" if has_normal else "2") + ' format=3]', ""]
    lines.append(f'[ext_resource type="Texture2D" path="{diffuse_res}" id="1_diff"]')
    if has_normal:
        lines.append(f'[ext_resource type="Texture2D" path="{normal_res}" id="2_norm"]')
    lines.append("")
    lines.append("[resource]")
    lines.append('diffuse_texture = ExtResource("1_diff")')
    if has_normal:
        lines.append('normal_texture = ExtResource("2_norm")')
    lines.append("texture_filter = 2")
    lines.append("")

    tres_path = out_dir / f"{asset_id}.tres"
    tres_path.write_text("\n".join(lines), encoding="utf-8")
    return tres_path


def save_qa_sheet(
    asset_id: str,
    diffuse: Image.Image,
    normal: Image.Image | None,
    emission: Image.Image | None,
    is_prop: bool = False,
) -> Path:
    """Writes a 2x2 QA inspection sheet: Diffuse | Normal | Emission | Simulated 2D Dynamic Light."""
    QA_DIR.mkdir(parents=True, exist_ok=True)
    pw = min(diffuse.width, 512)
    ph = max(128, int(diffuse.height * (pw / diffuse.width)))

    diff_preview = composite_on_checkerboard(diffuse) if is_prop else diffuse.convert("RGB")
    panels: list[tuple[str, Image.Image]] = [("DIFFUSE (HARMONIZED)", diff_preview)]
    if normal is not None:
        panels.append(("NORMAL MAP (MULTI-SCALE SOBEL)", normal))
    if emission is not None:
        panels.append(("EMISSION MASK (LAMPS + CRT)", emission))
    if normal is not None and emission is not None:
        panels.append(("SIMULATED GODOT 2D DYNAMIC LIGHT", simulate_godot_lighting(diffuse, normal, emission)))

    cols = 2 if len(panels) > 1 else 1
    rows = math.ceil(len(panels) / cols)
    header_h = 26
    pad = 10
    canvas = Image.new("RGB", (cols * (pw + pad) + pad, rows * (ph + header_h + pad) + pad), (15, 18, 22))
    draw = ImageDraw.Draw(canvas)

    for idx, (label, im) in enumerate(panels):
        c = idx % cols
        r = idx // cols
        x = pad + c * (pw + pad)
        y = pad + r * (ph + header_h + pad)
        draw.rectangle([x, y, x + pw, y + header_h - 2], fill=(28, 34, 40))
        draw.text((x + 8, y + 7), f"{asset_id} :: {label}", fill=(220, 232, 240))
        resized = im.resize((pw, ph), Image.Resampling.LANCZOS)
        canvas.paste(resized, (x, y + header_h))

    qa_path = QA_DIR / f"{asset_id}_qa.png"
    canvas.save(qa_path)
    return qa_path


def process_single_image(
    img: Image.Image,
    asset_id: str,
    out_dir: Path,
    entry: dict[str, Any],
    bible: dict[str, Any],
    is_prop: bool = False,
    already_keyed: bool = False,
) -> dict[str, str]:
    defaults = bible["processing_defaults"]
    out_dir.mkdir(parents=True, exist_ok=True)

    work = img.convert("RGBA")
    if is_prop and entry.get("chroma_key") and not already_keyed:
        work = remove_chroma_background(
            work,
            key_hex=entry.get("chroma_key", "#FF00FF"),
            tolerance=float(entry.get("chroma_tolerance", 0.28)),
        )

    if is_prop:
        bbox = work.getbbox()
        if bbox:
            work = work.crop(bbox)

    if "target_size" in entry and entry["target_size"]:
        tw, th = entry["target_size"]
        if is_prop:
            # Leave 4px clean transparent breathing room around prop silhouettes
            work.thumbnail((tw - 8, th - 8), Image.Resampling.LANCZOS)
            framed = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
            framed.paste(work, ((tw - work.width) // 2, th - 4 - work.height))
            work = framed
        else:
            work = fit_and_crop(work, tw, th)

    harm_strength = float(entry.get("palette_harmonize_strength", defaults["palette_harmonize_strength"]))
    work = harmonize_palette(work, bible, harm_strength)

    diff_path = out_dir / f"{asset_id}.png"
    work.save(diff_path)

    outputs: dict[str, str] = {"diffuse": str(diff_path.relative_to(REPO_ROOT))}
    normal_img: Image.Image | None = None
    emission_img: Image.Image | None = None

    if entry.get("generate_normal", True):
        normal_img = generate_normal_map(
            work,
            strength=float(entry.get("normal_strength", defaults["normal_strength"])),
            fine_weight=float(defaults["normal_fine_weight"]),
            coarse_weight=float(defaults["normal_coarse_weight"]),
        )
        norm_path = out_dir / f"{asset_id}_n.png"
        normal_img.save(norm_path)
        outputs["normal"] = str(norm_path.relative_to(REPO_ROOT))

    if entry.get("generate_emission", True):
        emission_img = generate_emission_mask(
            work,
            threshold=float(entry.get("emission_threshold", defaults["emission_luminance_threshold"])),
            sat_boost=float(defaults["emission_saturation_boost"]),
        )
        em_path = out_dir / f"{asset_id}_e.png"
        emission_img.save(em_path)
        outputs["emission"] = str(em_path.relative_to(REPO_ROOT))

    if entry.get("generate_godot_tres", True):
        tres_path = write_godot_canvas_texture(out_dir, asset_id, has_normal=normal_img is not None)
        outputs["tres"] = str(tres_path.relative_to(REPO_ROOT))

    qa_path = save_qa_sheet(asset_id, work, normal_img, emission_img, is_prop=is_prop)
    outputs["qa"] = str(qa_path.relative_to(REPO_ROOT))

    eq_meta_map = entry.get("equipment_meta", {})
    if isinstance(eq_meta_map, dict) and asset_id in eq_meta_map:
        comp_path = save_composite_equipment_qa(asset_id, work, eq_meta_map[asset_id])
        if comp_path is not None:
            outputs["composite_qa"] = str(comp_path.relative_to(REPO_ROOT))
    return outputs


def save_composite_equipment_qa(
    asset_id: str,
    sprite_rgba: Image.Image,
    meta: dict[str, Any],
) -> Path | None:
    """Composites an equipment sprite onto real Style-A backdrops with hitbox & port socket overlays."""
    backdrops = [
        ("DEEP PUMP STATION", REPO_ROOT / "assets/rooms/deep_mechanical/room_deep_pump_station.png"),
        ("DEEP WORKSHOP", REPO_ROOT / "assets/rooms/deep_mechanical/room_deep_workshop.png"),
    ]
    available = [(lbl, p) for lbl, p in backdrops if p.exists()]
    if not available:
        return None

    QA_DIR.mkdir(parents=True, exist_ok=True)
    pw, ph = 512, 288
    header_h = 24
    pad = 10
    canvas = Image.new("RGB", (len(available) * (pw + pad) + pad, ph + header_h + pad * 2), (14, 18, 22))
    draw = ImageDraw.Draw(canvas)

    port_colors = {
        "power": (242, 180, 73),
        "data": (75, 200, 214),
        "air": (69, 214, 138),
        "fluid": (82, 160, 245),
    }

    fp = meta.get("footprint_tiles", [2, 2])
    target_w = max(48, int(round(float(fp[0]) * 32.0)))
    target_h = max(48, int(round(float(fp[1]) * 32.0)))
    spr_scaled = sprite_rgba.resize((target_w, target_h), Image.Resampling.LANCZOS)
    anchor = str(meta.get("anchor", "floor_center"))

    for idx, (lbl, bg_path) in enumerate(available):
        bg = Image.open(bg_path).convert("RGBA").resize((pw, ph), Image.Resampling.LANCZOS)
        # Mild ambient dimming to simulate live Godot room mood
        bg_arr = np.asarray(bg, dtype=np.float32) / 255.0
        bg_arr[..., :3] *= np.array([0.74, 0.76, 0.80], dtype=np.float32)
        bg = Image.fromarray((np.clip(bg_arr, 0.0, 1.0) * 255.0).astype(np.uint8), mode="RGBA")

        cx = pw // 2
        floor_y = ph - 24 # 48px floor inset scaled 0.5x
        cy = (floor_y - target_h // 2) if anchor == "floor_center" else int(ph * 0.42)
        paste_x = cx - target_w // 2
        paste_y = cy - target_h // 2
        bg.alpha_composite(spr_scaled, (paste_x, paste_y))

        panel = bg.convert("RGB")
        pdraw = ImageDraw.Draw(panel)
        # Floor line reference
        pdraw.line([(0, floor_y), (pw, floor_y)], fill=(238, 178, 78), width=1)
        # Hitbox overlay
        hb = meta.get("hitbox_norm", [-0.4, -0.4, 0.8, 0.8])
        if len(hb) == 4:
            hx0 = cx + int(round(float(hb[0]) * target_w))
            hy0 = cy + int(round(float(hb[1]) * target_h))
            hx1 = hx0 + int(round(float(hb[2]) * target_w))
            hy1 = hy0 + int(round(float(hb[3]) * target_h))
            pdraw.rectangle([hx0, hy0, hx1, hy1], outline=(80, 230, 150), width=1)
        # Port socket crosshairs
        for port in meta.get("ports", []):
            npos = port.get("norm", [0.0, 0.0])
            px = cx + int(round(float(npos[0]) * target_w))
            py = cy + int(round(float(npos[1]) * target_h))
            col = port_colors.get(str(port.get("type", "power")), (255, 255, 255))
            pdraw.ellipse([px - 5, py - 5, px + 5, py + 5], fill=col, outline=(10, 14, 18))
            pdraw.text((px + 7, py - 6), str(port.get("id", "")), fill=col)

        x = pad + idx * (pw + pad)
        y = pad
        draw.rectangle([x, y, x + pw, y + header_h - 2], fill=(28, 34, 40))
        draw.text((x + 8, y + 6), f"{asset_id} on {lbl} ({anchor})", fill=(220, 232, 240))
        canvas.paste(panel, (x, y + header_h))

    out_path = QA_DIR / f"{asset_id}_composite_qa.png"
    canvas.save(out_path)
    return out_path


def validate_manifest(only_id: str | None = None) -> int:
    """Validates compiled asset dimensions, maps, magenta fringe, equipment_meta bounds, and catalog links."""
    manifest = load_json(MANIFEST_PATH)
    errors: list[str] = []
    checked = 0

    all_compiled_ids: set[str] = set()
    for entry in manifest.get("assets", []):
        eid = entry["id"]
        kind = entry["kind"]
        out_dir = REPO_ROOT / entry["out_dir"]
        ids = list(entry.get("cells", [])) if kind in ("prop_sheet", "portrait_sheet") else [eid]
        all_compiled_ids.update(ids)
        if only_id and eid != only_id and only_id not in ids:
            continue
        raw_path = REPO_ROOT / entry["raw_path"]
        if not raw_path.exists():
            continue

        tw, th = entry.get("target_size", [0, 0])
        is_prop = kind in ("prop_sheet", "prop")
        eq_meta_map = entry.get("equipment_meta", {})

        for cid in ids:
            checked += 1
            diff_path = out_dir / f"{cid}.png"
            if not diff_path.exists():
                errors.append(f"{cid}: missing compiled diffuse {diff_path.relative_to(REPO_ROOT)}")
                continue
            im = Image.open(diff_path).convert("RGBA")
            if tw > 0 and th > 0 and im.size != (tw, th):
                errors.append(f"{cid}: expected size {(tw, th)}, got {im.size}")
            if entry.get("generate_normal", True) and not (out_dir / f"{cid}_n.png").exists():
                errors.append(f"{cid}: missing normal map _n.png")
            if entry.get("generate_emission", True) and not (out_dir / f"{cid}_e.png").exists():
                errors.append(f"{cid}: missing emission mask _e.png")
            if entry.get("generate_godot_tres", True) and not (out_dir / f"{cid}.tres").exists():
                errors.append(f"{cid}: missing CanvasTexture .tres")

            if is_prop and entry.get("chroma_key", "").upper() == "#FF00FF":
                arr = np.asarray(im, dtype=np.float32) / 255.0
                vis = arr[..., 3] > 0.15
                vis_count = int(vis.sum())
                if vis_count == 0:
                    errors.append(f"{cid}: sprite is 100% transparent")
                else:
                    m_ex = np.minimum(arr[..., 0], arr[..., 2]) - arr[..., 1]
                    fringe_ratio = float(((m_ex > 0.22) & vis).sum()) / float(vis_count)
                    if fringe_ratio > 0.005:
                        errors.append(f"{cid}: residual magenta fringe {fringe_ratio * 100.0:.2f}% (> 0.50%)")

            if isinstance(eq_meta_map, dict) and cid in eq_meta_map:
                meta = eq_meta_map[cid]
                for p in meta.get("ports", []):
                    npos = p.get("norm", [])
                    if len(npos) != 2 or abs(float(npos[0])) > 0.5 or abs(float(npos[1])) > 0.5:
                        errors.append(f"{cid}: port '{p.get('id', '?')}' norm {npos} outside [-0.5, 0.5]")

    # Cross-check data/equipment_catalog.json if present
    catalog_path = REPO_ROOT / "data" / "equipment_catalog.json"
    if catalog_path.exists():
        cat = load_json(catalog_path)
        for def_id, eq_def in cat.get("equipment_defs", {}).items():
            aid = str(eq_def.get("asset_id", ""))
            if aid and aid not in all_compiled_ids:
                errors.append(f"equipment_catalog:{def_id}: references unknown asset_id '{aid}'")

    if errors:
        print(f"[VALIDATE FAIL] {len(errors)} error(s) across {checked} checked asset(s):", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1
    print(f"[VALIDATE PASS] {checked} asset(s) verified (dimensions, maps, chroma fringe <= 0.5%, port bounds).")
    return 0


def compile_manifest(only_id: str | None = None) -> int:
    bible = load_json(STYLE_BIBLE_PATH)
    manifest = load_json(MANIFEST_PATH)

    compiled_count = 0
    skipped_count = 0

    for entry in manifest.get("assets", []):
        asset_id = entry["id"]
        if only_id and asset_id != only_id:
            continue

        raw_path = REPO_ROOT / entry["raw_path"]
        if not raw_path.exists():
            print(f"[SKIP] {asset_id}: raw file not found at {entry['raw_path']}")
            skipped_count += 1
            continue

        out_dir = REPO_ROOT / entry["out_dir"]
        kind = entry["kind"]
        raw_img = Image.open(raw_path)

        if kind == "prop_sheet":
            cols, rows = entry["grid"]
            keyed_sheet = raw_img.convert("RGBA")
            if entry.get("chroma_key"):
                keyed_sheet = remove_chroma_background(
                    keyed_sheet,
                    key_hex=entry.get("chroma_key", "#FF00FF"),
                    tolerance=float(entry.get("chroma_tolerance", 0.28)),
                )
            alpha_arr = np.asarray(keyed_sheet, dtype=np.float32)[..., 3] / 255.0
            xs, ys = find_grid_splits(alpha_arr, cols, rows)
            cell_ids: list[str] = entry["cells"]
            for idx, cid in enumerate(cell_ids):
                r = idx // cols
                c = idx % cols
                if r >= rows:
                    break
                crop = keyed_sheet.crop((xs[c], ys[r], xs[c + 1], ys[r + 1]))
                res = process_single_image(
                    crop,
                    cid,
                    out_dir,
                    entry,
                    bible,
                    is_prop=True,
                    already_keyed=True,
                )
                print(f"[OK] {cid} ({kind}, cell=[{xs[c]}:{xs[c+1]}, {ys[r]}:{ys[r+1]}]) -> {res}")
                compiled_count += 1
        elif kind == "portrait_sheet":
            cols, rows = entry["grid"]
            cw = raw_img.width / float(cols)
            ch = raw_img.height / float(rows)
            inset = int(entry.get("cell_inset_px", 0))
            cell_ids = entry["cells"]
            for idx, cid in enumerate(cell_ids):
                r = idx // cols
                c = idx % cols
                if r >= rows:
                    break
                x0 = int(round(c * cw)) + inset
                y0 = int(round(r * ch)) + inset
                x1 = int(round((c + 1) * cw)) - inset
                y1 = int(round((r + 1) * ch)) - inset
                crop = raw_img.crop((x0, y0, x1, y1))
                res = process_single_image(
                    crop,
                    cid,
                    out_dir,
                    entry,
                    bible,
                    is_prop=False,
                )
                print(f"[OK] {cid} ({kind}) -> {res}")
                compiled_count += 1
        else:
            res = process_single_image(
                raw_img,
                asset_id,
                out_dir,
                entry,
                bible,
                is_prop=(kind == "prop"),
            )
            print(f"[OK] {asset_id} ({kind}) -> {res}")
            compiled_count += 1

    print(f"\nDone: {compiled_count} asset(s) compiled, {skipped_count} skipped.")
    return 0


def print_prompt(asset_id: str) -> int:
    bible = load_json(STYLE_BIBLE_PATH)
    manifest = load_json(MANIFEST_PATH)
    for entry in manifest.get("assets", []):
        if entry["id"] == asset_id:
            kind = entry["kind"]
            tmpl = bible["prompt_templates"][kind]
            if kind == "room_backdrop":
                print(tmpl.format(subject=entry["prompt_subject"]))
            elif kind == "prop_sheet":
                cols, rows = entry["grid"]
                print(tmpl.format(cols=cols, rows=rows, items=entry["prompt_items"]))
            elif kind == "portrait_sheet":
                cols, rows = entry["grid"]
                print(tmpl.format(cols=cols, rows=rows, subjects=entry["prompt_subjects"]))
            return 0
    print(f"Asset id not found: {asset_id}", file=sys.stderr)
    return 1


def main() -> int:
    parser = argparse.ArgumentParser(description="SILO v2 AI Art Asset Compiler")
    parser.add_argument("--id", help="Compile or validate only a specific manifest asset ID")
    parser.add_argument("--print-prompt", metavar="ASSET_ID", help="Print the style-locked generation prompt for an asset")
    parser.add_argument("--validate", action="store_true", help="Validate compiled asset sizes, maps, chroma fringe, port bounds, and catalog links")
    parser.add_argument("--validate-only", action="store_true", help="Run validation only without recompiling")
    args = parser.parse_args()

    if args.print_prompt:
        return print_prompt(args.print_prompt)
    if args.validate_only:
        return validate_manifest(only_id=args.id)
    rc = compile_manifest(only_id=args.id)
    if rc != 0:
        return rc
    if args.validate:
        return validate_manifest(only_id=args.id)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
