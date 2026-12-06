"""
HD-2D Grand Architecture & Bespoke Biome Floor Texture Generator for Rift Survivor (Godot 4.7)
Generates:
  1. Per-biome 3D pixel-art architectural textures under assets/art/arena/arch/:
     - wall_<biome>.png     (128x128 seamless stone/timber/obsidian/glacial masonry)
     - pillar_<biome>.png   (64x128 seamless carved column/torii/obelisk/ice shaft)
     - trim_<biome>.png     (128x32 seamless cornice & decorative frieze)
     - banner_<biome>.png   (64x128 RGBA faction war banner for wind shader)
     - accent_<biome>.png   (128x128 RGBA luminous centerpiece: rose window / shoji / rift core / frost seal)
  2. Per-biome non-repeating large-scale arena floor maps (1856x1152 = 58m x 36m @ 32px/m):
     - floor_grand_<biome>.png (strictly tuned 16-26% luminance for crystal-clear combat readability)
     - floor_mask_<biome>.png  (928x576 RGB mask: R=emissive veins/inlay, G=specular water/ice/marble, B=accent)
"""

from __future__ import annotations

import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

PROJECT_ROOT = Path(__file__).resolve().parent.parent
ARCH_DIR = PROJECT_ROOT / "assets" / "art" / "arena" / "arch"

ARENA_W_M = 58
ARENA_D_M = 36
PX_PER_M = 32
FLOOR_W = ARENA_W_M * PX_PER_M  # 1856
FLOOR_H = ARENA_D_M * PX_PER_M  # 1152

# Eight ceremonial architectural landmark coordinates (in meters)
LANDMARK_POINTS_M = [
    (29.0, 6.2),   # North Gate Dais
    (29.0, 29.8),  # South Pilgrimage Dais
    (9.5, 18.0),   # West Wing Dais
    (48.5, 18.0),  # East Wing Dais
    (17.5, 10.0),  # NW Courtyard
    (40.5, 10.0),  # NE Courtyard
    (17.5, 26.0),  # SW Courtyard
    (40.5, 26.0),  # SE Courtyard
]


def hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def rgb_arr(c: tuple[int, int, int]) -> np.ndarray:
    return np.array(c, dtype=np.float32)


def lerp_c(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(round(a[0] + (b[0] - a[0]) * t)),
        int(round(a[1] + (b[1] - a[1]) * t)),
        int(round(a[2] + (b[2] - a[2]) * t)),
    )


PALETTES = {
    "lyonar": {
        "mortar": hex_rgb("#13121a"),
        "stone_dark": hex_rgb("#211f2b"),
        "stone_base": hex_rgb("#2d2a38"),
        "stone_mid": hex_rgb("#3a3648"),
        "stone_hi": hex_rgb("#4f4961"),
        "marble_a": hex_rgb("#332f3f"),
        "marble_b": hex_rgb("#272432"),
        "wall_dark": hex_rgb("#23202e"),
        "wall_mid": hex_rgb("#3d384c"),
        "wall_hi": hex_rgb("#5f5773"),
        "wall_cap": hex_rgb("#7c7391"),
        "trim_dark": hex_rgb("#7a5718"),
        "trim_mid": hex_rgb("#c9962e"),
        "trim_bright": hex_rgb("#ffe07a"),
        "carpet_dark": hex_rgb("#3d141c"),
        "carpet_mid": hex_rgb("#591c27"),
        "carpet_hi": hex_rgb("#752432"),
        "accent_soft": hex_rgb("#3d5940"),
        "glow": hex_rgb("#ffe285"),
        "seed": 101,
    },
    "songhai": {
        "mortar": hex_rgb("#140b10"),
        "stone_dark": hex_rgb("#22141b"),
        "stone_base": hex_rgb("#2e1b24"),
        "stone_mid": hex_rgb("#3d2430"),
        "stone_hi": hex_rgb("#543242"),
        "gravel_dark": hex_rgb("#1e1218"),
        "gravel_base": hex_rgb("#291821"),
        "gravel_hi": hex_rgb("#3a2330"),
        "water_dark": hex_rgb("#120d1a"),
        "water_mid": hex_rgb("#1c1528"),
        "wall_dark": hex_rgb("#201118"),
        "wall_mid": hex_rgb("#3a1e28"),
        "wall_hi": hex_rgb("#5c2e3c"),
        "lacquer_dark": hex_rgb("#59141d"),
        "lacquer_mid": hex_rgb("#962230"),
        "lacquer_hi": hex_rgb("#cf3848"),
        "trim_dark": hex_rgb("#751d28"),
        "trim_mid": hex_rgb("#c93848"),
        "trim_bright": hex_rgb("#ff8a78"),
        "gold_mid": hex_rgb("#cfa03c"),
        "gold_hi": hex_rgb("#ffe082"),
        "petal_a": hex_rgb("#b53e56"),
        "petal_b": hex_rgb("#e86f85"),
        "glow": hex_rgb("#ff9b6b"),
        "seed": 202,
    },
    "abyssian": {
        "mortar": hex_rgb("#0b0714"),
        "stone_dark": hex_rgb("#171026"),
        "stone_base": hex_rgb("#211736"),
        "stone_mid": hex_rgb("#2d1f48"),
        "stone_hi": hex_rgb("#3f2c63"),
        "wall_dark": hex_rgb("#130c21"),
        "wall_mid": hex_rgb("#251840"),
        "wall_hi": hex_rgb("#3e2966"),
        "wall_cap": hex_rgb("#563a8a"),
        "trim_dark": hex_rgb("#4e1c80"),
        "trim_mid": hex_rgb("#913ee0"),
        "trim_bright": hex_rgb("#df9eff"),
        "rift_core": hex_rgb("#c55bff"),
        "rift_hot": hex_rgb("#f5c2ff"),
        "glow": hex_rgb("#d275ff"),
        "seed": 303,
    },
    "vanar": {
        "mortar": hex_rgb("#0b1421"),
        "stone_dark": hex_rgb("#162538"),
        "stone_base": hex_rgb("#1f334c"),
        "stone_mid": hex_rgb("#2a4361"),
        "stone_hi": hex_rgb("#3c5e85"),
        "ice_deep": hex_rgb("#112036"),
        "ice_mid": hex_rgb("#1a3250"),
        "ice_hi": hex_rgb("#2a4f78"),
        "ice_crack": hex_rgb("#6ec8f0"),
        "snow_dark": hex_rgb("#2b3f57"),
        "snow_mid": hex_rgb("#3b5573"),
        "wall_dark": hex_rgb("#142236"),
        "wall_mid": hex_rgb("#263f5e"),
        "wall_hi": hex_rgb("#3f648f"),
        "wall_cap": hex_rgb("#6592bf"),
        "trim_dark": hex_rgb("#1c5b87"),
        "trim_mid": hex_rgb("#3ca6de"),
        "trim_bright": hex_rgb("#a8f2ff"),
        "glow": hex_rgb("#82ebff"),
        "seed": 404,
    },
}

BAYER_4X4 = (
    np.array(
        [
            [0, 8, 2, 10],
            [12, 4, 14, 6],
            [3, 11, 1, 9],
            [15, 7, 13, 5],
        ],
        dtype=np.float32,
    )
    / 16.0
    - 0.5
)


def bayer_tile(h: int, w: int) -> np.ndarray:
    return np.tile(BAYER_4X4, (h // 4 + 1, w // 4 + 1))[:h, :w]


def hash2d(ix: np.ndarray, iy: np.ndarray, seed: int) -> np.ndarray:
    n = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + seed * 1442695041) & 0x7FFFFFFF
    n = (n ^ (n >> 13)) * 1274126177
    n = n ^ (n >> 16)
    return (n & 0xFFFF).astype(np.float32) / 65535.0


def value_noise_2d(x: np.ndarray, y: np.ndarray, seed: int) -> np.ndarray:
    ix = np.floor(x).astype(np.int32)
    iy = np.floor(y).astype(np.int32)
    fx = x - ix
    fy = y - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)
    a = hash2d(ix, iy, seed)
    b = hash2d(ix + 1, iy, seed)
    c = hash2d(ix, iy + 1, seed)
    d = hash2d(ix + 1, iy + 1, seed)
    return (a * (1.0 - ux) + b * ux) * (1.0 - uy) + (c * (1.0 - ux) + d * ux) * uy


