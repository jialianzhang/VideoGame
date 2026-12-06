"""
Pixel-Art Coliseum Tileset, Destructible Prop & Sanctuary Sigil Generator for Rift Survivor (Godot 4)
- Generates 4 cohesive 32x32 native pixel-art tilesets (8x4 atlas = 256x128) rendered at 2x (64x64 world px)
  to match Duelyst's 2x pixel density with zero blur or seam artifacts.
- Generates 4 biome destructible prop sprites (32x32) and 4 inlaid pixel-art center floor sigils (160x160).
- Strictly tuned dark-moody floor values (14-24% lum) so heroes, enemies, and PixelFX pop with maximum readability.
"""

import math
import random
from pathlib import Path
from PIL import Image, ImageDraw

PROJECT_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = PROJECT_ROOT / "assets" / "art" / "arena"
TILE = 32


def hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def rgba(rgb: tuple[int, int, int], a: int = 255) -> tuple[int, int, int, int]:
    return (rgb[0], rgb[1], rgb[2], a)


def lerp_rgb(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(round(a[0] + (b[0] - a[0]) * t)),
        int(round(a[1] + (b[1] - a[1]) * t)),
        int(round(a[2] + (b[2] - a[2]) * t)),
    )


def add_rgb(c: tuple[int, int, int], delta: int) -> tuple[int, int, int]:
    return (
        max(0, min(255, c[0] + delta)),
        max(0, min(255, c[1] + delta)),
        max(0, min(255, c[2] + delta)),
    )


BIOMES = {
    "lyonar": {
        "void_dark": hex_rgb("#07080e"),
        "void_mid": hex_rgb("#11131e"),
        "mortar": hex_rgb("#14131c"),
        "stone_dark": hex_rgb("#22202b"),
        "stone_base": hex_rgb("#2c2a36"),
        "stone_mid": hex_rgb("#373444"),
        "stone_hi": hex_rgb("#494458"),
        "sanctuary_base": hex_rgb("#322e3c"),
        "sanctuary_hi": hex_rgb("#484254"),
        "wall_dark": hex_rgb("#191722"),
        "wall_mid": hex_rgb("#2e2a38"),
        "wall_hi": hex_rgb("#4b455a"),
        "wall_cap": hex_rgb("#5a5368"),
        "trim_dark": hex_rgb("#7a5a1c"),
        "trim_mid": hex_rgb("#c99832"),
        "trim_bright": hex_rgb("#f7d86c"),
        "banner_dark": hex_rgb("#5e1c24"),
        "banner_mid": hex_rgb("#9e2c36"),
        "banner_hi": hex_rgb("#e8b848"),
        "accent_soft": hex_rgb("#3d5a3b"),   # subtle temple moss
        "accent_glow": hex_rgb("#ffde75"),
        "seed": 101,
    },
    "songhai": {
        "void_dark": hex_rgb("#0a0508"),
        "void_mid": hex_rgb("#190c12"),
        "mortar": hex_rgb("#160c11"),
        "stone_dark": hex_rgb("#26161d"),
        "stone_base": hex_rgb("#311d25"),
        "stone_mid": hex_rgb("#3f2530"),
        "stone_hi": hex_rgb("#543340"),
        "sanctuary_base": hex_rgb("#381f28"),
        "sanctuary_hi": hex_rgb("#522e3b"),
        "wall_dark": hex_rgb("#1e0e14"),
        "wall_mid": hex_rgb("#381a24"),
        "wall_hi": hex_rgb("#592b39"),
        "wall_cap": hex_rgb("#6e3240"),
        "trim_dark": hex_rgb("#78202c"),
        "trim_mid": hex_rgb("#cc3b4c"),
        "trim_bright": hex_rgb("#ff7b78"),
        "banner_dark": hex_rgb("#4f121b"),
        "banner_mid": hex_rgb("#a82436"),
        "banner_hi": hex_rgb("#ffd166"),
        "accent_soft": hex_rgb("#c44558"),   # crimson blossom petals
        "accent_glow": hex_rgb("#ff6e68"),
        "seed": 202,
    },
    "abyssian": {
        "void_dark": hex_rgb("#06040b"),
        "void_mid": hex_rgb("#120a1f"),
        "mortar": hex_rgb("#0f0a1a"),
        "stone_dark": hex_rgb("#1c142b"),
        "stone_base": hex_rgb("#251b38"),
        "stone_mid": hex_rgb("#31244a"),
        "stone_hi": hex_rgb("#433264"),
        "sanctuary_base": hex_rgb("#2b1e42"),
        "sanctuary_hi": hex_rgb("#402d61"),
        "wall_dark": hex_rgb("#140d21"),
        "wall_mid": hex_rgb("#271b3d"),
        "wall_hi": hex_rgb("#402c61"),
        "wall_cap": hex_rgb("#503878"),
        "trim_dark": hex_rgb("#522082"),
        "trim_mid": hex_rgb("#9642e0"),
        "trim_bright": hex_rgb("#d691ff"),
        "banner_dark": hex_rgb("#2e0f4a"),
        "banner_mid": hex_rgb("#6f28ad"),
        "banner_hi": hex_rgb("#e59eff"),
        "accent_soft": hex_rgb("#7b2cbf"),   # abyssal veins
        "accent_glow": hex_rgb("#d17aff"),
        "seed": 303,
    },
    "vanar": {
        "void_dark": hex_rgb("#040811"),
        "void_mid": hex_rgb("#0c1829"),
        "mortar": hex_rgb("#0d1724"),
        "stone_dark": hex_rgb("#18283b"),
        "stone_base": hex_rgb("#20344c"),
        "stone_mid": hex_rgb("#2b4461"),
        "stone_hi": hex_rgb("#3e5e82"),
        "sanctuary_base": hex_rgb("#243b57"),
        "sanctuary_hi": hex_rgb("#3c5e85"),
        "wall_dark": hex_rgb("#111f30"),
        "wall_mid": hex_rgb("#233a54"),
        "wall_hi": hex_rgb("#3b5d82"),
        "wall_cap": hex_rgb("#5c83ad"),
        "trim_dark": hex_rgb("#1d5e8a"),
        "trim_mid": hex_rgb("#38a2db"),
        "trim_bright": hex_rgb("#94ecff"),
        "banner_dark": hex_rgb("#143959"),
        "banner_mid": hex_rgb("#2674a8"),
        "banner_hi": hex_rgb("#a8f2ff"),
        "accent_soft": hex_rgb("#6f94b8"),   # frost / snowdrift
        "accent_glow": hex_rgb("#7be8ff"),
        "seed": 404,
    },
}


