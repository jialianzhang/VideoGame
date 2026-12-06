"""
HD-2D Grand Architecture, Pixel PBR Maps & Bespoke Biome Floor Texture Generator for Rift Survivor (Godot 4.7 v3.0)
Generates for all 5 biomes (lyonar, songhai, abyssian, vanar, rift_core):
  1. Per-biome 3D pixel-art architectural PBR triads under assets/art/arena/arch/:
     - wall_<biome>.png       + wall_<biome>_n.png   + wall_<biome>_r.png
     - pillar_<biome>.png     + pillar_<biome>_n.png + pillar_<biome>_r.png
     - trim_<biome>.png       + trim_<biome>_n.png   + trim_<biome>_r.png
     - cap_<biome>.png        + cap_<biome>_n.png    + cap_<biome>_r.png
     - roof_<biome>.png       + roof_<biome>_n.png   + roof_<biome>_r.png
     - banner_<biome>.png     (64x128 RGBA faction war banner for wind shader)
     - accent_<biome>.png     (128x128 RGBA luminous centerpiece)
  2. Per-biome non-repeating large-scale arena floor maps (1856x1152 = 58m x 36m @ 32px/m):
     - floor_grand_<biome>.png  (strictly tuned 16-24% luminance for crystal-clear combat readability)
     - floor_normal_<biome>.png (928x576 tangent-space pixel normal map derived from real surface height)
     - floor_mask_<biome>.png   (928x576 RGB mask: R=emissive veins/inlay, G=specular water/ice/marble/brass, B=relief accent)
  3. Shared & Biome-Specific HD-2D Exterior Props, Ground Scars, and Rift Core Arena Assets:
     - foliage_sakura.png, statue_lyonar.png, lantern_songhai.png, void_brazier_abyssian.png,
       ice_monolith_vanar.png, astral_pylon_rift.png, mist_ribbon.png, rune_ring_abyss.png, astrolabe_ring.png
     - scar_scorch.png, scar_frost.png, scar_holy.png, scar_void.png
     - assets/art/arena/sigil_rift_core.png, destructible_rift_core.png, tileset_rift_core.png
"""

from __future__ import annotations

import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