def fbm_2d(x: np.ndarray, y: np.ndarray, seed: int, octaves: int = 3) -> np.ndarray:
    total = np.zeros_like(x, dtype=np.float32)
    amp = 0.55
    freq = 1.0
    norm = 0.0
    for o in range(octaves):
        total += value_noise_2d(x * freq, y * freq, seed + o * 79) * amp
        norm += amp
        amp *= 0.5
        freq *= 2.05
    return total / max(norm, 1e-5)


def draw_bevel_block(img: Image.Image, x0: int, y0: int, w: int, h: int, base, hi, dark, mortar, rng: np.random.Generator):
    pix = img.load()
    W, H = img.size
    for dy in range(h):
        for dx in range(w):
            x = (x0 + dx) % W
            y = (y0 + dy) % H
            if dx == 0 or dy == 0:
                pix[x, y] = (*lerp_c(mortar, dark, 0.35), 255)
            elif dx == w - 1 or dy == h - 1:
                pix[x, y] = (*mortar, 255)
            elif dy == 1:
                pix[x, y] = (*hi, 255)
            elif dx == 1:
                pix[x, y] = (*lerp_c(base, hi, 0.55), 255)
            elif dy == h - 2 or dx == w - 2:
                pix[x, y] = (*dark, 255)
            else:
                r = rng.random()
                if r < 0.14:
                    c = dark
                elif r < 0.24:
                    c = lerp_c(base, hi, 0.35)
                else:
                    c = lerp_c(lerp_c(base, hi, 0.12), dark, (dy / max(1, h)) * 0.35)
                pix[x, y] = (*c, 255)


# ==============================================================================
# 1. 3D ARCHITECTURAL PIXEL TEXTURES (wall, pillar, trim, banner, accent)
# ==============================================================================

def make_wall_texture(biome_id: str, p: dict) -> Image.Image:
    W, H = 128, 128
    img = Image.new("RGBA", (W, H), (*p["mortar"], 255))
    rng = np.random.default_rng(p["seed"] + 11)
    d = ImageDraw.Draw(img)

    if biome_id == "lyonar":
        # Grand gothic dressed ashlar + arched recessed relief niches + gilt cornice band
        row_heights = [20, 22, 22, 22, 22, 20]
        y = 0
        for r_idx, rh in enumerate(row_heights):
            offset = 16 if (r_idx % 2 == 1) else 0
            x = 0
            while x < W:
                bw = 32 if (r_idx != 2 and r_idx != 3) else 64
                draw_bevel_block(img, x + offset, y, bw, rh, p["wall_mid"], p["wall_hi"], p["wall_dark"], p["mortar"], rng)
                x += bw
            y += rh
        # Two Gothic pointed-arch blind niches in middle band
        for cx in (32, 96):
            for yy in range(34, 92):
                hw = 16 if yy > 54 else max(2, int(round(16 * math.sqrt(max(0.0, 1.0 - ((54 - yy) / 21.0) ** 2)))))
                for xx in range(cx - hw, cx + hw + 1):
                    if xx == cx - hw or xx == cx + hw or yy == 91:
                        img.putpixel((xx, yy), (*p["trim_dark"], 255))
                    elif xx == cx - hw + 1 or xx == cx + hw - 1:
                        img.putpixel((xx, yy), (*p["trim_mid"], 255))
                    else:
                        img.putpixel((xx, yy), (*p["wall_dark"], 255))
            # Tiny golden sun diamond in niche
            d.polygon([(cx, 56), (cx + 5, 64), (cx, 72), (cx - 5, 64)], fill=(*p["trim_mid"], 255), outline=(*p["trim_bright"], 255))
        # Horizontal gold trim frieze top & bottom
        for yband in (18, 106):
            d.rectangle([0, yband, W - 1, yband + 4], fill=(*p["trim_dark"], 255))
            d.rectangle([0, yband + 1, W - 1, yband + 3], fill=(*p["trim_mid"], 255))
            for xx in range(2, W, 8):
                d.rectangle([xx, yband + 1, xx + 3, yband + 2], fill=(*p["trim_bright"], 255))

    elif biome_id == "songhai":
        # Lower castle stone (ishigaki) + upper vermilion-lacquered timber beam wall
        # Bottom half: staggered dark volcanic stone courses
        y = 64
        for r_idx in range(4):
            rh = 16
            off = 12 if r_idx % 2 == 1 else 0
            for x in range(0, W, 32):
                draw_bevel_block(img, x + off, y, 32, rh, p["wall_mid"], p["wall_hi"], p["wall_dark"], p["mortar"], rng)
            y += rh
        # Upper half: dark charcoal plaster panels framed by vermilion lacquer beams
        d.rectangle([0, 0, W - 1, 63], fill=(*p["wall_dark"], 255))
        for px in range(0, W, 32):
            draw_bevel_block(img, px + 4, 8, 24, 48, p["stone_base"], p["stone_mid"], p["wall_dark"], p["mortar"], rng)
            # Subtle wood lattice bars
            for ly in (20, 32, 44):
                d.line([(px + 5, ly), (px + 26, ly)], fill=(*p["mortar"], 255))
            # Vermilion vertical posts
            draw_bevel_block(img, px, 0, 5, 64, p["lacquer_mid"], p["lacquer_hi"], p["lacquer_dark"], p["mortar"], rng)
            draw_bevel_block(img, px + 27, 0, 5, 64, p["lacquer_mid"], p["lacquer_hi"], p["lacquer_dark"], p["mortar"], rng)
        # Horizontal vermilion crossbeams with brass studs
        for by in (0, 56):
            draw_bevel_block(img, 0, by, W, 8, p["lacquer_mid"], p["lacquer_hi"], p["lacquer_dark"], p["mortar"], rng)
            for sx in range(8, W, 16):
                d.rectangle([sx, by + 2, sx + 2, by + 4], fill=(*p["gold_hi"], 255))

    elif biome_id == "abyssian":
        # Jagged obsidian courses with vertical glowing violet runic fissures
        row_h = [22, 20, 22, 22, 20, 22]
        y = 0
        for r_idx, rh in enumerate(row_h):
            off = 20 if r_idx % 2 == 1 else 0
            for x in range(0, W, 32):
                draw_bevel_block(img, x + off, y, 32, rh, p["wall_mid"], p["wall_hi"], p["wall_dark"], p["mortar"], rng)
            y += rh
        # Two vertical arcane rune channels carved into stone
        for cx in (32, 96):
            d.rectangle([cx - 6, 0, cx + 6, H - 1], fill=(*p["wall_dark"], 255))
            d.line([(cx - 6, 0), (cx - 6, H - 1)], fill=(*p["wall_cap"], 255))
            d.line([(cx + 6, 0), (cx + 6, H - 1)], fill=(*p["mortar"], 255))
            for gy in range(8, H, 24):
                d.polygon([(cx, gy), (cx + 4, gy + 6), (cx, gy + 12), (cx - 4, gy + 6)], fill=(*p["trim_mid"], 255), outline=(*p["trim_bright"], 255))
                d.line([(cx, gy + 12), (cx, gy + 22)], fill=(*p["trim_dark"], 255))

    elif biome_id == "vanar":
        # Arctic frost-slate masonry encrusted with crystalline blue ice veins & Nordic chevron border
        y = 0
        for r_idx in range(6):
            rh = 22 if r_idx < 4 else 20
            off = 16 if r_idx % 2 == 1 else 0
            for x in range(0, W, 32):
                draw_bevel_block(img, x + off, y, 32, rh, p["wall_mid"], p["wall_hi"], p["wall_dark"], p["mortar"], rng)
            y += rh
        # Frost rim frosting along upper mortar ledges
        for yband in (21, 43, 65, 87, 107):
            for x in range(W):
                if (x * 7 + yband) % 5 < 3:
                    img.putpixel((x, yband), (*p["wall_cap"], 255))
                    if yband + 1 < H and (x + yband) % 3 == 0:
                        img.putpixel((x, yband + 1), (*p["trim_mid"], 255))
        # Carved Nordic diamond frost band across center
        for cx in range(16, W, 32):
            d.polygon([(cx, 54), (cx + 10, 64), (cx, 74), (cx - 10, 64)], fill=(*p["ice_mid"], 255), outline=(*p["trim_mid"], 255))
            d.polygon([(cx, 59), (cx + 5, 64), (cx, 69), (cx - 5, 64)], fill=(*p["trim_bright"], 255))

    return img