def put_px(img: Image.Image, x: int, y: int, col: tuple[int, int, int], alpha: int = 255):
    if 0 <= x < img.width and 0 <= y < img.height:
        if alpha >= 255:
            img.putpixel((x, y), rgba(col, 255))
        else:
            bg = img.getpixel((x, y))
            if bg[3] == 0:
                img.putpixel((x, y), rgba(col, alpha))
            else:
                t = alpha / 255.0
                nr = int(round(bg[0] * (1.0 - t) + col[0] * t))
                ng = int(round(bg[1] * (1.0 - t) + col[1] * t))
                nb = int(round(bg[2] * (1.0 - t) + col[2] * t))
                na = max(bg[3], alpha)
                img.putpixel((x, y), (nr, ng, nb, na))


def draw_slab(tile: Image.Image, x0: int, y0: int, w: int, h: int, p: dict, rng: random.Random, base_col=None, hi_col=None, dark_col=None):
    """Draw a beveled pixel-art stone slab with gentle organic dither & crisp mortar edge."""
    bc = base_col or p["stone_base"]
    hc = hi_col or p["stone_hi"]
    dc = dark_col or p["stone_dark"]
    mc = p["mortar"]

    for dy in range(h):
        for dx in range(w):
            x, y = x0 + dx, y0 + dy
            if dx == 0 or dy == 0 or dx == w - 1 or dy == h - 1:
                # Outer mortar seam (bottom/right slightly darker)
                if dx == w - 1 or dy == h - 1:
                    put_px(tile, x, y, mc)
                else:
                    put_px(tile, x, y, lerp_rgb(mc, dc, 0.45))
            elif dy == 1 and dx < w - 1:
                # Top bevel highlight
                col = hc if (dx % 3 != 0 or rng.random() > 0.3) else lerp_rgb(bc, hc, 0.5)
                put_px(tile, x, y, col)
            elif dx == 1 and dy < h - 1:
                # Left bevel subtle highlight
                put_px(tile, x, y, lerp_rgb(bc, hc, 0.55))
            elif dy == h - 2 or dx == w - 2:
                # Bottom/right inner shade
                put_px(tile, x, y, dc)
            else:
                # Interior stone grain with subtle Bayer-like texture
                n = rng.random()
                if n < 0.14:
                    put_px(tile, x, y, dc)
                elif n < 0.24:
                    put_px(tile, x, y, lerp_rgb(bc, hc, 0.35))
                else:
                    # Subtle top-to-bottom lighting falloff
                    grad = dy / max(1, h - 1)
                    put_px(tile, x, y, lerp_rgb(lerp_rgb(bc, hc, 0.15), dc, grad * 0.35))


def draw_crack(tile: Image.Image, pts: list[tuple[int, int]], p: dict, glow: bool = False):
    for i in range(len(pts) - 1):
        x0, y0 = pts[i]
        x1, y1 = pts[i + 1]
        steps = max(abs(x1 - x0), abs(y1 - y0), 1)
        for s in range(steps + 1):
            x = int(round(x0 + (x1 - x0) * (s / steps)))
            y = int(round(y0 + (y1 - y0) * (s / steps)))
            put_px(tile, x, y, p["accent_glow"] if glow else p["mortar"])
            if glow:
                put_px(tile, x + 1, y, p["trim_dark"], 130)
                put_px(tile, x, y + 1, p["trim_dark"], 130)
            else:
                put_px(tile, x, y + 1, p["stone_hi"], 90)


