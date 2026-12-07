#!/usr/bin/env python3
"""Deterministic 4x-supersampled industrial pictogram generator for SILO v2 (Sprint 7A).
Outputs 14 crisp 48x48 white-on-transparent RGBA PNGs into assets/icons/ so Godot UI
buttons and rich-text pills can modulate/tint them freely using SiloUITheme semantic colors.
"""
from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw

OUT_DIR = Path(__file__).resolve().parents[2] / "assets" / "icons"
HI_RES = 192
FINAL_RES = 48
WHITE = (255, 255, 255, 255)
CLEAR = (0, 0, 0, 0)


def _new_canvas() -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (HI_RES, HI_RES), CLEAR)
    return img, ImageDraw.Draw(img)


def _save_icon(img: Image.Image, name: str) -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    small = img.resize((FINAL_RES, FINAL_RES), Image.Resampling.LANCZOS)
    small.save(OUT_DIR / f"icon_{name}.png", "PNG")


def _draw_power() -> Image.Image:
    img, d = _new_canvas()
    d.polygon(
        [(108, 16), (44, 106), (92, 106), (76, 176), (148, 82), (98, 82)],
        fill=WHITE,
    )
    return img


def _draw_water() -> Image.Image:
    img, d = _new_canvas()
    # Droplet body + pointed tip
    pts = [(96, 18)]
    for deg in range(-55, 236, 10):
        rad = math.radians(deg)
        pts.append((96 + 54 * math.cos(rad), 116 + 54 * math.sin(rad)))
    d.polygon(pts, fill=WHITE)
    # Inner wave cut for clarity at 16px-48px
    d.arc((64, 92, 128, 152), 20, 160, fill=CLEAR, width=14)
    return img


def _draw_rations() -> Image.Image:
    img, d = _new_canvas()
    # Sealed canister / ration tin
    d.rounded_rectangle((36, 40, 156, 160), radius=20, outline=WHITE, width=14)
    d.line((36, 74, 156, 74), fill=WHITE, width=12)
    # Central grain/leaf emblem
    d.polygon([(96, 90), (118, 118), (96, 144), (74, 118)], fill=WHITE)
    return img


def _draw_parts() -> Image.Image:
    img, d = _new_canvas()
    cx, cy = 96.0, 96.0
    teeth = 8
    outer_r = 76.0
    root_r = 56.0
    pts: list[tuple[float, float]] = []
    step = (2.0 * math.pi) / teeth
    for i in range(teeth):
        a0 = i * step
        for frac, r in ((0.0, root_r), (0.18, outer_r), (0.42, outer_r), (0.60, root_r)):
            ang = a0 + frac * step
            pts.append((cx + r * math.cos(ang), cy + r * math.sin(ang)))
    d.polygon(pts, fill=WHITE)
    d.ellipse((68, 68, 124, 124), fill=CLEAR)
    d.ellipse((84, 84, 108, 108), fill=WHITE)
    return img


def _draw_compute() -> Image.Image:
    img, d = _new_canvas()
    # Microchip die + pins
    for offset in (60, 96, 132):
        d.line((offset, 20, offset, 46), fill=WHITE, width=12)
        d.line((offset, 146, offset, 172), fill=WHITE, width=12)
        d.line((20, offset, 46, offset), fill=WHITE, width=12)
        d.line((146, offset, 172, offset), fill=WHITE, width=12)
    d.rounded_rectangle((46, 46, 146, 146), radius=14, outline=WHITE, width=14)
    d.rectangle((72, 72, 120, 120), fill=WHITE)
    return img


def _draw_habitat() -> Image.Image:
    img, d = _new_canvas()
    # Bunker shield
    d.polygon(
        [(96, 22), (160, 44), (154, 114), (96, 172), (38, 114), (32, 44)],
        outline=WHITE,
        width=14,
    )
    # Crossbar inside bunker shield
    d.line((96, 56, 96, 134), fill=WHITE, width=14)
    d.line((62, 92, 130, 92), fill=WHITE, width=14)
    return img


def _draw_unrest() -> Image.Image:
    img, d = _new_canvas()
    # Protest flare / industrial flame
    d.polygon(
        [
            (98, 18), (124, 64), (144, 54), (152, 112),
            (132, 158), (96, 172), (56, 156), (40, 110),
            (54, 62), (74, 80),
        ],
        fill=WHITE,
    )
    d.polygon([(96, 84), (114, 118), (96, 150), (76, 122)], fill=CLEAR)
    return img


def _draw_suspicion() -> Image.Image:
    img, d = _new_canvas()
    # Surveillance eye
    d.arc((20, 46, 172, 146), 195, 345, fill=WHITE, width=14)
    d.arc((20, 46, 172, 146), 15, 165, fill=WHITE, width=14)
    d.ellipse((64, 64, 128, 128), outline=WHITE, width=12)
    d.ellipse((82, 82, 110, 110), fill=WHITE)
    return img


def _draw_clock() -> Image.Image:
    img, d = _new_canvas()
    d.ellipse((24, 24, 168, 168), outline=WHITE, width=14)
    d.line((96, 96, 96, 48), fill=WHITE, width=14)
    d.line((96, 96, 138, 118), fill=WHITE, width=14)
    d.ellipse((86, 86, 106, 106), fill=WHITE)
    return img


def _draw_population() -> Image.Image:
    img, d = _new_canvas()
    # Primary figure
    d.ellipse((50, 34, 98, 82), fill=WHITE)
    d.chord((26, 92, 122, 176), 180, 360, fill=WHITE)
    # Secondary silhouette beside it
    d.ellipse((110, 48, 150, 88), fill=WHITE)
    d.chord((98, 98, 172, 172), 180, 360, fill=WHITE)
    return img