def make_pillar_texture(biome_id: str, p: dict) -> Image.Image:
    W, H = 64, 128
    img = Image.new("RGBA", (W, H), (*p["mortar"], 255))
    d = ImageDraw.Draw(img)
    rng = np.random.default_rng(p["seed"] + 23)

    if biome_id == "lyonar":
        # Fluted classical column with ornate gilded capital & base bands
        for x in range(W):
            flute = math.sin((x / W) * math.pi * 16.0)
            col = lerp_c(p["wall_dark"], p["wall_cap"], 0.48 + 0.45 * flute)
            for y in range(H):
                n = -8 if rng.random() < 0.08 else (6 if rng.random() < 0.06 else 0)
                c = tuple(max(0, min(255, v + n)) for v in col)
                img.putpixel((x, y), (*c, 255))
        for yband in (0, 14, 108, 120):
            d.rectangle([0, yband, W - 1, yband + 7], fill=(*p["trim_dark"], 255))
            d.rectangle([0, yband + 1, W - 1, yband + 5], fill=(*p["trim_mid"], 255))
            d.line([(0, yband + 2), (W - 1, yband + 2)], fill=(*p["trim_bright"], 255))

    elif biome_id == "songhai":
        # Deep vermilion-lacquered cylindrical torii timber + dark bronze rings
        for x in range(W):
            grain = 0.5 + 0.35 * math.sin((x / W) * math.pi * 6.0) + 0.15 * math.sin((x / W) * math.pi * 22.0)
            col = lerp_c(p["lacquer_dark"], p["lacquer_hi"], grain)
            for y in range(H):
                v_grain = 0.92 + 0.08 * math.sin(y * 0.25 + x * 0.7)
                c = tuple(max(0, min(255, int(v * v_grain))) for v in col)
                img.putpixel((x, y), (*c, 255))
        for yband in (0, 22, 98, 118):
            d.rectangle([0, yband, W - 1, yband + 8], fill=(*p["wall_dark"], 255))
            d.line([(0, yband + 1), (W - 1, yband + 1)], fill=(*p["gold_mid"], 255))
            d.line([(0, yband + 7), (W - 1, yband + 7)], fill=(*p["gold_mid"], 255))
            for sx in range(4, W, 12):
                d.rectangle([sx, yband + 3, sx + 2, yband + 5], fill=(*p["gold_hi"], 255))

    elif biome_id == "abyssian":
        # Faceted dark obsidian shaft + glowing vertical arcane glyphs
        for x in range(W):
            facet = abs(((x % 16) / 16.0) - 0.5) * 2.0
            col = lerp_c(p["wall_hi"], p["wall_dark"], facet)
            for y in range(H):
                img.putpixel((x, y), (*col, 255))
        for cx in (16, 48):
            d.line([(cx, 0), (cx, H - 1)], fill=(*p["trim_dark"], 255), width=3)
            for gy in range(10, H, 28):
                d.polygon([(cx, gy), (cx + 4, gy + 7), (cx, gy + 14), (cx - 4, gy + 7)], fill=(*p["trim_mid"], 255), outline=(*p["trim_bright"], 255))
        for yband in (0, 120):
            d.rectangle([0, yband, W - 1, yband + 7], fill=(*p["wall_cap"], 255))

    elif biome_id == "vanar":
        # Faceted crystalline ice-and-iron shaft with diagonal frost reflections
        for y in range(H):
            for x in range(W):
                facet = (x // 16) % 4
                base_t = [0.25, 0.55, 0.85, 0.40][facet]
                diag = 0.22 if ((x + y // 2) % 24 < 3) else 0.0
                col = lerp_c(p["ice_deep"], p["trim_bright"], min(1.0, base_t * 0.65 + diag))
                img.putpixel((x, y), (*col, 255))
        for yband in (0, 56, 118):
            d.rectangle([0, yband, W - 1, yband + 8], fill=(*p["wall_dark"], 255))
            d.line([(0, yband + 2), (W - 1, yband + 2)], fill=(*p["trim_bright"], 255))
            d.line([(0, yband + 6), (W - 1, yband + 6)], fill=(*p["trim_mid"], 255))

    return img


def make_trim_texture(biome_id: str, p: dict) -> Image.Image:
    W, H = 128, 32
    img = Image.new("RGBA", (W, H), (*p["mortar"], 255))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, W - 1, H - 1], fill=(*p["wall_dark"], 255))
    d.rectangle([0, 3, W - 1, H - 4], fill=(*p["trim_dark"], 255))
    d.rectangle([0, 6, W - 1, H - 7], fill=(*p["trim_mid"], 255))
    d.line([(0, 6), (W - 1, 6)], fill=(*p["trim_bright"], 255))
    d.line([(0, H - 7), (W - 1, H - 7)], fill=(*p["mortar"], 255))

    for cx in range(8, W, 16):
        if biome_id == "lyonar":
            d.polygon([(cx, 9), (cx + 5, 16), (cx, 23), (cx - 5, 16)], fill=(*p["trim_bright"], 255), outline=(*p["trim_dark"], 255))
        elif biome_id == "songhai":
            d.rectangle([cx - 4, 10, cx + 4, 22], fill=(*p["wall_dark"], 255), outline=(*p["gold_hi"], 255))
            d.rectangle([cx - 1, 13, cx + 1, 19], fill=(*p["lacquer_hi"], 255))
        elif biome_id == "abyssian":
            d.polygon([(cx, 8), (cx + 4, 16), (cx, 24), (cx - 4, 16)], fill=(*p["rift_hot"], 255))
            d.line([(cx - 7, 16), (cx - 5, 16)], fill=(*p["trim_bright"], 255))
        elif biome_id == "vanar":
            d.polygon([(cx, 8), (cx + 6, 16), (cx, 24), (cx - 6, 16)], fill=(*p["ice_mid"], 255), outline=(*p["trim_bright"], 255))
            d.rectangle([cx - 1, 14, cx + 1, 18], fill=(*p["trim_bright"], 255))
    return img


def make_banner_texture(biome_id: str, p: dict) -> Image.Image:
    W, H = 64, 128
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # Top crossbar
    d.rectangle([2, 2, W - 3, 8], fill=(*p["trim_mid"], 255), outline=(*p["trim_bright"], 255))

    # Main cloth body with swallowtail / pointed hem
    cloth_dark = p.get("carpet_dark", p.get("lacquer_dark", p["wall_dark"]))
    cloth_mid = p.get("carpet_mid", p.get("lacquer_mid", p["trim_dark"]))
    cloth_hi = p.get("carpet_hi", p.get("lacquer_hi", p["trim_mid"]))

    for y in range(8, H - 4):
        if y < 96:
            x0, x1 = 8, W - 9
        else:
            t = (y - 96) / 28.0
            if biome_id in ("lyonar", "vanar"):
                # Swallowtail V-cut
                x0, x1 = 8, W - 9
                cut = int(round(t * 20))
                for x in range(x0, x1 + 1):
                    if abs(x - 31.5) < cut:
                        continue
                    is_border = (x <= x0 + 3 or x >= x1 - 3 or abs(abs(x - 31.5) - cut) <= 2)
                    col = p["trim_bright"] if is_border else (cloth_hi if ((x + y) % 4 == 0) else cloth_mid)
                    img.putpixel((x, y), (*col, 255))
                continue
            elif biome_id == "songhai":
                # Clean pointed penant
                inset = int(round(t * 22))
                x0, x1 = 8 + inset, W - 9 - inset
            else:
                # Abyssian tattered ragged hem
                x0, x1 = 8, W - 9
                for x in range(x0, x1 + 1):
                    jag = 98 + int(18 * (0.5 + 0.5 * math.sin(x * 0.55) * math.cos(x * 0.23)))
                    if y > jag:
                        continue
                    is_border = (x <= x0 + 2 or x >= x1 - 2)
                    col = p["trim_mid"] if is_border else (cloth_mid if y % 3 != 0 else cloth_dark)
                    img.putpixel((x, y), (*col, 255))
                continue

        for x in range(x0, x1 + 1):
            is_border = (x <= x0 + 3 or x >= x1 - 3 or y <= 11)
            if is_border:
                col = p["trim_bright"] if (x == x0 + 1 or x == x1 - 1) else p["trim_mid"]
            else:
                shade = 0.5 + 0.35 * math.sin((x - 8) / 48.0 * math.pi)
                col = lerp_c(cloth_dark, cloth_hi, shade)
            img.putpixel((x, y), (*col, 255))

    # Central Faction Emblem
    cx, cy = 32, 52
    if biome_id == "lyonar":
        # Sunburst & upright greatsword
        d.ellipse([cx - 14, cy - 14, cx + 14, cy + 14], outline=(*p["trim_bright"], 255), width=2)
        d.polygon([(cx, cy - 22), (cx + 4, cy - 6), (cx + 12, cy - 6), (cx + 4, cy - 1), (cx + 3, cy + 20), (cx - 3, cy + 20), (cx - 4, cy - 1), (cx - 12, cy - 6), (cx - 4, cy - 6)], fill=(*p["trim_bright"], 255))
    elif biome_id == "songhai":
        # Gold crescent moon & flame crest
        d.ellipse([cx - 14, cy - 14, cx + 14, cy + 14], fill=(*p["gold_hi"], 255))
        d.ellipse([cx - 8, cy - 17, cx + 16, cy + 7], fill=(*cloth_mid, 255))
        d.polygon([(cx + 2, cy - 10), (cx + 9, cy + 2), (cx + 2, cy + 10), (cx - 5, cy + 2)], fill=(*p["trim_bright"], 255))
    elif biome_id == "abyssian":
        # Glowing Void Eye / Rift Diamond
        d.polygon([(cx, cy - 20), (cx + 14, cy), (cx, cy + 20), (cx - 14, cy)], fill=(*p["wall_dark"], 255), outline=(*p["trim_bright"], 255))
        d.polygon([(cx, cy - 11), (cx + 7, cy), (cx, cy + 11), (cx - 7, cy)], fill=(*p["rift_core"], 255))
        d.rectangle([cx - 1, cy - 6, cx + 1, cy + 6], fill=(*p["rift_hot"], 255))
    elif biome_id == "vanar":
        # Crystalline Glacial Star Rune
        for ang_deg in range(0, 360, 60):
            rad = math.radians(ang_deg)
            x2 = int(round(cx + math.cos(rad) * 18))
            y2 = int(round(cy + math.sin(rad) * 18))
            d.line([(cx, cy), (x2, y2)], fill=(*p["trim_bright"], 255), width=2)
        d.polygon([(cx, cy - 10), (cx + 9, cy), (cx, cy + 10), (cx - 9, cy)], fill=(*p["ice_mid"], 255), outline=(*p["trim_bright"], 255))

    return img


def make_accent_texture(biome_id: str, p: dict) -> Image.Image:
    W, H = 128, 128
    img = Image.new("RGBA", (W, H), (*p["wall_dark"], 255))
    d = ImageDraw.Draw(img)
    cx, cy = W // 2, H // 2

    if biome_id == "lyonar":
        # Glowing Gothic Rose Stained-Glass Window (transparent alpha outside circular tracery!)
        img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.ellipse([4, 4, W - 5, H - 5], fill=(*p["wall_dark"], 255), outline=(*p["trim_mid"], 255), width=4)
        for y in range(8, H - 8):
            for x in range(8, W - 8):
                dx, dy = x - cx, y - cy
                r = math.hypot(dx, dy)
                if r > 55:
                    continue
                ang = math.atan2(dy, dx)
                spoke = abs(math.sin(ang * 6.0))
                if spoke < 0.08 or abs(r - 42) < 2.2 or abs(r - 24) < 2.0:
                    img.putpixel((x, y), (*p["mortar"], 255))
                elif r < 14:
                    img.putpixel((x, y), (255, 244, 195, 255))
                elif r < 24:
                    img.putpixel((x, y), (242, 185, 68, 255))
                elif r < 42:
                    sector = int(((ang + math.pi) / (2 * math.pi)) * 12) % 3
                    cols = [(222, 74, 88), (248, 202, 84), (82, 146, 224)]
                    img.putpixel((x, y), (*cols[sector], 255))
                else:
                    img.putpixel((x, y), (235, 165, 58, 255))

    elif biome_id == "songhai":
        # Warm glowing Paper Shoji Lattice Window
        for y in range(H):
            for x in range(W):
                dist = math.hypot((x - cx) / 72.0, (y - cy) / 72.0)
                col = lerp_c((255, 228, 152), (218, 92, 58), min(1.0, dist))
                img.putpixel((x, y), (*col, 255))
        # Dark wooden kumiko grid & outer crimson frame
        for gx in range(0, W, 16):
            d.rectangle([gx, 0, gx + 2, H - 1], fill=(*p["wall_dark"], 255))
        for gy in range(0, H, 16):
            d.rectangle([0, gy, W - 1, gy + 2], fill=(*p["wall_dark"], 255))
        d.rectangle([0, 0, W - 1, H - 1], outline=(*p["lacquer_mid"], 255), width=6)

    elif biome_id == "abyssian":
        # Pulsing Rift Seal Core Slab
        for y in range(H):
            for x in range(W):
                r = math.hypot(x - cx, y - cy) / 64.0
                ang = math.atan2(y - cy, x - cx)
                swirl = 0.5 + 0.5 * math.sin(ang * 5.0 + r * 12.0)
                if r < 0.25:
                    col = p["rift_hot"]
                elif r < 0.72:
                    col = lerp_c(p["rift_core"], p["wall_dark"], min(1.0, (r - 0.22) * 1.45 - swirl * 0.25))
                else:
                    col = p["wall_dark"]
                img.putpixel((x, y), (*col, 255))
        d.ellipse([14, 14, W - 15, H - 15], outline=(*p["trim_bright"], 255), width=3)
        d.polygon([(cx, 18), (W - 18, cy), (cx, H - 18), (18, cy)], outline=(*p["trim_mid"], 255), width=2)

    elif biome_id == "vanar":
        # Glowing Ice-Carved Nordic Mandala (transparent corners outside outer frost ring)
        img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        for y in range(H):
            for x in range(W):
                r = math.hypot(x - cx, y - cy) / 56.0
                if r <= 1.0:
                    col = lerp_c(p["trim_bright"], p["ice_deep"], min(1.0, r * 1.15))
                    img.putpixel((x, y), (*col, 255))
        for ang_deg in range(0, 360, 45):
            rad = math.radians(ang_deg)
            d.line([(cx, cy), (int(cx + math.cos(rad) * 52), int(cy + math.sin(rad) * 52))], fill=(*p["trim_bright"], 255), width=3)
        d.ellipse([8, 8, W - 9, H - 9], outline=(*p["trim_mid"], 255), width=4)
        d.ellipse([32, 32, W - 33, H - 33], outline=(*p["trim_bright"], 255), width=3)

    return img


# ==============================================================================
# 2. BESPOKE NON-REPEATING GRAND FLOOR COMPOSER (1856x1152 @ 32px/m)
# ==============================================================================

def build_grand_floor(biome_id: str, p: dict) -> tuple[Image.Image, Image.Image]:
    """
    Generate bespoke 1856x1152 pixel-art grand floor map + 928x576 RGB material mask
    (R = emissive veins/rune glow, G = specular marble/water/ice, B = surface accent).
    Strictly holds walkable luminance around 16%-26% for crystal-clear spell/bullet readability.
    """
    H, W = FLOOR_H, FLOOR_W
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    xm = xx / PX_PER_M  # 0..58m
    zm = yy / PX_PER_M  # 0..36m

    cx_m = ARENA_W_M * 0.5  # 29.0
    cz_m = ARENA_D_M * 0.5  # 18.0
    dx = xm - cx_m
    dz = zm - cz_m
    dist_c = np.hypot(dx, dz)
    ang_c = np.arctan2(dz, dx)

    bayer = bayer_tile(H, W)
    noise_macro = fbm_2d(xm * 0.22, zm * 0.22, p["seed"] + 50, octaves=3)
    noise_fine = fbm_2d(xm * 1.45, zm * 1.45, p["seed"] + 150, octaves=2)

    img_rgb = np.zeros((H, W, 3), dtype=np.float32)
    mask_emissive = np.zeros((H, W), dtype=np.float32)
    mask_spec = np.zeros((H, W), dtype=np.float32)
    mask_accent = np.zeros((H, W), dtype=np.float32)

    def paint_mask(cond: np.ndarray, col: tuple[int, int, int], weight: float = 1.0):
        c_arr = rgb_arr(col)
        if weight >= 0.999:
            img_rgb[cond] = c_arr
        else:
            img_rgb[cond] = img_rgb[cond] * (1.0 - weight) + c_arr * weight

    # Helper: 2m x 2m grand dressed stone flagstones (far calmer and grander than 1m bricks!)
    gx = (xx.astype(np.int32)) % 64
    gy = (yy.astype(np.int32)) % 64
    row_id = yy.astype(np.int32) // 64
    gx_stag = (xx.astype(np.int32) + (row_id % 2) * 32) % 64
    slab_mortar = (gx_stag <= 1) | (gy <= 1)
    slab_hi = ((gy == 2) & (gx_stag > 1)) | ((gx_stag == 2) & (gy > 1))
    slab_sh = (gy == 63) | (gx_stag == 63)

    if biome_id == "lyonar":
        # 1. Grand checkerboard polished cathedral marble slabs (2m x 2m)
        checker = ((xx.astype(np.int32) // 64 + yy.astype(np.int32) // 64) % 2) == 0
        t_stone = np.clip(0.32 + (noise_macro - 0.5) * 0.45 + bayer * 0.14, 0.0, 1.0)
        base_a = rgb_arr(p["marble_a"])
        base_b = rgb_arr(p["marble_b"])
        img_rgb[:] = np.where(checker[:, :, None], base_a, base_b) * (0.88 + 0.24 * t_stone[:, :, None])
        mask_spec[:] = np.where(checker, 0.45, 0.28)

        # Clean stone slab bevels
        paint_mask(slab_hi, p["stone_hi"], 0.42)
        paint_mask(slab_sh, p["stone_dark"], 0.55)
        paint_mask(slab_mortar, p["mortar"], 0.85)

        # 2. East-West Transept Marble Promenade (z in [15.5, 20.5])
        ew_nave = (np.abs(dz) <= 2.55) & (dist_c > 6.4)
        paint_mask(ew_nave, p["stone_mid"], 0.45)
        ew_trim = ((np.abs(np.abs(dz) - 2.38) < 0.14) | (np.abs(np.abs(dz) - 2.08) < 0.06)) & (dist_c > 6.6)
        paint_mask(ew_trim, p["trim_mid"], 0.78)
        mask_emissive[ew_trim] = 0.22

        # 3. Grand North-South Royal Crimson-Gold Processional Carpet (x in [26.4, 31.6])
        carpet = (np.abs(dx) <= 2.45) & (dist_c > 6.4) & (zm >= 1.2) & (zm <= 34.8)
        carpet_weft = 0.5 + 0.3 * np.sin(zm * 5.0) * np.cos(xm * 5.0) + (noise_fine - 0.5) * 0.35 + bayer * 0.18
        c_col = rgb_arr(p["carpet_dark"]) * (1.0 - carpet_weft[:, :, None]) + rgb_arr(p["carpet_hi"]) * carpet_weft[:, :, None]
        img_rgb[carpet] = c_col[carpet]
        mask_spec[carpet] = 0.06
        mask_accent[carpet] = 1.0

        # Gold border embroidery along carpet edges + subtle repeating diamond medallions (clear of north/south dais)
        carpet_gold_edge = (np.abs(np.abs(dx) - 2.15) < 0.14) & carpet
        carpet_gold_inner = (np.abs(np.abs(dx) - 1.82) < 0.05) & carpet
        med_z = np.abs(((zm + 1.5) % 4.0) - 2.0)
        away_from_ns_dais = (np.abs(zm - 6.2) > 2.5) & (np.abs(zm - 29.8) > 2.5)
        med_diamond = (np.abs(dx) + med_z < 0.80) & (np.abs(dx) + med_z > 0.62) & carpet & away_from_ns_dais
        paint_mask(carpet_gold_edge | carpet_gold_inner | med_diamond, p["trim_mid"], 0.72)
        paint_mask((np.abs(np.abs(dx) - 2.15) < 0.04) & carpet, p["trim_bright"], 0.45)
        mask_emissive[carpet_gold_edge | med_diamond] = 0.16

        # 4. Grand Circular Cathedral Sanctuary Plaza (r <= 7.8m)
        sanc = dist_c <= 7.6
        paint_mask(sanc, p["marble_a"], 0.65)
        rays = (np.abs(np.sin(ang_c * 4.0)) < 0.045) & (dist_c > 3.2) & (dist_c < 7.2)
        rings = (np.abs(dist_c - 7.45) < 0.16) | (np.abs(dist_c - 6.85) < 0.08) | (np.abs(dist_c - 4.8) < 0.10)
        paint_mask(rays | rings, p["trim_mid"], 0.82)
        mask_emissive[rings] = 0.32
        mask_spec[sanc] = 0.55

    elif biome_id == "songhai":
        # 1. Zen Karesansui Raked Dark-Plum Gravel across the 4 grand courtyard quadrants
        # Ripples curve around the 4 courtyard centers!
        min_d_court = np.full((H, W), 99.0, dtype=np.float32)
        for lx, lz in LANDMARK_POINTS_M[4:]:
            min_d_court = np.minimum(min_d_court, np.hypot(xm - lx, zm - lz))
        ripple_wave = np.where(min_d_court < 5.4, np.sin(min_d_court * 11.5), np.sin((xm + noise_macro * 1.4) * 9.5))
        r_t = np.clip(0.5 + 0.38 * ripple_wave + bayer * 0.18 + (noise_fine - 0.5) * 0.22, 0.0, 1.0)
        img_rgb[:] = rgb_arr(p["gravel_dark"]) * (1.0 - r_t[:, :, None]) + rgb_arr(p["gravel_hi"]) * r_t[:, :, None]
        mask_spec[:] = 0.08

        # 2. Recessed Reflective Koi/Lotus Water Channels flanking main axes (purely visual, smooth walkable!)
        water_ns = (np.abs(dx) >= 3.0) & (np.abs(dx) <= 4.35) & (dist_c > 7.4) & (zm > 2.2) & (zm < 33.8)
        water_ew = (np.abs(dz) >= 2.65) & (np.abs(dz) <= 3.85) & (dist_c > 7.4) & (xm > 2.4) & (xm < 55.6)
        water_ring = (dist_c >= 7.15) & (dist_c <= 8.25) & (np.abs(dx) > 2.8) & (np.abs(dz) > 2.4)
        water = water_ns | water_ew | water_ring
        w_wave = 0.5 + 0.35 * np.sin(xm * 2.4 + zm * 1.8 + noise_macro * 5.0)
        img_rgb[water] = (rgb_arr(p["water_dark"]) * (1.0 - w_wave[:, :, None]) + rgb_arr(p["water_mid"]) * w_wave[:, :, None])[water]
        mask_spec[water] = 0.92
        mask_accent[water] = 0.85

        # 3. Grand Flagstone & Timber Processional Cross-Walkways + Central Shrine Court
        walk_ns = (np.abs(dx) <= 2.95)
        walk_ew = (np.abs(dz) <= 2.60)
        sanc = dist_c <= 7.15
        stone_area = walk_ns | walk_ew | sanc
        paint_mask(stone_area, p["stone_base"], 0.95)
        paint_mask(stone_area & slab_hi, p["stone_hi"], 0.45)
        paint_mask(stone_area & slab_mortar, p["mortar"], 0.82)

        # Vermilion lacquered curb trim bordering walkways & central circle
        curb = (
            ((np.abs(np.abs(dx) - 2.88) < 0.14) & (dist_c > 7.0))
            | ((np.abs(np.abs(dz) - 2.52) < 0.14) & (dist_c > 7.0))
            | (np.abs(dist_c - 7.05) < 0.16)
            | (np.abs(dist_c - 5.2) < 0.08)
        )
        paint_mask(curb, p["lacquer_mid"], 0.90)
        paint_mask(curb & (noise_fine > 0.55), p["trim_bright"], 0.35)
        mask_emissive[curb] = 0.18

        # 4. Scattered organic cherry blossom petal clusters across courtyard corners
        petal_field = fbm_2d(xm * 0.65, zm * 0.65, p["seed"] + 400, octaves=2)
        petal_speck = hash2d((xx // 2).astype(np.int32), (yy // 2).astype(np.int32), p["seed"] + 411)
        petals = (petal_field > 0.62) & (petal_speck > 0.972) & (~water)
        paint_mask(petals, p["petal_a"], 0.90)
        paint_mask(petals & (petal_speck > 0.988), p["petal_b"], 0.95)

    elif biome_id == "abyssian":
        # 1. Massive organic Voronoi fractured obsidian megalith slabs (no boring square grid!)
        cell_scale = 0.24  # ~4m huge polygonal stone plates
        sx = xm * cell_scale
        sz = zm * cell_scale
        ix = np.floor(sx).astype(np.int32)
        iz = np.floor(sz).astype(np.int32)

        d1 = np.full((H, W), 99.0, dtype=np.float32)
        d2 = np.full((H, W), 99.0, dtype=np.float32)
        cell_tone = np.zeros((H, W), dtype=np.float32)
        for ox in (-1, 0, 1):
            for oz in (-1, 0, 1):
                nx = ix + ox
                nz = iz + oz
                px = nx + 0.18 + 0.64 * hash2d(nx, nz, p["seed"] + 701)
                pz = nz + 0.18 + 0.64 * hash2d(nx, nz, p["seed"] + 709)
                dist = np.hypot(sx - px, sz - pz)
                closer = dist < d1
                d2 = np.where(closer, d1, np.minimum(d2, dist))
                d1 = np.where(closer, dist, d1)
                cell_tone = np.where(closer, hash2d(nx, nz, p["seed"] + 733), cell_tone)

        edge_gap = d2 - d1
        # Crisp beveled obsidian plate colors
        t_obs = np.clip(cell_tone * 0.55 + noise_macro * 0.45 + bayer * 0.16, 0.0, 1.0)
        img_rgb[:] = rgb_arr(p["stone_dark"]) * (1.0 - t_obs[:, :, None]) + rgb_arr(p["stone_mid"]) * t_obs[:, :, None]
        bevel = (edge_gap >= 0.028) & (edge_gap < 0.055)
        paint_mask(bevel, p["stone_hi"], 0.42)
        crack_dark = edge_gap < 0.028
        paint_mask(crack_dark, p["mortar"], 0.95)

        # 2. Glowing Violet Arcane Rift Veins along deep fracture seams + subtle ritual ring
        vein_zone = (noise_macro > 0.56) | (dist_c < 9.2) | (np.abs(dx) < 3.4) | (np.abs(dz) < 2.8)
        glowing_vein = (edge_gap < 0.014) & vein_zone
        paint_mask(glowing_vein, p["trim_mid"], 0.62)
        mask_emissive[glowing_vein] = 0.48

        # Restrained carved ritual sanctuary rings (keeps organic fractured obsidian dominant)
        sanc_ring = (np.abs(dist_c - 7.3) < 0.14) | (np.abs(dist_c - 5.1) < 0.09)
        radial_channel = (np.abs(np.sin(ang_c * 4.0)) < 0.018) & (dist_c > 7.4) & (dist_c < 14.5)
        paint_mask(sanc_ring | radial_channel, p["trim_dark"], 0.52)
        paint_mask(np.abs(dist_c - 7.3) < 0.05, p["trim_mid"], 0.55)
        mask_emissive[sanc_ring | radial_channel] = np.maximum(mask_emissive[sanc_ring | radial_channel], 0.28)
        mask_spec[:] = np.where(crack_dark, 0.05, 0.30)

    elif biome_id == "vanar":
        # 1. Vast Frozen Black-Blue Glacial Lake in the 4 quadrants + Ancient Frost-Basalt Causeways
        t_ice = np.clip(noise_macro * 0.65 + noise_fine * 0.35 + bayer * 0.14, 0.0, 1.0)
        img_rgb[:] = rgb_arr(p["ice_deep"]) * (1.0 - t_ice[:, :, None]) + rgb_arr(p["ice_hi"]) * t_ice[:, :, None]
        mask_spec[:] = 0.82

        # Deep internal glacial fracture lines (Voronoi ice cracks)
        sx = xm * 0.28
        sz = zm * 0.28
        ix = np.floor(sx).astype(np.int32)
        iz = np.floor(sz).astype(np.int32)
        d1 = np.full((H, W), 99.0, dtype=np.float32)
        d2 = np.full((H, W), 99.0, dtype=np.float32)
        for ox in (-1, 0, 1):
            for oz in (-1, 0, 1):
                nx, nz = ix + ox, iz + oz
                px = nx + 0.15 + 0.7 * hash2d(nx, nz, p["seed"] + 811)
                pz = nz + 0.15 + 0.7 * hash2d(nx, nz, p["seed"] + 823)
                dist = np.hypot(sx - px, sz - pz)
                closer = dist < d1
                d2 = np.where(closer, d1, np.minimum(d2, dist))
                d1 = np.where(closer, dist, d1)
        ice_edge = d2 - d1
        ice_crack = ice_edge < 0.022
        ice_crack_hi = ice_edge < 0.009
        paint_mask(ice_crack, p["trim_dark"], 0.72)
        paint_mask(ice_crack_hi, p["ice_crack"], 0.68)
        mask_emissive[ice_crack_hi] = 0.35

        # 2. Ancient Nordic Basalt Stone Causeways (North-South, East-West, Central Ring)
        causeway = (np.abs(dx) <= 2.9) | (np.abs(dz) <= 2.4) | (dist_c <= 7.2)
        paint_mask(causeway, p["stone_base"], 0.90)
        paint_mask(causeway & slab_hi, p["stone_hi"], 0.45)
        paint_mask(causeway & slab_mortar, p["mortar"], 0.80)
        mask_spec[causeway] = 0.28

        # Frosted Nordic geometric rings & causeway borders
        frost_trim = (
            (np.abs(dist_c - 7.1) < 0.16)
            | (np.abs(dist_c - 5.1) < 0.10)
            | ((np.abs(np.abs(dx) - 2.82) < 0.12) & (dist_c > 7.1))
            | ((np.abs(np.abs(dz) - 2.32) < 0.12) & (dist_c > 7.1))
        )
        paint_mask(frost_trim, p["trim_mid"], 0.85)
        mask_emissive[frost_trim] = 0.42

        # 3. Wind-Swept Subdued Slate-Blue Snowdrifts hugging outer borders & stone edges
        edge_prox = np.minimum(np.minimum(xm, ARENA_W_M - xm), np.minimum(zm, ARENA_D_M - zm))
        snow_noise = fbm_2d(xm * 0.30 + zm * 0.12, zm * 0.42, p["seed"] + 911, octaves=3)
        snow_mask = ((edge_prox < 4.8) & (snow_noise > 0.48 + edge_prox * 0.055)) | ((snow_noise > 0.74) & (~causeway))
        paint_mask(snow_mask, p["snow_dark"], 0.65)
        paint_mask(snow_mask & (snow_noise > 0.68), p["snow_mid"], 0.55)
        mask_spec[snow_mask] = 0.18

    # ==========================================================================
    # SHARED ARCHITECTURAL LANDMARK DAIS INLAYS & PERIMETER CURB FRAMING
    # ==========================================================================
    # Ceremonial landmark stone inlays (subtle & architectural so they never compete with active spell circles)
    for lx, lz in LANDMARK_POINTS_M:
        ld = np.hypot(xm - lx, zm - lz)
        outer_dais = (ld >= 1.98) & (ld <= 2.12)
        inner_dais = (ld >= 1.32) & (ld <= 1.40)
        dais_fill = ld < 1.98
        paint_mask(dais_fill, p["stone_mid"], 0.20)
        paint_mask(outer_dais, p["trim_dark"], 0.52)
        paint_mask((ld >= 2.02) & (ld <= 2.08), p["trim_mid"], 0.38)
        paint_mask(inner_dais, p["trim_dark"], 0.42)
        mask_emissive[outer_dais] = np.maximum(mask_emissive[outer_dais], 0.14)

    # Outer Perimeter Curb Stone Border (1.05m rim around whole floating platform)
    edge_d = np.minimum(np.minimum(xm, ARENA_W_M - xm), np.minimum(zm, ARENA_D_M - zm))
    rim_outer = edge_d < 0.95
    rim_line = (edge_d >= 0.95) & (edge_d < 1.12)
    paint_mask(rim_outer, p["wall_dark"], 0.78)
    paint_mask(rim_line, p["trim_mid"], 0.78)
    mask_emissive[rim_line] = np.maximum(mask_emissive[rim_line], 0.25)

    # North Wall Architectural Cast Drop Shadow (grounding the giant north monuments)
    north_ao = np.clip(1.0 - (zm / 2.2), 0.0, 1.0) ** 1.65
    img_rgb *= (1.0 - north_ao[:, :, None] * 0.52)

    # Gentle corner vignette for natural stage framing
    vign = np.clip(((dx / (cx_m * 1.05)) ** 2 + (dz / (cz_m * 1.05)) ** 2 - 0.55) * 0.28, 0.0, 0.26)
    img_rgb *= (1.0 - vign[:, :, None])

    floor_img = Image.fromarray(np.clip(img_rgb, 0, 255).astype(np.uint8), mode="RGB")

    # Pack RGB material mask at half-res (928x576) for lightweight sampling
    mask_rgb = np.stack(
        [
            np.clip(mask_emissive * 255.0, 0, 255).astype(np.uint8),
            np.clip(mask_spec * 255.0, 0, 255).astype(np.uint8),
            np.clip(mask_accent * 255.0, 0, 255).astype(np.uint8),
        ],
        axis=-1,
    )
    mask_img = Image.fromarray(mask_rgb, mode="RGB").resize((W // 2, H // 2), Image.Resampling.NEAREST)
    return floor_img, mask_img


def make_cap_texture(biome_id: str, p: dict) -> Image.Image:
    """Low-contrast seamless horizontal stone/slate/wood cap slab (eliminates striped triplanar Moire shimmer)."""
    W, H = 128, 128
    img = Image.new("RGBA", (W, H), (*p["mortar"], 255))
    rng = np.random.default_rng(p["seed"] + 55)
    # 2x2 large calm beveled slabs (64x64 each)
    for gy in (0, 64):
        for gx in (0, 64):
            off = 32 if gy == 64 else 0
            draw_bevel_block(img, gx + off, gy, 64, 64, p["wall_mid"], p["wall_hi"], p["wall_dark"], p["mortar"], rng)
    d = ImageDraw.Draw(img)
    # Subtle restrained inner frame stud (no high-frequency stripes!)
    for gy in (0, 64):
        for gx in (0, 64):
            x0 = (gx + (32 if gy == 64 else 0)) % W
            if x0 + 58 < W:
                d.rectangle([x0 + 5, gy + 5, x0 + 58, gy + 58], outline=(*p["trim_dark"], 255))
    return img


def make_roof_texture(biome_id: str, p: dict) -> Image.Image:
    """Seamless 128x128 pixel-art tiled roof shingles (kawara ceramic / gothic slate / obsidian scales / frost tile)."""
    W, H = 128, 128
    img = Image.new("RGBA", (W, H), (*p["mortar"], 255))
    d = ImageDraw.Draw(img)
    rng = np.random.default_rng(p["seed"] + 67)
    base_c = p["wall_dark"] if biome_id == "songhai" else p["wall_mid"]
    hi_c = p["wall_mid"] if biome_id == "songhai" else p["wall_hi"]
    ridge_c = p["trim_dark"] if biome_id in ("lyonar", "songhai") else p["trim_mid"]

    tile_w, tile_h = 16, 16
    for row in range(H // tile_h):
        y0 = row * tile_h
        off = 8 if (row % 2 == 1 and biome_id != "songhai") else 0
        for col_i in range(W // tile_w + 1):
            x0 = (col_i * tile_w + off) % W
            # Scalloped/ribbed roof tile shading
            for dy in range(tile_h):
                for dx in range(tile_w):
                    px = (x0 + dx) % W
                    py = (y0 + dy) % H
                    if dy == tile_h - 1:
                        c = p["mortar"]
                    elif dy == tile_h - 2:
                        c = ridge_c if (dx % 4 != 0) else p["trim_mid"]
                    elif dx == 0 or dx == tile_w - 1:
                        c = p["mortar"]
                    elif dx <= 3:
                        c = hi_c
                    else:
                        shade = 1.0 - (dx / tile_w) * 0.45 - (dy / tile_h) * 0.25
                        c = lerp_c(p["mortar"], base_c, max(0.25, shade))
                        if rng.random() < 0.08:
                            c = lerp_c(c, hi_c, 0.35)
                    img.putpixel((px, py), (*c, 255))
    return img


def make_sakura_foliage_texture() -> Image.Image:
    """Lush 128x128 RGBA multi-layered crimson-blush pixel sakura blossom cluster for Songhai cliff trees."""
    W, H = 128, 128
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rng = np.random.default_rng(2029)
    puffs = [
        (64, 56, 36, 26),
        (36, 66, 28, 22),
        (92, 64, 28, 22),
        (50, 38, 26, 20),
        (80, 40, 25, 20),
        (24, 78, 18, 14),
        (104, 76, 18, 14),
        (64, 76, 30, 18),
    ]
    c_shadow = hex_rgb("#4a1220")
    c_deep = hex_rgb("#7c1d34")
    c_mid = hex_rgb("#c43b5a")
    c_hi = hex_rgb("#f07894")
    c_tip = hex_rgb("#ffc7d4")

    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    density = np.zeros((H, W), dtype=np.float32)
    light_map = np.zeros((H, W), dtype=np.float32)
    n_jit = fbm_2d(xx * 0.11, yy * 0.11, 2207, octaves=3)

    for px, py, rx, ry in puffs:
        d = np.hypot((xx - px) / rx, (yy - py) / ry) + (n_jit - 0.5) * 0.38
        mask = np.clip(1.0 - d, 0.0, 1.0)
        density = np.maximum(density, mask)
        l_val = np.clip(0.65 - (yy - (py - ry * 0.5)) / (ry * 1.9) + (n_jit - 0.5) * 0.35, 0.0, 1.0)
        light_map = np.where(mask > 0.08, np.maximum(light_map, l_val * (0.55 + 0.45 * mask)), light_map)

    bayer = bayer_tile(H, W)
    # Pixelated organic silhouette
    solid = density > (0.18 + bayer * 0.14)
    arr = np.zeros((H, W, 4), dtype=np.uint8)
    for y in range(H):
        for x in range(W):
            if not solid[y, x]:
                continue
            lv = float(light_map[y, x]) + float(bayer[y, x]) * 0.18
            if lv < 0.28:
                c = c_shadow
            elif lv < 0.48:
                c = c_deep
            elif lv < 0.68:
                c = c_mid
            elif lv < 0.85:
                c = c_hi
            else:
                c = c_tip
            arr[y, x] = (c[0], c[1], c[2], 255)

    # Crisp 1px dark crimson-ink outline around outer edge for HD-2D sprite cohesion
    out = arr.copy()
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            if arr[y, x, 3] > 0:
                continue
            if arr[y - 1, x, 3] > 0 or arr[y + 1, x, 3] > 0 or arr[y, x - 1, 3] > 0 or arr[y, x + 1, 3] > 0:
                out[y, x] = (34, 9, 18, 255)
    # Trailing falling blossom specks beneath canopy
    for _ in range(28):
        sx = int(rng.integers(14, W - 14))
        sy = int(rng.integers(88, H - 6))
        col = c_hi if rng.random() > 0.4 else c_tip
        out[sy, sx] = (*col, 235)
        if sx + 1 < W:
            out[sy, sx + 1] = (*c_mid, 210)
    return Image.fromarray(out, mode="RGBA")


def make_lyonar_statue_texture() -> Image.Image:
    """128x192 RGBA HD-2D pixel-art Winged Angelic Sword Sentinel Statue for Lyonar Cathedral."""
    W, H = 128, 192
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = W // 2

    stone_dk = hex_rgb("#2e2a3b")
    stone_md = hex_rgb("#544d69")
    stone_hi = hex_rgb("#887fa1")
    stone_br = hex_rgb("#b9b0d1")
    gold_dk = hex_rgb("#8a611c")
    gold_md = hex_rgb("#d6a036")
    gold_hi = hex_rgb("#ffe68a")
    ink = (18, 15, 26, 255)

    # Radiant sun halo ring behind head
    d.ellipse([cx - 24, 14, cx + 24, 62], outline=(*gold_hi, 255), width=3)
    d.ellipse([cx - 18, 20, cx + 18, 56], outline=(*gold_md, 255), width=2)
    for ang_deg in range(0, 360, 30):
        rad = math.radians(ang_deg)
        d.line(
            [(int(cx + math.cos(rad) * 23), int(38 + math.sin(rad) * 23)), (int(cx + math.cos(rad) * 31), int(38 + math.sin(rad) * 31))],
            fill=(*gold_hi, 255),
            width=2,
        )

    # Sweeping symmetrical angel wings (layered marble feathers + gold rim)
    for side in (-1, 1):
        for feather in range(5):
            fy0 = 42 + feather * 14
            fx_outer = cx + side * (56 - feather * 5)
            fy_outer = 24 + feather * 19
            poly = [
                (cx + side * 12, fy0),
                (fx_outer, fy_outer),
                (fx_outer - side * 8, fy_outer + 15),
                (cx + side * 14, fy0 + 14),
            ]
            d.polygon(poly, fill=(*stone_hi, 255), outline=(*stone_dk, 255))
            d.line([(cx + side * 12, fy0 + 2), (fx_outer - side * 2, fy_outer + 2)], fill=(*stone_br, 255), width=2)
            if feather == 0:
                d.line([(cx + side * 12, fy0), (fx_outer, fy_outer)], fill=(*gold_hi, 255), width=3)

    # Carved stone pedestal base
    d.rectangle([cx - 34, 174, cx + 34, 189], fill=(*stone_dk, 255), outline=(*gold_dk, 255), width=2)
    d.rectangle([cx - 28, 162, cx + 28, 174], fill=(*stone_md, 255), outline=(*gold_md, 255), width=2)

    # Robed armored torso & flowing pleated cloak
    d.polygon([(cx - 18, 60), (cx + 18, 60), (cx + 26, 162), (cx - 26, 162)], fill=(*stone_md, 255))
    d.polygon([(cx - 14, 60), (cx, 60), (cx - 4, 162), (cx - 22, 162)], fill=(*stone_hi, 255))
    d.polygon([(cx + 4, 60), (cx + 16, 60), (cx + 24, 162), (cx + 8, 162)], fill=(*stone_dk, 255))
    # Armored pauldrons & gilded sash
    d.ellipse([cx - 25, 52, cx - 7, 72], fill=(*stone_hi, 255), outline=(*gold_hi, 255), width=2)
    d.ellipse([cx + 7, 52, cx + 25, 72], fill=(*stone_md, 255), outline=(*gold_md, 255), width=2)
    # Hooded helm head
    d.ellipse([cx - 11, 28, cx + 11, 52], fill=(*stone_hi, 255), outline=(*stone_dk, 255), width=2)
    d.rectangle([cx - 5, 37, cx + 5, 45], fill=(*stone_dk, 255))
    d.line([(cx - 3, 40), (cx + 3, 40)], fill=(*gold_hi, 255), width=2)

    # Upright Greatsword held solemnly in front (pommel -> guard -> long glowing-trimmed blade)
    d.rectangle([cx - 3, 56, cx + 3, 76], fill=(*gold_md, 255))
    d.rectangle([cx - 18, 74, cx + 18, 81], fill=(*gold_hi, 255), outline=(*gold_dk, 255))
    d.polygon([(cx - 6, 81), (cx + 6, 81), (cx + 4, 152), (cx, 166), (cx - 4, 152)], fill=(*stone_br, 255), outline=(*stone_dk, 255))
    d.line([(cx, 82), (cx, 160)], fill=(*gold_hi, 255), width=2)

    # 1px crisp dark pixel outline
    arr = np.array(img)
    out = arr.copy()
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            if arr[y, x, 3] > 0:
                continue
            if arr[y - 1, x, 3] > 180 or arr[y + 1, x, 3] > 180 or arr[y, x - 1, 3] > 180 or arr[y, x + 1, 3] > 180:
                out[y, x] = ink
    return Image.fromarray(out, mode="RGBA")


def make_mist_ribbon_texture() -> Image.Image:
    """256x128 RGBA seamlessly tileable (in X) soft pixel-dithered mist/cloud ribbon."""
    W, H = 256, 128
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    # Periodic X coordinates for seamless horizontal scrolling
    ang = (xx / W) * (2.0 * math.pi)
    nx = np.cos(ang) * 1.45 + 3.0
    nz = np.sin(ang) * 1.45 + 3.0
    n1 = fbm_2d(nx * 1.4, (yy / H) * 3.8 + nz * 0.65, 901, octaves=3)
    n2 = fbm_2d(nx * 2.8 + 4.0, (yy / H) * 6.5 - nz * 0.8, 919, octaves=2)
    cloud = np.clip((n1 * 0.68 + n2 * 0.32 - 0.26) * 1.65, 0.0, 1.0)
    # Soft billowy bottom & misty upper wisps
    v_env = np.sin(np.clip(yy / H, 0.0, 1.0) * math.pi) ** 1.25
    alpha = np.clip(cloud * v_env, 0.0, 1.0)
    shade = np.clip(0.55 + 0.45 * (1.0 - yy / H) + (n2 - 0.5) * 0.35, 0.0, 1.0)

    arr = np.zeros((H, W, 4), dtype=np.uint8)
    val = np.clip(shade * 255.0, 0, 255).astype(np.uint8)
    arr[:, :, 0] = val
    arr[:, :, 1] = val
    arr[:, :, 2] = val
    arr[:, :, 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)
    return Image.fromarray(arr, mode="RGBA")


def make_abyss_rune_ring_texture() -> Image.Image:
    """128x128 RGBA intricate concentric hollow violet arcane ring for hovering Abyssian monoliths."""
    W, H = 128, 128
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cx = cy = 63.5
    c_mid = hex_rgb("#9a42f0")
    c_hot = hex_rgb("#f0b5ff")
    for y in range(H):
        for x in range(W):
            dx, dy = x - cx, y - cy
            r = math.hypot(dx, dy)
            ang = math.atan2(dy, dx)
            if 53.0 <= r <= 58.0 or 40.0 <= r <= 43.0:
                col = c_hot if (54.5 <= r <= 56.5 or 41.0 <= r <= 42.0) else c_mid
                img.putpixel((x, y), (*col, 245))
            elif 43.0 < r < 53.0:
                seg = ((ang + math.pi) / (2.0 * math.pi)) * 20.0
                frac = seg - math.floor(seg)
                if 0.32 <= frac <= 0.68 and (45.0 <= r <= 51.0):
                    img.putpixel((x, y), (*c_hot, 225))
    return img


def enable_arch_mipmaps():
    """Ensure every .import file in assets/art/arena/arch/ enables GPU mipmaps to prevent grazing shimmer."""
    updated = 0
    for imp in ARCH_DIR.glob("*.png.import"):
        txt = imp.read_text(encoding="utf-8")
        if "mipmaps/generate=false" in txt:
            imp.write_text(txt.replace("mipmaps/generate=false", "mipmaps/generate=true"), encoding="utf-8")
            updated += 1
    if updated > 0:
        print(f"[arch] Enabled mipmaps/generate=true on {updated} .import files.")


def main():
    ARCH_DIR.mkdir(parents=True, exist_ok=True)
    print(f"[arch] Generating HD-2D pixel architecture, nature props & bespoke grand floors ({FLOOR_W}x{FLOOR_H})...")
    for biome_id, pal in PALETTES.items():
        make_wall_texture(biome_id, pal).save(ARCH_DIR / f"wall_{biome_id}.png", optimize=True)
        make_pillar_texture(biome_id, pal).save(ARCH_DIR / f"pillar_{biome_id}.png", optimize=True)
        make_trim_texture(biome_id, pal).save(ARCH_DIR / f"trim_{biome_id}.png", optimize=True)
        make_cap_texture(biome_id, pal).save(ARCH_DIR / f"cap_{biome_id}.png", optimize=True)
        make_roof_texture(biome_id, pal).save(ARCH_DIR / f"roof_{biome_id}.png", optimize=True)
        make_banner_texture(biome_id, pal).save(ARCH_DIR / f"banner_{biome_id}.png", optimize=True)
        make_accent_texture(biome_id, pal).save(ARCH_DIR / f"accent_{biome_id}.png", optimize=True)

        floor_img, mask_img = build_grand_floor(biome_id, pal)
        floor_img.save(ARCH_DIR / f"floor_grand_{biome_id}.png", optimize=True)
        mask_img.save(ARCH_DIR / f"floor_mask_{biome_id}.png", optimize=True)
        print(f"  OK {biome_id}: arch (7) + floor_grand + floor_mask")

    make_sakura_foliage_texture().save(ARCH_DIR / "foliage_sakura.png", optimize=True)
    make_lyonar_statue_texture().save(ARCH_DIR / "statue_lyonar.png", optimize=True)
    make_mist_ribbon_texture().save(ARCH_DIR / "mist_ribbon.png", optimize=True)
    make_abyss_rune_ring_texture().save(ARCH_DIR / "rune_ring_abyss.png", optimize=True)
    print("  OK shared HD-2D exterior props: foliage_sakura, statue_lyonar, mist_ribbon, rune_ring_abyss")
    enable_arch_mipmaps()
    print("[arch] All grand biome textures generated successfully!")


if __name__ == "__main__":
    main()