def make_floor_base(p: dict, variant: int, rng: random.Random) -> Image.Image:
    t = Image.new("RGBA", (TILE, TILE), rgba(p["mortar"]))
    if variant % 2 == 0:
        # 2x2 slightly offset flagstones
        draw_slab(t, 0, 0, 17, 16, p, rng)
        draw_slab(t, 17, 0, 15, 16, p, rng)
        draw_slab(t, 0, 16, 13, 16, p, rng)
        draw_slab(t, 13, 16, 19, 16, p, rng)
    else:
        # Staggered ashlar masonry
        draw_slab(t, 0, 0, 14, 15, p, rng)
        draw_slab(t, 14, 0, 18, 15, p, rng)
        draw_slab(t, 0, 15, 20, 17, p, rng)
        draw_slab(t, 20, 15, 12, 17, p, rng)

    if variant == 2:
        draw_crack(t, [(5, 4), (10, 9), (12, 13), (15, 14)], p, glow=False)
        draw_crack(t, [(22, 19), (25, 24), (28, 27)], p, glow=False)
    elif variant == 3:
        # Biome subtle organic accent
        draw_crack(t, [(4, 20), (9, 22), (14, 26)], p, glow=(p["seed"] == 303))
        acc = p["accent_soft"]
        for ox, oy in [(15, 14), (16, 15), (17, 14), (16, 16), (2, 16), (3, 17)]:
            put_px(t, ox, oy, acc, 175)
            put_px(t, ox, oy - 1, lerp_rgb(acc, p["trim_bright"], 0.35), 110)
    elif variant == 4:
        # Carved inlaid corner chevron tile
        draw_slab(t, 0, 0, 32, 32, p, rng, base_col=p["stone_base"])
        for i in range(4, 28):
            put_px(t, i, 4, p["trim_dark"])
            put_px(t, i, 27, p["trim_dark"])
            put_px(t, 4, i, p["trim_dark"])
            put_px(t, 27, i, p["trim_dark"])
        for cx, cy in [(4, 4), (27, 4), (4, 27), (27, 27)]:
            put_px(t, cx, cy, p["trim_mid"])
    elif variant == 5:
        # Engraved ancient rune slab
        draw_slab(t, 0, 0, 32, 32, p, rng, base_col=p["sanctuary_base"], hi_col=p["sanctuary_hi"])
        # Diamond etched glyph in center
        for d in range(8):
            for sx, sy in [(15 - d, 8 + d), (16 + d, 8 + d), (15 - d, 23 - d), (16 + d, 23 - d)]:
                put_px(t, sx, sy, p["trim_dark"])
        for x, y in [(15, 15), (16, 15), (15, 16), (16, 16)]:
            put_px(t, x, y, p["trim_mid"])
        for x, y in [(15, 11), (16, 11), (15, 20), (16, 20), (11, 15), (20, 15)]:
            put_px(t, x, y, p["trim_mid"], 170)
    elif variant == 6:
        # North wall cast drop-shadow onto floor
        t = make_floor_base(p, 0, rng)
        for y in range(18):
            a = int((1.0 - y / 18.0) ** 1.7 * 175)
            for x in range(TILE):
                put_px(t, x, y, p["void_dark"], a)
    elif variant == 7:
        # Slightly darkened perimeter shadow stone
        t = make_floor_base(p, 1, rng)
        for y in range(TILE):
            for x in range(TILE):
                put_px(t, x, y, p["void_dark"], 52)
    return t


def make_avenue_tile(p: dict, orient: str, rng: random.Random) -> Image.Image:
    t = Image.new("RGBA", (TILE, TILE), rgba(p["mortar"]))
    if orient == "h":
        draw_slab(t, 0, 0, 32, 6, p, rng, base_col=p["stone_dark"])
        draw_slab(t, 0, 6, 16, 20, p, rng, base_col=p["sanctuary_base"], hi_col=p["sanctuary_hi"])
        draw_slab(t, 16, 6, 16, 20, p, rng, base_col=p["sanctuary_base"], hi_col=p["sanctuary_hi"])
        draw_slab(t, 0, 26, 32, 6, p, rng, base_col=p["stone_dark"])
        for x in range(TILE):
            put_px(t, x, 6, p["trim_dark"])
            put_px(t, x, 7, p["trim_mid"] if (x % 4 != 0) else p["trim_bright"])
            put_px(t, x, 24, p["trim_mid"] if (x % 4 != 0) else p["trim_bright"])
            put_px(t, x, 25, p["trim_dark"])
    elif orient == "v":
        draw_slab(t, 0, 0, 6, 32, p, rng, base_col=p["stone_dark"])
        draw_slab(t, 6, 0, 20, 16, p, rng, base_col=p["sanctuary_base"], hi_col=p["sanctuary_hi"])
        draw_slab(t, 6, 16, 20, 16, p, rng, base_col=p["sanctuary_base"], hi_col=p["sanctuary_hi"])
        draw_slab(t, 26, 0, 6, 32, p, rng, base_col=p["stone_dark"])
        for y in range(TILE):
            put_px(t, 6, y, p["trim_dark"])
            put_px(t, 7, y, p["trim_mid"] if (y % 4 != 0) else p["trim_bright"])
            put_px(t, 24, y, p["trim_mid"] if (y % 4 != 0) else p["trim_bright"])
            put_px(t, 25, y, p["trim_dark"])
    elif orient == "cross":
        draw_slab(t, 0, 0, 32, 32, p, rng, base_col=p["sanctuary_base"], hi_col=p["sanctuary_hi"])
        for i in range(6, 26):
            put_px(t, i, 6, p["trim_mid"])
            put_px(t, i, 25, p["trim_mid"])
            put_px(t, 6, i, p["trim_mid"])
            put_px(t, 25, i, p["trim_mid"])
        for d in range(7):
            for sx, sy in [(15 - d, 9 + d), (16 + d, 9 + d), (15 - d, 22 - d), (16 + d, 22 - d)]:
                put_px(t, sx, sy, p["trim_bright"] if d in (0, 6) else p["trim_mid"])
    return t


