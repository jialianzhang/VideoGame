#!/usr/bin/env python3
"""
RIFT SURVIVOR · 裂隙幸存者 — 图文产品说明书视觉资产自动合成流水线
------------------------------------------------------------------
直接读取项目 `data/*.json`、`assets/art/` 原生美术资产与 `docs/manual_assets/raw/`
中的 AI 插画及 Godot 实机截图，生成全套 13 张高清精排图文展板、UI 标注图与机制信息图。

用法（在仓库根目录执行）:
    python tools/build_manual_assets.py
"""

from __future__ import annotations

import json
import math
import os
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = ROOT / "data"
ART_DIR = ROOT / "assets" / "art"
RAW_DIR = ROOT / "docs" / "manual_assets" / "raw"
OUT_DIR = ROOT / "docs" / "manual_assets"
OUT_DIR.mkdir(parents=True, exist_ok=True)

# ================= THEME & COLOR PALETTE =================
BG_DEEP = (10, 13, 22)
BG_PANEL = (17, 22, 36)
BG_CARD = (22, 28, 46)
BG_CARD_ALT = (15, 20, 34)
BORDER_SUBTLE = (56, 70, 104)
BORDER_GOLD = (242, 201, 76)
GOLD = (242, 201, 76)
GOLD_BRIGHT = (255, 226, 132)
TEXT_MAIN = (238, 242, 252)
TEXT_SUB = (178, 190, 218)
TEXT_MUTED = (128, 142, 174)
MYTHIC_COLOR = (255, 118, 246)
AWAKEN_COLOR = (255, 209, 102)
SUCCESS_GREEN = (84, 232, 158)
CYAN_GLOW = (86, 204, 242)

FACTION_META = {
    "lyonar": {"name": "圣光阵营", "short": "圣光", "en": "LYONAR", "hex": "#f2c94c", "rgb": (242, 201, 76), "biome": "圣光金殿"},
    "songhai": {"name": "忍术阵营", "short": "忍术", "en": "SONGHAI", "hex": "#eb5757", "rgb": (235, 87, 87), "biome": "绯红忍庭"},
    "abyssian": {"name": "暗影阵营", "short": "暗影", "en": "ABYSSIAN", "hex": "#bb6bd9", "rgb": (187, 107, 217), "biome": "暗影深渊"},
    "vanar": {"name": "冰霜阵营", "short": "冰霜", "en": "VANAR", "hex": "#56ccf2", "rgb": (86, 204, 242), "biome": "极寒冰原"},
}

RARITY_META = {
    "epic": {"label": "史诗", "rgb": (205, 120, 255)},
    "rare": {"label": "稀有", "rgb": (92, 186, 255)},
    "common": {"label": "普通", "rgb": (162, 176, 204)},
}

PATTERN_CN = {
    "melee_arc": "近战弧斩",
    "projectile": "穿透弹道",
    "self_aoe": "自身环爆",
    "target_aoe": "锁敌爆破",
    "ground_zone": "持续地砖",
}

BEHAVIOR_CN = {
    "chaser": ("追击型", (166, 186, 224)),
    "rusher": ("突袭型", (244, 118, 112)),
    "ranged": ("远程型", (255, 202, 92)),
    "tank": ("重甲型", (187, 134, 252)),
}

# ================= FONT LOADER =================
_FONT_CACHE: Dict[Tuple[str, int], ImageFont.FreeTypeFont] = {}


def get_font(size: int, bold: bool = False, style: str = "sans") -> ImageFont.FreeTypeFont:
    key = (f"{style}_{'b' if bold else 'r'}", size)
    if key in _FONT_CACHE:
        return _FONT_CACHE[key]
    candidates: List[str] = []
    if style == "serif":
        candidates = [
            r"C:\Windows\Fonts\constanb.ttf" if bold else r"C:\Windows\Fonts\constan.ttf",
            r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc",
        ]
    elif style == "mono":
        candidates = [
            r"C:\Windows\Fonts\consolab.ttf" if bold else r"C:\Windows\Fonts\consola.ttf",
            r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc",
        ]
    elif style == "en":
        candidates = [
            r"C:\Windows\Fonts\bahnschrift.ttf",
            r"C:\Windows\Fonts\segoeuib.ttf" if bold else r"C:\Windows\Fonts\segoeui.ttf",
            r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc",
        ]
    else:
        candidates = [
            r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc",
            r"C:\Windows\Fonts\Dengb.ttf" if bold else r"C:\Windows\Fonts\Deng.ttf",
            r"C:\Windows\Fonts\simhei.ttf",
        ]
    for path in candidates:
        if os.path.exists(path):
            font = ImageFont.truetype(path, size)
            _FONT_CACHE[key] = font
            return font
    return ImageFont.load_default()


# ================= DATA & ASSET HELPERS =================
def load_json(name: str) -> Any:
    with open(DATA_DIR / name, "r", encoding="utf-8") as fh:
        return json.load(fh)


def res_to_path(res_path: str) -> Path:
    rel = res_path.replace("res://", "")
    return ROOT / rel


def load_rgba(path: Path) -> Image.Image:
    return Image.open(path).convert("RGBA")


def extract_unit_frame(unit_id: str, anim: str = "idle", frame_offset: int = 0) -> Image.Image:
    """Extract a tight-cropped single pixel frame from a Duelyst unit spritesheet."""
    meta_path = ART_DIR / "units" / f"{unit_id}.json"
    png_path = ART_DIR / "units" / f"{unit_id}.png"
    with open(meta_path, "r", encoding="utf-8") as fh:
        meta = json.load(fh)
    sheet = load_rgba(png_path)
    cw, ch, cols = int(meta["cell_w"]), int(meta["cell_h"]), int(meta["cols"])
    anims = meta["animations"]
    info = anims.get(anim) or next(iter(anims.values()))
    idx = int(info["start"]) + min(frame_offset, max(0, int(info["count"]) - 1))
    c = idx % cols
    r = idx // cols
    cell = sheet.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
    bbox = cell.getbbox()
    if bbox:
        # Leave 2px clean margin
        x0 = max(0, bbox[0] - 2)
        y0 = max(0, bbox[1] - 2)
        x1 = min(cw, bbox[2] + 2)
        y1 = min(ch, bbox[3] + 2)
        cell = cell.crop((x0, y0, x1, y1))
    return cell


def scale_pixel_art(img: Image.Image, max_w: int, max_h: int) -> Image.Image:
    """Crisp pixel-art scaling preserving sharp pixel edges."""
    w, h = img.size
    ratio = min(max_w / max(1, w), max_h / max(1, h))
    # Prefer clean integer scaling when >= 1.5x, otherwise nearest
    if ratio >= 1.8:
        scale = max(1, int(math.floor(ratio)))
        nw, nh = w * scale, h * scale
        if nw < max_w * 0.65 and nh < max_h * 0.65:
            nw, nh = max(1, int(w * ratio)), max(1, int(h * ratio))
    else:
        nw, nh = max(1, int(w * ratio)), max(1, int(h * ratio))
    return img.resize((nw, nh), Image.Resampling.NEAREST)


def fit_cover(img: Image.Image, target_w: int, target_h: int, focus_y: float = 0.5) -> Image.Image:
    w, h = img.size
    scale = max(target_w / w, target_h / h)
    nw, nh = int(round(w * scale)), int(round(h * scale))
    resized = img.resize((nw, nh), Image.Resampling.LANCZOS)
    x0 = (nw - target_w) // 2
    y0 = int(round((nh - target_h) * focus_y))
    y0 = max(0, min(nh - target_h, y0))
    return resized.crop((x0, y0, x0 + target_w, y0 + target_h))


def fit_contain(img: Image.Image, max_w: int, max_h: int) -> Image.Image:
    w, h = img.size
    scale = min(max_w / w, max_h / h)
    nw, nh = max(1, int(round(w * scale))), max(1, int(round(h * scale)))
    return img.resize((nw, nh), Image.Resampling.LANCZOS)


# ================= DRAWING PRIMITIVES =================
def make_bg_canvas(w: int, h: int) -> Image.Image:
    """Dark obsidian-navy gradient canvas with subtle arcane grid sheen."""
    img = Image.new("RGBA", (w, h), BG_DEEP + (255,))
    draw = ImageDraw.Draw(img)
    # Subtle top-to-bottom atmospheric gradient
    for y in range(0, h, 2):
        t = y / max(1, h - 1)
        r = int(13 + 5 * (1 - t))
        g = int(16 + 6 * (1 - t))
        b = int(28 + 11 * (1 - t))
        draw.line([(0, y), (w, y)], fill=(r, g, b, 255), width=2)
    # Subtle decorative stone grid lines (soft dark navy, never harsh white)
    grid_col = (21, 27, 45, 255)
    for x in range(0, w, 64):
        draw.line([(x, 0), (x, h)], fill=grid_col, width=1)
    for y in range(0, h, 64):
        draw.line([(0, y), (w, y)], fill=grid_col, width=1)
    # Outer dark-gold filigree border
    draw.rectangle([10, 10, w - 11, h - 11], outline=(180, 150, 62, 255), width=2)
    draw.rectangle([16, 16, w - 17, h - 17], outline=(48, 60, 92, 255), width=1)
    # Corner diamond flourishes
    for cx, cy in [(16, 16), (w - 17, 16), (16, h - 17), (w - 17, h - 17)]:
        draw.polygon([(cx, cy - 6), (cx + 6, cy), (cx, cy + 6), (cx - 6, cy)], fill=(230, 192, 74, 255))
    return img


def draw_header(img: Image.Image, kicker: str, title: str, subtitle: str = "") -> int:
    draw = ImageDraw.Draw(img)
    w = img.width
    f_kick = get_font(15, bold=True, style="en")
    f_title = get_font(34, bold=True)
    f_sub = get_font(17, bold=False)

    # Subtle header band
    draw.rectangle([18, 18, w - 19, 116], fill=(16, 21, 36, 220))
    draw.line([(40, 116), (w - 40, 116)], fill=(242, 201, 76, 130), width=2)

    draw.text((48, 28), kicker.upper(), font=f_kick, fill=GOLD)
    draw.text((48, 50), title, font=f_title, fill=TEXT_MAIN)
    if subtitle:
        bbox = draw.textbbox((0, 0), subtitle, font=f_sub)
        sw = bbox[2] - bbox[0]
        draw.text((w - 48 - sw, 64), subtitle, font=f_sub, fill=TEXT_SUB)
    return 134


def draw_rounded_panel(
    img: Image.Image,
    box: Tuple[int, int, int, int],
    fill: Tuple[int, int, int, int] = (20, 26, 44, 238),
    outline: Tuple[int, int, int, int] = (62, 78, 118, 220),
    radius: int = 12,
    width: int = 2,
    top_accent: Optional[Tuple[int, int, int]] = None,
) -> None:
    overlay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    d.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=width)
    if top_accent is not None:
        x0, y0, x1, _ = box
        d.rounded_rectangle([x0 + 1, y0 + 1, x1 - 1, y0 + 7], radius=3, fill=top_accent + (235,))
    img.alpha_composite(overlay)


