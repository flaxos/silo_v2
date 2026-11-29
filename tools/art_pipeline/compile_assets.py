#!/usr/bin/env python3
"""
SILO v2 — AI Art Asset Compiler & QA Preview Generator
======================================================
Transforms raw AI-generated images (art/raw/) into cohesive, Godot 4-ready assets (assets/):
  - Exact grid scaling / cropping (room backdrops, portraits, prop sheets)
  - Optional sheet slicing (NxM grids -> individual assets from 1 AI generation!)
  - Chroma-key / solid-background alpha extraction + edge de-fringing for props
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

    # Build a smooth 3-stop tonal target curve from luminance
    w_shadow = np.clip(1.0 - luma * 2.2, 0.0, 1.0)
    w_high = np.clip((luma - 0.55) * 2.2, 0.0, 1.0)
    w_mid = np.clip(1.0 - w_shadow - w_high, 0.0, 1.0)

    # Preserve strong cool/cyan/green CRT hues so we don't muddy glowing terminals
    is_cool_glow = np.clip((rgb[..., 1:2] + rgb[..., 2:3]) * 0.5 - rgb[..., 0:1], 0.0, 1.0)
    effective_strength = strength * (1.0 - 0.75 * np.clip(is_cool_glow * 3.0, 0.0, 1.0))

    graded = (
        rgb * (1.0 - effective_strength)
        + (w_shadow * shadow_tint + w_mid * (rgb * 0.65 + mid_tint * 0.35) + w_high * (rgb * 0.7 + warm_tint * 0.3))
        * effective_strength
    )

    # Gentle S-curve micro-contrast for gritty depth
    graded = np.clip(graded, 0.0, 1.0)
    out = np.concatenate([graded, alpha], axis=-1)
    return Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), mode="RGBA")


def remove_chroma_background(img_rgba: Image.Image, key_hex: str = "#FF00FF", tolerance: float = 0.28) -> Image.Image:
    """
    Removes a solid chroma-key backdrop (default #FF00FF) from isolated props with
    smooth alpha feathering and magenta spill suppression along edges.
    """
    arr = np.asarray(img_rgba, dtype=np.float32) / 255.0
    rgb = arr[..., :3]
    key = hex_to_rgb01(key_hex)

    # Color distance to chroma key
    dist = np.linalg.norm(rgb - key[None, None, :], axis=-1)
    # Soft transition band
    low = tolerance * 0.65
    high = tolerance * 1.35
    alpha = np.clip((dist - low) / max(high - low, 1e-5), 0.0, 1.0)

    # Spill suppression on semi-transparent boundary pixels (magenta has high R+B, low G)
    if key_hex.upper() == "#FF00FF":
        spill = np.maximum(0.0, np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1])
        edge_mask = np.clip((1.0 - alpha) * 1.5, 0.0, 1.0)
        rgb = rgb.copy()
        rgb[..., 0] = np.clip(rgb[..., 0] - spill * edge_mask * 0.85, 0.0, 1.0)
        rgb[..., 2] = np.clip(rgb[..., 2] - spill * edge_mask * 0.85, 0.0, 1.0)

    final_alpha = np.minimum(arr[..., 3], alpha)[..., None]
    out = np.concatenate([rgb, final_alpha], axis=-1)
    return Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), mode="RGBA")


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
    Generates a multi-scale tangent-space Normal Map (OpenGL / Godot Y-up or standard 2D convention)
    by combining fine surface grain with blurred medium structural forms so pipes, beams, and
    concrete ribs catch Godot 4 PointLight2D smoothly without noisy pixel static.
    """
    rgb = img_rgba.convert("RGB")
    fine_gray = np.asarray(rgb.convert("L"), dtype=np.float32) / 255.0
    coarse_gray = np.asarray(rgb.convert("L").filter(ImageFilter.GaussianBlur(radius=3.5)), dtype=np.float32) / 255.0

    fx, fy = _sobel_gradients(fine_gray)
    cx, cy = _sobel_gradients(coarse_gray)

    dx = (fx * fine_weight + cx * coarse_weight) * strength
    dy = (fy * fine_weight + cy * coarse_weight) * strength
    dz = np.ones_like(dx, dtype=np.float32)

    # Godot 2D CanvasTexture normal convention: R = X (+right), G = Y (+down inverted to -dy), B = Z (+out)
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
    Extracts self-illuminated elements (caged amber lamps, CRT screens, status LEDs)
    into a clean additive emission mask (_e.png) so rooms glow authentically in dark
    power-saving states and flicker cleanly during brownouts.
    """
    arr = np.asarray(img_rgba, dtype=np.float32) / 255.0
    rgb = arr[..., :3]
    alpha = arr[..., 3]

    cmax = np.max(rgb, axis=-1)
    cmin = np.min(rgb, axis=-1)
    sat = np.where(cmax > 1e-5, (cmax - cmin) / np.maximum(cmax, 1e-5), 0.0)
    luma = 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]

    # Bright highlights OR saturated bright glows (amber bulbs, cyan/green CRT displays)
    glow_score = np.maximum(luma, cmax * (0.72 + 0.28 * sat))
    mask = np.clip((glow_score - threshold) / max(1.0 - threshold, 0.08), 0.0, 1.0)
    mask = (mask ** 1.35) * alpha

    # Boost saturation slightly so emissive colors pop cleanly under bloom
    mean_rgb = luma[..., None]
    boosted = np.clip(mean_rgb + (rgb - mean_rgb) * sat_boost, 0.0, 1.0)
    emissive = np.clip(boosted * mask[..., None], 0.0, 1.0)

    # Soften tiny pixel sparkles slightly
    em_img = Image.fromarray((emissive * 255.0 + 0.5).astype(np.uint8), mode="RGB")
    return em_img.filter(ImageFilter.GaussianBlur(radius=0.8))


def simulate_godot_lighting(
    diffuse_rgba: Image.Image,
    normal_rgb: Image.Image,
    emission_rgb: Image.Image,
) -> Image.Image:
    """
    Renders a virtual Godot 2D lighting pass (dark moody ambient + warm sodium PointLight2D
    on the left + cyan/green CRT bounce light on the right + additive emission) so we can
    verify normal-map depth & glow quality directly in the QA preview sheet!
    """
    diff = np.asarray(diffuse_rgba.convert("RGB"), dtype=np.float32) / 255.0
    norm = (np.asarray(normal_rgb, dtype=np.float32) / 255.0) * 2.0 - 1.0
    emis = np.asarray(emission_rgb, dtype=np.float32) / 255.0

    h, w, _ = diff.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / max(w - 1, 1)
    v = yy / max(h - 1, 1)

    # Dark subterranean ambient fill
    lit = diff * np.array([0.20, 0.23, 0.27], dtype=np.float32)[None, None, :]

    lights = [
        # (ux, uy, height_z, radius, color_rgb, energy)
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

    # Add glowing emission layer
    lit = np.clip(lit + emis * 1.15, 0.0, 1.0)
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
) -> Path:
    """Writes a 2x2 QA inspection sheet: Diffuse | Normal | Emission | Simulated 2D Dynamic Light."""
    QA_DIR.mkdir(parents=True, exist_ok=True)
    pw = min(diffuse.width, 512)
    ph = max(128, int(diffuse.height * (pw / diffuse.width)))

    panels: list[tuple[str, Image.Image]] = [("DIFFUSE (HARMONIZED)", diffuse.convert("RGB"))]
    if normal is not None:
        panels.append(("NORMAL MAP (MULTI-SCALE SOBEL)", normal))
    if emission is not None:
        panels.append(("EMISSION MASK (LAMPS + CRT)", emission))
    if normal is not None and emission is not None:
        panels.append(("SIMULATED GODOT 2D DYNAMIC LIGHT", simulate_godot_lighting(diffuse, normal, emission)))

    cols = 2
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
) -> dict[str, str]:
    defaults = bible["processing_defaults"]
    out_dir.mkdir(parents=True, exist_ok=True)

    work = img.convert("RGBA")
    if is_prop and entry.get("chroma_key"):
        work = remove_chroma_background(
            work,
            key_hex=entry.get("chroma_key", "#FF00FF"),
            tolerance=float(entry.get("chroma_tolerance", 0.28)),
        )
        bbox = work.getbbox()
        if bbox:
            work = work.crop(bbox)

    if "target_size" in entry and entry["target_size"]:
        tw, th = entry["target_size"]
        if is_prop:
            work.thumbnail((tw, th), Image.Resampling.LANCZOS)
            framed = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
            framed.paste(work, ((tw - work.width) // 2, th - work.height))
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

    qa_path = save_qa_sheet(asset_id, work, normal_img, emission_img)
    outputs["qa"] = str(qa_path.relative_to(REPO_ROOT))
    return outputs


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

        if kind in ("prop_sheet", "portrait_sheet"):
            cols, rows = entry["grid"]
            cw = raw_img.width // cols
            ch = raw_img.height // rows
            cell_ids: list[str] = entry["cells"]
            for idx, cid in enumerate(cell_ids):
                r = idx // cols
                c = idx % cols
                if r >= rows:
                    break
                crop = raw_img.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
                res = process_single_image(
                    crop,
                    cid,
                    out_dir,
                    entry,
                    bible,
                    is_prop=(kind == "prop_sheet"),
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
    parser.add_argument("--id", help="Compile only a specific manifest asset ID")
    parser.add_argument("--print-prompt", metavar="ASSET_ID", help="Print the style-locked generation prompt for an asset")
    args = parser.parse_args()

    if args.print_prompt:
        return print_prompt(args.print_prompt)
    return compile_manifest(only_id=args.id)


if __name__ == "__main__":
    raise SystemExit(main())