def make_sanctuary_tile(p: dict, bordered: bool, rng: random.Random) -> Image.Image:
    t = Image.new("RGBA", (TILE, TILE), rgba(p["mortar"]))
    draw_slab(t, 0, 0, 16, 16, p, rng, base_col=p["sanctuary_base"], hi_col=p["sanctuary_hi"])
    draw_slab(t, 16, 0, 16, 16, p, rng, base_col=p["sanctuary_base"], hi_col=p["sanctuary_hi"])
    draw_slab(t, 0, 16, 16, 16, p, rng, base_col=p["sanctuary_base"], hi_col=p["sanctuary_hi"])
    draw_slab(t, 16, 16, 16, 16, p, rng, base_col=p["sanctuary_base"], hi_col=p["sanctuary_hi"])
    if bordered:
        # Restrained architectural transition marble with delicate corner inlay studs (no noisy dashed box!)
        for i in range(4, 28):
            if i % 2 == 0:
                put_px(t, i, 2, p["trim_dark"], 130)
                put_px(t, i, 29, p["trim_dark"], 110)
                put_px(t, 2, i, p["trim_dark"], 130)
                put_px(t, 29, i, p["trim_dark"], 110)
        for cx, cy in [(3, 3), (28, 3), (3, 28), (28, 28)]:
            put_px(t, cx, cy, p["trim_mid"], 195)
        for cx, cy in [(15, 15), (16, 16)]:
            put_px(t, cx, cy, p["trim_dark"], 140)
    return t


def make_pedestal_tile(p: dict, rng: random.Random) -> Image.Image:
    t = make_floor_base(p, 0, rng)
    # Carved stepped stone dais for perimeter pillars & corner braziers
    draw_slab(t, 3, 3, 26, 26, p, rng, base_col=p["wall_mid"], hi_col=p["wall_hi"], dark_col=p["wall_dark"])
    draw_slab(t, 6, 6, 20, 20, p, rng, base_col=p["sanctuary_base"], hi_col=p["wall_cap"], dark_col=p["wall_dark"])
    for cx, cy in [(6, 6), (25, 6), (6, 25), (25, 25)]:
        put_px(t, cx, cy, p["trim_bright"])
    for i in range(9, 23):
        put_px(t, i, 8, p["trim_mid"])
        put_px(t, i, 23, p["trim_dark"])
        put_px(t, 8, i, p["trim_mid"])
        put_px(t, 23, i, p["trim_dark"])
    return t


def make_fissure_tile(p: dict, rng: random.Random) -> Image.Image:
    t = make_floor_base(p, 0, rng)
    # Subtle smoldering biome vein tucked organically along stone cracks
    pts = [(5, 8), (11, 12), (16, 17), (22, 21), (26, 25)]
    draw_crack(t, pts, p, glow=False)
    for x, y in [(11, 12), (14, 15), (16, 17), (19, 19), (22, 21)]:
        put_px(t, x, y, p["trim_mid"], 190)
    put_px(t, 16, 17, p["trim_bright"], 210)
    return t


def make_debris_tile(p: dict, rng: random.Random) -> Image.Image:
    t = make_floor_base(p, 1, rng)
    # Subtle biome floor storytelling details (tiny petals/pebbles/snow/crystals)
    for ox, oy in [(7, 9), (22, 11), (12, 23), (25, 24)]:
        put_px(t, ox, oy, p["mortar"])
        put_px(t, ox, oy - 1, p["accent_soft"])
        put_px(t, ox + 1, oy - 1, lerp_rgb(p["accent_soft"], p["trim_bright"], 0.45))
    return t