def draw_pill(
    img: Image.Image,
    x: int,
    y: int,
    text: str,
    bg_rgb: Tuple[int, int, int],
    border_rgb: Tuple[int, int, int],
    text_rgb: Tuple[int, int, int] = TEXT_MAIN,
    font: Optional[ImageFont.FreeTypeFont] = None,
    pad_x: int = 12,
    pad_y: int = 5,
) -> Tuple[int, int]:
    f = font or get_font(14, bold=True)
    d_tmp = ImageDraw.Draw(img)
    bb = d_tmp.textbbox((0, 0), text, font=f)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    pw, ph = tw + pad_x * 2, th + pad_y * 2 + 2
    overlay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    od = ImageDraw.Draw(overlay)
    od.rounded_rectangle([x, y, x + pw, y + ph], radius=ph // 2, fill=bg_rgb + (225,), outline=border_rgb + (235,), width=1)
    img.alpha_composite(overlay)
    d_tmp.text((x + pad_x, y + pad_y - bb[1]), text, font=f, fill=text_rgb)
    return pw, ph


def wrap_text(draw: ImageDraw.ImageDraw, text: str, font: ImageFont.FreeTypeFont, max_w: int) -> List[str]:
    """CJK-friendly character/word wrapping with line-start punctuation avoidance."""
    no_start = set("！。，、：；！？）)】》」』%.,;:!?)]")
    lines: List[str] = []
    for para in text.split("\n"):
        if not para:
            lines.append("")
            continue
        cur = ""
        for ch in para:
            test = cur + ch
            bb = draw.textbbox((0, 0), test, font=font)
            if bb[2] - bb[0] <= max_w or (ch in no_start and bb[2] - bb[0] <= max_w + 14):
                cur = test
            else:
                if cur:
                    lines.append(cur)
                cur = ch
        if cur:
            lines.append(cur)
    return lines


def draw_wrapped(
    draw: ImageDraw.ImageDraw,
    x: int,
    y: int,
    text: str,
    font: ImageFont.FreeTypeFont,
    fill: Tuple[int, int, int],
    max_w: int,
    line_gap: int = 5,
    max_lines: Optional[int] = None,
) -> int:
    lines = wrap_text(draw, text, font, max_w)
    if max_lines is not None and len(lines) > max_lines:
        lines = lines[:max_lines]
        if len(lines[-1]) > 2:
            lines[-1] = lines[-1][:-1] + "…"
    cy = y
    sample_h = draw.textbbox((0, 0), "测试Ag", font=font)[3]
    for ln in lines:
        draw.text((x, cy), ln, font=font, fill=fill)
        cy += sample_h + line_gap
    return cy


def paste_centered(canvas: Image.Image, sprite: Image.Image, cx: int, cy: int) -> None:
    x = cx - sprite.width // 2
    y = cy - sprite.height // 2
    canvas.alpha_composite(sprite, (x, y))


def draw_glow_disc(canvas: Image.Image, cx: int, cy: int, radius: int, rgb: Tuple[int, int, int], alpha: int = 90) -> None:
    glow = Image.new("RGBA", (radius * 2 + 4, radius * 2 + 4), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([2, 2, radius * 2 + 2, radius * 2 + 2], fill=rgb + (alpha,))
    glow = glow.filter(ImageFilter.GaussianBlur(radius * 0.42))
    canvas.alpha_composite(glow, (cx - radius - 2, cy - radius - 2))


def draw_arrow(
    draw: ImageDraw.ImageDraw,
    p1: Tuple[int, int],
    p2: Tuple[int, int],
    color: Tuple[int, int, int, int],
    width: int = 3,
    head_len: int = 13,
) -> None:
    draw.line([p1, p2], fill=color, width=width)
    ang = math.atan2(p2[1] - p1[1], p2[0] - p1[0])
    left = (p2[0] - head_len * math.cos(ang - 0.45), p2[1] - head_len * math.sin(ang - 0.45))
    right = (p2[0] - head_len * math.cos(ang + 0.45), p2[1] - head_len * math.sin(ang + 0.45))
    draw.polygon([p2, left, right], fill=color)


def draw_stat_bar(
    img: Image.Image,
    x: int,
    y: int,
    w: int,
    h: int,
    ratio: float,
    fill_rgb: Tuple[int, int, int],
) -> None:
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([x, y, x + w, y + h], radius=h // 2, fill=(14, 18, 30, 255), outline=(55, 68, 98, 220), width=1)
    clamped = max(0.0, min(1.0, ratio))
    if clamped > 0.001:
        fw = max(h, int(round(w * clamped)))
        d.rounded_rectangle([x + 1, y + 1, x + fw - 1, y + h - 1], radius=h // 2, fill=fill_rgb + (245,))


def draw_callout_badge(
    img: Image.Image,
    num: int,
    tx: int,
    ty: int,
    bx: int,
    by: int,
    color: Tuple[int, int, int],
) -> None:
    """Draw a glowing leader line from target (tx, ty) to numbered badge (bx, by)."""
    overlay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    od = ImageDraw.Draw(overlay)
    # Shadow line + colored line
    od.line([(tx, ty), (bx, by)], fill=(0, 0, 0, 190), width=5)
    od.line([(tx, ty), (bx, by)], fill=color + (240,), width=3)
    # Target anchor dot
    od.ellipse([tx - 6, ty - 6, tx + 6, ty + 6], fill=color + (255,), outline=(10, 12, 20, 255), width=2)
    # Badge circle
    r = 17
    od.ellipse([bx - r, by - r, bx + r, by + r], fill=(14, 18, 30, 250), outline=color + (255,), width=3)
    f = get_font(17, bold=True, style="en")
    s = str(num)
    bb = od.textbbox((0, 0), s, font=f)
    od.text((bx - (bb[2] - bb[0]) // 2, by - (bb[3] - bb[1]) // 2 - bb[1]), s, font=f, fill=color + (255,))
    img.alpha_composite(overlay)


# =====================================================================
# PLATE 01: OFFICIAL COVER BANNER
# =====================================================================
def build_01_cover_banner() -> None:
    W, H = 1600, 900
    bg_path = RAW_DIR / "ai_cover_bg.png"
    bg = fit_cover(load_rgba(bg_path), W, H, focus_y=0.45)
    canvas = bg.copy()

    # Atmospheric cinematic vignette + lower title readability gradient
    grad = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(grad)
    for y in range(H):
        if y < 130:
            a = int(155 * (1 - y / 130))
            gd.line([(0, y), (W, y)], fill=(8, 10, 18, a))
        if y > 470:
            t = (y - 470) / (H - 470)
            a = int(228 * (t ** 1.15))
            gd.line([(0, y), (W, y)], fill=(7, 10, 18, a))
    canvas.alpha_composite(grad)

    d = ImageDraw.Draw(canvas)
    # Ornate collector's manual frame
    d.rectangle([20, 20, W - 21, H - 21], outline=(242, 201, 76, 170), width=3)
    d.rectangle([28, 28, W - 29, H - 29], outline=(242, 201, 76, 85), width=1)
    for cx, cy in [(28, 28), (W - 29, 28), (28, H - 29), (W - 29, H - 29)]:
        d.polygon([(cx, cy - 10), (cx + 10, cy), (cx, cy + 10), (cx - 10, cy)], fill=(242, 201, 76, 235))

    # Top edition bar
    top_pill = "OFFICIAL PRODUCT MANUAL & COLLECTOR'S FIELD GUIDE  ·  VERSION 2.0  ·  HD-2D 3D STAGE"
    f_top = get_font(16, bold=True, style="en")
    bb = d.textbbox((0, 0), top_pill, font=f_top)
    tw = bb[2] - bb[0]
    draw_rounded_panel(
        canvas,
        (W // 2 - tw // 2 - 26, 44, W // 2 + tw // 2 + 26, 78),
        fill=(12, 16, 28, 210),
        outline=(242, 201, 76, 175),
        radius=17,
        width=1,
    )
    d = ImageDraw.Draw(canvas)
    d.text((W // 2 - tw // 2, 51), top_pill, font=f_top, fill=GOLD_BRIGHT)

    # Four Faction Crests medallion ribbon near lower-mid
    crest_y = 548
    crest_order = ["lyonar", "songhai", "abyssian", "vanar"]
    spacing = 104
    start_x = W // 2 - int(spacing * 1.5)
    d.line([(start_x - 160, crest_y), (start_x - 42, crest_y)], fill=(242, 201, 76, 130), width=2)
    d.line([(start_x + spacing * 3 + 42, crest_y), (start_x + spacing * 3 + 160, crest_y)], fill=(242, 201, 76, 130), width=2)
    for i, fac in enumerate(crest_order):
        cx = start_x + i * spacing
        rgb = FACTION_META[fac]["rgb"]
        draw_glow_disc(canvas, cx, crest_y, 34, rgb, alpha=110)
        crest = fit_contain(load_rgba(ART_DIR / "crests" / f"{fac}.png"), 58, 58)
        paste_centered(canvas, crest, cx, crest_y)

    # Main Title Typography (with crisp drop shadow)
    d = ImageDraw.Draw(canvas)
    f_en = get_font(76, bold=True, style="serif")
    en_title = "RIFT SURVIVOR"
    ebb = d.textbbox((0, 0), en_title, font=f_en)
    ew = ebb[2] - ebb[0]
    ex, ey = W // 2 - ew // 2, 594
    for ox, oy in [(0, 5), (3, 4), (-2, 4)]:
        d.text((ex + ox, ey + oy), en_title, font=f_en, fill=(0, 0, 0, 210))
    d.text((ex, ey), en_title, font=f_en, fill=GOLD_BRIGHT)

    f_cn = get_font(42, bold=True)
    cn_title = "裂  隙  幸  存  者"
    cbb = d.textbbox((0, 0), cn_title, font=f_cn)
    cw = cbb[2] - cbb[0]
    cx0, cy0 = W // 2 - cw // 2, 682
    d.text((cx0 + 2, cy0 + 3), cn_title, font=f_cn, fill=(0, 0, 0, 220))
    d.text((cx0, cy0), cn_title, font=f_cn, fill=TEXT_MAIN)

    f_sub = get_font(20, bold=False)
    sub = "真·HD-2D 3D 舞台像素法术割草  ·  产品说明书与官方典藏图鉴"
    sbb = d.textbbox((0, 0), sub, font=f_sub)
    d.text((W // 2 - (sbb[2] - sbb[0]) // 2, 742), sub, font=f_sub, fill=(214, 224, 248))

    # Bottom Spec Badges
    badges = [
        ("4 大阵营主将", FACTION_META["lyonar"]["rgb"]),
        ("12 种 5★ 神话法术", FACTION_META["songhai"]["rgb"]),
        ("18 件跨阵营联动神器", FACTION_META["abyssian"]["rgb"]),
        ("10 波主线 + 无尽双霸主", FACTION_META["vanar"]["rgb"]),
        ("Godot 4.7 Forward+", GOLD),
    ]
    f_b = get_font(15, bold=True)
    widths = []
    for txt, _ in badges:
        bb = d.textbbox((0, 0), txt, font=f_b)
        widths.append((bb[2] - bb[0]) + 28)
    total_w = sum(widths) + (len(badges) - 1) * 14
    bx = W // 2 - total_w // 2
    by = 796
    for (txt, rgb), bw in zip(badges, widths):
        draw_pill(canvas, bx, by, txt, (18, 23, 38), rgb, TEXT_MAIN, font=f_b, pad_x=14, pad_y=6)
        bx += bw + 14

    canvas.convert("RGB").save(OUT_DIR / "01_cover_banner.png", optimize=True)


# =====================================================================
# PLATE 02: LORE PROLOGUE SPREAD
# =====================================================================
def build_02_lore_prologue() -> None:
    W, H = 1600, 820
    bg = fit_cover(load_rgba(RAW_DIR / "ai_lore_spread.png"), W, H, focus_y=0.42)
    canvas = bg.copy()

    grad = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(grad)
    for y in range(110):
        a = int(190 * (1 - y / 110))
        gd.line([(0, y), (W, y)], fill=(8, 10, 18, a))
    for y in range(H - 170, H):
        t = (y - (H - 170)) / 170
        a = int(235 * (t ** 1.1))
        gd.line([(0, y), (W, y)], fill=(8, 10, 18, a))
    canvas.alpha_composite(grad)

    d = ImageDraw.Draw(canvas)
    d.rectangle([16, 16, W - 17, H - 17], outline=(242, 201, 76, 150), width=2)
    d.rectangle([23, 23, W - 24, H - 24], outline=(242, 201, 76, 65), width=1)

    d.text((48, 34), "PROLOGUE  ·  WORLD OF THE RIFT", font=get_font(15, bold=True, style="en"), fill=GOLD)
    d.text((48, 56), "四界裂隙降临，唯有执掌法则者得以存续", font=get_font(30, bold=True), fill=TEXT_MAIN)

    quote = (
        "「当圣光金殿、绯红忍庭、暗影深渊与极寒冰原在虚空交汇，远古斗技场的封印随之崩裂。"
        "四方统帅踏入裂隙核心——以双步瞬闪游走于魔潮之间，将异界法术熔炼至五星神话，以跨阵营神器改写战局法则。」"
    )
    draw_wrapped(d, 52, H - 122, quote, get_font(19, bold=False), (232, 236, 248), W - 104, line_gap=8)
    canvas.convert("RGB").save(OUT_DIR / "02_lore_prologue.png", optimize=True)


# =====================================================================
# PLATE 03: CORE GAMEPLAY LOOP INFOGRAPHIC
# =====================================================================
def build_03_core_loop() -> None:
    W, H = 1600, 740
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 01  ·  CORE GAMEPLAY LOOP",
        "核心玩法闭环：走位割草 × 波间构筑 × 神话蜕变",
        "一局 10~15 分钟高密度爽感 · 易上手、深构筑",
    )

    stages = [
        {
            "num": "01",
            "title": "主将出征",
            "en": "SELECT GENERAL",
            "color": FACTION_META["lyonar"]["rgb"],
            "icon": ART_DIR / "portraits" / "f1_hex.png",
            "bullets": [
                "4 大阵营主将任选其一",
                "自带专属初始法术与被动天赋",
                "第 1–2 波在所属主场生态开战",
                "开局 18 灵珠 + 1 号槽初始法术",
            ],
        },
        {
            "num": "02",
            "title": "竞技场割草",
            "en": "ARENA COMBAT",
            "color": FACTION_META["songhai"]["rgb"],
            "icon": ART_DIR / "icons" / "icon_f2_cobrastrike.png",
            "bullets": [
                "WASD 走位 + 全自动索敌施法",
                "双充能无敌冲刺（0.25s 无敌帧）",
                "击杀敌群拾取灵珠与升星残页",
                "抢占宝箱、圣坛、生态符阵与遗物",
            ],
        },
        {
            "num": "03",
            "title": "休整商店构筑",
            "en": "SHOP & SYNERGY",
            "color": FACTION_META["abyssian"]["rgb"],
            "icon": ART_DIR / "icons" / "artifact_f4_darkstonering.png",
            "bullets": [
                "4 格货架买法术/神器，支持单格锁定",
                "1★→3★ 同阶二合一，3★→5★ 喂卡/残页突破",
                "凑齐 2/4/6 阵营羁绊触发质变机制",
                "选购跨阵营神器打通双流派联动",
            ],
        },
        {
            "num": "04",
            "title": "霸主与无尽挑战",
            "en": "BOSS & ENDLESS",
            "color": FACTION_META["vanar"]["rgb"],
            "icon": ART_DIR / "icons" / "artifact_f6_iceshatter.png",
            "bullets": [
                "第 5 波/4 羁绊触发主将「重甲觉醒」",
                "第 5 波影刃剑圣 · 第 10 波冰原巨像",
                "第 6 波起刷新精英怪掉落升星残页",
                "通关后直入第 11+ 波无尽双 Boss 冲榜",
            ],
        },
    ]

    card_w = 342
    card_h = 415
    gap = 46
    start_x = (W - (card_w * 4 + gap * 3)) // 2
    card_y = top_y + 24

    for i, st in enumerate(stages):
        x0 = start_x + i * (card_w + gap)
        y0 = card_y
        rgb = st["color"]
        draw_rounded_panel(
            canvas,
            (x0, y0, x0 + card_w, y0 + card_h),
            fill=(20, 26, 44, 242),
            outline=rgb + (210,),
            radius=14,
            width=2,
            top_accent=rgb,
        )
        d = ImageDraw.Draw(canvas)
        # Step number badge
        draw_pill(canvas, x0 + 18, y0 + 22, f"STEP {st['num']}", (14, 18, 30), rgb, rgb, font=get_font(13, bold=True, style="en"))
        # Icon medallion
        ic_cx, ic_cy = x0 + card_w // 2, y0 + 108
        draw_glow_disc(canvas, ic_cx, ic_cy, 44, rgb, alpha=85)
        d = ImageDraw.Draw(canvas)
        d.ellipse([ic_cx - 42, ic_cy - 42, ic_cx + 42, ic_cy + 42], fill=(14, 18, 32, 245), outline=rgb + (230,), width=2)
        icon_img = load_rgba(st["icon"])
        if icon_img.width <= 64:
            icon_img = scale_pixel_art(icon_img, 56, 56)
        else:
            icon_img = fit_contain(icon_img, 62, 62)
        paste_centered(canvas, icon_img, ic_cx, ic_cy)

        d = ImageDraw.Draw(canvas)
        f_t = get_font(24, bold=True)
        bb = d.textbbox((0, 0), st["title"], font=f_t)
        d.text((x0 + (card_w - (bb[2] - bb[0])) // 2, y0 + 164), st["title"], font=f_t, fill=TEXT_MAIN)
        f_en = get_font(13, bold=True, style="en")
        ebb = d.textbbox((0, 0), st["en"], font=f_en)
        d.text((x0 + (card_w - (ebb[2] - ebb[0])) // 2, y0 + 196), st["en"], font=f_en, fill=rgb)

        d.line([(x0 + 24, y0 + 222), (x0 + card_w - 24, y0 + 222)], fill=(65, 80, 118, 160), width=1)

        by = y0 + 238
        f_bul = get_font(15, bold=False)
        for bul in st["bullets"]:
            d.ellipse([x0 + 22, by + 7, x0 + 29, by + 14], fill=rgb)
            by = draw_wrapped(d, x0 + 38, by, bul, f_bul, TEXT_SUB, card_w - 56, line_gap=4) + 8

        # Forward arrow between cards
        if i < 3:
            ax1 = x0 + card_w + 6
            ax2 = x0 + card_w + gap - 6
            ay = y0 + card_h // 2
            draw_arrow(d, (ax1, ay), (ax2, ay), GOLD + (230,), width=4, head_len=14)

    # Return Loop curved bracket from Step 03 back to Step 02 ("波次循环 × 10")
    d = ImageDraw.Draw(canvas)
    loop_y = card_y + card_h + 24
    x_s3 = start_x + 2 * (card_w + gap) + card_w // 2
    x_s2 = start_x + 1 * (card_w + gap) + card_w // 2
    d.line([(x_s3, card_y + card_h + 4), (x_s3, loop_y), (x_s2, loop_y)], fill=CYAN_GLOW + (220,), width=3)
    draw_arrow(d, (x_s2, loop_y), (x_s2, card_y + card_h + 4), CYAN_GLOW + (220,), width=3, head_len=12)
    loop_txt = "波间循环（进入下波自动回复 35% 最大生命并刷新开局圣盾）"
    f_lp = get_font(15, bold=True)
    lbb = d.textbbox((0, 0), loop_txt, font=f_lp)
    draw_rounded_panel(
        canvas,
        ((x_s2 + x_s3) // 2 - (lbb[2] - lbb[0]) // 2 - 16, loop_y - 16, (x_s2 + x_s3) // 2 + (lbb[2] - lbb[0]) // 2 + 16, loop_y + 16),
        fill=(14, 24, 42, 245),
        outline=CYAN_GLOW + (220,),
        radius=16,
        width=1,
    )
    d = ImageDraw.Draw(canvas)
    d.text(((x_s2 + x_s3) // 2 - (lbb[2] - lbb[0]) // 2, loop_y - 10), loop_txt, font=f_lp, fill=CYAN_GLOW)

    # Bottom Key Numbers Strip
    strip_y = H - 86
    draw_rounded_panel(canvas, (44, strip_y, W - 44, H - 30), fill=(16, 21, 36, 235), outline=(242, 201, 76, 130), radius=10, width=1)
    d = ImageDraw.Draw(canvas)
    kpis = [
        ("6 格法术槽", "全自动索敌释放，可叠同类羁绊"),
        ("最高 5★ 神话", "4★ 觉醒 + 5★ 终极形态质变"),
        ("125% 护盾上限", "圣盾可超额叠加，安全容错"),
        ("60% 出售返还", "含已投喂经验价值，灵活转型"),
    ]
    seg_w = (W - 88) // len(kpis)
    for idx, (k, v) in enumerate(kpis):
        kx = 44 + idx * seg_w + 20
        d.text((kx, strip_y + 8), k, font=get_font(17, bold=True), fill=GOLD)
        d.text((kx, strip_y + 31), v, font=get_font(13, bold=False), fill=TEXT_SUB)
        if idx > 0:
            d.line([(44 + idx * seg_w, strip_y + 10), (44 + idx * seg_w, H - 40)], fill=(60, 74, 108, 160), width=1)

    canvas.convert("RGB").save(OUT_DIR / "03_core_loop_infographic.png", optimize=True)


# =====================================================================
# PLATE 04: ANNOTATED BATTLE HUD SCREENSHOT
# =====================================================================
def build_04_hud_annotated() -> None:
    W, H = 1600, 1060
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 02  ·  BATTLEFIELD HUD & CONTROLS",
        "实机战斗界面（HUD）与战场交互全要素拆解",
        "基于 Godot 4.7 Forward+ 真·HD-2D 3D 舞台实机画面 · 圣光金殿第 8 波",
    )

    shot = load_rgba(RAW_DIR / "shot_02_battle_action.png")
    sw, sh = 1200, 675
    sx, sy = (W - sw) // 2, top_y + 42
    shot_resized = shot.resize((sw, sh), Image.Resampling.LANCZOS)
    canvas.alpha_composite(shot_resized, (sx, sy))

    d = ImageDraw.Draw(canvas)
    d.rectangle([sx - 2, sy - 2, sx + sw + 2, sy + sh + 2], outline=GOLD + (210,), width=2)

    def pt(nx: float, ny: float) -> Tuple[int, int]:
        return (sx + int(nx / 1600.0 * sw), sy + int(ny / 900.0 * sh))

    callouts = [
        (1, pt(185, 52), (sx - 86, sy + 52), GOLD, "主将状态栏", "六边形头像、生命值、圣盾条与当前灵珠余额"),
        (2, pt(225, 74), (sx - 86, sy + 148), CYAN_GLOW, "双充能冲刺槽", "SPACE / SHIFT 触发，2 层充能 + 0.25s 无敌帧"),
        (3, pt(800, 34), (W // 2, sy - 22), (255, 196, 98), "波次与生态顶栏", "显示当前波次、生态主题、倒计时或 Boss 血条"),
        (4, pt(1360, 50), (sx + sw + 86, sy + 64), FACTION_META["songhai"]["rgb"], "阵营羁绊指示器", "实时点亮 2 / 4 / 6 阶已激活阵营羁绊"),
        (5, pt(575, 395), (sx - 86, sy + 275), (255, 224, 110), "战场互动机关", "裂隙宝箱（必掉残页）、阵营符阵与可破坏遗物"),
        (6, pt(860, 845), (sx + sw + 86, sy + 595), FACTION_META["abyssian"]["rgb"], "底部 6 格法术槽", "全自动索敌释放，带实时冷却遮罩与星级光效"),
        (7, pt(140, 865), (sx - 86, sy + 610), SUCCESS_GREEN, "局内资产统计", "实时汇总神器数、升星残页、免费刷新券与击杀"),
    ]

    for num, target, badge, col, _, _ in callouts:
        draw_callout_badge(canvas, num, target[0], target[1], badge[0], badge[1], col)

    # Clean Legend Grid below screenshot
    leg_y = sy + sh + 24
    draw_rounded_panel(canvas, (36, leg_y, W - 36, H - 24), fill=(17, 22, 38, 242), outline=(66, 82, 124, 210), radius=12, width=1)
    cols_n = 4
    cell_w = (W - 96) // cols_n
    for idx, (num, _, _, col, title, desc) in enumerate(callouts):
        r = idx // cols_n
        c = idx % cols_n
        cx = 52 + c * cell_w
        cy = leg_y + 16 + r * 78
        d = ImageDraw.Draw(canvas)
        d.ellipse([cx, cy + 2, cx + 26, cy + 28], fill=(14, 18, 30, 255), outline=col + (255,), width=2)
        f_n = get_font(15, bold=True, style="en")
        s = str(num)
        bb = d.textbbox((0, 0), s, font=f_n)
        d.text((cx + 13 - (bb[2] - bb[0]) // 2, cy + 15 - (bb[3] - bb[1]) // 2 - bb[1]), s, font=f_n, fill=col)
        d.text((cx + 34, cy + 1), title, font=get_font(16, bold=True), fill=TEXT_MAIN)
        draw_wrapped(d, cx + 34, cy + 24, desc, get_font(13, bold=False), TEXT_SUB, cell_w - 46, line_gap=3)

    cx = 52 + 3 * cell_w
    cy = leg_y + 16 + 78
    draw_rounded_panel(canvas, (cx, cy, cx + cell_w - 10, cy + 64), fill=(26, 33, 56, 240), outline=GOLD + (180,), radius=8, width=1)
    d = ImageDraw.Draw(canvas)
    d.text((cx + 12, cy + 8), "快捷操控速查", font=get_font(15, bold=True), fill=GOLD)
    d.text((cx + 12, cy + 31), "WASD/方向键 移动 · SPACE/SHIFT 冲刺 · F11 全屏", font=get_font(13, bold=False), fill=TEXT_MAIN)

    canvas.convert("RGB").save(OUT_DIR / "04_hud_annotated.png", optimize=True)


# =====================================================================
# PLATE 05: ANNOTATED SHOP SCREENSHOT
# =====================================================================
def build_05_shop_annotated() -> None:
    W, H = 1600, 1070
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 02  ·  BETWEEN-WAVE BUILD SHOP",
        "波间休整商店详解：喂卡突破、锁定货架与羁绊预览",
        "基于 Godot 4.7 真实实机画面 · 第 8 波休整商店",
    )

    shot = load_rgba(RAW_DIR / "shot_03_shop_build.png")
    sw, sh = 1200, 675
    sx, sy = (W - sw) // 2, top_y + 42
    canvas.alpha_composite(shot.resize((sw, sh), Image.Resampling.LANCZOS), (sx, sy))
    d = ImageDraw.Draw(canvas)
    d.rectangle([sx - 2, sy - 2, sx + sw + 2, sy + sh + 2], outline=GOLD + (210,), width=2)

    def pt(nx: float, ny: float) -> Tuple[int, int]:
        return (sx + int(nx / 1600.0 * sw), sy + int(ny / 900.0 * sh))

    callouts = [
        (1, pt(1060, 42), (pt(1060, 42)[0], sy - 22), GOLD, "资产与刷新控制", "灵珠 / 升星残页余额；优先扣免费刷新券，基础刷新 6+2×波次（递增 +3）"),
        (2, pt(1460, 56), (sx + sw + 86, sy + 52), SUCCESS_GREEN, "出征下一波", "准备就绪立即开战，自动回复 35% 最大生命并刷新开局圣盾"),
        (3, pt(220, 415), (sx - 86, sy + 275), CYAN_GLOW, "智能合成/喂卡预览", "自动提示二合一升星或 3★/4★ 喂卡充能进度，支持单格「锁定」留到下波"),
        (4, pt(1320, 270), (sx + sw + 86, sy + 245), FACTION_META["abyssian"]["rgb"], "史诗跨阵营神器", "3/4 号货架高概率刷新被动神器，直接打通双阵营联动机制"),
        (5, pt(235, 625), (sx - 86, sy + 495), MYTHIC_COLOR, "6 格法术与残页突破", "显示 3★→4★(4充能) / 4★→5★(6充能) 进度条，点「残页+1」定向突破或出售返 60%"),
        (6, pt(1180, 650), (sx + sw + 86, sy + 505), FACTION_META["lyonar"]["rgb"], "阵营羁绊总览面板", "实时展示四大阵营 2 / 4 / 6 阶质变条款与当前点亮状态"),
    ]

    for num, target, badge, col, _, _ in callouts:
        draw_callout_badge(canvas, num, target[0], target[1], badge[0], badge[1], col)

    leg_y = sy + sh + 24
    draw_rounded_panel(canvas, (36, leg_y, W - 36, H - 24), fill=(17, 22, 38, 242), outline=(66, 82, 124, 210), radius=12, width=1)
    cols_n = 3
    cell_w = (W - 96) // cols_n
    for idx, (num, _, _, col, title, desc) in enumerate(callouts):
        r = idx // cols_n
        c = idx % cols_n
        cx = 52 + c * cell_w
        cy = leg_y + 16 + r * 82
        d = ImageDraw.Draw(canvas)
        d.ellipse([cx, cy + 2, cx + 26, cy + 28], fill=(14, 18, 30, 255), outline=col + (255,), width=2)
        f_n = get_font(15, bold=True, style="en")
        s = str(num)
        bb = d.textbbox((0, 0), s, font=f_n)
        d.text((cx + 13 - (bb[2] - bb[0]) // 2, cy + 15 - (bb[3] - bb[1]) // 2 - bb[1]), s, font=f_n, fill=col)
        d.text((cx + 34, cy + 1), title, font=get_font(16, bold=True), fill=TEXT_MAIN)
        draw_wrapped(d, cx + 34, cy + 24, desc, get_font(13, bold=False), TEXT_SUB, cell_w - 48, line_gap=3)

    canvas.convert("RGB").save(OUT_DIR / "05_shop_annotated.png", optimize=True)


# =====================================================================
# PLATE 06: FOUR GENERALS COLLECTOR'S ROSTER (2x2)
# =====================================================================
def build_06_heroes_roster() -> None:
    heroes = load_json("heroes.json")
    spells_by_id = {s["id"]: s for s in load_json("spells.json")}

    W, H = 1600, 1260
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 03  ·  PLAYABLE GENERALS",
        "四大阵营主将典藏档案（含第 5 波 / 4 羁绊「重甲觉醒」双形态）",
        "初始属性 · 专属被动 · 初始法术 · 像素形态进化对照",
    )

    pad_x, gap_x, gap_y = 42, 28, 28
    card_w = (W - pad_x * 2 - gap_x) // 2
    card_h = 526

    for idx, h in enumerate(heroes):
        col_i = idx % 2
        row_i = idx // 2
        x0 = pad_x + col_i * (card_w + gap_x)
        y0 = top_y + 18 + row_i * (card_h + gap_y)
        fac = h["faction"]
        fmeta = FACTION_META[fac]
        rgb = fmeta["rgb"]

        draw_rounded_panel(
            canvas,
            (x0, y0, x0 + card_w, y0 + card_h),
            fill=(19, 25, 42, 245),
            outline=rgb + (220,),
            radius=16,
            width=2,
            top_accent=rgb,
        )

        # Left portrait panel
        px0, py0, pw, ph = x0 + 20, y0 + 22, 250, 290
        draw_rounded_panel(canvas, (px0, py0, px0 + pw, py0 + ph), fill=(12, 16, 28, 255), outline=rgb + (130,), radius=12, width=1)
        portrait = fit_cover(load_rgba(res_to_path(h["portrait"])), pw - 6, ph - 6, focus_y=0.25)
        canvas.alpha_composite(portrait, (px0 + 3, py0 + 3))
        # Crest badge on top-right of portrait
        crest = fit_contain(load_rgba(res_to_path(h["crest"])), 54, 54)
        draw_glow_disc(canvas, px0 + pw - 32, py0 + 32, 28, rgb, alpha=110)
        paste_centered(canvas, crest, px0 + pw - 32, py0 + 32)

        # Dual Pixel Sprite Evolution Box below portrait!
        ev_y = py0 + ph + 14
        ev_h = card_h - (ev_y - y0) - 18
        draw_rounded_panel(canvas, (px0, ev_y, px0 + pw, ev_y + ev_h), fill=(13, 17, 30, 245), outline=(66, 80, 118, 200), radius=10, width=1)
        d = ImageDraw.Draw(canvas)
        d.text((px0 + 12, ev_y + 8), "形态演变（初始 → 重甲觉醒）", font=get_font(13, bold=True), fill=GOLD)

        t1_spr = scale_pixel_art(extract_unit_frame(h["unit_id"], "idle", 0), 96, 118)
        t2_spr = scale_pixel_art(extract_unit_frame(h["tier2_unit_id"], "idle", 0), 104, 126)
        draw_glow_disc(canvas, px0 + 62, ev_y + 104, 34, rgb, alpha=60)
        draw_glow_disc(canvas, px0 + 188, ev_y + 100, 42, GOLD, alpha=85)
        paste_centered(canvas, t1_spr, px0 + 62, ev_y + 104)
        paste_centered(canvas, t2_spr, px0 + 188, ev_y + 100)
        d = ImageDraw.Draw(canvas)
        draw_arrow(d, (px0 + 108, ev_y + 104), (px0 + 138, ev_y + 104), GOLD + (235,), width=3, head_len=10)
        d.text((px0 + 36, ev_y + ev_h - 24), "初始主将", font=get_font(12, bold=False), fill=TEXT_MUTED)
        d.text((px0 + 150, ev_y + ev_h - 24), "★ 重甲觉醒", font=get_font(12, bold=True), fill=GOLD)

        # Right Details Column
        rx = px0 + pw + 22
        rw = x0 + card_w - rx - 20
        d = ImageDraw.Draw(canvas)
        draw_pill(canvas, rx, y0 + 22, f"{fmeta['name']}  ·  {fmeta['en']}", (14, 18, 30), rgb, rgb, font=get_font(13, bold=True))
        draw_pill(canvas, rx + 215, y0 + 22, f"主场：{fmeta['biome']}", (18, 24, 40), (80, 96, 134), TEXT_SUB, font=get_font(13, bold=False))

        d = ImageDraw.Draw(canvas)
        d.text((rx, y0 + 58), h["name"], font=get_font(28, bold=True), fill=TEXT_MAIN)

        # Stat Bars
        stats_cfg = [
            ("最大生命", f"{h['max_hp']}", h["max_hp"] / 140.0, (235, 87, 102)),
            ("移动速度", f"{h['move_speed']}", h["move_speed"] / 360.0, (86, 204, 242)),
            ("冲刺充能", f"{h['dash_cooldown']:.2f}s ×2", max(0.25, 1.5 - h["dash_cooldown"]), (112, 232, 178)),
            ("基础暴击", f"{int(round(h['crit_chance'] * 100))}%", h["crit_chance"] / 0.22, (242, 201, 76)),
            ("开局圣盾", f"{h['start_shield']}" if h["start_shield"] > 0 else "0", h["start_shield"] / 25.0, (255, 214, 102)),
        ]
        sy = y0 + 106
        f_sl = get_font(14, bold=True)
        f_sv = get_font(14, bold=True, style="mono")
        for label, val, ratio, scol in stats_cfg:
            d.text((rx, sy), label, font=f_sl, fill=TEXT_SUB)
            draw_stat_bar(canvas, rx + 76, sy + 4, rw - 166, 13, ratio, scol)
            d = ImageDraw.Draw(canvas)
            vbb = d.textbbox((0, 0), val, font=f_sv)
            d.text((rx + rw - (vbb[2] - vbb[0]), sy + 1), val, font=f_sv, fill=TEXT_MAIN)
            sy += 34

        # Passive Box
        pbox_y = sy + 8
        draw_rounded_panel(canvas, (rx, pbox_y, rx + rw, pbox_y + 92), fill=(14, 19, 34, 235), outline=rgb + (140,), radius=10, width=1)
        d = ImageDraw.Draw(canvas)
        d.text((rx + 14, pbox_y + 10), "主将专属被动天赋", font=get_font(14, bold=True), fill=rgb)
        draw_wrapped(d, rx + 14, pbox_y + 34, h["passive_desc"], get_font(15, bold=False), TEXT_MAIN, rw - 28, line_gap=5)

        # Starting Spell Card
        sp = spells_by_id[h["start_spell"]]
        sbox_y = pbox_y + 106
        sbox_h = y0 + card_h - sbox_y - 18
        draw_rounded_panel(canvas, (rx, sbox_y, rx + rw, sbox_y + sbox_h), fill=(16, 22, 38, 240), outline=(80, 96, 138, 200), radius=10, width=1)
        sp_ic = scale_pixel_art(load_rgba(res_to_path(sp["icon"])), 64, 64)
        draw_rounded_panel(canvas, (rx + 14, sbox_y + 18, rx + 86, sbox_y + 90), fill=(10, 14, 24, 255), outline=rgb + (210,), radius=8, width=2)
        paste_centered(canvas, sp_ic, rx + 50, sbox_y + 54)
        d = ImageDraw.Draw(canvas)
        d.text((rx + 100, sbox_y + 14), f"初始法术 · {sp['name']}", font=get_font(17, bold=True), fill=GOLD_BRIGHT)
        draw_wrapped(d, rx + 100, sbox_y + 42, sp["desc"], get_font(14, bold=False), TEXT_SUB, rw - 114, line_gap=4, max_lines=3)

    canvas.convert("RGB").save(OUT_DIR / "06_heroes_roster.png", optimize=True)


# =====================================================================
# PLATE 07: SYNERGIES (2/4/6) & 1★-5★ ASCENSION LADDER
# =====================================================================
def build_07_synergy_and_ascension() -> None:
    synergies = load_json("synergies.json")
    W, H = 1600, 1080
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 04  ·  SYNERGY & 5-STAR MYTHIC ASCENSION",
        "四大阵营羁绊（2 / 4 / 6 阶质变）与 1★–5★ 神话升星阶梯",
        "6 格法术槽自由混搭：纯阵营 6 阶封神，或 4+2 / 2+2+2 跨阵营共振",
    )

    # TOP HALF: 4 Faction Synergy Columns
    pad_x, gap_x = 40, 20
    col_w = (W - pad_x * 2 - gap_x * 3) // 4
    col_h = 468
    sy_y = top_y + 16
    order = ["lyonar", "songhai", "abyssian", "vanar"]

    for i, fac in enumerate(order):
        x0 = pad_x + i * (col_w + gap_x)
        sdata = synergies[fac]
        fmeta = FACTION_META[fac]
        rgb = fmeta["rgb"]

        draw_rounded_panel(
            canvas,
            (x0, sy_y, x0 + col_w, sy_y + col_h),
            fill=(19, 25, 42, 242),
            outline=rgb + (215,),
            radius=14,
            width=2,
            top_accent=rgb,
        )
        crest = fit_contain(load_rgba(ART_DIR / "crests" / f"{fac}.png"), 54, 54)
        draw_glow_disc(canvas, x0 + 42, sy_y + 48, 28, rgb, alpha=95)
        paste_centered(canvas, crest, x0 + 42, sy_y + 48)
        d = ImageDraw.Draw(canvas)
        d.text((x0 + 78, sy_y + 24), f"{sdata['name']}羁绊", font=get_font(23, bold=True), fill=TEXT_MAIN)
        d.text((x0 + 78, sy_y + 54), fmeta["en"], font=get_font(13, bold=True, style="en"), fill=rgb)

        ty = sy_y + 92
        for t in sdata["tiers"]:
            cnt = t["count"]
            box_h = 112
            tier_bg = (24, 31, 52, 240) if cnt < 6 else (34, 28, 56, 245)
            tier_bd = rgb + (135 if cnt < 6 else 240,)
            draw_rounded_panel(canvas, (x0 + 14, ty, x0 + col_w - 14, ty + box_h), fill=tier_bg, outline=tier_bd, radius=10, width=1 if cnt < 6 else 2)
            draw_pill(canvas, x0 + 24, ty + 10, f"★ {cnt} 阶", (12, 16, 28), rgb, rgb if cnt < 6 else GOLD_BRIGHT, font=get_font(13, bold=True))
            d = ImageDraw.Draw(canvas)
            d.text((x0 + 96, ty + 12), t["title"], font=get_font(16, bold=True), fill=GOLD_BRIGHT if cnt == 6 else TEXT_MAIN)
            draw_wrapped(d, x0 + 24, ty + 42, t["desc"], get_font(14, bold=False), TEXT_SUB, col_w - 48, line_gap=4)
            ty += box_h + 10

    # BOTTOM HALF: 1★ -> 5★ Ascension Ladder
    lad_y = sy_y + col_h + 24
    lad_h = H - lad_y - 30
    draw_rounded_panel(canvas, (40, lad_y, W - 40, lad_y + lad_h), fill=(16, 21, 36, 242), outline=GOLD + (185,), radius=14, width=2)
    d = ImageDraw.Draw(canvas)
    d.text((64, lad_y + 18), "法术 1★ → 5★ 阶梯合成与飞升机制（满 6 槽也能无缝突破！）", font=get_font(22, bold=True), fill=GOLD_BRIGHT)
    d.text((64, lad_y + 48), "商店仅售 1★ / 2★ 法术卡，3★ 以上全靠构筑经营与局内升星残页突破达成", font=get_font(14, bold=False), fill=TEXT_SUB)

    tiers_info = [
        ("★ 1 星", "基础形态", "16–20 灵珠", "商店购买入槽\n同阶两张自动合并", (156, 174, 206)),
        ("★★ 2 星", "进阶强化", "1★ + 1★ 合并", "数值大幅跃升\n喂 3★/4★ 卡提供 +2 充能", (92, 196, 255)),
        ("★★★ 3 星", "核心成型", "2★ + 2★ 合并", "开启「充能槽」\n支持喂同名卡或升星残页", (187, 107, 217)),
        ("★★★★ 4 星", "【觉醒形态】", "需 4 点充能", "触发质变觉醒机制\n齐射/二段爆破/满层冰封", GOLD),
        ("★★★★★ 5 星", "【神话终极】", "需 6 点充能", "全屏天罚/吞噬黑洞/地裂\n终结无尽波次的绝对核心", MYTHIC_COLOR),
    ]

    sw = 262
    sgap = 40
    sx0 = (W - (sw * 5 + sgap * 4)) // 2
    sy0 = lad_y + 84
    sh = 198
    for idx, (star, role, req, desc, col) in enumerate(tiers_info):
        bx = sx0 + idx * (sw + sgap)
        draw_rounded_panel(canvas, (bx, sy0, bx + sw, sy0 + sh), fill=(22, 28, 48, 245), outline=col + (235,), radius=12, width=2, top_accent=col)
        d = ImageDraw.Draw(canvas)
        d.text((bx + 16, sy0 + 18), star, font=get_font(20, bold=True), fill=col)
        d.text((bx + 16, sy0 + 48), role, font=get_font(16, bold=True), fill=TEXT_MAIN)
        draw_pill(canvas, bx + 16, sy0 + 78, req, (12, 16, 28), col, col, font=get_font(13, bold=True))
        d = ImageDraw.Draw(canvas)
        draw_wrapped(d, bx + 16, sy0 + 114, desc, get_font(14, bold=False), TEXT_SUB, sw - 32, line_gap=5)
        if idx < 4:
            draw_arrow(d, (bx + sw + 5, sy0 + sh // 2), (bx + sw + sgap - 5, sy0 + sh // 2), GOLD + (225,), width=3, head_len=11)

    # Ascension Shard Sources Strip at bottom
    sh_y = sy0 + sh + 22
    draw_rounded_panel(canvas, (64, sh_y, W - 64, lad_y + lad_h - 16), fill=(26, 20, 44, 235), outline=MYTHIC_COLOR + (185,), radius=10, width=1)
    d = ImageDraw.Draw(canvas)
    d.text((84, sh_y + 12), "★「升星残页」四大获取途径（每枚定向为任意 3★/4★ 法术 +1 充能）：", font=get_font(15, bold=True), fill=MYTHIC_COLOR)
    sources = [
        ("裂隙宝箱", "开启必得 +1"),
        ("可破坏遗物", "击碎 12% 概率 +1"),
        ("精英魔物（6波+）", "击杀 65% 概率 +1"),
        ("霸主 Boss", "击杀必掉 +2"),
    ]
    px = 84
    for title, val in sources:
        pw, _ = draw_pill(canvas, px, sh_y + 42, f"{title}：{val}", (18, 16, 34), MYTHIC_COLOR, TEXT_MAIN, font=get_font(14, bold=True), pad_x=14, pad_y=6)
        px += pw + 18

    canvas.convert("RGB").save(OUT_DIR / "07_synergy_and_ascension.png", optimize=True)


# =====================================================================
# PLATE 08: 12 SPELLS GRIMOIRE WALL
# =====================================================================
def build_08_spells_grimoire() -> None:
    spells = load_json("spells.json")
    W, H = 1600, 1460
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 05  ·  GRIMOIRE OF 12 SPELLS",
        "十二大自动法术全图鉴（按阵营分组 · 含 4★ 觉醒与 5★ 神话质变）",
        "每项列出 1★ → 5★ 伤害/冷却成长区间与高星质变机制",
    )

    by_fac: Dict[str, List[Dict[str, Any]]] = {"lyonar": [], "songhai": [], "abyssian": [], "vanar": []}
    for sp in spells:
        by_fac[sp["faction"]].append(sp)

    pad_x = 38
    row_h = 304
    row_gap = 18
    card_gap = 18
    card_w = (W - pad_x * 2 - card_gap * 2) // 3

    for r_idx, fac in enumerate(["lyonar", "songhai", "abyssian", "vanar"]):
        fmeta = FACTION_META[fac]
        rgb = fmeta["rgb"]
        ry = top_y + 16 + r_idx * (row_h + row_gap)

        # Faction header bar
        draw_rounded_panel(canvas, (pad_x, ry, W - pad_x, ry + 36), fill=(22, 27, 44, 235), outline=rgb + (180,), radius=8, width=1)
        crest = fit_contain(load_rgba(ART_DIR / "crests" / f"{fac}.png"), 28, 28)
        paste_centered(canvas, crest, pad_x + 22, ry + 18)
        d = ImageDraw.Draw(canvas)
        d.text((pad_x + 44, ry + 7), f"{fmeta['name']}  ·  {fmeta['en']} SPELLS", font=get_font(17, bold=True), fill=rgb)

        cy = ry + 44
        ch = row_h - 44
        for c_idx, sp in enumerate(by_fac[fac]):
            cx = pad_x + c_idx * (card_w + card_gap)
            draw_rounded_panel(canvas, (cx, cy, cx + card_w, cy + ch), fill=(18, 24, 40, 245), outline=rgb + (175,), radius=12, width=2, top_accent=rgb)

            # Spell Icon
            ic = scale_pixel_art(load_rgba(res_to_path(sp["icon"])), 58, 58)
            draw_rounded_panel(canvas, (cx + 14, cy + 16, cx + 80, cy + 82), fill=(10, 14, 24, 255), outline=rgb + (210,), radius=8, width=2)
            paste_centered(canvas, ic, cx + 47, cy + 49)

            d = ImageDraw.Draw(canvas)
            d.text((cx + 92, cy + 14), sp["name"], font=get_font(20, bold=True), fill=TEXT_MAIN)
            pat_txt = PATTERN_CN.get(sp["pattern"], sp["pattern"])
            draw_pill(canvas, cx + 92, cy + 44, pat_txt, (14, 18, 30), rgb, rgb, font=get_font(12, bold=True), pad_x=9, pad_y=3)

            t1 = sp["tiers"][0]
            t5 = sp["tiers"][-1]
            stat_txt = f"伤 {t1['damage']}→{t5['damage']}  |  冷 {t1['cooldown']:.2f}→{t5['cooldown']:.2f}s"
            d = ImageDraw.Draw(canvas)
            d.text((cx + 182, cy + 47), stat_txt, font=get_font(13, bold=True), fill=GOLD_BRIGHT)

            # Base desc
            by = draw_wrapped(d, cx + 16, cy + 90, sp["desc"], get_font(14, bold=False), TEXT_SUB, card_w - 32, line_gap=3, max_lines=2)
            # 4★ Awakening box
            aw_y = max(by + 4, cy + 136)
            aw_txt = sp["awakening_desc"].replace("【★★★★ 觉醒】", "★★★★ 觉醒：")
            by2 = draw_wrapped(d, cx + 16, aw_y, aw_txt, get_font(13, bold=True), AWAKEN_COLOR, card_w - 32, line_gap=3, max_lines=2)
            # 5★ Mythic box
            my_y = max(by2 + 5, cy + 188)
            my_txt = sp["mythic_desc"].replace("【★★★★★ 神话】", "★★★★★ 神话：")
            draw_wrapped(d, cx + 16, my_y, my_txt, get_font(13, bold=True), MYTHIC_COLOR, card_w - 32, line_gap=3, max_lines=3)

    canvas.convert("RGB").save(OUT_DIR / "08_spells_grimoire.png", optimize=True)


# =====================================================================
# PLATE 09: CROSS-FACTION SYNERGY WEB & 18 ARTIFACTS WALL
# =====================================================================
def build_09_artifacts_web() -> None:
    artifacts = load_json("artifacts.json")
    arts_by_id = {a["id"]: a for a in artifacts}

    W, H = 1600, 1340
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 06  ·  CROSS-FACTION ARTIFACT WEB",
        "六大跨阵营联动神器关系网 × 十二件策略与成长遗物全图鉴",
        "6 件跨阵营神器贯通五大双阵营路线，打破单阵营构筑边界",
    )

    # TOP SECTION: Cross-Faction Constellation Web
    web_y = top_y + 14
    web_h = 560
    draw_rounded_panel(canvas, (38, web_y, W - 38, web_y + web_h), fill=(15, 20, 34, 242), outline=GOLD + (170,), radius=14, width=2)
    d = ImageDraw.Draw(canvas)
    d.text((60, web_y + 14), "6 大跨阵营规则改写神器关系网（忍术×暗影双史诗联动，其余四条跨界引擎各具流派）", font=get_font(19, bold=True), fill=GOLD_BRIGHT)

    # Four Faction Nodes in wide rectangle corners
    nodes = {
        "lyonar": (255, web_y + 150),
        "songhai": (1325, web_y + 150),
        "vanar": (255, web_y + 448),
        "abyssian": (1325, web_y + 448),
    }

    # 6 Cross-Faction Artifact Edges
    edges = [
        ("lyonar", "songhai", "sun_crit_prism", (790, web_y + 124), "暴击即回 +2 圣盾"),
        ("vanar", "abyssian", "frost_corpse_box", (790, web_y + 474), "冻结击杀必触发暗影尸爆"),
        ("lyonar", "vanar", "frost_aegis_plate", (255, web_y + 300), "持盾每秒散发寒气叠霜寒"),
        ("songhai", "abyssian", "shadow_step_ring", (1325, web_y + 262), "冲刺沿途生成 3 块暗影地砖"),
        ("songhai", "abyssian", "crimson_crit_mask", (1325, web_y + 340), "暗影地砖可暴击并触发减 CD"),
        ("songhai", "vanar", "frost_blade_dance", (790, web_y + 300), "放冰霜法术追加 2 枚炽焰飞镖"),
    ]
    # Note: let's check actual pairs in data/artifacts.json!
    # 1. shadow_step_ring: 忍术 × 暗影 (songhai - abyssian)
    # 2. crimson_crit_mask: 暗影 × 忍术 (songhai - abyssian)
    # 3. frost_corpse_box: 冰霜 × 暗影 (vanar - abyssian)
    # 4. frost_aegis_plate: 圣光 × 冰霜 (lyonar - vanar)
    # 5. sun_crit_prism: 忍术 × 圣光 (songhai - lyonar)
    # 6. frost_blade_dance: 冰霜 × 忍术 (vanar - songhai)
    # Notice: 圣光×暗影 has no dedicated artifact while 忍术×暗影 has TWO epic ones (shadow_step_ring + crimson_crit_mask)!
    # Showing the EXACT connections from data/artifacts.json is 100% truthful!

    # Draw connecting lines first
    d = ImageDraw.Draw(canvas)
    drawn_pairs = set()
    for a, b, aid, center, _ in edges:
        pair = tuple(sorted([a, b]))
        if pair in drawn_pairs:
            continue
        drawn_pairs.add(pair)
        p1, p2 = nodes[a], nodes[b]
        c1, c2 = FACTION_META[a]["rgb"], FACTION_META[b]["rgb"]
        mid_col = ((c1[0] + c2[0]) // 2, (c1[1] + c2[1]) // 2, (c1[2] + c2[2]) // 2)
        d.line([p1, p2], fill=mid_col + (165,), width=4)

    # Draw 4 Faction Medallion Nodes
    for fac, (nx, ny) in nodes.items():
        rgb = FACTION_META[fac]["rgb"]
        draw_glow_disc(canvas, nx, ny, 62, rgb, alpha=110)
        d = ImageDraw.Draw(canvas)
        d.ellipse([nx - 52, ny - 52, nx + 52, ny + 52], fill=(14, 18, 32, 250), outline=rgb + (245,), width=3)
        crest = fit_contain(load_rgba(ART_DIR / "crests" / f"{fac}.png"), 76, 76)
        paste_centered(canvas, crest, nx, ny - 4)
        lbl = FACTION_META[fac]["short"]
        draw_pill(canvas, nx - 28, ny + 36, lbl, (12, 16, 28), rgb, rgb, font=get_font(14, bold=True), pad_x=12, pad_y=3)

    # Draw the 6 Cross-Faction Artifact Callout Cards along their edges
    for a, b, aid, (cx, cy), short_fx in edges:
        art = arts_by_id[aid]
        rmeta = RARITY_META[art["rarity"]]
        col = rmeta["rgb"]
        bw, bh = 370, 70
        x0, y0 = cx - bw // 2, cy - bh // 2
        draw_rounded_panel(canvas, (x0, y0, x0 + bw, y0 + bh), fill=(20, 25, 44, 248), outline=col + (240,), radius=11, width=2)
        ic = scale_pixel_art(load_rgba(res_to_path(art["icon"])), 48, 48)
        draw_rounded_panel(canvas, (x0 + 10, y0 + 11, x0 + 60, y0 + 61), fill=(10, 14, 24, 255), outline=col + (200,), radius=7, width=1)
        paste_centered(canvas, ic, x0 + 35, y0 + 36)
        d = ImageDraw.Draw(canvas)
        pair_tag = f"{FACTION_META[a]['short']}×{FACTION_META[b]['short']}"
        d.text((x0 + 70, y0 + 10), f"{art['name']}", font=get_font(16, bold=True), fill=TEXT_MAIN)
        draw_pill(canvas, x0 + bw - 146, y0 + 8, f"{pair_tag} · {art['cost']}珠", (14, 18, 30), col, col, font=get_font(11, bold=True), pad_x=8, pad_y=2)
        d = ImageDraw.Draw(canvas)
        d.text((x0 + 70, y0 + 37), short_fx, font=get_font(14, bold=False), fill=GOLD_BRIGHT if art["rarity"] == "epic" else TEXT_SUB)

    # BOTTOM SECTION: Remaining 12 Strategic & Stat Artifacts (3 cols × 4 rows)
    rem_ids = [
        "soul_furnace", "overload_grimoire", "refract_spear", "greed_banner",
        "arclyte_regalia", "phalanx_shield", "cyclone_mask", "gorehorn_mark",
        "ghost_azalea", "snow_piercer", "magnet_talisman", "swift_seal",
    ]
    grid_y = web_y + web_h + 22
    d = ImageDraw.Draw(canvas)
    d.text((44, grid_y), "策略特化与成长神器图鉴（12 件 · 含风险回报与通用核心面板）", font=get_font(20, bold=True), fill=TEXT_MAIN)

    cols = 3
    gap_x, gap_y = 18, 14
    cw = (W - 76 - gap_x * (cols - 1)) // cols
    ch = 114
    gy0 = grid_y + 36
    for idx, aid in enumerate(rem_ids):
        art = arts_by_id[aid]
        rmeta = RARITY_META[art["rarity"]]
        col = rmeta["rgb"]
        c = idx % cols
        r = idx // cols
        x0 = 38 + c * (cw + gap_x)
        y0 = gy0 + r * (ch + gap_y)

        draw_rounded_panel(canvas, (x0, y0, x0 + cw, y0 + ch), fill=(19, 24, 42, 242), outline=col + (180,), radius=11, width=2)
        ic = scale_pixel_art(load_rgba(res_to_path(art["icon"])), 58, 58)
        draw_rounded_panel(canvas, (x0 + 14, y0 + 20, x0 + 82, y0 + 88), fill=(10, 14, 24, 255), outline=col + (210,), radius=8, width=2)
        paste_centered(canvas, ic, x0 + 48, y0 + 54)
        d = ImageDraw.Draw(canvas)
        d.text((x0 + 96, y0 + 14), art["name"], font=get_font(18, bold=True), fill=TEXT_MAIN)
        draw_pill(canvas, x0 + cw - 116, y0 + 13, f"{rmeta['label']} · {art['cost']}珠", (14, 18, 30), col, col, font=get_font(12, bold=True), pad_x=9, pad_y=3)
        d = ImageDraw.Draw(canvas)
        draw_wrapped(d, x0 + 96, y0 + 47, art["desc"], get_font(14, bold=False), TEXT_SUB, cw - 112, line_gap=4, max_lines=2)

    canvas.convert("RGB").save(OUT_DIR / "09_artifacts_synergy_web.png", optimize=True)


# =====================================================================
# PLATE 10: 4 BIOMES, INTERACTABLES & DESTRUCTIBLES
# =====================================================================
def build_10_arena_biomes() -> None:
    W, H = 1600, 1140
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 07  ·  3D ARENA BIOMES & FIELD MECHANICS",
        "四大 3D 生态神殿巨构 × 战场互动机关与可破坏遗物",
        "58×36 辽阔 3D 透视斗技场（3712×2304）· 四大生态实景截取 + 机关收益速查",
    )

    biomes = [
        {
            "fac": "lyonar",
            "title": "圣光金殿 · 云巅大圣堂 × 圣盾符阵",
            "wave": "阿杰恩主场 · 第 8–9 波",
            "shot": RAW_DIR / "shot_07_vista_lyonar.png",
            "prop_name": "圣光金瓮",
            "rune_desc": "哥特玫瑰彩窗与 48m 圣剑巨构；充能 0.6s 获 +28 圣盾并释放 280px 圣光震退波",
        },
        {
            "fac": "songhai",
            "title": "绯红忍庭 · 血月鸟居圣域 × 影刃符阵",
            "wave": "凯莱奥斯主场 · 第 5 波 Boss",
            "shot": RAW_DIR / "shot_08_vista_songhai.png",
            "prop_name": "绯红灯笼坛",
            "rune_desc": "三重朱红鸟居、绯红巨樱与河灯；充能 0.6s 获 8s 暴击 +25%、爆伤 +35%、移速 +15%",
        },
        {
            "fac": "abyssian",
            "title": "暗影深渊 · 锁链裂隙祭坛 × 噬影符阵",
            "wave": "莉莉丝主场 · 第 6–7 波",
            "shot": RAW_DIR / "shot_09_vista_abyssian.png",
            "prop_name": "裂隙暗晶",
            "rune_desc": "断裂黑曜巨门与悬链浮空巨碑；充能 0.6s 铺 4 块暗影地砖 + 8s 击杀回血（每次 +3）",
        },
        {
            "fac": "vanar",
            "title": "极寒冰原 · 极光冻渊要塞 × 凛冬符阵",
            "wave": "菲丝主场 · 第 10 波终战",
            "shot": RAW_DIR / "shot_10_vista_vanar.png",
            "prop_name": "极寒冰簇",
            "rune_desc": "三重无缝冰川肋骨穹拱与极光苍穹；充能 0.6s 引发 360px 极寒新星直接满层瞬冻",
        },
    ]

    pad_x, gap_x, gap_y = 40, 24, 20
    bw = (W - pad_x * 2 - gap_x) // 2
    bh = 312
    for idx, b in enumerate(biomes):
        c = idx % 2
        r = idx // 2
        x0 = pad_x + c * (bw + gap_x)
        y0 = top_y + 14 + r * (bh + gap_y)
        fac = b["fac"]
        rgb = FACTION_META[fac]["rgb"]

        draw_rounded_panel(canvas, (x0, y0, x0 + bw, y0 + bh), fill=(18, 24, 40, 245), outline=rgb + (210,), radius=14, width=2)

        # Crop rich architectural + arena slice of real 3D Godot vista (favor north monuments + hero)
        raw = load_rgba(b["shot"])
        crop = raw.crop((80, 96, 1520, 660))
        thumb = fit_cover(crop, bw - 16, 198, focus_y=0.14)
        canvas.alpha_composite(thumb, (x0 + 8, y0 + 8))

        # Overlay top-left crest + wave tag on thumbnail
        draw_pill(canvas, x0 + 18, y0 + 18, b["wave"], (10, 14, 24), rgb, TEXT_MAIN, font=get_font(12, bold=True))
        crest = fit_contain(load_rgba(ART_DIR / "crests" / f"{fac}.png"), 44, 44)
        paste_centered(canvas, crest, x0 + bw - 34, y0 + 34)

        # Destructible prop badge on bottom-right of thumbnail
        prop_img = scale_pixel_art(load_rgba(ART_DIR / "arena" / f"destructible_{fac}.png"), 48, 48)
        draw_rounded_panel(canvas, (x0 + bw - 168, y0 + 148, x0 + bw - 16, y0 + 198), fill=(12, 16, 28, 225), outline=rgb + (185,), radius=8, width=1)
        paste_centered(canvas, prop_img, x0 + bw - 140, y0 + 173)
        d = ImageDraw.Draw(canvas)
        d.text((x0 + bw - 114, y0 + 155), "可破坏遗物", font=get_font(11, bold=False), fill=TEXT_MUTED)
        d.text((x0 + bw - 114, y0 + 172), b["prop_name"], font=get_font(13, bold=True), fill=rgb)

        # Bottom text info strip
        d.text((x0 + 18, y0 + 218), b["title"], font=get_font(19, bold=True), fill=rgb)
        draw_wrapped(d, x0 + 18, y0 + 248, b["rune_desc"], get_font(14, bold=False), TEXT_SUB, bw - 36, line_gap=4)

    # BOTTOM SECTION: 3 Universal Interactables + Destructible Drop Odds Bar
    bot_y = top_y + 14 + bh * 2 + gap_y + 18
    bot_h = H - bot_y - 26
    draw_rounded_panel(canvas, (40, bot_y, W - 40, bot_y + bot_h), fill=(16, 21, 36, 242), outline=GOLD + (170,), radius=14, width=2)
    d = ImageDraw.Draw(canvas)
    d.text((62, bot_y + 14), "通用战场互动点（每波沿 8 处建筑仪式地标刷出 3 处，屏外自动弹出距离雷达箭头） & 可破坏遗物掉落分布", font=get_font(17, bold=True), fill=GOLD_BRIGHT)

    chest_spr = scale_pixel_art(extract_unit_frame("item_treasurechest", "idle", 0), 64, 64)
    mana_base = scale_pixel_art(extract_unit_frame("tile_mana", "idle", 0), 56, 56)

    def tint_sprite(spr: Image.Image, rgb: Tuple[int, int, int]) -> Image.Image:
        out = spr.copy()
        px = out.load()
        for yy in range(out.height):
            for xx in range(out.width):
                r, g, b, a = px[xx, yy]
                if a > 0:
                    nr = min(255, int(r * (rgb[0] / 255.0 * 0.65 + 0.45)))
                    ng = min(255, int(g * (rgb[1] / 255.0 * 0.65 + 0.45)))
                    nb = min(255, int(b * (rgb[2] / 255.0 * 0.65 + 0.45)))
                    px[xx, yy] = (nr, ng, nb, a)
        return out

    heal_spr = tint_sprite(mana_base, SUCCESS_GREEN)
    frenzy_spr = tint_sprite(mana_base, (255, 148, 66))

    inter_cards = [
        ("裂隙宝箱", "触碰即开", GOLD, chest_spr, "必得 16+3×波次灵珠 + 12圣盾 + 1升星残页，50%额外掉免费刷新券"),
        ("圣愈圣坛", "充能 0.75s", SUCCESS_GREEN, heal_spr, "立刻回复 30% 最大生命（圣光6阶溢出转盾）并额外 +25 点圣盾"),
        ("狂暴圣坛", "充能 0.75s", (255, 148, 66), frenzy_spr, "8.5 秒内全法术攻速 +45%、移速 +18%，清场冲刺爆发窗口"),
    ]
    icw = 472
    ic_gap = 20
    ix0 = 62
    iy0 = bot_y + 48
    for idx, (name, tag, col, spr, desc) in enumerate(inter_cards):
        cx = ix0 + idx * (icw + ic_gap)
        draw_rounded_panel(canvas, (cx, iy0, cx + icw, iy0 + 120), fill=(22, 28, 46, 242), outline=col + (195,), radius=10, width=2)
        draw_glow_disc(canvas, cx + 48, iy0 + 60, 32, col, alpha=85)
        paste_centered(canvas, spr, cx + 48, iy0 + 60)
        d = ImageDraw.Draw(canvas)
        d.text((cx + 94, iy0 + 14), name, font=get_font(18, bold=True), fill=col)
        draw_pill(canvas, cx + icw - 102, iy0 + 13, tag, (12, 16, 28), col, col, font=get_font(12, bold=True), pad_x=10, pad_y=3)
        d = ImageDraw.Draw(canvas)
        draw_wrapped(d, cx + 94, iy0 + 48, desc, get_font(14, bold=False), TEXT_SUB, icw - 110, line_gap=4)

    # Segmented Drop Probability Bar for Destructibles (冲刺穿行可直接震碎)
    bar_y = iy0 + 138
    bar_x = 62
    bar_w = W - 124
    d = ImageDraw.Draw(canvas)
    d.text((bar_x, bar_y), "可破坏遗物（冲刺穿行即可顺手震碎，每波最多刷新 7 个）随机奖励概率：", font=get_font(14, bold=True), fill=TEXT_MAIN)
    segs = [
        (0.12, "12% 升星残页", MYTHIC_COLOR),
        (0.20, "20% 免费刷新券", CYAN_GLOW),
        (0.22, "22% 回血 8%HP", SUCCESS_GREEN),
        (0.22, "22% 疾风 +18%速", (120, 210, 255)),
        (0.24, "24% 双倍灵珠爆裂", GOLD),
    ]
    cur_x = bar_x
    by_bar = bar_y + 26
    bh_bar = 34
    for pct, label, col in segs:
        sw_seg = int(round(bar_w * pct))
        if cur_x + sw_seg > bar_x + bar_w:
            sw_seg = bar_x + bar_w - cur_x
        d.rectangle([cur_x, by_bar, cur_x + sw_seg - 2, by_bar + bh_bar], fill=col + (215,))
        f_s = get_font(13, bold=True)
        bb = d.textbbox((0, 0), label, font=f_s)
        d.text((cur_x + (sw_seg - (bb[2] - bb[0])) // 2, by_bar + 8), label, font=f_s, fill=(10, 12, 20))
        cur_x += sw_seg

    canvas.convert("RGB").save(OUT_DIR / "10_arena_biomes_interactables.png", optimize=True)


# =====================================================================
# PLATE 11: BESTIARY, BOSS PROFILES & WAVE SCALING CURVE
# =====================================================================
def build_11_bestiary_and_bosses() -> None:
    enemies = load_json("enemies.json")
    waves = load_json("waves.json")

    W, H = 1600, 1520
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 08  ·  BESTIARY, BOSSES & WAVE CURVE",
        "裂隙魔物图鉴、双霸主档案与波次曲线",
        "8 类常规魔物（第 6 波起精英化）· 第 5/10 波霸主 · 无尽 15 波双 Boss",
    )

    # SECTION 1: TWO BOSS DOSSIERS
    boss_cfgs = [
        {
            "id": "boss_shinkagezendo",
            "wave": "第 5 波霸主 · 绯红忍庭",
            "color": FACTION_META["songhai"]["rgb"],
            "skills": [
                "【蓄力瞬斩】追踪后进入 0.72s 红色预警，瞬移 400px 发动 1.25× 十字重斩",
                "【八向苦无阵】瞬斩落点瞬间向四周 8 方向迸射高速绯红弹幕",
                "【应对提示】见预警光环立即斜向交冲刺拉出身位，避开落点贴脸重斩",
            ],
        },
        {
            "id": "boss_borealjuggernaut",
            "wave": "第 10 波终战霸主 · 极寒冰原",
            "color": FACTION_META["vanar"]["rgb"],
            "skills": [
                "【半血凛冬狂暴】HP < 50% 移速 +28%、技能冷却缩短、弹幕与冰环数升级",
                "【三招轮换】5/7 联扇形冰弹 · 220px 近身冰爆震击 · 3/5 处延迟爆裂冰环阵",
                "【应对提示】切忌贪站原地；善用无敌冲刺穿越冰弹扇面并绕离延迟冰环",
            ],
        },
    ]

    pad_x, gap_x = 38, 24
    bw = (W - pad_x * 2 - gap_x) // 2
    bh = 408
    by0 = top_y + 14

    for idx, bcfg in enumerate(boss_cfgs):
        en = enemies[bcfg["id"]]
        col = bcfg["color"]
        x0 = pad_x + idx * (bw + gap_x)
        draw_rounded_panel(canvas, (x0, by0, x0 + bw, by0 + bh), fill=(19, 24, 42, 245), outline=col + (225,), radius=14, width=2, top_accent=col)

        # Ultra-HD Portrait banner on left
        pw, ph = 266, 250
        px0, py0 = x0 + 18, by0 + 20
        draw_rounded_panel(canvas, (px0, py0, px0 + pw, py0 + ph), fill=(10, 14, 24, 255), outline=col + (160,), radius=10, width=1)
        port = fit_cover(load_rgba(res_to_path(en["portrait"])), pw - 6, ph - 6, focus_y=0.30)
        canvas.alpha_composite(port, (px0 + 3, py0 + 3))

        # Pixel Boss Sprite overlay box below portrait
        spr_box_y = py0 + ph + 12
        draw_rounded_panel(canvas, (px0, spr_box_y, px0 + pw, by0 + bh - 16), fill=(13, 17, 30, 245), outline=(66, 80, 118, 200), radius=10, width=1)
        bspr = scale_pixel_art(extract_unit_frame(en["unit_id"], "idle", 0), 108, 98)
        draw_glow_disc(canvas, px0 + 66, spr_box_y + 54, 34, col, alpha=85)
        paste_centered(canvas, bspr, px0 + 66, spr_box_y + 54)
        d = ImageDraw.Draw(canvas)
        d.text((px0 + 124, spr_box_y + 16), "击杀战利品", font=get_font(14, bold=True), fill=GOLD)
        d.text((px0 + 124, spr_box_y + 42), f"• 升星残页 +2（必掉）", font=get_font(13, bold=True), fill=MYTHIC_COLOR)
        d.text((px0 + 124, spr_box_y + 66), f"• 灵珠 ×6（总值 {en['orb_value']}）", font=get_font(13, bold=False), fill=TEXT_SUB)

        # Right Boss Info
        rx = px0 + pw + 20
        rw = x0 + bw - rx - 18
        draw_pill(canvas, rx, by0 + 20, bcfg["wave"], (14, 18, 30), col, col, font=get_font(13, bold=True))
        d = ImageDraw.Draw(canvas)
        d.text((rx, by0 + 54), en["name"], font=get_font(25, bold=True), fill=TEXT_MAIN)

        stat_line = f"基础生命 {en['hp']}  |  移速 {en['speed']}  |  伤害 {en['damage']}  |  抗击退 {int(en['knockback_resist']*100)}%"
        draw_rounded_panel(canvas, (rx, by0 + 94, rx + rw, by0 + 130), fill=(13, 18, 32, 240), outline=col + (120,), radius=8, width=1)
        d = ImageDraw.Draw(canvas)
        d.text((rx + 12, by0 + 103), stat_line, font=get_font(13, bold=True), fill=GOLD_BRIGHT)

        sy = by0 + 144
        for sk in bcfg["skills"]:
            draw_rounded_panel(canvas, (rx, sy, rx + rw, sy + 76), fill=(16, 21, 36, 235), outline=(60, 74, 112, 180), radius=8, width=1)
            d = ImageDraw.Draw(canvas)
            draw_wrapped(d, rx + 12, sy + 10, sk, get_font(14, bold=False), TEXT_SUB, rw - 24, line_gap=4)
            sy += 84

    # SECTION 2: 8 REGULAR ENEMIES PIXEL BESTIARY (4 cols × 2 rows)
    reg_y = by0 + bh + 24
    d = ImageDraw.Draw(canvas)
    d.text((42, reg_y), "8 大常规魔物像素图鉴（第 6 波起刷新发光「精英个体」：更高血量，击杀 65% 掉升星残页 + 3 颗灵珠）", font=get_font(19, bold=True), fill=TEXT_MAIN)

    reg_ids = ["sentinel", "amu", "phantom", "azurite_lion", "archer", "whistler", "rhyno", "abomination"]
    ecols = 4
    egap_x, egap_y = 18, 16
    ecw = (W - pad_x * 2 - egap_x * (ecols - 1)) // ecols
    ech = 176
    ey0 = reg_y + 34

    for idx, eid in enumerate(reg_ids):
        en = enemies[eid]
        b_label, b_col = BEHAVIOR_CN[en["behavior"]]
        c = idx % ecols
        r = idx // ecols
        x0 = pad_x + c * (ecw + egap_x)
        y0 = ey0 + r * (ech + egap_y)

        draw_rounded_panel(canvas, (x0, y0, x0 + ecw, y0 + ech), fill=(19, 25, 42, 242), outline=b_col + (180,), radius=12, width=2)
        spr = scale_pixel_art(extract_unit_frame(en["unit_id"], "idle", 0), 106, 128)
        draw_glow_disc(canvas, x0 + 66, y0 + 92, 38, b_col, alpha=70)
        paste_centered(canvas, spr, x0 + 66, y0 + 92)

        d = ImageDraw.Draw(canvas)
        rx = x0 + 132
        d.text((rx, y0 + 16), en["name"], font=get_font(18, bold=True), fill=TEXT_MAIN)
        draw_pill(canvas, rx, y0 + 46, b_label, (14, 18, 30), b_col, b_col, font=get_font(12, bold=True), pad_x=10, pad_y=3)
        d = ImageDraw.Draw(canvas)
        f_st = get_font(13, bold=False)
        d.text((rx, y0 + 80), f"生命 HP：{en['hp']}", font=f_st, fill=TEXT_SUB)
        d.text((rx, y0 + 100), f"移速 SPD：{en['speed']}", font=f_st, fill=TEXT_SUB)
        d.text((rx, y0 + 120), f"伤害 DMG：{en['damage']}", font=f_st, fill=TEXT_SUB)
        extra = f"抗退 {int(en.get('knockback_resist',0)*100)}%" if en.get("knockback_resist") else (f"射速 {en['shoot_interval']}s" if en.get("shoot_interval") else f"灵珠 +{en['orb_value']}")
        d.text((rx, y0 + 142), f"特征/价值：{extra}", font=get_font(13, bold=True), fill=GOLD_BRIGHT)

    # SECTION 3: 10-WAVE + ENDLESS PROGRESSION CHART
    ch_y = ey0 + ech * 2 + egap_y + 24
    ch_h = H - ch_y - 28
    draw_rounded_panel(canvas, (38, ch_y, W - 38, ch_y + ch_h), fill=(15, 20, 34, 245), outline=GOLD + (175,), radius=14, width=2)
    d = ImageDraw.Draw(canvas)
    d.text((62, ch_y + 16), "10 波主线 + 裂隙无尽模式强度曲线（血量倍率 × 场上并发上限 × 关键里程碑）", font=get_font(19, bold=True), fill=GOLD_BRIGHT)

    # Plot area
    px0, py0, px1, py1 = 110, ch_y + 64, W - 76, ch_y + ch_h - 62
    d.line([(px0, py1), (px1, py1)], fill=(120, 138, 178, 220), width=2)
    d.line([(px0, py0), (px0, py1)], fill=(120, 138, 178, 220), width=2)

    # Horizontal guide lines for hp_scale (1x .. 4x)
    max_hp_scale = 4.2
    for val in [1.0, 2.0, 3.0, 4.0]:
        gy = int(py1 - (val / max_hp_scale) * (py1 - py0))
        d.line([(px0, gy), (px1, gy)], fill=(55, 68, 102, 120), width=1)
        d.text((px0 - 52, gy - 9), f"{val:.1f}×", font=get_font(13, bold=True, style="mono"), fill=TEXT_MUTED)

    # 11 columns: Wave 1..10 + Wave 11+ Endless
    plot_items = []
    for w in waves:
        plot_items.append({
            "lbl": f"W{w['wave']}",
            "hp_scale": float(w["hp_scale"]),
            "max_alive": int(w["max_alive"]),
            "dur": f"{w['duration']}s",
            "tag": "禅道" if w["wave"] == 5 else ("霸主" if w["wave"] == 10 else ("精英开" if w["wave"] == 6 else "")),
            "is_boss": "boss" in w,
            "is_endless": False,
        })
    plot_items.append({
        "lbl": "W11+",
        "hp_scale": 4.03,
        "max_alive": 80,
        "dur": "无尽",
        "tag": "15波双Boss",
        "is_boss": True,
        "is_endless": True,
    })

    step_x = (px1 - px0) / len(plot_items)
    pts_curve = []
    for i, item in enumerate(plot_items):
        cx = int(px0 + (i + 0.5) * step_x)
        # Bar for max_alive (normalized to 92)
        bar_h = int((item["max_alive"] / 95.0) * (py1 - py0) * 0.85)
        bar_col = (187, 107, 217, 130) if item["is_endless"] else ((235, 87, 87, 145) if item["is_boss"] else (86, 204, 242, 115))
        bar_bd = MYTHIC_COLOR if item["is_endless"] else (FACTION_META["songhai"]["rgb"] if item["is_boss"] else CYAN_GLOW)
        overlay = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        od = ImageDraw.Draw(overlay)
        od.rounded_rectangle([cx - 24, py1 - bar_h, cx + 24, py1 - 1], radius=4, fill=bar_col, outline=bar_bd + (220,), width=1)
        canvas.alpha_composite(overlay)

        # Curve point for hp_scale
        cy_pt = int(py1 - (item["hp_scale"] / max_hp_scale) * (py1 - py0))
        pts_curve.append((cx, cy_pt, item))

        d = ImageDraw.Draw(canvas)
        lbb = d.textbbox((0, 0), item["lbl"], font=get_font(14, bold=True, style="en"))
        d.text((cx - (lbb[2] - lbb[0]) // 2, py1 + 8), item["lbl"], font=get_font(14, bold=True, style="en"), fill=GOLD if item["is_boss"] else TEXT_MAIN)
        dbb = d.textbbox((0, 0), item["dur"], font=get_font(12, bold=False))
        d.text((cx - (dbb[2] - dbb[0]) // 2, py1 + 28), item["dur"], font=get_font(12, bold=False), fill=TEXT_MUTED)

    d = ImageDraw.Draw(canvas)
    for i in range(len(pts_curve) - 1):
        d.line([(pts_curve[i][0], pts_curve[i][1]), (pts_curve[i + 1][0], pts_curve[i + 1][1])], fill=GOLD_BRIGHT, width=3)
    for cx, cy_pt, item in pts_curve:
        col = MYTHIC_COLOR if item["is_endless"] else (FACTION_META["songhai"]["rgb"] if item["is_boss"] else GOLD)
        d.ellipse([cx - 6, cy_pt - 6, cx + 6, cy_pt + 6], fill=col, outline=(12, 16, 28), width=2)
        val_txt = f"{item['hp_scale']:.2f}×" if not item["is_endless"] else "×1.24^n"
        f_val = get_font(12, bold=True)
        vbb = d.textbbox((0, 0), val_txt, font=f_val)
        d.text((cx - (vbb[2] - vbb[0]) // 2, cy_pt - 24), val_txt, font=f_val, fill=GOLD_BRIGHT)
        if item["tag"]:
            draw_pill(canvas, cx - 36, max(py0 - 10, cy_pt - 52), item["tag"], (22, 16, 36), col, col, font=get_font(11, bold=True), pad_x=8, pad_y=2)
            d = ImageDraw.Draw(canvas)

    # Chart Legend top-right
    d.rectangle([W - 430, ch_y + 20, W - 414, ch_y + 34], fill=CYAN_GLOW + (180,))
    d.text((W - 406, ch_y + 18), "柱状：同屏最大怪数", font=get_font(13, bold=False), fill=TEXT_SUB)
    d.line([(W - 245, ch_y + 27), (W - 218, ch_y + 27)], fill=GOLD_BRIGHT, width=3)
    d.text((W - 210, ch_y + 18), "折线：敌人血量倍率", font=get_font(13, bold=False), fill=TEXT_SUB)

    canvas.convert("RGB").save(OUT_DIR / "11_bestiary_and_bosses.png", optimize=True)


# =====================================================================
# PLATE 12: DUAL BOSS LIVE COMBAT GALLERY
# =====================================================================
def build_12_boss_gallery() -> None:
    W, H = 1600, 668
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "LIVE GAMEPLAY SHOWCASE  ·  BOSS ENCOUNTERS",
        "双霸主实机激战实录：绯红忍庭 × 极寒冰原 5★ 神话爆发",
        "Godot 4.7 Forward+ 3D 舞台 · Boss 拉镜 · 五层特效与震波",
    )

    items = [
        ("shot_04_boss_zendo.png", "第 5 波 · 绯红忍庭激战「影刃剑圣 · 禅道」", FACTION_META["songhai"]["rgb"], "凯莱奥斯 4★ 十字裂斩 + 凤凰火镖齐射"),
        ("shot_05_boss_juggernaut.png", "第 10 波 · 极寒冰原终战「冰原巨像 · 凛冬霸主」", FACTION_META["vanar"]["rgb"], "菲丝 5★ 神话寒霜急冻迸发冰刺地裂波 + 暗影双联"),
    ]
    pad_x, gap_x = 38, 24
    cw = (W - pad_x * 2 - gap_x) // 2
    img_h = int(cw * 9 / 16)
    y0 = top_y + 14

    for idx, (fname, title, col, sub) in enumerate(items):
        x0 = pad_x + idx * (cw + gap_x)
        shot = load_rgba(RAW_DIR / fname).resize((cw - 8, img_h - 8), Image.Resampling.LANCZOS)
        draw_rounded_panel(canvas, (x0, y0, x0 + cw, y0 + img_h + 68), fill=(18, 24, 40, 245), outline=col + (210,), radius=12, width=2)
        canvas.alpha_composite(shot, (x0 + 4, y0 + 4))
        d = ImageDraw.Draw(canvas)
        d.text((x0 + 16, y0 + img_h + 8), title, font=get_font(17, bold=True), fill=col)
        d.text((x0 + 16, y0 + img_h + 36), sub, font=get_font(14, bold=False), fill=TEXT_SUB)

    canvas.convert("RGB").save(OUT_DIR / "12_live_boss_showcase.png", optimize=True)


# =====================================================================
# PLATE 13 (BONUS): LIVE TITLE & HERO SELECT CLEAN SHOWCASE
# =====================================================================
def build_13_title_showcase() -> None:
    """Clean framed showcase of the real in-game hero select screen."""
    W, H = 1600, 940
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "IN-GAME UI  ·  HERO SELECTION",
        "实机主将出征界面实拍",
        "HD-2D 阵营石台立绘橱窗 · 悬停挥武演出 · 一键预览 ★二阶重甲觉醒形态",
    )
    shot = load_rgba(RAW_DIR / "shot_01_title_select.png")
    sw = 1360
    sh = int(sw * 9 / 16)
    sx = (W - sw) // 2
    sy = top_y + 16
    canvas.alpha_composite(shot.resize((sw, sh), Image.Resampling.LANCZOS), (sx, sy))
    d = ImageDraw.Draw(canvas)
    d.rectangle([sx - 2, sy - 2, sx + sw + 2, sy + sh + 2], outline=GOLD + (200,), width=2)
    canvas.convert("RGB").save(OUT_DIR / "00_title_select_live.png", optimize=True)


def main() -> None:
    builders = [
        ("00_title_select_live.png", build_13_title_showcase),
        ("01_cover_banner.png", build_01_cover_banner),
        ("02_lore_prologue.png", build_02_lore_prologue),
        ("03_core_loop_infographic.png", build_03_core_loop),
        ("04_hud_annotated.png", build_04_hud_annotated),
        ("05_shop_annotated.png", build_05_shop_annotated),
        ("06_heroes_roster.png", build_06_heroes_roster),
        ("07_synergy_and_ascension.png", build_07_synergy_and_ascension),
        ("08_spells_grimoire.png", build_08_spells_grimoire),
        ("09_artifacts_synergy_web.png", build_09_artifacts_web),
        ("10_arena_biomes_interactables.png", build_10_arena_biomes),
        ("11_bestiary_and_bosses.png", build_11_bestiary_and_bosses),
        ("12_live_boss_showcase.png", build_12_boss_gallery),
    ]
    for name, fn in builders:
        fn()
        out_p = OUT_DIR / name
        im = Image.open(out_p)
        print(f"[OK] {name:38s} {im.size[0]}x{im.size[1]} ({out_p.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