PROJECT_ROOT = Path(__file__).resolve().parent.parent
ARENA_DIR = PROJECT_ROOT / "assets" / "art" / "arena"
ARCH_DIR = ARENA_DIR / "arch"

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
        "mortar": hex_rgb("#111018"),
        "stone_dark": hex_rgb("#1d1b26"),
        "stone_base": hex_rgb("#292634"),
        "stone_mid": hex_rgb("#353142"),
        "stone_hi": hex_rgb("#4b455d"),
        "marble_a": hex_rgb("#2e2b3a"),
        "marble_b": hex_rgb("#23202d"),
        "basin_dark": hex_rgb("#181e2c"),
        "basin_mid": hex_rgb("#232c3f"),
        "wall_dark": hex_rgb("#221f2d"),
        "wall_mid": hex_rgb("#3d384d"),
        "wall_hi": hex_rgb("#625a78"),
        "wall_cap": hex_rgb("#827999"),
        "trim_dark": hex_rgb("#7a5718"),
        "trim_mid": hex_rgb("#cc9830"),
        "trim_bright": hex_rgb("#ffe282"),
        "carpet_dark": hex_rgb("#381119"),
        "carpet_mid": hex_rgb("#541925"),
        "carpet_hi": hex_rgb("#6f2130"),
        "accent_soft": hex_rgb("#3d5940"),
        "glow": hex_rgb("#ffe285"),
        "seed": 101,
    },
    "songhai": {
        "mortar": hex_rgb("#12090e"),
        "stone_dark": hex_rgb("#1f1219"),
        "stone_base": hex_rgb("#2b1922"),
        "stone_mid": hex_rgb("#3a222e"),
        "stone_hi": hex_rgb("#523140"),
        "gravel_dark": hex_rgb("#1b1016"),
        "gravel_base": hex_rgb("#25161e"),
        "gravel_hi": hex_rgb("#35202b"),
        "water_dark": hex_rgb("#100b18"),
        "water_mid": hex_rgb("#1a1428"),
        "wall_dark": hex_rgb("#1e1017"),
        "wall_mid": hex_rgb("#391d28"),
        "wall_hi": hex_rgb("#5d2f3e"),
        "lacquer_dark": hex_rgb("#59131d"),
        "lacquer_mid": hex_rgb("#9c2332"),
        "lacquer_hi": hex_rgb("#d63a4b"),
        "trim_dark": hex_rgb("#751d28"),
        "trim_mid": hex_rgb("#c93848"),
        "trim_bright": hex_rgb("#ff8c7a"),
        "gold_mid": hex_rgb("#d1a13d"),
        "gold_hi": hex_rgb("#ffe286"),
        "petal_a": hex_rgb("#b83e58"),
        "petal_b": hex_rgb("#f0748c"),
        "glow": hex_rgb("#ff9b6b"),
        "seed": 202,
    },
    "abyssian": {
        "mortar": hex_rgb("#090612"),
        "stone_dark": hex_rgb("#140e22"),
        "stone_base": hex_rgb("#1e1532"),
        "stone_mid": hex_rgb("#2a1c45"),
        "stone_hi": hex_rgb("#3d2a61"),
        "wall_dark": hex_rgb("#120b20"),
        "wall_mid": hex_rgb("#251840"),
        "wall_hi": hex_rgb("#402b6a"),
        "wall_cap": hex_rgb("#5b3e92"),
        "trim_dark": hex_rgb("#4e1c80"),
        "trim_mid": hex_rgb("#9440e6"),
        "trim_bright": hex_rgb("#e2a2ff"),
        "rift_core": hex_rgb("#c55bff"),
        "rift_hot": hex_rgb("#f6c6ff"),
        "glow": hex_rgb("#d275ff"),
        "seed": 303,
    },
    "vanar": {
        "mortar": hex_rgb("#09121e"),
        "stone_dark": hex_rgb("#142234"),
        "stone_base": hex_rgb("#1d3048"),
        "stone_mid": hex_rgb("#28405e"),
        "stone_hi": hex_rgb("#3b5d85"),
        "ice_deep": hex_rgb("#0e1c30"),
        "ice_mid": hex_rgb("#172d48"),
        "ice_hi": hex_rgb("#264970"),
        "ice_crack": hex_rgb("#74cef5"),
        "snow_dark": hex_rgb("#283b52"),
        "snow_mid": hex_rgb("#37506d"),
        "wall_dark": hex_rgb("#132135"),
        "wall_mid": hex_rgb("#263f5f"),
        "wall_hi": hex_rgb("#426996"),
        "wall_cap": hex_rgb("#6b99c7"),
        "trim_dark": hex_rgb("#1b5c8a"),
        "trim_mid": hex_rgb("#3caae3"),
        "trim_bright": hex_rgb("#aef4ff"),
        "glow": hex_rgb("#82ebff"),
        "seed": 404,
    },
    "rift_core": {
        "mortar": hex_rgb("#090814"),
        "stone_dark": hex_rgb("#141226"),
        "stone_base": hex_rgb("#1e1b36"),
        "stone_mid": hex_rgb("#2a264a"),
        "stone_hi": hex_rgb("#3f396b"),
        "wall_dark": hex_rgb("#151329"),
        "wall_mid": hex_rgb("#282447"),
        "wall_hi": hex_rgb("#463f73"),
        "wall_cap": hex_rgb("#685f99"),
        "trim_dark": hex_rgb("#7a5c22"),
        "trim_mid": hex_rgb("#d4a43b"),
        "trim_bright": hex_rgb("#ffea99"),
        "astral_cyan": hex_rgb("#5ce8ff"),
        "astral_violet": hex_rgb("#c76bff"),
        "astral_crimson": hex_rgb("#ff5d78"),
        "glow": hex_rgb("#9eeaff"),
        "seed": 505,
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


def height_to_normal_image(height: np.ndarray, strength: float = 2.6, wrap: bool = True) -> Image.Image:
    """Convert a 2D float32 height field [0..1] into a Godot OpenGL tangent-space Normal Map (RGB)."""
    if wrap:
        h_l = np.roll(height, 1, axis=1)
        h_r = np.roll(height, -1, axis=1)
        h_u = np.roll(height, 1, axis=0)
        h_d = np.roll(height, -1, axis=0)
    else:
        p = np.pad(height, 1, mode="edge")
        h_l = p[1:-1, :-2]
        h_r = p[1:-1, 2:]
        h_u = p[:-2, 1:-1]
        h_d = p[2:, 1:-1]

    # OpenGL tangent space: +X right, +Y up (so downward height diff is inverted)
    nx = (h_l - h_r) * strength
    ny = (h_d - h_u) * strength
    nz = np.ones_like(height, dtype=np.float32)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nx *= inv_len
    ny *= inv_len
    nz *= inv_len

    rgb = np.stack(
        [
            np.clip((nx * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8),
            np.clip((ny * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8),
            np.clip((nz * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8),
        ],
        axis=-1,
    )
    return Image.fromarray(rgb, mode="RGB")


def derive_arch_pbr_maps(
    albedo_img: Image.Image,
    strength: float = 2.8,
    base_rough: float = 0.84,
    smooth_boost: float = 0.36,
    wrap: bool = True,
) -> tuple[Image.Image, Image.Image]:
    """Derive crisp pixel-art Normal Map and Roughness Map from an architectural albedo texture."""
    arr = np.array(albedo_img.convert("RGB"), dtype=np.float32) / 255.0
    lum = arr[:, :, 0] * 0.299 + arr[:, :, 1] * 0.587 + arr[:, :, 2] * 0.114
    sat = np.max(arr, axis=-1) - np.min(arr, axis=-1)

    # Slight normalization preserves deep mortar grooves & bright carved ridges
    l_min = float(np.percentile(lum, 5))
    l_max = float(np.percentile(lum, 97))
    height = np.clip((lum - l_min) / max(0.06, l_max - l_min), 0.0, 1.0)
    # Emphasize mortar crevices (darkest 18% drop deeper)
    height = np.where(height < 0.18, height * 0.35, 0.063 + (height - 0.18) * 1.14)
    height = np.clip(height, 0.0, 1.0)

    normal_img = height_to_normal_image(height, strength=strength, wrap=wrap)

    # Metallic/gilt/lacquer/icy saturated highlights become smoother; dark mortar is very rough
    gloss = np.clip(sat * 1.15 + np.maximum(0.0, height - 0.55) * 0.75, 0.0, 1.0)
    rough = np.clip(base_rough - gloss * smooth_boost + (1.0 - height) * 0.14, 0.18, 0.98)
    rough_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    rough_img = Image.fromarray(rough_u8, mode="L")
    return normal_img, rough_img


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
# 1. 3D ARCHITECTURAL PIXEL TEXTURES (wall, pillar, trim, cap, roof, banner, accent)
# ==============================================================================

def make_wall_texture(biome_id: str, p: dict) -> Image.Image:
    W, H = 128, 128
    img = Image.new("RGBA", (W, H), (*p["mortar"], 255))
    rng = np.random.default_rng(p["seed"] + 11)
    d = ImageDraw.Draw(img)

    if biome_id == "lyonar":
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
            d.polygon([(cx, 56), (cx + 5, 64), (cx, 72), (cx - 5, 64)], fill=(*p["trim_mid"], 255), outline=(*p["trim_bright"], 255))
        for yband in (18, 106):
            d.rectangle([0, yband, W - 1, yband + 4], fill=(*p["trim_dark"], 255))
            d.rectangle([0, yband + 1, W - 1, yband + 3], fill=(*p["trim_mid"], 255))
            for xx in range(2, W, 8):
                d.rectangle([xx, yband + 1, xx + 3, yband + 2], fill=(*p["trim_bright"], 255))

    elif biome_id == "songhai":
        y = 64
        for r_idx in range(4):
            rh = 16
            off = 12 if r_idx % 2 == 1 else 0
            for x in range(0, W, 32):
                draw_bevel_block(img, x + off, y, 32, rh, p["wall_mid"], p["wall_hi"], p["wall_dark"], p["mortar"], rng)
            y += rh
        d.rectangle([0, 0, W - 1, 63], fill=(*p["wall_dark"], 255))
        for px in range(0, W, 32):
            draw_bevel_block(img, px + 4, 8, 24, 48, p["stone_base"], p["stone_mid"], p["wall_dark"], p["mortar"], rng)
            for ly in (20, 32, 44):
                d.line([(px + 5, ly), (px + 26, ly)], fill=(*p["mortar"], 255))
            draw_bevel_block(img, px, 0, 5, 64, p["lacquer_mid"], p["lacquer_hi"], p["lacquer_dark"], p["mortar"], rng)
            draw_bevel_block(img, px + 27, 0, 5, 64, p["lacquer_mid"], p["lacquer_hi"], p["lacquer_dark"], p["mortar"], rng)
        for by in (0, 56):
            draw_bevel_block(img, 0, by, W, 8, p["lacquer_mid"], p["lacquer_hi"], p["lacquer_dark"], p["mortar"], rng)
            for sx in range(8, W, 16):
                d.rectangle([sx, by + 2, sx + 2, by + 4], fill=(*p["gold_hi"], 255))

    elif biome_id == "abyssian":
        row_h = [22, 20, 22, 22, 20, 22]
        y = 0
        for r_idx, rh in enumerate(row_h):
            off = 20 if r_idx % 2 == 1 else 0
            for x in range(0, W, 32):
                draw_bevel_block(img, x + off, y, 32, rh, p["wall_mid"], p["wall_hi"], p["wall_dark"], p["mortar"], rng)
            y += rh
        for cx in (32, 96):
            d.rectangle([cx - 6, 0, cx + 6, H - 1], fill=(*p["wall_dark"], 255))
            d.line([(cx - 6, 0), (cx - 6, H - 1)], fill=(*p["wall_cap"], 255))
            d.line([(cx + 6, 0), (cx + 6, H - 1)], fill=(*p["mortar"], 255))
            for gy in range(8, H, 24):
                d.polygon([(cx, gy), (cx + 4, gy + 6), (cx, gy + 12), (cx - 4, gy + 6)], fill=(*p["trim_mid"], 255), outline=(*p["trim_bright"], 255))
                d.line([(cx, gy + 12), (cx, gy + 22)], fill=(*p["trim_dark"], 255))

    elif biome_id == "vanar":
        y = 0
        for r_idx in range(6):
            rh = 22 if r_idx < 4 else 20
            off = 16 if r_idx % 2 == 1 else 0
            for x in range(0, W, 32):
                draw_bevel_block(img, x + off, y, 32, rh, p["wall_mid"], p["wall_hi"], p["wall_dark"], p["mortar"], rng)
            y += rh
        for yband in (21, 43, 65, 87, 107):
            for x in range(W):
                if (x * 7 + yband) % 5 < 3:
                    img.putpixel((x, yband), (*p["wall_cap"], 255))
                    if yband + 1 < H and (x + yband) % 3 == 0:
                        img.putpixel((x, yband + 1), (*p["trim_mid"], 255))
        for cx in range(16, W, 32):
            d.polygon([(cx, 54), (cx + 10, 64), (cx, 74), (cx - 10, 64)], fill=(*p["ice_mid"], 255), outline=(*p["trim_mid"], 255))
            d.polygon([(cx, 59), (cx + 5, 64), (cx, 69), (cx - 5, 64)], fill=(*p["trim_bright"], 255))

    elif biome_id == "rift_core":
        # Cosmic indigo-slate ashlar inlaid with antique brass astrolabe arcs & starlight rivets
        row_h = [20, 24, 20, 24, 20, 20]
        y = 0
        for r_idx, rh in enumerate(row_h):
            off = 24 if r_idx % 2 == 1 else 0
            for x in range(0, W, 32):
                draw_bevel_block(img, x + off, y, 32, rh, p["wall_mid"], p["wall_hi"], p["wall_dark"], p["mortar"], rng)
            y += rh
        # Central antique-brass celestial dial band
        d.rectangle([0, 44, W - 1, 84], fill=(*p["wall_dark"], 255))
        for yband in (44, 82):
            d.rectangle([0, yband, W - 1, yband + 2], fill=(*p["trim_mid"], 255))
            d.line([(0, yband), (W - 1, yband)], fill=(*p["trim_bright"], 255))
        for cx in (32, 96):
            d.ellipse([cx - 15, 49, cx + 15, 79], outline=(*p["trim_mid"], 255), width=2)
            d.ellipse([cx - 9, 55, cx + 9, 73], outline=(*p["astral_cyan"], 255), width=1)
            d.polygon([(cx, 53), (cx + 4, 64), (cx, 75), (cx - 4, 64)], fill=(*p["trim_bright"], 255))
            d.polygon([(cx - 11, 64), (cx, 60), (cx + 11, 64), (cx, 68)], fill=(*p["astral_violet"], 255))

    return img


def make_pillar_texture(biome_id: str, p: dict) -> Image.Image:
    W, H = 64, 128
    img = Image.new("RGBA", (W, H), (*p["mortar"], 255))
    d = ImageDraw.Draw(img)
    rng = np.random.default_rng(p["seed"] + 23)

    if biome_id == "lyonar":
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

    elif biome_id == "rift_core":
        # Fluted cosmic obsidian & gilded astrolabe shaft with cyan energy channels
        for x in range(W):
            flute = 0.5 + 0.45 * math.cos((x / W) * math.pi * 12.0)
            col = lerp_c(p["wall_dark"], p["wall_cap"], flute)
            for y in range(H):
                img.putpixel((x, y), (*col, 255))
        for cx in (16, 48):
            d.line([(cx, 0), (cx, H - 1)], fill=(*p["astral_cyan"], 255), width=2)
        for yband in (0, 32, 88, 118):
            d.rectangle([0, yband, W - 1, yband + 8], fill=(*p["trim_dark"], 255))
            d.rectangle([0, yband + 2, W - 1, yband + 5], fill=(*p["trim_mid"], 255))
            d.line([(0, yband + 2), (W - 1, yband + 2)], fill=(*p["trim_bright"], 255))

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
        elif biome_id == "rift_core":
            accent = p["astral_cyan"] if (cx // 16) % 2 == 0 else p["astral_violet"]
            d.polygon([(cx, 8), (cx + 5, 16), (cx, 24), (cx - 5, 16)], fill=(*accent, 255), outline=(*p["trim_bright"], 255))
            d.rectangle([cx - 1, 15, cx + 1, 17], fill=(255, 255, 255, 255))
    return img


def make_banner_texture(biome_id: str, p: dict) -> Image.Image:
    W, H = 64, 128
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    d.rectangle([2, 2, W - 3, 8], fill=(*p["trim_mid"], 255), outline=(*p["trim_bright"], 255))

    cloth_dark = p.get("carpet_dark", p.get("lacquer_dark", p["wall_dark"]))
    cloth_mid = p.get("carpet_mid", p.get("lacquer_mid", p["wall_mid"] if biome_id == "rift_core" else p["trim_dark"]))
    cloth_hi = p.get("carpet_hi", p.get("lacquer_hi", p["wall_hi"] if biome_id == "rift_core" else p["trim_mid"]))

    for y in range(8, H - 4):
        if y < 96:
            x0, x1 = 8, W - 9
        else:
            t = (y - 96) / 28.0
            if biome_id in ("lyonar", "vanar"):
                x0, x1 = 8, W - 9
                cut = int(round(t * 20))
                for x in range(x0, x1 + 1):
                    if abs(x - 31.5) < cut:
                        continue
                    is_border = (x <= x0 + 3 or x >= x1 - 3 or abs(abs(x - 31.5) - cut) <= 2)
                    col = p["trim_bright"] if is_border else (cloth_hi if ((x + y) % 4 == 0) else cloth_mid)
                    img.putpixel((x, y), (*col, 255))
                continue
            elif biome_id in ("songhai", "rift_core"):
                inset = int(round(t * 22))
                x0, x1 = 8 + inset, W - 9 - inset
            else:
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

    cx, cy = 32, 52
    if biome_id == "lyonar":
        d.ellipse([cx - 14, cy - 14, cx + 14, cy + 14], outline=(*p["trim_bright"], 255), width=2)
        d.polygon([(cx, cy - 22), (cx + 4, cy - 6), (cx + 12, cy - 6), (cx + 4, cy - 1), (cx + 3, cy + 20), (cx - 3, cy + 20), (cx - 4, cy - 1), (cx - 12, cy - 6), (cx - 4, cy - 6)], fill=(*p["trim_bright"], 255))
    elif biome_id == "songhai":
        d.ellipse([cx - 14, cy - 14, cx + 14, cy + 14], fill=(*p["gold_hi"], 255))
        d.ellipse([cx - 8, cy - 17, cx + 16, cy + 7], fill=(*cloth_mid, 255))
        d.polygon([(cx + 2, cy - 10), (cx + 9, cy + 2), (cx + 2, cy + 10), (cx - 5, cy + 2)], fill=(*p["trim_bright"], 255))
    elif biome_id == "abyssian":
        d.polygon([(cx, cy - 20), (cx + 14, cy), (cx, cy + 20), (cx - 14, cy)], fill=(*p["wall_dark"], 255), outline=(*p["trim_bright"], 255))
        d.polygon([(cx, cy - 11), (cx + 7, cy), (cx, cy + 11), (cx - 7, cy)], fill=(*p["rift_core"], 255))
        d.rectangle([cx - 1, cy - 6, cx + 1, cy + 6], fill=(*p["rift_hot"], 255))
    elif biome_id == "vanar":
        for ang_deg in range(0, 360, 60):
            rad = math.radians(ang_deg)
            x2 = int(round(cx + math.cos(rad) * 18))
            y2 = int(round(cy + math.sin(rad) * 18))
            d.line([(cx, cy), (x2, y2)], fill=(*p["trim_bright"], 255), width=2)
        d.polygon([(cx, cy - 10), (cx + 9, cy), (cx, cy + 10), (cx - 9, cy)], fill=(*p["ice_mid"], 255), outline=(*p["trim_bright"], 255))
    elif biome_id == "rift_core":
        # Four-faction astrolabe star compass
        d.ellipse([cx - 16, cy - 16, cx + 16, cy + 16], outline=(*p["trim_bright"], 255), width=2)
        d.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], outline=(*p["astral_cyan"], 255), width=2)
        d.polygon([(cx, cy - 22), (cx + 4, cy - 4), (cx + 20, cy), (cx + 4, cy + 4), (cx, cy + 22), (cx - 4, cy + 4), (cx - 20, cy), (cx - 4, cy - 4)], fill=(*p["trim_bright"], 255))
        d.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=(*p["astral_cyan"], 255))

    return img


def make_accent_texture(biome_id: str, p: dict) -> Image.Image:
    W, H = 128, 128
    img = Image.new("RGBA", (W, H), (*p["wall_dark"], 255))
    d = ImageDraw.Draw(img)
    cx, cy = W // 2, H // 2

    if biome_id == "lyonar":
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
        for y in range(H):
            for x in range(W):
                dist = math.hypot((x - cx) / 72.0, (y - cy) / 72.0)
                col = lerp_c((255, 228, 152), (218, 92, 58), min(1.0, dist))
                img.putpixel((x, y), (*col, 255))
        for gx in range(0, W, 16):
            d.rectangle([gx, 0, gx + 2, H - 1], fill=(*p["wall_dark"], 255))
        for gy in range(0, H, 16):
            d.rectangle([0, gy, W - 1, gy + 2], fill=(*p["wall_dark"], 255))
        d.rectangle([0, 0, W - 1, H - 1], outline=(*p["lacquer_mid"], 255), width=6)

    elif biome_id == "abyssian":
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

    elif biome_id == "rift_core":
        # Glowing Spacetime Astrolabe Eye (transparent outside rim)
        img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        for y in range(H):
            for x in range(W):
                r = math.hypot(x - cx, y - cy) / 58.0
                if r > 1.0:
                    continue
                ang = math.atan2(y - cy, x - cx)
                swirl = 0.5 + 0.5 * math.cos(ang * 8.0 - r * 10.0)
                if r < 0.22:
                    col = (255, 250, 224)
                elif r < 0.55:
                    col = lerp_c(p["astral_cyan"], p["astral_violet"], (r - 0.22) / 0.33 * 0.75 + swirl * 0.25)
                else:
                    col = lerp_c(p["astral_violet"], p["wall_dark"], (r - 0.55) / 0.45)
                img.putpixel((x, y), (*col, 255))
        d.ellipse([6, 6, W - 7, H - 7], outline=(*p["trim_bright"], 255), width=4)
        d.ellipse([24, 24, W - 25, H - 25], outline=(*p["trim_mid"], 255), width=2)
        for ang_deg in range(0, 360, 30):
            rad = math.radians(ang_deg)
            d.line([(int(cx + math.cos(rad) * 38), int(cy + math.sin(rad) * 38)), (int(cx + math.cos(rad) * 56), int(cy + math.sin(rad) * 56))], fill=(*p["trim_bright"], 255), width=2)

    return img


# ==============================================================================
# 2. BESPOKE NON-REPEATING GRAND FLOOR COMPOSER (1856x1152 @ 32px/m + NORMAL MAP)
# ==============================================================================

def build_grand_floor(biome_id: str, p: dict) -> tuple[Image.Image, Image.Image, Image.Image]:
    """
    Generate bespoke 1856x1152 pixel-art grand floor map + 928x576 RGB material mask
    + 928x576 tangent-space pixel normal map derived from real architectural relief height.
    Strictly holds walkable luminance around 16%-24% for crystal-clear spell/bullet readability.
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
    height_map = np.full((H, W), 0.55, dtype=np.float32)

    def paint_mask(cond: np.ndarray, col: tuple[int, int, int], weight: float = 1.0):
        c_arr = rgb_arr(col)
        if weight >= 0.999:
            img_rgb[cond] = c_arr
        else:
            img_rgb[cond] = img_rgb[cond] * (1.0 - weight) + c_arr * weight

    # 2m x 2m dressed flagstones with crisp mortar grooves
    gx = (xx.astype(np.int32)) % 64
    gy = (yy.astype(np.int32)) % 64
    row_id = yy.astype(np.int32) // 64
    gx_stag = (xx.astype(np.int32) + (row_id % 2) * 32) % 64
    slab_mortar = (gx_stag <= 1) | (gy <= 1)
    slab_hi = ((gy == 2) & (gx_stag > 1)) | ((gx_stag == 2) & (gy > 1))
    slab_sh = (gy == 63) | (gx_stag == 63)

    if biome_id == "lyonar":
        checker = ((xx.astype(np.int32) // 64 + yy.astype(np.int32) // 64) % 2) == 0
        t_stone = np.clip(0.32 + (noise_macro - 0.5) * 0.42 + bayer * 0.12, 0.0, 1.0)
        vein = np.abs(np.sin(xm * 0.85 + zm * 0.65 + noise_macro * 4.5)) < 0.055
        base_a = rgb_arr(p["marble_a"])
        base_b = rgb_arr(p["marble_b"])
        img_rgb[:] = np.where(checker[:, :, None], base_a, base_b) * (0.86 + 0.24 * t_stone[:, :, None])
        paint_mask(vein, p["stone_hi"], 0.22)
        mask_spec[:] = np.where(checker, 0.48, 0.30)
        height_map[:] = 0.56 + (noise_fine - 0.5) * 0.06

        paint_mask(slab_hi, p["stone_hi"], 0.42)
        paint_mask(slab_sh, p["stone_dark"], 0.55)
        paint_mask(slab_mortar, p["mortar"], 0.85)
        height_map[slab_hi] += 0.08
        height_map[slab_mortar] = 0.20

        # Recessed Shallow Reflecting Holy Water Basins flanking the N-S nave (walkable specular depth!)
        basin_ns = (np.abs(dx) >= 3.3) & (np.abs(dx) <= 4.65) & (dist_c > 7.9) & (zm > 2.8) & (zm < 33.2)
        basin_curb = (
            ((np.abs(np.abs(dx) - 3.24) < 0.14) | (np.abs(np.abs(dx) - 4.72) < 0.14))
            & (dist_c > 7.8) & (zm > 2.6) & (zm < 33.4)
        )
        b_t = 0.5 + 0.35 * np.sin(zm * 2.2 + noise_macro * 4.0)
        img_rgb[basin_ns] = (rgb_arr(p["basin_dark"]) * (1.0 - b_t[:, :, None]) + rgb_arr(p["basin_mid"]) * b_t[:, :, None])[basin_ns]
        mask_spec[basin_ns] = 0.90
        mask_accent[basin_ns] = 0.55
        height_map[basin_ns] = 0.32
        paint_mask(basin_curb, p["stone_hi"], 0.65)
        height_map[basin_curb] = 0.68

        # East-West Transept Marble Promenade
        ew_nave = (np.abs(dz) <= 2.55) & (dist_c > 6.4)
        paint_mask(ew_nave, p["stone_mid"], 0.45)
        ew_trim = ((np.abs(np.abs(dz) - 2.38) < 0.12) | (np.abs(np.abs(dz) - 2.08) < 0.05)) & (dist_c > 6.6)
        paint_mask(ew_trim, p["trim_mid"], 0.68)
        mask_emissive[ew_trim] = 0.18
        height_map[ew_trim] = 0.66

        # Royal Crimson-Gold Processional Velvet Carpet
        carpet = (np.abs(dx) <= 2.45) & (dist_c > 6.4) & (zm >= 1.2) & (zm <= 34.8)
        carpet_weft = 0.5 + 0.28 * np.sin(zm * 6.0) * np.cos(xm * 6.0) + (noise_fine - 0.5) * 0.32 + bayer * 0.15
        c_col = rgb_arr(p["carpet_dark"]) * (1.0 - carpet_weft[:, :, None]) + rgb_arr(p["carpet_hi"]) * carpet_weft[:, :, None]
        img_rgb[carpet] = c_col[carpet]
        mask_spec[carpet] = 0.06
        mask_accent[carpet] = 1.0
        height_map[carpet] = 0.64 + (carpet_weft[carpet] - 0.5) * 0.06

        carpet_gold_edge = (np.abs(np.abs(dx) - 2.15) < 0.12) & carpet
        carpet_gold_inner = (np.abs(np.abs(dx) - 1.82) < 0.045) & carpet
        med_z = np.abs(((zm + 1.5) % 4.0) - 2.0)
        away_from_ns_dais = (np.abs(zm - 6.2) > 2.5) & (np.abs(zm - 29.8) > 2.5)
        med_diamond = (np.abs(dx) + med_z < 0.78) & (np.abs(dx) + med_z > 0.62) & carpet & away_from_ns_dais
        paint_mask(carpet_gold_edge | carpet_gold_inner | med_diamond, p["trim_mid"], 0.68)
        paint_mask((np.abs(np.abs(dx) - 2.15) < 0.035) & carpet, p["trim_bright"], 0.42)
        mask_emissive[carpet_gold_edge | med_diamond] = 0.14
        height_map[carpet_gold_edge | med_diamond] = 0.74

        # Grand Circular Cathedral Sanctuary Plaza (cleaner, subtler gold inlay!)
        sanc = dist_c <= 7.6
        paint_mask(sanc, p["marble_a"], 0.65)
        rays = (np.abs(np.sin(ang_c * 4.0)) < 0.028) & (dist_c > 3.2) & (dist_c < 7.2)
        rings = (np.abs(dist_c - 7.45) < 0.12) | (np.abs(dist_c - 6.85) < 0.06) | (np.abs(dist_c - 4.8) < 0.08)
        paint_mask(rays | rings, p["trim_mid"], 0.72)
        mask_emissive[rings] = 0.24
        mask_spec[sanc] = 0.56
        height_map[rings | rays] = 0.70

    elif biome_id == "songhai":
        min_d_court = np.full((H, W), 99.0, dtype=np.float32)
        for lx, lz in LANDMARK_POINTS_M[4:]:
            min_d_court = np.minimum(min_d_court, np.hypot(xm - lx, zm - lz))
        ripple_wave = np.where(min_d_court < 5.4, np.sin(min_d_court * 11.5), np.sin((xm + noise_macro * 1.4) * 9.5))
        r_t = np.clip(0.5 + 0.36 * ripple_wave + bayer * 0.16 + (noise_fine - 0.5) * 0.20, 0.0, 1.0)
        img_rgb[:] = rgb_arr(p["gravel_dark"]) * (1.0 - r_t[:, :, None]) + rgb_arr(p["gravel_hi"]) * r_t[:, :, None]
        mask_spec[:] = 0.08
        height_map[:] = 0.48 + ripple_wave * 0.14

        # Recessed Reflective Koi/Lotus Water Channels
        water_ns = (np.abs(dx) >= 3.0) & (np.abs(dx) <= 4.45) & (dist_c > 7.4) & (zm > 2.2) & (zm < 33.8)
        water_ew = (np.abs(dz) >= 2.65) & (np.abs(dz) <= 3.95) & (dist_c > 7.4) & (xm > 2.4) & (xm < 55.6)
        water_ring = (dist_c >= 7.15) & (dist_c <= 8.35) & (np.abs(dx) > 2.8) & (np.abs(dz) > 2.4)
        water = water_ns | water_ew | water_ring
        w_wave = 0.5 + 0.35 * np.sin(xm * 2.4 + zm * 1.8 + noise_macro * 5.0)
        img_rgb[water] = (rgb_arr(p["water_dark"]) * (1.0 - w_wave[:, :, None]) + rgb_arr(p["water_mid"]) * w_wave[:, :, None])[water]
        mask_spec[water] = 0.94
        mask_accent[water] = 0.88
        height_map[water] = 0.24

        # Flagstone & Timber Processional Cross-Walkways + Central Shrine Court
        walk_ns = (np.abs(dx) <= 2.95)
        walk_ew = (np.abs(dz) <= 2.60)
        sanc = dist_c <= 7.15
        stone_area = walk_ns | walk_ew | sanc
        paint_mask(stone_area, p["stone_base"], 0.95)
        paint_mask(stone_area & slab_hi, p["stone_hi"], 0.48)
        paint_mask(stone_area & slab_mortar, p["mortar"], 0.84)
        height_map[stone_area] = 0.62
        height_map[stone_area & slab_mortar] = 0.34
        height_map[stone_area & slab_hi] = 0.68

        curb = (
            ((np.abs(np.abs(dx) - 2.88) < 0.13) & (dist_c > 7.0))
            | ((np.abs(np.abs(dz) - 2.52) < 0.13) & (dist_c > 7.0))
            | (np.abs(dist_c - 7.05) < 0.14)
            | (np.abs(dist_c - 5.2) < 0.07)
        )
        paint_mask(curb, p["lacquer_mid"], 0.88)
        paint_mask(curb & (noise_fine > 0.55), p["trim_bright"], 0.32)
        mask_emissive[curb] = 0.15
        height_map[curb] = 0.74

        # Organic cherry blossom petal drifts across courtyard
        petal_field = fbm_2d(xm * 0.65, zm * 0.65, p["seed"] + 400, octaves=2)
        petal_speck = hash2d((xx // 2).astype(np.int32), (yy // 2).astype(np.int32), p["seed"] + 411)
        petals = (petal_field > 0.60) & (petal_speck > 0.970) & (~water)
        paint_mask(petals, p["petal_a"], 0.88)
        paint_mask(petals & (petal_speck > 0.986), p["petal_b"], 0.95)

    elif biome_id == "abyssian":
        # Multi-scale organic fractured obsidian plates (warped domain eliminates uniform hex look!)
        warp_x = (noise_macro - 0.5) * 1.45
        warp_z = (fbm_2d(xm * 0.25 + 11.0, zm * 0.25 - 7.0, p["seed"] + 61, octaves=2) - 0.5) * 1.45
        cell_scale = 0.23
        sx = (xm + warp_x) * cell_scale
        sz = (zm + warp_z) * cell_scale
        ix = np.floor(sx).astype(np.int32)
        iz = np.floor(sz).astype(np.int32)

        d1 = np.full((H, W), 99.0, dtype=np.float32)
        d2 = np.full((H, W), 99.0, dtype=np.float32)
        cell_tone = np.zeros((H, W), dtype=np.float32)
        for ox in (-1, 0, 1):
            for oz in (-1, 0, 1):
                nx = ix + ox
                nz = iz + oz
                px = nx + 0.14 + 0.72 * hash2d(nx, nz, p["seed"] + 701)
                pz = nz + 0.14 + 0.72 * hash2d(nx, nz, p["seed"] + 709)
                dist = np.hypot(sx - px, sz - pz)
                closer = dist < d1
                d2 = np.where(closer, d1, np.minimum(d2, dist))
                d1 = np.where(closer, dist, d1)
                cell_tone = np.where(closer, hash2d(nx, nz, p["seed"] + 733), cell_tone)

        edge_gap = d2 - d1
        t_obs = np.clip(cell_tone * 0.55 + noise_macro * 0.45 + bayer * 0.14, 0.0, 1.0)
        img_rgb[:] = rgb_arr(p["stone_dark"]) * (1.0 - t_obs[:, :, None]) + rgb_arr(p["stone_mid"]) * t_obs[:, :, None]
        height_map[:] = 0.54 + cell_tone * 0.16 + (noise_fine - 0.5) * 0.08

        bevel = (edge_gap >= 0.026) & (edge_gap < 0.058)
        paint_mask(bevel, p["stone_hi"], 0.45)
        height_map[bevel] += 0.10
        crack_dark = edge_gap < 0.026
        paint_mask(crack_dark, p["mortar"], 0.95)
        height_map[crack_dark] = 0.12

        vein_zone = (noise_macro > 0.56) | (dist_c < 9.2) | (np.abs(dx) < 3.4) | (np.abs(dz) < 2.8)
        glowing_vein = (edge_gap < 0.013) & vein_zone
        paint_mask(glowing_vein, p["trim_mid"], 0.62)
        mask_emissive[glowing_vein] = 0.44

        sanc_ring = (np.abs(dist_c - 7.3) < 0.12) | (np.abs(dist_c - 5.1) < 0.08)
        radial_channel = (np.abs(np.sin(ang_c * 4.0)) < 0.016) & (dist_c > 7.4) & (dist_c < 14.5)
        paint_mask(sanc_ring | radial_channel, p["trim_dark"], 0.50)
        paint_mask(np.abs(dist_c - 7.3) < 0.045, p["trim_mid"], 0.52)
        mask_emissive[sanc_ring | radial_channel] = np.maximum(mask_emissive[sanc_ring | radial_channel], 0.24)
        mask_spec[:] = np.where(crack_dark, 0.04, 0.34)
        height_map[sanc_ring] = 0.35

    elif biome_id == "vanar":
        # Deep frozen glacier lake with subsurface depth striations + sharp fractures
        t_ice = np.clip(noise_macro * 0.62 + noise_fine * 0.38 + bayer * 0.12, 0.0, 1.0)
        img_rgb[:] = rgb_arr(p["ice_deep"]) * (1.0 - t_ice[:, :, None]) + rgb_arr(p["ice_hi"]) * t_ice[:, :, None]
        mask_spec[:] = 0.86
        mask_accent[:] = 0.65
        height_map[:] = 0.46 + (noise_fine - 0.5) * 0.06

        warp_x = (noise_macro - 0.5) * 0.95
        warp_z = (noise_fine - 0.5) * 0.45
        sx = (xm + warp_x) * 0.26
        sz = (zm + warp_z) * 0.26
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
        ice_crack = ice_edge < 0.020
        ice_crack_hi = ice_edge < 0.008
        paint_mask(ice_crack, p["trim_dark"], 0.70)
        paint_mask(ice_crack_hi, p["ice_crack"], 0.64)
        mask_emissive[ice_crack_hi] = 0.30
        height_map[ice_crack] = 0.22

        # Nordic Basalt Stone Causeways
        causeway = (np.abs(dx) <= 2.9) | (np.abs(dz) <= 2.4) | (dist_c <= 7.2)
        paint_mask(causeway, p["stone_base"], 0.92)
        paint_mask(causeway & slab_hi, p["stone_hi"], 0.46)
        paint_mask(causeway & slab_mortar, p["mortar"], 0.82)
        mask_spec[causeway] = 0.26
        mask_accent[causeway] = 0.0
        height_map[causeway] = 0.62
        height_map[causeway & slab_mortar] = 0.34

        frost_trim = (
            (np.abs(dist_c - 7.1) < 0.13)
            | (np.abs(dist_c - 5.1) < 0.08)
            | ((np.abs(np.abs(dx) - 2.82) < 0.10) & (dist_c > 7.1))
            | ((np.abs(np.abs(dz) - 2.32) < 0.10) & (dist_c > 7.1))
        )
        paint_mask(frost_trim, p["trim_mid"], 0.78)
        mask_emissive[frost_trim] = 0.32
        height_map[frost_trim] = 0.72

        edge_prox = np.minimum(np.minimum(xm, ARENA_W_M - xm), np.minimum(zm, ARENA_D_M - zm))
        snow_noise = fbm_2d(xm * 0.30 + zm * 0.12, zm * 0.42, p["seed"] + 911, octaves=3)
        snow_mask = ((edge_prox < 4.8) & (snow_noise > 0.48 + edge_prox * 0.055)) | ((snow_noise > 0.74) & (~causeway))
        paint_mask(snow_mask, p["snow_dark"], 0.62)
        paint_mask(snow_mask & (snow_noise > 0.68), p["snow_mid"], 0.52)
        mask_spec[snow_mask] = 0.16
        height_map[snow_mask] += 0.09

    elif biome_id == "rift_core":
        # Cosmic obsidian sanctuary inlaid with concentric antique-brass astrolabe rings & 4-faction harmonic quadrants
        t_cos = np.clip(noise_macro * 0.55 + noise_fine * 0.45 + bayer * 0.14, 0.0, 1.0)
        img_rgb[:] = rgb_arr(p["stone_dark"]) * (1.0 - t_cos[:, :, None]) + rgb_arr(p["stone_mid"]) * t_cos[:, :, None]
        mask_spec[:] = 0.38
        height_map[:] = 0.54 + (noise_fine - 0.5) * 0.06

        # Subtle octagonal/radial stone slabs
        rad_seg = np.abs(np.sin(ang_c * 8.0)) < (0.045 / np.maximum(1.6, dist_c * 0.25))
        ring_grooves = np.abs(((dist_c + 0.5) % 3.5) - 1.75) < 0.045
        slab_lines = (rad_seg & (dist_c > 3.5)) | ring_grooves
        paint_mask(slab_lines, p["mortar"], 0.84)
        height_map[slab_lines] = 0.22

        # Subtle quadrant harmonic tinting (NW Lyonar gold, NE Songhai crimson, SW Abyssian violet, SE Vanar cyan)
        nw = (dx < -2.2) & (dz < -2.2) & (dist_c > 7.5)
        ne = (dx > 2.2) & (dz < -2.2) & (dist_c > 7.5)
        sw = (dx < -2.2) & (dz > 2.2) & (dist_c > 7.5)
        se = (dx > 2.2) & (dz > 2.2) & (dist_c > 7.5)
        paint_mask(nw, hex_rgb("#352c22"), 0.22)
        paint_mask(ne, hex_rgb("#361b26"), 0.22)
        paint_mask(sw, hex_rgb("#26183d"), 0.22)
        paint_mask(se, hex_rgb("#162c42"), 0.22)

        # Concentric brass astrolabe rings + celestial degree tick marks
        astro_rings = (
            (np.abs(dist_c - 4.8) < 0.09)
            | (np.abs(dist_c - 7.6) < 0.14)
            | (np.abs(dist_c - 12.8) < 0.12)
            | (np.abs(dist_c - 18.2) < 0.10)
        )
        ticks = (
            (np.abs(np.sin(ang_c * 18.0)) < 0.05)
            & (((dist_c >= 7.2) & (dist_c <= 8.0)) | ((dist_c >= 12.4) & (dist_c <= 13.2)))
        )
        cross_axes = (
            ((np.abs(dx) < 0.10) | (np.abs(dz) < 0.10)) & (dist_c > 4.8) & (dist_c < 22.0)
        )
        brass_all = astro_rings | ticks | cross_axes
        paint_mask(brass_all, p["trim_mid"], 0.74)
        paint_mask(np.abs(dist_c - 7.6) < 0.05, p["trim_bright"], 0.55)
        mask_emissive[astro_rings | cross_axes] = 0.28
        mask_spec[brass_all] = 0.82
        height_map[brass_all] = 0.74

        # Ultra-fine subtle starlight rift veins at outer quadrants (never competes with brass astrolabe rings!)
        rift_crack = (np.abs(noise_macro - 0.5) < 0.0042) & (dist_c > 11.0)
        paint_mask(rift_crack, p["astral_cyan"], 0.28)
        mask_emissive[rift_crack] = 0.22
        height_map[rift_crack] = 0.26

    # ==========================================================================
    # SHARED ARCHITECTURAL LANDMARK DAIS INLAYS & PERIMETER CURB FRAMING
    # ==========================================================================
    for lx, lz in LANDMARK_POINTS_M:
        ld = np.hypot(xm - lx, zm - lz)
        outer_dais = (ld >= 1.98) & (ld <= 2.14)
        inner_dais = (ld >= 1.32) & (ld <= 1.40)
        dais_fill = ld < 1.98
        paint_mask(dais_fill, p["stone_mid"], 0.20)
        paint_mask(outer_dais, p["trim_dark"], 0.54)
        paint_mask((ld >= 2.02) & (ld <= 2.08), p["trim_mid"], 0.40)
        paint_mask(inner_dais, p["trim_dark"], 0.42)
        mask_emissive[outer_dais] = np.maximum(mask_emissive[outer_dais], 0.14)
        height_map[dais_fill] += 0.05
        height_map[outer_dais] = 0.72

    edge_d = np.minimum(np.minimum(xm, ARENA_W_M - xm), np.minimum(zm, ARENA_D_M - zm))
    rim_outer = edge_d < 0.95
    rim_line = (edge_d >= 0.95) & (edge_d < 1.12)
    paint_mask(rim_outer, p["wall_dark"], 0.80)
    paint_mask(rim_line, p["trim_mid"], 0.74)
    mask_emissive[rim_line] = np.maximum(mask_emissive[rim_line], 0.22)
    height_map[rim_outer] = 0.68
    height_map[rim_line] = 0.76

    # North Wall Architectural Cast Drop Shadow (grounding the giant north monuments)
    north_ao = np.clip(1.0 - (zm / 2.4), 0.0, 1.0) ** 1.65
    img_rgb *= (1.0 - north_ao[:, :, None] * 0.54)

    # Gentle corner vignette for natural stage framing
    vign = np.clip(((dx / (cx_m * 1.05)) ** 2 + (dz / (cz_m * 1.05)) ** 2 - 0.55) * 0.28, 0.0, 0.26)
    img_rgb *= (1.0 - vign[:, :, None])

    floor_img = Image.fromarray(np.clip(img_rgb, 0, 255).astype(np.uint8), mode="RGB")

    mask_rgb = np.stack(
        [
            np.clip(mask_emissive * 255.0, 0, 255).astype(np.uint8),
            np.clip(mask_spec * 255.0, 0, 255).astype(np.uint8),
            np.clip(mask_accent * 255.0, 0, 255).astype(np.uint8),
        ],
        axis=-1,
    )
    mask_img = Image.fromarray(mask_rgb, mode="RGB").resize((W // 2, H // 2), Image.Resampling.NEAREST)

    # Downsample height field cleanly to 928x576 and compute crisp tangent-space Normal Map
    h_half = height_map.reshape(H // 2, 2, W // 2, 2).mean(axis=(1, 3))
    normal_img = height_to_normal_image(h_half, strength=2.4, wrap=False)
    return floor_img, mask_img, normal_img


def make_cap_texture(biome_id: str, p: dict) -> Image.Image:
    W, H = 128, 128
    img = Image.new("RGBA", (W, H), (*p["mortar"], 255))
    rng = np.random.default_rng(p["seed"] + 55)
    for gy in (0, 64):
        for gx in (0, 64):
            off = 32 if gy == 64 else 0
            draw_bevel_block(img, gx + off, gy, 64, 64, p["wall_mid"], p["wall_hi"], p["wall_dark"], p["mortar"], rng)
    d = ImageDraw.Draw(img)
    for gy in (0, 64):
        for gx in (0, 64):
            x0 = (gx + (32 if gy == 64 else 0)) % W
            if x0 + 58 < W:
                d.rectangle([x0 + 5, gy + 5, x0 + 58, gy + 58], outline=(*p["trim_dark"], 255))
    return img


def make_roof_texture(biome_id: str, p: dict) -> Image.Image:
    W, H = 128, 128
    img = Image.new("RGBA", (W, H), (*p["mortar"], 255))
    rng = np.random.default_rng(p["seed"] + 67)
    base_c = p["wall_dark"] if biome_id == "songhai" else p["wall_mid"]
    hi_c = p["wall_mid"] if biome_id == "songhai" else p["wall_hi"]
    ridge_c = p["trim_dark"] if biome_id in ("lyonar", "songhai", "rift_core") else p["trim_mid"]

    tile_w, tile_h = 16, 16
    for row in range(H // tile_h):
        y0 = row * tile_h
        off = 8 if (row % 2 == 1 and biome_id != "songhai") else 0
        for col_i in range(W // tile_w + 1):
            x0 = (col_i * tile_w + off) % W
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


# ==============================================================================
# 3. HD-2D PIXEL EXTERIOR PROPS, RINGS, SCARS & RIFT CORE ARENA ASSETS
# ==============================================================================

def add_pixel_outline(img: Image.Image, ink: tuple[int, int, int, int] = (16, 13, 24, 255)) -> Image.Image:
    arr = np.array(img)
    out = arr.copy()
    H, W = arr.shape[:2]
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            if arr[y, x, 3] > 0:
                continue
            if arr[y - 1, x, 3] > 160 or arr[y + 1, x, 3] > 160 or arr[y, x - 1, 3] > 160 or arr[y, x + 1, 3] > 160:
                out[y, x] = ink
    return Image.fromarray(out, mode="RGBA")


def make_sakura_foliage_texture() -> Image.Image:
    W, H = 128, 128
    rng = np.random.default_rng(2029)
    puffs = [
        (64, 56, 36, 26), (36, 66, 28, 22), (92, 64, 28, 22),
        (50, 38, 26, 20), (80, 40, 25, 20), (24, 78, 18, 14),
        (104, 76, 18, 14), (64, 76, 30, 18),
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

    out_img = add_pixel_outline(Image.fromarray(arr, mode="RGBA"), (34, 9, 18, 255))
    out = np.array(out_img)
    for _ in range(28):
        sx = int(rng.integers(14, W - 14))
        sy = int(rng.integers(88, H - 6))
        col = c_hi if rng.random() > 0.4 else c_tip
        out[sy, sx] = (*col, 235)
        if sx + 1 < W:
            out[sy, sx + 1] = (*c_mid, 210)
    return Image.fromarray(out, mode="RGBA")


def make_lyonar_statue_texture() -> Image.Image:
    W, H = 128, 192
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = W // 2

    stone_dk = hex_rgb("#2e2a3b")
    stone_md = hex_rgb("#564f6c")
    stone_hi = hex_rgb("#8c83a6")
    stone_br = hex_rgb("#c2b9db")
    gold_dk = hex_rgb("#8a611c")
    gold_md = hex_rgb("#d6a036")
    gold_hi = hex_rgb("#ffe88f")

    d.ellipse([cx - 24, 14, cx + 24, 62], outline=(*gold_hi, 255), width=3)
    d.ellipse([cx - 18, 20, cx + 18, 56], outline=(*gold_md, 255), width=2)
    for ang_deg in range(0, 360, 30):
        rad = math.radians(ang_deg)
        d.line(
            [(int(cx + math.cos(rad) * 23), int(38 + math.sin(rad) * 23)), (int(cx + math.cos(rad) * 31), int(38 + math.sin(rad) * 31))],
            fill=(*gold_hi, 255),
            width=2,
        )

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

    d.rectangle([cx - 34, 174, cx + 34, 189], fill=(*stone_dk, 255), outline=(*gold_dk, 255), width=2)
    d.rectangle([cx - 28, 162, cx + 28, 174], fill=(*stone_md, 255), outline=(*gold_md, 255), width=2)
    d.polygon([(cx - 18, 60), (cx + 18, 60), (cx + 26, 162), (cx - 26, 162)], fill=(*stone_md, 255))
    d.polygon([(cx - 14, 60), (cx, 60), (cx - 4, 162), (cx - 22, 162)], fill=(*stone_hi, 255))
    d.polygon([(cx + 4, 60), (cx + 16, 60), (cx + 24, 162), (cx + 8, 162)], fill=(*stone_dk, 255))
    d.ellipse([cx - 25, 52, cx - 7, 72], fill=(*stone_hi, 255), outline=(*gold_hi, 255), width=2)
    d.ellipse([cx + 7, 52, cx + 25, 72], fill=(*stone_md, 255), outline=(*gold_md, 255), width=2)
    d.ellipse([cx - 11, 28, cx + 11, 52], fill=(*stone_hi, 255), outline=(*stone_dk, 255), width=2)
    d.rectangle([cx - 5, 37, cx + 5, 45], fill=(*stone_dk, 255))
    d.line([(cx - 3, 40), (cx + 3, 40)], fill=(*gold_hi, 255), width=2)
    d.rectangle([cx - 3, 56, cx + 3, 76], fill=(*gold_md, 255))
    d.rectangle([cx - 18, 74, cx + 18, 81], fill=(*gold_hi, 255), outline=(*gold_dk, 255))
    d.polygon([(cx - 6, 81), (cx + 6, 81), (cx + 4, 152), (cx, 166), (cx - 4, 152)], fill=(*stone_br, 255), outline=(*stone_dk, 255))
    d.line([(cx, 82), (cx, 160)], fill=(*gold_hi, 255), width=2)
    return add_pixel_outline(img, (18, 15, 26, 255))


def make_songhai_lantern_texture() -> Image.Image:
    """96x144 RGBA HD-2D ornate stone Toro shrine lantern with glowing vermilion paper core."""
    W, H = 96, 144
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = W // 2
    st_dk, st_md, st_hi = hex_rgb("#261720"), hex_rgb("#482d3b"), hex_rgb("#734d60")
    red_md, red_hi = hex_rgb("#b82b3b"), hex_rgb("#ff6e61")
    gl_mid, gl_hot = hex_rgb("#ffad5c"), hex_rgb("#fff1b8")

    # Wide stone base + pillar
    d.polygon([(cx - 24, 138), (cx + 24, 138), (cx + 18, 124), (cx - 18, 124)], fill=(*st_dk, 255), outline=(*st_hi, 255))
    d.rectangle([cx - 9, 82, cx + 9, 124], fill=(*st_md, 255))
    d.rectangle([cx - 9, 82, cx - 3, 124], fill=(*st_hi, 255))
    # Lantern platform (chudai)
    d.polygon([(cx - 22, 82), (cx + 22, 82), (cx + 16, 72), (cx - 16, 72)], fill=(*st_hi, 255), outline=(*st_dk, 255))
    # Glowing firebox (hibukuro)
    d.rectangle([cx - 15, 44, cx + 15, 72], fill=(*gl_mid, 255))
    d.rectangle([cx - 10, 48, cx + 10, 68], fill=(*gl_hot, 255))
    for lx in (cx - 15, cx - 5, cx + 5, cx + 13):
        d.rectangle([lx, 44, lx + 2, 72], fill=(*st_dk, 255))
    d.line([(cx - 15, 58), (cx + 15, 58)], fill=(*st_dk, 255), width=2)
    # Curved pagoda cap (kasa) + crimson lacquered finial (hoju)
    d.polygon([(cx - 32, 46), (cx - 20, 32), (cx, 24), (cx + 20, 32), (cx + 32, 46), (cx + 24, 48), (cx - 24, 48)], fill=(*st_md, 255), outline=(*st_dk, 255))
    d.line([(cx - 28, 43), (cx, 27), (cx + 28, 43)], fill=(*red_hi, 255), width=2)
    d.polygon([(cx, 10), (cx + 7, 22), (cx, 27), (cx - 7, 22)], fill=(*red_md, 255), outline=(*gl_hot, 255))
    return add_pixel_outline(img, (22, 10, 16, 255))


def make_vanar_monolith_texture() -> Image.Image:
    """96x160 RGBA HD-2D carved frost rune monolith with glowing Nordic sigil & hanging icicles."""
    W, H = 96, 160
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = W // 2
    dk, md, hi = hex_rgb("#162840"), hex_rgb("#2e4f78"), hex_rgb("#5a8cc2")
    ice_m, ice_h = hex_rgb("#48c6f0"), hex_rgb("#c8f8ff")

    d.polygon([(cx - 26, 154), (cx + 26, 154), (cx + 20, 140), (cx - 20, 140)], fill=(*dk, 255), outline=(*hi, 255))
    d.polygon([(cx - 19, 140), (cx - 22, 46), (cx, 12), (cx + 21, 50), (cx + 18, 140)], fill=(*md, 255), outline=(*dk, 255))
    d.polygon([(cx - 19, 140), (cx - 22, 46), (cx, 12), (cx - 2, 140)], fill=(*hi, 255))
    # Glowing carved Nordic rune
    d.line([(cx, 34), (cx, 122)], fill=(*ice_h, 255), width=3)
    d.polygon([(cx, 48), (cx + 12, 66), (cx, 84), (cx - 12, 66)], outline=(*ice_h, 255), width=3)
    d.line([(cx - 11, 98), (cx, 88), (cx + 11, 98)], fill=(*ice_m, 255), width=3)
    # Flanking ice crystals
    d.polygon([(cx - 30, 142), (cx - 22, 104), (cx - 14, 142)], fill=(*ice_m, 255), outline=(*ice_h, 255))
    d.polygon([(cx + 14, 142), (cx + 24, 110), (cx + 32, 142)], fill=(*ice_m, 255), outline=(*ice_h, 255))
    return add_pixel_outline(img, (10, 18, 30, 255))


def make_abyssian_brazier_texture() -> Image.Image:
    """96x160 RGBA HD-2D jagged chained obsidian censer obelisk."""
    W, H = 96, 160
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = W // 2
    dk, md, hi = hex_rgb("#160e26"), hex_rgb("#312052"), hex_rgb("#5a3d91")
    v_m, v_h = hex_rgb("#b84dff"), hex_rgb("#f5c2ff")

    d.polygon([(cx - 24, 154), (cx + 24, 154), (cx + 16, 138), (cx - 16, 138)], fill=(*dk, 255), outline=(*hi, 255))
    d.polygon([(cx - 12, 138), (cx - 18, 54), (cx - 8, 22), (cx - 4, 60), (cx + 4, 60), (cx + 8, 22), (cx + 18, 54), (cx + 12, 138)], fill=(*md, 255), outline=(*dk, 255))
    # Floating violet void eye between horns
    d.polygon([(cx, 26), (cx + 10, 44), (cx, 62), (cx - 10, 44)], fill=(*v_m, 255), outline=(*v_h, 255))
    d.ellipse([cx - 4, 40, cx + 4, 48], fill=(255, 240, 255, 255))
    for gy in (76, 98, 118):
        d.polygon([(cx, gy), (cx + 5, gy + 7), (cx, gy + 14), (cx - 5, gy + 7)], fill=(*v_m, 255), outline=(*v_h, 255))
    return add_pixel_outline(img, (14, 7, 24, 255))


def make_astral_pylon_texture() -> Image.Image:
    """96x160 RGBA HD-2D brass & cyan-crystal spacetime astrolabe pylon for Rift Core."""
    W, H = 96, 160
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = W // 2
    dk, md, hi = hex_rgb("#1b1833"), hex_rgb("#352f61"), hex_rgb("#5f559e")
    g_m, g_h = hex_rgb("#d4a43b"), hex_rgb("#ffea99")
    cy_m, cy_h = hex_rgb("#48d8ff"), hex_rgb("#e0fbff")

    d.polygon([(cx - 24, 154), (cx + 24, 154), (cx + 18, 136), (cx - 18, 136)], fill=(*dk, 255), outline=(*g_m, 255))
    d.polygon([(cx - 12, 136), (cx - 8, 66), (cx + 8, 66), (cx + 12, 136)], fill=(*md, 255), outline=(*hi, 255))
    d.line([(cx, 72), (cx, 132)], fill=(*cy_m, 255), width=2)
    # Rotating brass astrolabe crown
    d.ellipse([cx - 24, 18, cx + 24, 66], outline=(*g_h, 255), width=3)
    d.ellipse([cx - 16, 26, cx + 16, 58], outline=(*g_m, 255), width=2)
    d.polygon([(cx, 24), (cx + 10, 42), (cx, 60), (cx - 10, 42)], fill=(*cy_m, 255), outline=(*cy_h, 255))
    d.ellipse([cx - 4, 38, cx + 4, 46], fill=(255, 255, 255, 255))
    return add_pixel_outline(img, (12, 10, 24, 255))


def make_mist_ribbon_texture() -> Image.Image:
    W, H = 256, 128
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    ang = (xx / W) * (2.0 * math.pi)
    nx = np.cos(ang) * 1.45 + 3.0
    nz = np.sin(ang) * 1.45 + 3.0
    n1 = fbm_2d(nx * 1.4, (yy / H) * 3.8 + nz * 0.65, 901, octaves=3)
    n2 = fbm_2d(nx * 2.8 + 4.0, (yy / H) * 6.5 - nz * 0.8, 919, octaves=2)
    cloud = np.clip((n1 * 0.68 + n2 * 0.32 - 0.26) * 1.65, 0.0, 1.0)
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


def make_astrolabe_ring_texture() -> Image.Image:
    W, H = 128, 128
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cx = cy = 63.5
    g_m, g_h = hex_rgb("#d4a43b"), hex_rgb("#ffea99")
    cy_h = hex_rgb("#88f2ff")
    for y in range(H):
        for x in range(W):
            dx, dy = x - cx, y - cy
            r = math.hypot(dx, dy)
            ang = math.atan2(dy, dx)
            if 54.0 <= r <= 59.0 or 44.0 <= r <= 46.5 or 33.0 <= r <= 35.0:
                col = g_h if (55.5 <= r <= 57.5 or 33.5 <= r <= 34.5) else g_m
                img.putpixel((x, y), (*col, 245))
            elif 46.5 < r < 54.0:
                seg = ((ang + math.pi) / (2.0 * math.pi)) * 24.0
                frac = seg - math.floor(seg)
                if 0.40 <= frac <= 0.60:
                    img.putpixel((x, y), (*cy_h, 230))
            elif 35.0 < r < 44.0:
                seg = ((ang + math.pi) / (2.0 * math.pi)) * 12.0
                frac = seg - math.floor(seg)
                if 0.44 <= frac <= 0.56:
                    img.putpixel((x, y), (*g_h, 210))
    return img


def make_ground_scar_textures() -> dict[str, Image.Image]:
    """Generate 4 pixel-art 128x128 RGBA combat ground scar decals (scorch, frost, holy, void)."""
    W = H = 128
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    dx = (xx - 63.5) / 58.0
    dy = (yy - 63.5) / 58.0
    r = np.hypot(dx, dy)
    ang = np.arctan2(dy, dx)
    bayer = bayer_tile(H, W)
    out: dict[str, Image.Image] = {}

    # 1. Scorch (charred blast crater + glowing radial cracks)
    n1 = fbm_2d(xx * 0.09, yy * 0.09, 711, octaves=3)
    rays = np.abs(np.sin(ang * 7.0 + n1 * 3.5))
    cracks = (rays < 0.12) & (r < 0.90) & (r > 0.14)
    soot = np.clip(1.0 - (r + (n1 - 0.5) * 0.35), 0.0, 1.0)
    arr = np.zeros((H, W, 4), dtype=np.uint8)
    mask = (soot > (0.22 + bayer * 0.12)) | cracks
    col = np.zeros((H, W, 3), dtype=np.float32)
    col[:] = rgb_arr(hex_rgb("#140b0e"))
    ember = cracks & (r < 0.62)
    col[ember] = rgb_arr(hex_rgb("#d96b38"))
    alpha = np.where(cracks, np.clip((1.0 - r) * 0.85, 0.0, 0.85), np.clip(soot * 0.78, 0.0, 0.78))
    alpha = np.where(mask, alpha, 0.0)
    arr[:, :, :3] = np.clip(col, 0, 255).astype(np.uint8)
    arr[:, :, 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)
    out["scar_scorch"] = Image.fromarray(arr, mode="RGBA")

    # 2. Frost (crystalline fractured hoarfrost ring + star rays)
    n2 = fbm_2d(xx * 0.12, yy * 0.12, 722, octaves=3)
    star6 = np.abs(np.cos(ang * 3.0)) ** 6
    frost_body = np.clip(1.0 - (r * 0.95 - star6 * 0.25 + (n2 - 0.5) * 0.26), 0.0, 1.0)
    crack_f = (np.abs(np.sin(ang * 6.0 + n2 * 1.4)) < 0.09) & (r < 0.88)
    arr = np.zeros((H, W, 4), dtype=np.uint8)
    col = rgb_arr(hex_rgb("#2b5c82")) * (1.0 - frost_body[:, :, None]) + rgb_arr(hex_rgb("#9eeaff")) * frost_body[:, :, None]
    col[crack_f] = rgb_arr(hex_rgb("#dffaff"))
    alpha = np.where((frost_body > (0.28 + bayer * 0.12)) | crack_f, np.clip(frost_body * 0.72 + crack_f * 0.35, 0.0, 0.82), 0.0)
    arr[:, :, :3] = np.clip(col, 0, 255).astype(np.uint8)
    arr[:, :, 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)
    out["scar_frost"] = Image.fromarray(arr, mode="RGBA")

    # 3. Holy (seared cathedral sun-sigil scorch)
    n3 = fbm_2d(xx * 0.10, yy * 0.10, 733, octaves=2)
    ring1 = np.abs(r - 0.68) < 0.045
    ring2 = np.abs(r - 0.36) < 0.035
    cross = (np.abs(np.sin(ang * 4.0)) < 0.065) & (r < 0.85)
    core = np.clip(1.0 - r * 1.35 + (n3 - 0.5) * 0.2, 0.0, 1.0)
    seal = ring1 | ring2 | cross
    arr = np.zeros((H, W, 4), dtype=np.uint8)
    col = np.zeros((H, W, 3), dtype=np.float32)
    col[:] = rgb_arr(hex_rgb("#3b2814"))
    col[seal] = rgb_arr(hex_rgb("#ffd66b"))
    alpha = np.where(seal, np.clip((1.05 - r * 0.7) * 0.85, 0.0, 0.85), np.where(core > 0.25 + bayer * 0.12, core * 0.45, 0.0))
    arr[:, :, :3] = np.clip(col, 0, 255).astype(np.uint8)
    arr[:, :, 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)
    out["scar_holy"] = Image.fromarray(arr, mode="RGBA")

    # 4. Void (corrupted swirling rift burn)
    n4 = fbm_2d(xx * 0.10, yy * 0.10, 744, octaves=3)
    swirl = np.abs(np.sin(ang * 4.0 + r * 7.5 + n4 * 2.4))
    tendril = (swirl < 0.16) & (r < 0.92) & (r > 0.15)
    pit = np.clip(1.0 - (r + (n4 - 0.5) * 0.32), 0.0, 1.0)
    arr = np.zeros((H, W, 4), dtype=np.uint8)
    col = np.zeros((H, W, 3), dtype=np.float32)
    col[:] = rgb_arr(hex_rgb("#150826"))
    col[tendril] = rgb_arr(hex_rgb("#c76bff"))
    alpha = np.where(tendril, np.clip((1.0 - r * 0.8) * 0.82, 0.0, 0.82), np.where(pit > 0.24 + bayer * 0.12, pit * 0.75, 0.0))
    arr[:, :, :3] = np.clip(col, 0, 255).astype(np.uint8)
    arr[:, :, 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)
    out["scar_void"] = Image.fromarray(arr, mode="RGBA")

    return out


def make_rift_core_arena_assets(p: dict) -> None:
    """Create sigil_rift_core.png, destructible_rift_core.png, tileset_rift_core.png under assets/art/arena/."""
    # 1. Central Sigil (256x256 RGBA)
    S = 256
    sig = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(sig)
    cx = cy = S // 2
    d.ellipse([12, 12, S - 13, S - 13], outline=(*p["trim_mid"], 235), width=4)
    d.ellipse([26, 26, S - 27, S - 27], outline=(*p["astral_cyan"], 210), width=2)
    d.ellipse([54, 54, S - 55, S - 55], outline=(*p["trim_bright"], 225), width=3)
    d.ellipse([86, 86, S - 87, S - 87], outline=(*p["astral_violet"], 210), width=2)
    for k in range(12):
        rad = math.radians(k * 30)
        x1, y1 = int(cx + math.cos(rad) * 56), int(cy + math.sin(rad) * 56)
        x2, y2 = int(cx + math.cos(rad) * 112), int(cy + math.sin(rad) * 112)
        col = p["trim_bright"] if k % 3 == 0 else p["astral_cyan"]
        d.line([(x1, y1), (x2, y2)], fill=(*col, 215), width=2)
    # Four-point inner star
    d.polygon(
        [(cx, cy - 52), (cx + 14, cy - 14), (cx + 52, cy), (cx + 14, cy + 14),
         (cx, cy + 52), (cx - 14, cy + 14), (cx - 52, cy), (cx - 14, cy - 14)],
        outline=(*p["trim_bright"], 240), width=3
    )
    sig.save(ARENA_DIR / "sigil_rift_core.png", optimize=True)

    # 2. Destructible Spacetime Prism (64x64 RGBA)
    dp = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    dd = ImageDraw.Draw(dp)
    dd.ellipse([14, 48, 50, 59], fill=(*p["wall_dark"], 255), outline=(*p["trim_mid"], 255), width=2)
    dd.polygon([(32, 6), (48, 28), (32, 52), (16, 28)], fill=(*p["astral_violet"], 255), outline=(*p["trim_bright"], 255))
    dd.polygon([(32, 6), (32, 52), (16, 28)], fill=(*p["astral_cyan"], 255))
    dd.polygon([(32, 16), (39, 28), (32, 40), (25, 28)], fill=(255, 252, 232, 255))
    dd.ellipse([12, 24, 52, 34], outline=(*p["trim_bright"], 240), width=2)
    add_pixel_outline(dp, (14, 10, 28, 255)).save(ARENA_DIR / "destructible_rift_core.png", optimize=True)

    # 3. Fallback 2D Tileset (copy-structure 256x128 cosmic stone)
    ts = Image.new("RGBA", (256, 128), (*p["stone_base"], 255))
    rng = np.random.default_rng(5051)
    for row in range(4):
        for col_i in range(8):
            draw_bevel_block(ts, col_i * 32, row * 32, 32, 32, p["stone_base"], p["stone_hi"], p["stone_dark"], p["mortar"], rng)
    ts.save(ARENA_DIR / "tileset_rift_core.png", optimize=True)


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
    print(f"[arch] Generating HD-2D v3.0 Pixel PBR architecture, props, scars & 5 grand floors ({FLOOR_W}x{FLOOR_H})...")
    for biome_id, pal in PALETTES.items():
        arch_specs = [
            ("wall", make_wall_texture(biome_id, pal), 2.9, 0.86, 0.34),
            ("pillar", make_pillar_texture(biome_id, pal), 2.7, 0.78, 0.38),
            ("trim", make_trim_texture(biome_id, pal), 2.4, 0.46, 0.34),
            ("cap", make_cap_texture(biome_id, pal), 2.2, 0.82, 0.28),
            ("roof", make_roof_texture(biome_id, pal), 3.1, 0.76, 0.32),
        ]
        for prefix, img, n_str, b_rough, sm_boost in arch_specs:
            img.save(ARCH_DIR / f"{prefix}_{biome_id}.png", optimize=True)
            n_img, r_img = derive_arch_pbr_maps(img, strength=n_str, base_rough=b_rough, smooth_boost=sm_boost, wrap=True)
            n_img.save(ARCH_DIR / f"{prefix}_{biome_id}_n.png", optimize=True)
            r_img.save(ARCH_DIR / f"{prefix}_{biome_id}_r.png", optimize=True)

        make_banner_texture(biome_id, pal).save(ARCH_DIR / f"banner_{biome_id}.png", optimize=True)
        make_accent_texture(biome_id, pal).save(ARCH_DIR / f"accent_{biome_id}.png", optimize=True)

        floor_img, mask_img, floor_n_img = build_grand_floor(biome_id, pal)
        floor_img.save(ARCH_DIR / f"floor_grand_{biome_id}.png", optimize=True)
        mask_img.save(ARCH_DIR / f"floor_mask_{biome_id}.png", optimize=True)
        floor_n_img.save(ARCH_DIR / f"floor_normal_{biome_id}.png", optimize=True)
        print(f"  OK {biome_id}: arch PBR triads (5x3) + banner/accent + floor_grand/mask/normal")

    make_sakura_foliage_texture().save(ARCH_DIR / "foliage_sakura.png", optimize=True)
    make_lyonar_statue_texture().save(ARCH_DIR / "statue_lyonar.png", optimize=True)
    make_songhai_lantern_texture().save(ARCH_DIR / "lantern_songhai.png", optimize=True)
    make_vanar_monolith_texture().save(ARCH_DIR / "ice_monolith_vanar.png", optimize=True)
    make_abyssian_brazier_texture().save(ARCH_DIR / "void_brazier_abyssian.png", optimize=True)
    make_astral_pylon_texture().save(ARCH_DIR / "astral_pylon_rift.png", optimize=True)
    make_mist_ribbon_texture().save(ARCH_DIR / "mist_ribbon.png", optimize=True)
    make_abyss_rune_ring_texture().save(ARCH_DIR / "rune_ring_abyss.png", optimize=True)
    make_astrolabe_ring_texture().save(ARCH_DIR / "astrolabe_ring.png", optimize=True)

    for scar_name, scar_img in make_ground_scar_textures().items():
        scar_img.save(ARCH_DIR / f"{scar_name}.png", optimize=True)

    make_rift_core_arena_assets(PALETTES["rift_core"])
    print("  OK shared HD-2D props, 4 combat scars, and Rift Core arena assets")
    enable_arch_mipmaps()
    print("[arch] All v3.0 grand biome PBR textures generated successfully!")


if __name__ == "__main__":
    main()