def make_north_wall_cap(p: dict, rng: random.Random) -> Image.Image:
    t = Image.new("RGBA", (TILE, TILE), rgba(p["void_dark"]))
    # Top abyss margin (0..10), then heavy beveled stone parapet cap (10..32)
    for y in range(10):
        for x in range(TILE):
            put_px(t, x, y, p["void_dark"] if rng.random() > 0.08 else p["void_mid"])
    draw_slab(t, 0, 10, 16, 18, p, rng, base_col=p["wall_hi"], hi_col=p["wall_cap"], dark_col=p["wall_mid"])
    draw_slab(t, 16, 10, 16, 18, p, rng, base_col=p["wall_hi"], hi_col=p["wall_cap"], dark_col=p["wall_mid"])
    # Glowing cornice trim strip along bottom edge of wall cap
    for x in range(TILE):
        put_px(t, x, 28, p["wall_dark"])
        put_px(t, x, 29, p["trim_dark"])
        put_px(t, x, 30, p["trim_mid"] if (x % 4 != 0) else p["trim_bright"])
        put_px(t, x, 31, p["wall_dark"])
    return t


def make_north_wall_face(p: dict, kind: str, rng: random.Random) -> Image.Image:
    t = Image.new("RGBA", (TILE, TILE), rgba(p["wall_dark"]))
    # Layered 3D temple wall vertical masonry
    draw_slab(t, 0, 0, 16, 12, p, rng, base_col=p["wall_mid"], hi_col=p["wall_hi"], dark_col=p["wall_dark"])
    draw_slab(t, 16, 0, 16, 12, p, rng, base_col=p["wall_mid"], hi_col=p["wall_hi"], dark_col=p["wall_dark"])
    draw_slab(t, 0, 12, 10, 14, p, rng, base_col=p["wall_mid"], hi_col=p["wall_hi"], dark_col=p["wall_dark"])
    draw_slab(t, 10, 12, 14, 14, p, rng, base_col=p["wall_mid"], hi_col=p["wall_hi"], dark_col=p["wall_dark"])
    draw_slab(t, 24, 12, 8, 14, p, rng, base_col=p["wall_mid"], hi_col=p["wall_hi"], dark_col=p["wall_dark"])
    # Heavy plinth baseboard (26..32)
    draw_slab(t, 0, 26, 32, 6, p, rng, base_col=p["wall_dark"], hi_col=p["wall_mid"], dark_col=p["mortar"])

    if kind == "pilaster":
        # Fluted vertical stone pilaster column protruding slightly
        draw_slab(t, 9, 0, 14, 28, p, rng, base_col=p["wall_hi"], hi_col=p["wall_cap"], dark_col=p["wall_dark"])
        for y in range(2, 26):
            put_px(t, 13, y, p["wall_dark"])
            put_px(t, 18, y, p["wall_dark"])
            put_px(t, 14, y, p["wall_cap"])
            put_px(t, 19, y, p["wall_cap"])
        for x in range(8, 24):
            put_px(t, x, 1, p["trim_mid"])
            put_px(t, x, 27, p["trim_dark"])
    elif kind == "banner":
        # Recessed faction banner & glowing wall sconce
        for y in range(3, 24):
            w_half = 6 if y < 19 else max(1, 6 - (y - 18))
            for x in range(16 - w_half, 16 + w_half):
                edge = (x == 16 - w_half or x == 15 + w_half)
                put_px(t, x, y, p["banner_hi"] if edge else (p["banner_mid"] if y % 2 == 0 else p["banner_dark"]))
        # Hanging bar + glowing emblem in center of banner
        for x in range(8, 24):
            put_px(t, x, 2, p["trim_bright"])
            put_px(t, x, 3, p["trim_dark"])
        for dx, dy in [(0, 0), (-1, 0), (1, 0), (0, -1), (0, 1), (0, -2), (0, 2)]:
            put_px(t, 15 + dx, 11 + dy, p["trim_bright"])
            put_px(t, 16 + dx, 11 + dy, p["accent_glow"])
    return t