def _draw_informant() -> Image.Image:
    img, d = _new_canvas()
    # Brim & spy visor
    d.polygon([(36, 90), (60, 36), (132, 36), (156, 90)], fill=WHITE)
    d.rectangle((22, 86, 170, 104), fill=WHITE)
    d.rounded_rectangle((46, 118, 90, 150), radius=10, outline=WHITE, width=10)
    d.rounded_rectangle((102, 118, 146, 150), radius=10, outline=WHITE, width=10)
    d.line((88, 130, 104, 130), fill=WHITE, width=10)
    return img


def _draw_shadow() -> Image.Image:
    img, d = _new_canvas()
    # Twin layered heirloom diamond
    d.polygon([(82, 22), (136, 86), (82, 150), (28, 86)], fill=WHITE)
    d.polygon([(114, 42), (168, 106), (114, 170), (88, 140), (132, 88)], fill=WHITE)
    return img


def _draw_vault() -> Image.Image:
    img, d = _new_canvas()
    # Heavy circular safe lock + spokes
    d.ellipse((24, 24, 168, 168), outline=WHITE, width=16)
    d.ellipse((74, 74, 118, 118), fill=WHITE)
    for ang in (0, 60, 120, 180, 240, 300):
        rad = math.radians(ang)
        d.line((96, 96, 96 + 62 * math.cos(rad), 96 + 62 * math.sin(rad)), fill=WHITE, width=12)
    return img


def _draw_monitor() -> Image.Image:
    img, d = _new_canvas()
    d.rounded_rectangle((20, 30, 172, 152), radius=14, outline=WHITE, width=12)
    d.line((36, 98, 66, 98, 84, 56, 106, 134, 124, 82, 138, 98, 158, 98), fill=WHITE, width=12)
    d.line((68, 168, 124, 168), fill=WHITE, width=12)
    return img


def _draw_item_part_seal() -> Image.Image:
    img, d = _new_canvas()
    # Heavy circular gasket ring with 4 bolt holes
    d.ellipse((24, 24, 168, 168), outline=WHITE, width=26)
    for ang in (45, 135, 225, 315):
        rad = math.radians(ang)
        bx = 96 + 59 * math.cos(rad)
        by = 96 + 59 * math.sin(rad)
        d.ellipse((bx - 9, by - 9, bx + 9, by + 9), fill=CLEAR)
    d.ellipse((78, 78, 114, 114), outline=WHITE, width=10)
    return img


def _draw_item_part_relay() -> Image.Image:
    img, d = _new_canvas()
    # Contactor / signal relay block with contacts & legs
    d.rounded_rectangle((42, 34, 150, 136), radius=14, outline=WHITE, width=14)
    d.line((68, 86, 96, 62, 124, 86), fill=WHITE, width=12)
    for x in (60, 96, 132):
        d.line((x, 136, x, 172), fill=WHITE, width=14)
    return img


def _draw_item_part_coil() -> Image.Image:
    img, d = _new_canvas()
    # Heavy copper stator winding spool
    d.rounded_rectangle((36, 26, 156, 48), radius=8, fill=WHITE)
    d.rounded_rectangle((36, 144, 156, 166), radius=8, fill=WHITE)
    for y in (60, 86, 112):
        d.rounded_rectangle((50, y, 142, y + 18), radius=8, fill=WHITE)
    return img


def _draw_item_crate_rations() -> Image.Image:
    img, d = _new_canvas()
    # Reinforced supply crate with diagonal brace
    d.rounded_rectangle((26, 36, 166, 158), radius=12, outline=WHITE, width=14)
    d.line((26, 72, 166, 72), fill=WHITE, width=10)
    d.line((42, 144, 150, 82), fill=WHITE, width=12)
    return img


def _draw_item_kit_medical() -> Image.Image:
    img, d = _new_canvas()
    # Medical kit box with crisp cross cutout
    d.rounded_rectangle((70, 24, 122, 52), radius=8, outline=WHITE, width=12)
    d.rounded_rectangle((28, 48, 164, 162), radius=16, fill=WHITE)
    d.rectangle((82, 72, 110, 138), fill=CLEAR)
    d.rectangle((62, 92, 130, 118), fill=CLEAR)
    return img


def _draw_item_scrap_stock() -> Image.Image:
    img, d = _new_canvas()
    # Stacked steel I-beam / reclaimed ingots
    d.polygon([(34, 152), (54, 108), (138, 108), (158, 152)], fill=WHITE)
    d.polygon([(56, 94), (74, 52), (124, 52), (140, 94)], fill=WHITE)
    return img


BUILDERS = {
    "power": _draw_power,
    "water": _draw_water,
    "rations": _draw_rations,
    "parts": _draw_parts,
    "compute": _draw_compute,
    "habitat": _draw_habitat,
    "unrest": _draw_unrest,
    "suspicion": _draw_suspicion,
    "clock": _draw_clock,
    "population": _draw_population,
    "informant": _draw_informant,
    "shadow": _draw_shadow,
    "vault": _draw_vault,
    "monitor": _draw_monitor,
    "item_part_seal": _draw_item_part_seal,
    "item_part_relay": _draw_item_part_relay,
    "item_part_coil": _draw_item_part_coil,
    "item_crate_rations": _draw_item_crate_rations,
    "item_kit_medical": _draw_item_kit_medical,
    "item_scrap_stock": _draw_item_scrap_stock,
}


def main() -> None:
    for name, fn in BUILDERS.items():
        _save_icon(fn(), name)
    print(f"Generated {len(BUILDERS)} icons -> {OUT_DIR}")


if __name__ == "__main__":
    main()