def make_parapet(p: dict, side: str, rng: random.Random) -> Image.Image:
    t = Image.new("RGBA", (TILE, TILE), rgba(p["void_dark"]))
    if side == "south":
        # Top inner glowing edge -> beveled parapet top -> dark cliff drop
        for x in range(TILE):
            put_px(t, x, 0, p["trim_mid"] if x % 4 != 0 else p["trim_bright"])
            put_px(t, x, 1, p["trim_dark"])
        draw_slab(t, 0, 2, 16, 14, p, rng, base_col=p["wall_hi"], hi_col=p["wall_cap"], dark_col=p["wall_mid"])
        draw_slab(t, 16, 2, 16, 14, p, rng, base_col=p["wall_hi"], hi_col=p["wall_cap"], dark_col=p["wall_mid"])
        draw_slab(t, 0, 16, 32, 12, p, rng, base_col=p["wall_dark"], hi_col=p["wall_mid"], dark_col=p["void_dark"])
    elif side == "west":
        draw_slab(t, 0, 0, 10, 32, p, rng, base_col=p["wall_dark"], hi_col=p["wall_mid"], dark_col=p["void_dark"])
        draw_slab(t, 10, 0, 19, 16, p, rng, base_col=p["wall_hi"], hi_col=p["wall_cap"], dark_col=p["wall_mid"])
        draw_slab(t, 10, 16, 19, 16, p, rng, base_col=p["wall_hi"], hi_col=p["wall_cap"], dark_col=p["wall_mid"])
        for y in range(TILE):
            put_px(t, 29, y, p["trim_dark"])
            put_px(t, 30, y, p["trim_mid"] if y % 4 != 0 else p["trim_bright"])
            put_px(t, 31, y, p["mortar"])
    elif side == "east":
        for y in range(TILE):
            put_px(t, 0, y, p["mortar"])
            put_px(t, 1, y, p["trim_mid"] if y % 4 != 0 else p["trim_bright"])
            put_px(t, 2, y, p["trim_dark"])
        draw_slab(t, 3, 0, 19, 16, p, rng, base_col=p["wall_hi"], hi_col=p["wall_cap"], dark_col=p["wall_mid"])
        draw_slab(t, 3, 16, 19, 16, p, rng, base_col=p["wall_hi"], hi_col=p["wall_cap"], dark_col=p["wall_mid"])
        draw_slab(t, 22, 0, 10, 32, p, rng, base_col=p["wall_dark"], hi_col=p["wall_mid"], dark_col=p["void_dark"])
    elif side == "corner":
        draw_slab(t, 0, 0, 32, 32, p, rng, base_col=p["wall_hi"], hi_col=p["wall_cap"], dark_col=p["wall_dark"])
        draw_slab(t, 5, 5, 22, 22, p, rng, base_col=p["wall_mid"], hi_col=p["wall_cap"], dark_col=p["wall_dark"])
        for i in range(9, 23):
            put_px(t, i, 9, p["trim_mid"])
            put_px(t, i, 22, p["trim_dark"])
            put_px(t, 9, i, p["trim_mid"])
            put_px(t, 22, i, p["trim_dark"])
        for y in range(13, 19):
            for x in range(13, 19):
                put_px(t, x, y, p["trim_bright"] if (14 <= x <= 17 and 14 <= y <= 17) else p["trim_mid"])
    return t


def make_void_tile(p: dict, detailed: bool, rng: random.Random) -> Image.Image:
    t = Image.new("RGBA", (TILE, TILE), rgba(p["void_dark"]))
    for y in range(TILE):
        for x in range(TILE):
            n = rng.random()
            if n < 0.06:
                put_px(t, x, y, p["void_mid"])
            elif detailed and n < 0.072:
                put_px(t, x, y, p["trim_dark"], 140)
    if detailed:
        # Subtle distant abyssal fissure/star glint
        draw_crack(t, [(6, 10), (14, 15), (24, 18)], p, glow=False)
        for x, y in [(14, 15), (15, 15), (14, 16)]:
            put_px(t, x, y, p["trim_mid"], 165)
    return t


def make_cliff_skirt(p: dict, rng: random.Random) -> Image.Image:
    t = Image.new("RGBA", (TILE, TILE), rgba(p["void_dark"]))
    for y in range(22):
        ratio = 1.0 - y / 22.0
        for x in range(TILE):
            jagged = 16 + int(math.sin(x * 0.55) * 3.0 + (rng.random() * 2.5))
            if y < jagged:
                col = lerp_rgb(p["void_dark"], p["wall_dark"], ratio)
                if (x + y) % 5 == 0:
                    col = lerp_rgb(col, p["wall_mid"], 0.35)
                put_px(t, x, y, col)
    return t


def make_gate_tile(p: dict, part: str, rng: random.Random) -> Image.Image:
    if part == "left":
        t = make_north_wall_face(p, "pilaster", rng)
        for y in range(4, 30):
            put_px(t, 30, y, p["trim_mid"])
            put_px(t, 31, y, p["trim_bright"])
        return t
    if part == "right":
        t = make_north_wall_face(p, "pilaster", rng)
        for y in range(4, 30):
            put_px(t, 0, y, p["trim_bright"])
            put_px(t, 1, y, p["trim_mid"])
        return t
    # Center sealed temple portal gate
    t = Image.new("RGBA", (TILE, TILE), rgba(p["void_dark"]))
    draw_slab(t, 0, 0, 32, 6, p, rng, base_col=p["wall_hi"], hi_col=p["wall_cap"], dark_col=p["wall_dark"])
    for y in range(6, 30):
        for x in range(2, 30):
            dist = math.hypot((x - 15.5) / 13.0, (y - 20.0) / 14.0)
            if dist < 0.85:
                col = lerp_rgb(p["trim_bright"], p["trim_dark"], dist / 0.85)
                if (x + y) % 3 == 0:
                    col = lerp_rgb(col, p["void_dark"], 0.25)
                put_px(t, x, y, col)
            else:
                put_px(t, x, y, p["wall_dark"])
    # Vertical temple bars across gate
    for bx in [6, 12, 19, 25]:
        for y in range(6, 30):
            put_px(t, bx, y, p["wall_dark"])
            put_px(t, bx + 1, y, p["wall_mid"])
    for x in range(TILE):
        put_px(t, x, 5, p["trim_bright"])
        put_px(t, x, 30, p["trim_mid"])
        put_px(t, x, 31, p["mortar"])
    return t


def build_tileset(biome_id: str, p: dict):
    rng = random.Random(p["seed"])
    atlas = Image.new("RGBA", (TILE * 8, TILE * 4), (0, 0, 0, 0))

    def place(col: int, row: int, tile_img: Image.Image):
        atlas.paste(tile_img, (col * TILE, row * TILE))

    # Row 0: Base flagstones
    for i in range(8):
        place(i, 0, make_floor_base(p, i, rng))

    # Row 1: Pathways, sanctuary, pedestal, fissure, debris
    place(0, 1, make_avenue_tile(p, "h", rng))
    place(1, 1, make_avenue_tile(p, "v", rng))
    place(2, 1, make_avenue_tile(p, "cross", rng))
    place(3, 1, make_sanctuary_tile(p, False, rng))
    place(4, 1, make_sanctuary_tile(p, True, rng))
    place(5, 1, make_pedestal_tile(p, rng))
    place(6, 1, make_fissure_tile(p, rng))
    place(7, 1, make_debris_tile(p, rng))

    # Row 2: 3D Walls & Parapets
    place(0, 2, make_north_wall_cap(p, rng))
    place(1, 2, make_north_wall_face(p, "plain", rng))
    place(2, 2, make_north_wall_face(p, "pilaster", rng))
    place(3, 2, make_north_wall_face(p, "banner", rng))
    place(4, 2, make_parapet(p, "south", rng))
    place(5, 2, make_parapet(p, "west", rng))
    place(6, 2, make_parapet(p, "east", rng))
    place(7, 2, make_parapet(p, "corner", rng))

    # Row 3: Outer Abyss, Cliff Drop, North Gate Arch
    place(0, 3, make_void_tile(p, False, rng))
    place(1, 3, make_void_tile(p, True, rng))
    place(2, 3, make_cliff_skirt(p, rng))
    place(3, 3, make_gate_tile(p, "left", rng))
    place(4, 3, make_gate_tile(p, "center", rng))
    place(5, 3, make_gate_tile(p, "right", rng))
    place(6, 3, make_parapet(p, "corner", rng))
    place(7, 3, make_floor_base(p, 4, rng))

    out_path = OUT_DIR / f"tileset_{biome_id}.png"
    atlas.save(out_path, optimize=True)
    print(f"  ✓ tileset_{biome_id}.png ({atlas.width}x{atlas.height})")


def build_destructible_sprite(biome_id: str, p: dict):
    """Build crisp 32x32 pixel-art breakable prop sprite per biome."""
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    outline = (10, 8, 16, 255)

    # Soft ground contact ellipse
    for y in range(25, 31):
        for x in range(6, 26):
            if ((x - 15.5) / 9.5) ** 2 + ((y - 27.5) / 2.6) ** 2 <= 1.0:
                img.putpixel((x, y), (6, 5, 10, 145))

    if biome_id == "lyonar":
        # Golden-marble relic urn with glowing sun crest
        profile = [
            (6, 5), (7, 6), (8, 4), (9, 4), (10, 5), (11, 7), (12, 8), (13, 9),
            (14, 9), (15, 9), (16, 9), (17, 9), (18, 8), (19, 8), (20, 7),
            (21, 7), (22, 6), (23, 6), (24, 5), (25, 6), (26, 7), (27, 7),
        ]
        for y, hw in profile:
            for x in range(16 - hw, 16 + hw):
                rel = (x - (16 - hw)) / max(1, hw * 2 - 1)
                is_band = y in (6, 7, 11, 20, 25, 26)
                if is_band:
                    col = lerp_rgb(p["trim_dark"], p["trim_bright"], 1.0 - abs(rel - 0.35) * 1.4)
                else:
                    col = lerp_rgb(p["wall_dark"], p["wall_cap"], 1.0 - abs(rel - 0.32) * 1.35)
                put_px(img, x, y, col)
        # Glowing sun diamond on urn belly
        for dy in range(-3, 4):
            for dx in range(-3, 4):
                if abs(dx) + abs(dy) <= 3:
                    col = (255, 252, 220) if abs(dx) + abs(dy) <= 1 else p["trim_bright"]
                    put_px(img, 16 + dx, 16 + dy, col)

    elif biome_id == "songhai":
        # Crimson-lacquered shrine lantern jar
        for y in range(7, 27):
            hw = 5 if y in (7, 8, 25, 26) else (8 if y in (9, 24) else 9)
            for x in range(16 - hw, 16 + hw):
                rel = (x - (16 - hw)) / max(1, hw * 2 - 1)
                if y in (7, 8, 25, 26):
                    col = lerp_rgb(p["wall_dark"], p["trim_mid"], 1.0 - abs(rel - 0.35) * 1.3)
                elif 11 <= y <= 22 and 11 <= x <= 20:
                    # Warm glowing lantern core
                    d = math.hypot((x - 15.5) / 5.0, (y - 16.5) / 6.0)
                    col = lerp_rgb((255, 248, 210), p["trim_mid"], min(1.0, d))
                else:
                    col = lerp_rgb(p["banner_dark"], p["trim_bright"], 1.0 - abs(rel - 0.3) * 1.4)
                put_px(img, x, y, col)
        # Top finial ring
        for x in range(14, 18):
            put_px(img, x, 5, p["trim_bright"])
            put_px(img, x, 6, p["trim_mid"])

    elif biome_id == "abyssian":
        # Jagged abyssal crystal cluster jutting from obsidian base
        spikes = [
            (16, 4, 24, 5),   # tall center crystal
            (10, 10, 25, 3),  # left shard
            (22, 11, 25, 3),  # right shard
        ]
        for cx, top_y, bot_y, max_hw in spikes:
            for y in range(top_y, bot_y + 1):
                u = (y - top_y) / max(1, bot_y - top_y)
                hw = max(1, int(round(max_hw * (1.0 - abs(u - 0.55) * 1.1))))
                for x in range(cx - hw, cx + hw + 1):
                    if x < cx:
                        col = lerp_rgb(p["trim_bright"], p["trim_mid"], u * 0.75)
                    elif x == cx:
                        col = (250, 232, 255) if u < 0.45 else p["trim_bright"]
                    else:
                        col = lerp_rgb(p["trim_mid"], p["trim_dark"], u * 0.8)
                    put_px(img, x, y, col)
        # Obsidian base stones
        for y in range(22, 28):
            hw = 9 - max(0, (y - 25) * 2)
            for x in range(16 - hw, 16 + hw):
                put_px(img, x, y, p["wall_mid"] if x < 16 else p["wall_dark"])

    elif biome_id == "vanar":
        # Faceted glacial frost crystal cluster
        spikes = [
            (15, 5, 25, 5),
            (9, 12, 25, 3),
            (22, 9, 25, 4),
        ]
        for cx, top_y, bot_y, max_hw in spikes:
            for y in range(top_y, bot_y + 1):
                u = (y - top_y) / max(1, bot_y - top_y)
                hw = max(1, int(round(max_hw * (1.0 - abs(u - 0.5) * 1.15))))
                for x in range(cx - hw, cx + hw + 1):
                    if x < cx:
                        col = (240, 253, 255) if u < 0.38 else p["trim_bright"]
                    elif x == cx:
                        col = p["trim_bright"]
                    else:
                        col = lerp_rgb(p["trim_mid"], p["trim_dark"], u * 0.85)
                    put_px(img, x, y, col)
        # Frost snowdrifts at base
        for y in range(23, 28):
            hw = 10 - max(0, (y - 25) * 2)
            for x in range(16 - hw, 16 + hw):
                put_px(img, x, y, p["wall_cap"] if y < 25 else p["wall_mid"])

    # Clean 1px dark pixel outline around non-shadow silhouette
    outlined = img.copy()
    for y in range(1, 31):
        for x in range(1, 31):
            if img.getpixel((x, y))[3] >= 200:
                continue
            has_solid = False
            for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                if img.getpixel((x + dx, y + dy))[3] >= 220:
                    has_solid = True
                    break
            if has_solid:
                outlined.putpixel((x, y), outline)

    out_path = OUT_DIR / f"destructible_{biome_id}.png"
    outlined.save(out_path, optimize=True)
    print(f"  ✓ destructible_{biome_id}.png (32x32)")


def build_center_sigil(biome_id: str, p: dict):
    """Build crisp 160x160 native pixel-art inlaid arena floor sigil."""
    sz = 160
    c = sz / 2.0
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    for y in range(sz):
        for x in range(sz):
            dx = x - c + 0.5
            dy = y - c + 0.5
            r = math.hypot(dx, dy)
            ang = math.atan2(dy, dx)
            # Outer & inner double inlaid floor rings
            if 70.5 <= r <= 73.5 or 58.0 <= r <= 60.0 or 38.0 <= r <= 39.8:
                col = p["trim_bright"] if (69.5 <= r <= 72.0) else p["trim_mid"]
                a = 145 if r > 65 else 115
                put_px(img, x, y, col, a)
            elif 60.0 < r < 70.5:
                # 16 geometric rune notches around ring band
                sector = ((ang + math.pi) / (2.0 * math.pi)) * 16.0
                frac = sector - math.floor(sector)
                if 0.35 <= frac <= 0.65 and 63.0 <= r <= 67.5:
                    put_px(img, x, y, p["trim_mid"], 115)
            # 8-point geometric star / compass inlaid lines
            if 39.8 < r < 58.0:
                star_wave = abs(math.sin(ang * 4.0))
                if star_wave < 0.08:
                    put_px(img, x, y, p["trim_mid"], 105)
            # Subtle inner diamond frame
            md = abs(dx) + abs(dy)
            if 35.5 <= md <= 37.5:
                put_px(img, x, y, p["trim_bright"], 110)

    out_path = OUT_DIR / f"sigil_{biome_id}.png"
    img.save(out_path, optimize=True)
    print(f"  ✓ sigil_{biome_id}.png ({sz}x{sz})")


def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    print("[arena] Generating 4 biome pixel tilesets, destructible props & inlaid sigils...")
    for biome_id, palette in BIOMES.items():
        build_tileset(biome_id, palette)
        build_destructible_sprite(biome_id, palette)
        build_center_sigil(biome_id, palette)
    print("[arena] All pixel arena assets generated successfully!")


if __name__ == "__main__":
    main()
