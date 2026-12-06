#!/usr/bin/env python3
"""
RIFT SURVIVOR · 裂隙幸存者 — v3.0 图文产品说明书视觉资产自动合成流水线
------------------------------------------------------------------
直接读取项目 `data/*.json`、`assets/art/` 原生美术资产与 `docs/manual_assets/raw/`
中的 AI 插画及 Godot 4.7.2 实机截图，生成全套 13 张高清精排图文展板、UI 标注图与机制信息图。

用法（在仓库根目录执行）:
    python tools/build_manual_assets.py
"""

from __future__ import annotations

import json
import math
import os
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

from PIL import Image, ImageDraw, ImageFilter, ImageFont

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
    "orbit": "环绕护盾",
    "chain": "连锁影雷",
    "summon": "追踪召唤",
    "beam": "穿透射线",
}

BEHAVIOR_CN = {
    "chaser": ("追击型", (166, 186, 224)),
    "rusher": ("突袭型", (244, 118, 112)),
    "ranged": ("远程型", (255, 202, 92)),
    "tank": ("冲撞重甲", (187, 134, 252)),
    "bomber": ("自爆型", (255, 132, 74)),
    "shielder": ("护盾祭司", (242, 201, 76)),
    "splitter": ("分裂型", (214, 118, 255)),
    "sniper": ("狙击型", (96, 224, 255)),
}

NEW_V3_SPELLS = {"aegis_orbit", "shadow_chain", "wraith_swarm", "aurora_beam"}

ACHIEVEMENT_SHORT = {
    "perfect_dodger": "瞬步大师：单局 5 次精准闪避",
    "ult_master": "裂隙解放：单局 3 次裂隙大招",
    "mythic_forger": "神话铸造者：合成 5★ 神话法术",
    "first_clear": "裂隙征服者：首次通关第 10 波",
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
    for y in range(0, h, 2):
        t = y / max(1, h - 1)
        r = int(13 + 5 * (1 - t))
        g = int(16 + 6 * (1 - t))
        b = int(28 + 11 * (1 - t))
        draw.line([(0, y), (w, y)], fill=(r, g, b, 255), width=2)
    grid_col = (21, 27, 45, 255)
    for x in range(0, w, 64):
        draw.line([(x, 0), (x, h)], fill=grid_col, width=1)
    for y in range(0, h, 64):
        draw.line([(0, y), (w, y)], fill=grid_col, width=1)
    draw.rectangle([10, 10, w - 11, h - 11], outline=(180, 150, 62, 255), width=2)
    draw.rectangle([16, 16, w - 17, h - 17], outline=(48, 60, 92, 255), width=1)
    for cx, cy in [(16, 16), (w - 17, 16), (16, h - 17), (w - 17, h - 17)]:
        draw.polygon([(cx, cy - 6), (cx + 6, cy), (cx, cy + 6), (cx - 6, cy)], fill=(230, 192, 74, 255))
    return img


def draw_header(img: Image.Image, kicker: str, title: str, subtitle: str = "") -> int:
    draw = ImageDraw.Draw(img)
    w = img.width
    f_kick = get_font(15, bold=True, style="en")
    f_title = get_font(33, bold=True)
    f_sub = get_font(16, bold=False)

    draw.rectangle([18, 18, w - 19, 116], fill=(16, 21, 36, 220))
    draw.line([(40, 116), (w - 40, 116)], fill=(242, 201, 76, 130), width=2)

    draw.text((48, 28), kicker.upper(), font=f_kick, fill=GOLD)
    draw.text((48, 51), title, font=f_title, fill=TEXT_MAIN)
    if subtitle:
        bbox = draw.textbbox((0, 0), subtitle, font=f_sub)
        sw = bbox[2] - bbox[0]
        draw.text((w - 48 - sw, 65), subtitle, font=f_sub, fill=TEXT_SUB)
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
    od.line([(tx, ty), (bx, by)], fill=(0, 0, 0, 190), width=5)
    od.line([(tx, ty), (bx, by)], fill=color + (240,), width=3)
    od.ellipse([tx - 6, ty - 6, tx + 6, ty + 6], fill=color + (255,), outline=(10, 12, 20, 255), width=2)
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
    d.rectangle([20, 20, W - 21, H - 21], outline=(242, 201, 76, 170), width=3)
    d.rectangle([28, 28, W - 29, H - 29], outline=(242, 201, 76, 85), width=1)
    for cx, cy in [(28, 28), (W - 29, 28), (28, H - 29), (W - 29, H - 29)]:
        d.polygon([(cx, cy - 10), (cx + 10, cy), (cx, cy + 10), (cx - 10, cy)], fill=(242, 201, 76, 235))

    top_pill = "OFFICIAL PRODUCT MANUAL & COLLECTOR'S FIELD GUIDE  ·  VERSION 3.0  ·  HD-2D 3D STAGE"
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
    sub = "真·HD-2D 3D 舞台像素法术割草  ·  v3.0 产品说明书与官方典藏图鉴"
    sbb = d.textbbox((0, 0), sub, font=f_sub)
    d.text((W // 2 - (sbb[2] - sbb[0]) // 2, 742), sub, font=f_sub, fill=(214, 224, 248))

    badges = [
        ("4 大主将 + 裂隙大招", FACTION_META["lyonar"]["rgb"]),
        ("16 种 5★ 神话法术", FACTION_META["songhai"]["rgb"]),
        ("22 件跨阵营/成就神器", FACTION_META["abyssian"]["rgb"]),
        ("4 大霸主 + 危险 D0-D5", FACTION_META["vanar"]["rgb"]),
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
        "四方统帅踏入裂隙核心——以双步瞬闪与精准闪避游走于魔潮之间，释放裂隙大招与五星神话法术，直面四大阵营霸主与终焉裂隙。」"
    )
    draw_wrapped(d, 52, H - 122, quote, get_font(19, bold=False), (232, 236, 248), W - 104, line_gap=8)
    canvas.convert("RGB").save(OUT_DIR / "02_lore_prologue.png", optimize=True)


# =====================================================================
# PLATE 03: CORE GAMEPLAY LOOP INFOGRAPHIC
# =====================================================================
def build_03_core_loop() -> None:
    W, H = 1600, 760
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 01  ·  CORE GAMEPLAY LOOP",
        "核心玩法闭环：精准闪避 × 裂隙大招 × 星级共振构筑",
        "一局 10~15 分钟高密度爽感 · 零局外数值 · 深度公平肉鸽",
    )

    stages = [
        {
            "num": "01",
            "title": "主将出征",
            "en": "SELECT GENERAL",
            "color": FACTION_META["lyonar"]["rgb"],
            "icon": ART_DIR / "portraits" / "f1_hex.png",
            "bullets": [
                "4 大阵营主将任选，原生 +1 阵营羁绊",
                "自带初始法术、被动天赋与专属裂隙大招",
                "自由选择危险等级 D0–D5（零局外数值）",
                "开局 18 灵珠 + 1 号槽初始法术出战",
            ],
        },
        {
            "num": "02",
            "title": "竞技场割草",
            "en": "ARENA COMBAT",
            "color": FACTION_META["songhai"]["rgb"],
            "icon": ART_DIR / "icons" / "icon_f2_cobrastrike.png",
            "bullets": [
                "WASD / 手柄走位 + 16 种法术自动施放",
                "双充能无敌冲刺，擦弹触发「精准闪避」",
                "满能按 E / 右键 释放主将裂隙大招",
                "抢占 3D 宝箱、圣坛、符阵与可破坏遗物",
            ],
        },
        {
            "num": "03",
            "title": "休整商店构筑",
            "en": "SHOP & SYNERGY",
            "color": FACTION_META["abyssian"]["rgb"],
            "icon": ART_DIR / "icons" / "artifact_f4_darkstonering.png",
            "bullets": [
                "4 格货架支持锁定与每局 2 次永久禁用",
                "同名专槽 1★→5★ 升星，不占冗余槽位",
                "4★ 额外 +1 / 5★ 额外 +2 星级共振羁绊",
                "唯一神器自动去重，实时预览面板条",
            ],
        },
        {
            "num": "04",
            "title": "霸主与无尽挑战",
            "en": "BOSS & ENDLESS",
            "color": FACTION_META["vanar"]["rgb"],
            "icon": ART_DIR / "icons" / "artifact_f6_iceshatter.png",
            "bullets": [
                "第 5 波 / 4 羁绊触发主将「重甲觉醒」",
                "第 5/10 波随机轮换 4 大阵营霸主",
                "精英带 4 词缀，D5 终战直面双终阶霸主",
                "通关直入无尽双 Boss，解锁 12 项成就",
            ],
        },
    ]

    card_w = 342
    card_h = 432
    gap = 46
    start_x = (W - (card_w * 4 + gap * 3)) // 2
    card_y = top_y + 22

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
        draw_pill(canvas, x0 + 18, y0 + 22, f"STEP {st['num']}", (14, 18, 30), rgb, rgb, font=get_font(13, bold=True, style="en"))
        ic_cx, ic_cy = x0 + card_w // 2, y0 + 106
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
        d.text((x0 + (card_w - (bb[2] - bb[0])) // 2, y0 + 162), st["title"], font=f_t, fill=TEXT_MAIN)
        f_en = get_font(13, bold=True, style="en")
        ebb = d.textbbox((0, 0), st["en"], font=f_en)
        d.text((x0 + (card_w - (ebb[2] - ebb[0])) // 2, y0 + 194), st["en"], font=f_en, fill=rgb)

        d.line([(x0 + 24, y0 + 220), (x0 + card_w - 24, y0 + 220)], fill=(65, 80, 118, 160), width=1)

        by = y0 + 236
        f_bul = get_font(14, bold=False)
        for bul in st["bullets"]:
            d.ellipse([x0 + 20, by + 7, x0 + 27, by + 14], fill=rgb)
            by = draw_wrapped(d, x0 + 36, by, bul, f_bul, TEXT_SUB, card_w - 54, line_gap=4) + 8

        if i < 3:
            ax1 = x0 + card_w + 6
            ax2 = x0 + card_w + gap - 6
            ay = y0 + card_h // 2
            draw_arrow(d, (ax1, ay), (ax2, ay), GOLD + (230,), width=4, head_len=14)

    d = ImageDraw.Draw(canvas)
    loop_y = card_y + card_h + 24
    x_s3 = start_x + 2 * (card_w + gap) + card_w // 2
    x_s2 = start_x + 1 * (card_w + gap) + card_w // 2
    d.line([(x_s3, card_y + card_h + 4), (x_s3, loop_y), (x_s2, loop_y)], fill=CYAN_GLOW + (220,), width=3)
    draw_arrow(d, (x_s2, loop_y), (x_s2, card_y + card_h + 4), CYAN_GLOW + (220,), width=3, head_len=12)
    loop_txt = "波间循环（标准自动回复 35% 最大生命，D4+ 降至 20%，并刷新开局圣盾）"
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

    strip_y = H - 86
    draw_rounded_panel(canvas, (44, strip_y, W - 44, H - 30), fill=(16, 21, 36, 235), outline=(242, 201, 76, 130), radius=10, width=1)
    d = ImageDraw.Draw(canvas)
    kpis = [
        ("6 格专槽共振", "同名专槽升星，主将+1 · 4★+1 · 5★+2"),
        ("16 法术 × 5★", "9 大技能原型共 80 档，4★/5★ 双质变"),
        ("精准闪避 + 大招", "擦弹无敌反击，满能 E/右键 逆转战局"),
        ("零数值公平局外", "12 成就解锁 4 史诗神器 + 危险 D0–D5"),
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
    W, H = 1600, 1110
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 02  ·  BATTLEFIELD HUD & CONTROLS",
        "实机战斗界面（HUD）与 3D 战场交互全要素拆解",
        "Godot 4.7 Forward+ 真·HD-2D 3D 舞台实机画面 · 圣光金殿第 8 波",
    )

    shot = load_rgba(RAW_DIR / "shot_02_battle_action.png")
    sw, sh = 1200, 675
    sx, sy = (W - sw) // 2, top_y + 42
    canvas.alpha_composite(shot.resize((sw, sh), Image.Resampling.LANCZOS), (sx, sy))

    d = ImageDraw.Draw(canvas)
    d.rectangle([sx - 2, sy - 2, sx + sw + 2, sy + sh + 2], outline=GOLD + (210,), width=2)

    def pt(nx: float, ny: float) -> Tuple[int, int]:
        return (sx + int(nx / 1600.0 * sw), sy + int(ny / 900.0 * sh))

    callouts = [
        (1, pt(185, 42), (sx - 86, sy + 36), GOLD, "主将状态栏", "六边形头像、生命值、圣盾条与当前灵珠余额"),
        (2, pt(220, 92), (sx - 86, sy + 132), MYTHIC_COLOR, "冲刺与裂隙大招", "双充能精准闪避 + 满能 [E/右键] 释放主将大招"),
        (3, pt(800, 34), (W // 2, sy - 22), (255, 196, 98), "波次与生态顶栏", "显示波次、生态主题、倒计时或 Boss 合并血条"),
        (4, pt(1360, 50), (sx + sw + 86, sy + 60), FACTION_META["songhai"]["rgb"], "星级共振羁绊栏", "主将+1/4★+1/5★+2，实时点亮 2/4/6 阶羁绊"),
        (5, pt(570, 315), (sx - 86, sy + 275), CYAN_GLOW, "3D 机关与词缀精英", "宝箱/圣坛带 3D 浮标与充能环，精英显词缀名牌"),
        (6, pt(860, 845), (sx + sw + 86, sy + 500), FACTION_META["abyssian"]["rgb"], "底部 6 格专槽", "同名专槽自动施法，实时冷却遮罩与星级光效"),
        (7, pt(140, 865), (sx - 86, sy + 610), SUCCESS_GREEN, "局内资产统计", "实时汇总神器数、升星残页、刷新券与总击杀"),
        (8, pt(1425, 862), (sx + sw + 86, sy + 610), (140, 210, 255), "暂停设置与系统栏", "ESC 调音量/特效透明度/震屏/飘字，F11 全屏"),
    ]

    for num, target, badge, col, _, _ in callouts:
        draw_callout_badge(canvas, num, target[0], target[1], badge[0], badge[1], col)

    leg_y = sy + sh + 22
    leg_h = 176
    draw_rounded_panel(canvas, (36, leg_y, W - 36, leg_y + leg_h), fill=(17, 22, 38, 242), outline=(66, 82, 124, 210), radius=12, width=1)
    cols_n = 4
    cell_w = (W - 96) // cols_n
    for idx, (num, _, _, col, title, desc) in enumerate(callouts):
        r = idx // cols_n
        c = idx % cols_n
        cx = 52 + c * cell_w
        cy = leg_y + 14 + r * 80
        d = ImageDraw.Draw(canvas)
        d.ellipse([cx, cy + 2, cx + 26, cy + 28], fill=(14, 18, 30, 255), outline=col + (255,), width=2)
        f_n = get_font(15, bold=True, style="en")
        s = str(num)
        bb = d.textbbox((0, 0), s, font=f_n)
        d.text((cx + 13 - (bb[2] - bb[0]) // 2, cy + 15 - (bb[3] - bb[1]) // 2 - bb[1]), s, font=f_n, fill=col)
        d.text((cx + 34, cy + 1), title, font=get_font(16, bold=True), fill=TEXT_MAIN)
        draw_wrapped(d, cx + 34, cy + 24, desc, get_font(13, bold=False), TEXT_SUB, cell_w - 46, line_gap=3)

    # Bottom Shortcut Strip
    bar_y = leg_y + leg_h + 12
    draw_rounded_panel(canvas, (36, bar_y, W - 36, H - 22), fill=(24, 30, 52, 240), outline=GOLD + (170,), radius=8, width=1)
    d = ImageDraw.Draw(canvas)
    sc_txt = "全键位与手柄速查：WASD / 方向键 / 左摇杆 移动   ·   SPACE / SHIFT / A键 冲刺与精准闪避   ·   E / 鼠标右键 / RB 裂隙大招   ·   ESC / Start 暂停与画质音效设置   ·   F11 全屏"
    bb = d.textbbox((0, 0), sc_txt, font=get_font(14, bold=True))
    d.text((W // 2 - (bb[2] - bb[0]) // 2, bar_y + 10), sc_txt, font=get_font(14, bold=True), fill=GOLD_BRIGHT)

    canvas.convert("RGB").save(OUT_DIR / "04_hud_annotated.png", optimize=True)


# =====================================================================
# PLATE 05: ANNOTATED SHOP SCREENSHOT
# =====================================================================
def build_05_shop_annotated() -> None:
    W, H = 1600, 1080
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 02  ·  BETWEEN-WAVE BUILD SHOP",
        "波间休整商店详解：实时面板、永久禁用与星级共振预览",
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
        (1, pt(1055, 56), (pt(1055, 56)[0], sy - 22), GOLD, "资产与刷新控制", "灵珠/残页/禁用余额；[R] 刷新（优先扣免费券），[Space] 立即出征"),
        (2, pt(360, 114), (sx - 86, sy + 88), SUCCESS_GREEN, "实时英雄面板条", "随时核对生命、波初圣盾、伤害/急速/暴击/范围/移速/护甲聚合值"),
        (3, pt(225, 488), (sx - 86, sy + 325), CYAN_GLOW, "喂卡预览与禁用/锁定", "[1-4] 快捷购卡，满槽提示先售出；单格支持「锁定」或「禁用」永不刷新"),
        (4, pt(1320, 310), (sx + sw + 86, sy + 235), FACTION_META["abyssian"]["rgb"], "唯一史诗与成就神器", "同页绝不重复，11 件唯一规则神器持有后自动移出刷新池，含成就解锁史诗"),
        (5, pt(245, 615), (sx - 86, sy + 490), MYTHIC_COLOR, "专槽升星与残页突破", "同名法术专槽 1★→5★，点「残页+1」定向突破，3★+ 售出享二次防误点确认"),
        (6, pt(1210, 675), (sx + sw + 86, sy + 520), FACTION_META["lyonar"]["rgb"], "星级共振羁绊总览", "主将原生 +1、4★ 觉醒 +1、5★ 神话 +2，实时展示四大阵营 2/4/6 阶状态"),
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
        cy = leg_y + 18 + r * 84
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

    W, H = 1600, 1420
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 03  ·  PLAYABLE GENERALS",
        "四大阵营主将典藏档案（含裂隙大招与「重甲觉醒」双形态）",
        "初始属性 · 原生 +1 羁绊被动 · 专属裂隙大招 [E/右键] · 初始法术",
    )

    pad_x, gap_x, gap_y = 42, 28, 26
    card_w = (W - pad_x * 2 - gap_x) // 2
    card_h = 608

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
        px0, py0, pw, ph = x0 + 20, y0 + 22, 248, 336
        draw_rounded_panel(canvas, (px0, py0, px0 + pw, py0 + ph), fill=(12, 16, 28, 255), outline=rgb + (130,), radius=12, width=1)
        portrait = fit_cover(load_rgba(res_to_path(h["portrait"])), pw - 6, ph - 6, focus_y=0.25)
        canvas.alpha_composite(portrait, (px0 + 3, py0 + 3))
        crest = fit_contain(load_rgba(res_to_path(h["crest"])), 54, 54)
        draw_glow_disc(canvas, px0 + pw - 32, py0 + 32, 28, rgb, alpha=110)
        paste_centered(canvas, crest, px0 + pw - 32, py0 + 32)

        # Dual Pixel Sprite Evolution Box below portrait
        ev_y = py0 + ph + 14
        ev_h = card_h - (ev_y - y0) - 18
        draw_rounded_panel(canvas, (px0, ev_y, px0 + pw, ev_y + ev_h), fill=(13, 17, 30, 245), outline=(66, 80, 118, 200), radius=10, width=1)
        d = ImageDraw.Draw(canvas)
        d.text((px0 + 12, ev_y + 10), "形态演变（初始 → 重甲觉醒）", font=get_font(13, bold=True), fill=GOLD)

        t1_spr = scale_pixel_art(extract_unit_frame(h["unit_id"], "idle", 0), 96, 126)
        t2_spr = scale_pixel_art(extract_unit_frame(h["tier2_unit_id"], "idle", 0), 106, 134)
        spr_cy = ev_y + ev_h // 2 + 4
        draw_glow_disc(canvas, px0 + 62, spr_cy, 34, rgb, alpha=60)
        draw_glow_disc(canvas, px0 + 186, spr_cy - 4, 42, GOLD, alpha=85)
        paste_centered(canvas, t1_spr, px0 + 62, spr_cy)
        paste_centered(canvas, t2_spr, px0 + 186, spr_cy - 4)
        d = ImageDraw.Draw(canvas)
        draw_arrow(d, (px0 + 106, spr_cy), (px0 + 136, spr_cy), GOLD + (235,), width=3, head_len=10)
        d.text((px0 + 36, ev_y + ev_h - 24), "初始主将", font=get_font(12, bold=False), fill=TEXT_MUTED)
        d.text((px0 + 148, ev_y + ev_h - 24), "★ 重甲觉醒", font=get_font(12, bold=True), fill=GOLD)

        # Right Details Column
        rx = px0 + pw + 20
        rw = x0 + card_w - rx - 18
        draw_pill(canvas, rx, y0 + 22, f"{fmeta['name']}  ·  {fmeta['en']}", (14, 18, 30), rgb, rgb, font=get_font(13, bold=True))
        draw_pill(canvas, rx + 215, y0 + 22, f"主场：{fmeta['biome']}", (18, 24, 40), (80, 96, 134), TEXT_SUB, font=get_font(13, bold=False))

        d = ImageDraw.Draw(canvas)
        d.text((rx, y0 + 56), h["name"], font=get_font(27, bold=True), fill=TEXT_MAIN)

        stats_cfg = [
            ("最大生命", f"{h['max_hp']}", h["max_hp"] / 140.0, (235, 87, 102)),
            ("移动速度", f"{h['move_speed']}", h["move_speed"] / 360.0, (86, 204, 242)),
            ("冲刺充能", f"{h['dash_cooldown']:.2f}s ×2", max(0.25, 1.5 - h["dash_cooldown"]), (112, 232, 178)),
            ("基础暴击", f"{int(round(h['crit_chance'] * 100))}%", h["crit_chance"] / 0.22, (242, 201, 76)),
            ("开局圣盾", f"{h['start_shield']}" if h["start_shield"] > 0 else "0", h["start_shield"] / 25.0, (255, 214, 102)),
        ]
        sy = y0 + 100
        f_sl = get_font(14, bold=True)
        f_sv = get_font(14, bold=True, style="mono")
        for label, val, ratio, scol in stats_cfg:
            d.text((rx, sy), label, font=f_sl, fill=TEXT_SUB)
            draw_stat_bar(canvas, rx + 76, sy + 4, rw - 166, 12, ratio, scol)
            d = ImageDraw.Draw(canvas)
            vbb = d.textbbox((0, 0), val, font=f_sv)
            d.text((rx + rw - (vbb[2] - vbb[0]), sy + 1), val, font=f_sv, fill=TEXT_MAIN)
            sy += 31

        # Passive Box
        pbox_y = sy + 8
        pbox_h = 84
        draw_rounded_panel(canvas, (rx, pbox_y, rx + rw, pbox_y + pbox_h), fill=(14, 19, 34, 235), outline=rgb + (150,), radius=10, width=1)
        d = ImageDraw.Draw(canvas)
        d.text((rx + 14, pbox_y + 9), "主将专属被动天赋（原生 +1 阵营羁绊）", font=get_font(13, bold=True), fill=rgb)
        draw_wrapped(d, rx + 14, pbox_y + 32, h["passive_desc"], get_font(14, bold=False), TEXT_MAIN, rw - 28, line_gap=4, max_lines=2)

        # Rift Ultimate Box (NEW v3.0)
        ubox_y = pbox_y + pbox_h + 10
        ubox_h = 94
        draw_rounded_panel(canvas, (rx, ubox_y, rx + rw, ubox_y + ubox_h), fill=(26, 18, 44, 240), outline=MYTHIC_COLOR + (195,), radius=10, width=2)
        d = ImageDraw.Draw(canvas)
        d.text((rx + 14, ubox_y + 9), f"★ 裂隙大招 [E/右键] · {h['ult_name']}", font=get_font(15, bold=True), fill=GOLD_BRIGHT)
        draw_wrapped(d, rx + 14, ubox_y + 35, h["ult_desc"], get_font(14, bold=False), (235, 224, 255), rw - 28, line_gap=4, max_lines=2)

        # Starting Spell Card
        sp = spells_by_id[h["start_spell"]]
        sbox_y = ubox_y + ubox_h + 10
        sbox_h = y0 + card_h - sbox_y - 18
        draw_rounded_panel(canvas, (rx, sbox_y, rx + rw, sbox_y + sbox_h), fill=(16, 22, 38, 240), outline=(80, 96, 138, 200), radius=10, width=1)
        sp_ic = scale_pixel_art(load_rgba(res_to_path(sp["icon"])), 62, 62)
        ic_y = sbox_y + (sbox_h - 72) // 2
        draw_rounded_panel(canvas, (rx + 14, ic_y, rx + 86, ic_y + 72), fill=(10, 14, 24, 255), outline=rgb + (210,), radius=8, width=2)
        paste_centered(canvas, sp_ic, rx + 50, ic_y + 36)
        d = ImageDraw.Draw(canvas)
        d.text((rx + 100, sbox_y + 12), f"初始法术 · {sp['name']}", font=get_font(16, bold=True), fill=GOLD_BRIGHT)
        draw_wrapped(d, rx + 100, sbox_y + 39, sp["desc"], get_font(14, bold=False), TEXT_SUB, rw - 114, line_gap=4, max_lines=3)

    canvas.convert("RGB").save(OUT_DIR / "06_heroes_roster.png", optimize=True)


# =====================================================================
# PLATE 07: SYNERGIES (2/4/6) & 1★-5★ ASCENSION LADDER
# =====================================================================
def build_07_synergy_and_ascension() -> None:
    synergies = load_json("synergies.json")
    W, H = 1600, 1090
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 04  ·  SYNERGY RESONANCE & 5-STAR ASCENSION",
        "四大阵营羁绊（星级共振 2/4/6 阶）与 1★–5★ 专槽升星阶梯",
        "主将原生 +1 羁绊 · 同名法术专槽升星 · 4★ 额外 +1 / 5★ 额外 +2",
    )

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

    lad_y = sy_y + col_h + 22
    lad_h = H - lad_y - 28
    draw_rounded_panel(canvas, (40, lad_y, W - 40, lad_y + lad_h), fill=(16, 21, 36, 242), outline=GOLD + (185,), radius=14, width=2)
    d = ImageDraw.Draw(canvas)
    d.text((64, lad_y + 18), "法术 1★ → 5★ 专槽升星与星级共振机制（同名卡不占重复槽位，满 6 槽也能无缝飞升！）", font=get_font(21, bold=True), fill=GOLD_BRIGHT)
    d.text((64, lad_y + 48), "商店仅售 1★ / 2★ 法术卡：喂给同名槽位时 1★ 提供 +1 充能、2★ 提供 +2 充能；3★/4★ 可消耗「升星残页」定向充能", font=get_font(14, bold=False), fill=TEXT_SUB)

    tiers_info = [
        ("★ 1 星", "基础入槽", "16–20 灵珠", "每种法术仅占 1 专槽\n提供 +1 阵营羁绊点数", (156, 174, 206)),
        ("★★ 2 星", "二合一进阶", "1★ + 1★ 合并", "数值大幅跃升\n2★→3★ 需 2 点充能", (92, 196, 255)),
        ("★★★ 3 星", "核心成型", "需 2 点充能", "开启残页定向充能\n3★→4★ 需 4 点充能", (187, 107, 217)),
        ("★★★★ 4 星", "【觉醒形态】", "需 4 点充能", "触发质变觉醒机制\n羁绊贡献升至 +2 点！", GOLD),
        ("★★★★★ 5 星", "【神话终极】", "需 6 点充能", "全屏天罚/黑洞/三联主炮\n羁绊贡献升至 +3 点！", MYTHIC_COLOR),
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

    sh_y = sy0 + sh + 22
    draw_rounded_panel(canvas, (64, sh_y, W - 64, lad_y + lad_h - 16), fill=(26, 20, 44, 235), outline=MYTHIC_COLOR + (185,), radius=10, width=1)
    d = ImageDraw.Draw(canvas)
    d.text((84, sh_y + 12), "★「升星残页」四大获取途径（每枚定向为任意 3★/4★ 法术 +1 充能）：", font=get_font(15, bold=True), fill=MYTHIC_COLOR)
    sources = [
        ("裂隙宝箱", "开启必得 +1"),
        ("可破坏遗物", "击碎 12% 掉 +1"),
        ("词缀精英怪", "65% 掉 +1（霸主征印 100%）"),
        ("阵营霸主 Boss", "击杀必掉 +2"),
    ]
    px = 84
    for title, val in sources:
        pw, _ = draw_pill(canvas, px, sh_y + 42, f"{title}：{val}", (18, 16, 34), MYTHIC_COLOR, TEXT_MAIN, font=get_font(14, bold=True), pad_x=14, pad_y=6)
        px += pw + 16

    canvas.convert("RGB").save(OUT_DIR / "07_synergy_and_ascension.png", optimize=True)


# =====================================================================
# PLATE 08: 16 SPELLS GRIMOIRE WALL (4 FACTIONS × 4 SPELLS)
# =====================================================================
def build_08_spells_grimoire() -> None:
    spells = load_json("spells.json")
    W, H = 1720, 1580
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 05  ·  GRIMOIRE OF 16 SPELLS (80 TIERS)",
        "十六大自动法术全图鉴（4 阵营 × 4 法术 · 新增环绕/影雷/召唤/射线原型）",
        "每项列出 1★ → 5★ 伤害/冷却成长区间与 4★/5★ 双重质变",
    )

    by_fac: Dict[str, List[Dict[str, Any]]] = {"lyonar": [], "songhai": [], "abyssian": [], "vanar": []}
    for sp in spells:
        by_fac[sp["faction"]].append(sp)

    pad_x = 36
    row_h = 336
    row_gap = 16
    card_gap = 14
    card_w = (W - pad_x * 2 - card_gap * 3) // 4

    for r_idx, fac in enumerate(["lyonar", "songhai", "abyssian", "vanar"]):
        fmeta = FACTION_META[fac]
        rgb = fmeta["rgb"]
        ry = top_y + 14 + r_idx * (row_h + row_gap)

        draw_rounded_panel(canvas, (pad_x, ry, W - pad_x, ry + 36), fill=(22, 27, 44, 235), outline=rgb + (180,), radius=8, width=1)
        crest = fit_contain(load_rgba(ART_DIR / "crests" / f"{fac}.png"), 28, 28)
        paste_centered(canvas, crest, pad_x + 22, ry + 18)
        d = ImageDraw.Draw(canvas)
        d.text((pad_x + 44, ry + 7), f"{fmeta['name']}  ·  {fmeta['en']} SPELLS（4 种法术）", font=get_font(17, bold=True), fill=rgb)

        cy = ry + 44
        ch = row_h - 44
        for c_idx, sp in enumerate(by_fac[fac]):
            cx = pad_x + c_idx * (card_w + card_gap)
            draw_rounded_panel(canvas, (cx, cy, cx + card_w, cy + ch), fill=(18, 24, 40, 245), outline=rgb + (175,), radius=12, width=2, top_accent=rgb)

            ic = scale_pixel_art(load_rgba(res_to_path(sp["icon"])), 52, 52)
            draw_rounded_panel(canvas, (cx + 12, cy + 16, cx + 72, cy + 76), fill=(10, 14, 24, 255), outline=rgb + (210,), radius=8, width=2)
            paste_centered(canvas, ic, cx + 42, cy + 46)

            d = ImageDraw.Draw(canvas)
            d.text((cx + 82, cy + 14), sp["name"], font=get_font(19, bold=True), fill=TEXT_MAIN)
            if sp["id"] in NEW_V3_SPELLS:
                draw_pill(canvas, cx + card_w - 64, cy + 14, "v3 新", (36, 22, 56), GOLD, GOLD_BRIGHT, font=get_font(11, bold=True), pad_x=8, pad_y=2)

            pat_txt = PATTERN_CN.get(sp["pattern"], sp["pattern"])
            pw, _ = draw_pill(canvas, cx + 82, cy + 44, pat_txt, (14, 18, 30), rgb, rgb, font=get_font(11, bold=True), pad_x=8, pad_y=3)

            t1 = sp["tiers"][0]
            t5 = sp["tiers"][-1]
            stat_txt = f"伤 {t1['damage']}→{t5['damage']} · 冷 {t1['cooldown']:.2f}→{t5['cooldown']:.2f}s"
            d = ImageDraw.Draw(canvas)
            d.text((cx + 82 + pw + 8, cy + 47), stat_txt, font=get_font(12, bold=True), fill=GOLD_BRIGHT)

            by = draw_wrapped(d, cx + 14, cy + 84, sp["desc"], get_font(13, bold=False), TEXT_SUB, card_w - 28, line_gap=3, max_lines=2)
            aw_y = max(by + 6, cy + 132)
            aw_txt = sp["awakening_desc"].replace("【★★★★ 觉醒】", "★★★★ 觉醒：")
            by2 = draw_wrapped(d, cx + 14, aw_y, aw_txt, get_font(13, bold=True), AWAKEN_COLOR, card_w - 28, line_gap=3, max_lines=3)
            my_y = max(by2 + 6, cy + 200)
            my_txt = sp["mythic_desc"].replace("【★★★★★ 神话】", "★★★★★ 神话：")
            draw_wrapped(d, cx + 14, my_y, my_txt, get_font(13, bold=True), MYTHIC_COLOR, card_w - 28, line_gap=3, max_lines=3)

    canvas.convert("RGB").save(OUT_DIR / "08_spells_grimoire.png", optimize=True)


# =====================================================================
# PLATE 09: CROSS-FACTION SYNERGY WEB & 22 ARTIFACTS WALL
# =====================================================================
def build_09_artifacts_web() -> None:
    artifacts = load_json("artifacts.json")
    arts_by_id = {a["id"]: a for a in artifacts}

    W, H = 1600, 1580
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 06  ·  CROSS-FACTION WEB & 22 ARTIFACTS",
        "六大跨阵营联动网 × 四件成就史诗 × 十二件策略与成长遗物",
        "共 22 件神器 · 11 件「唯一」规则改写神器持有后自动移出刷新池",
    )

    # TOP SECTION: Cross-Faction Constellation Web
    web_y = top_y + 14
    web_h = 540
    draw_rounded_panel(canvas, (38, web_y, W - 38, web_y + web_h), fill=(15, 20, 34, 242), outline=GOLD + (170,), radius=14, width=2)
    d = ImageDraw.Draw(canvas)
    d.text((60, web_y + 14), "6 大跨阵营规则改写神器关系网（均为「唯一」神器 · 忍术×暗影双史诗联动，其余四条跨界引擎各具流派）", font=get_font(18, bold=True), fill=GOLD_BRIGHT)

    nodes = {
        "lyonar": (255, web_y + 145),
        "songhai": (1325, web_y + 145),
        "vanar": (255, web_y + 432),
        "abyssian": (1325, web_y + 432),
    }

    edges = [
        ("lyonar", "songhai", "sun_crit_prism", (790, web_y + 120), "暴击即回 +2 圣盾"),
        ("vanar", "abyssian", "frost_corpse_box", (790, web_y + 458), "冻结击杀必触发暗影尸爆"),
        ("lyonar", "vanar", "frost_aegis_plate", (255, web_y + 290), "持盾每秒散发寒气叠霜寒"),
        ("songhai", "abyssian", "shadow_step_ring", (1325, web_y + 252), "冲刺沿途生成 3 块暗影地砖"),
        ("songhai", "abyssian", "crimson_crit_mask", (1325, web_y + 328), "暗影地砖可暴击并触发减 CD"),
        ("songhai", "vanar", "frost_blade_dance", (790, web_y + 290), "放冰霜法术追加 2 枚炽焰飞镖"),
    ]

    d = ImageDraw.Draw(canvas)
    drawn_pairs = set()
    for a, b, _aid, _center, _ in edges:
        pair = tuple(sorted([a, b]))
        if pair in drawn_pairs:
            continue
        drawn_pairs.add(pair)
        p1, p2 = nodes[a], nodes[b]
        c1, c2 = FACTION_META[a]["rgb"], FACTION_META[b]["rgb"]
        mid_col = ((c1[0] + c2[0]) // 2, (c1[1] + c2[1]) // 2, (c1[2] + c2[2]) // 2)
        d.line([p1, p2], fill=mid_col + (165,), width=4)

    for fac, (nx, ny) in nodes.items():
        rgb = FACTION_META[fac]["rgb"]
        draw_glow_disc(canvas, nx, ny, 60, rgb, alpha=110)
        d = ImageDraw.Draw(canvas)
        d.ellipse([nx - 50, ny - 50, nx + 50, ny + 50], fill=(14, 18, 32, 250), outline=rgb + (245,), width=3)
        crest = fit_contain(load_rgba(ART_DIR / "crests" / f"{fac}.png"), 74, 74)
        paste_centered(canvas, crest, nx, ny - 4)
        lbl = FACTION_META[fac]["short"]
        draw_pill(canvas, nx - 28, ny + 34, lbl, (12, 16, 28), rgb, rgb, font=get_font(14, bold=True), pad_x=12, pad_y=3)

    for a, b, aid, (cx, cy), short_fx in edges:
        art = arts_by_id[aid]
        rmeta = RARITY_META[art["rarity"]]
        col = rmeta["rgb"]
        bw, bh = 376, 68
        x0, y0 = cx - bw // 2, cy - bh // 2
        draw_rounded_panel(canvas, (x0, y0, x0 + bw, y0 + bh), fill=(20, 25, 44, 248), outline=col + (240,), radius=11, width=2)
        ic = scale_pixel_art(load_rgba(res_to_path(art["icon"])), 46, 46)
        draw_rounded_panel(canvas, (x0 + 10, y0 + 11, x0 + 58, y0 + 59), fill=(10, 14, 24, 255), outline=col + (200,), radius=7, width=1)
        paste_centered(canvas, ic, x0 + 34, y0 + 35)
        d = ImageDraw.Draw(canvas)
        pair_tag = f"{FACTION_META[a]['short']}×{FACTION_META[b]['short']}"
        d.text((x0 + 68, y0 + 9), f"{art['name']}", font=get_font(16, bold=True), fill=TEXT_MAIN)
        draw_pill(canvas, x0 + bw - 166, y0 + 8, f"{pair_tag} · 唯一 · {art['cost']}珠", (14, 18, 30), col, col, font=get_font(11, bold=True), pad_x=8, pad_y=2)
        d = ImageDraw.Draw(canvas)
        d.text((x0 + 68, y0 + 37), short_fx, font=get_font(14, bold=False), fill=GOLD_BRIGHT if art["rarity"] == "epic" else TEXT_SUB)

    # MIDDLE SECTION: 4 ACHIEVEMENT-UNLOCKED EPIC ARTIFACTS (NEW v3.0)
    ach_y = web_y + web_h + 20
    ach_h = 224
    draw_rounded_panel(canvas, (38, ach_y, W - 38, ach_y + ach_h), fill=(24, 18, 42, 242), outline=MYTHIC_COLOR + (195,), radius=14, width=2)
    d = ImageDraw.Draw(canvas)
    d.text((60, ach_y + 14), "零数值里程碑成就解锁 · 4 件专属史诗唯一神器（达成条件后永久加入局内商店刷新池，局外零属性膨胀）", font=get_font(18, bold=True), fill=MYTHIC_COLOR)

    ach_ids = ["dodge_mirror", "rift_catalyst", "star_crown", "apex_emblem"]
    acols = 4
    agap = 16
    acw = (W - 112 - agap * (acols - 1)) // acols
    ach_card_h = 158
    ay0 = ach_y + 48
    for idx, aid in enumerate(ach_ids):
        art = arts_by_id[aid]
        col = RARITY_META["epic"]["rgb"]
        x0 = 56 + idx * (acw + agap)
        draw_rounded_panel(canvas, (x0, ay0, x0 + acw, ay0 + ach_card_h), fill=(18, 22, 38, 245), outline=GOLD + (205,), radius=11, width=2, top_accent=MYTHIC_COLOR)
        ic = scale_pixel_art(load_rgba(res_to_path(art["icon"])), 46, 46)
        draw_rounded_panel(canvas, (x0 + 12, ay0 + 16, x0 + 64, ay0 + 68), fill=(10, 14, 24, 255), outline=col + (210,), radius=8, width=2)
        paste_centered(canvas, ic, x0 + 38, ay0 + 42)
        d = ImageDraw.Draw(canvas)
        d.text((x0 + 74, ay0 + 14), art["name"], font=get_font(17, bold=True), fill=GOLD_BRIGHT)
        draw_pill(canvas, x0 + 74, ay0 + 42, f"史诗 · 唯一 · {art['cost']}珠", (14, 18, 30), col, col, font=get_font(11, bold=True), pad_x=8, pad_y=2)
        req_txt = ACHIEVEMENT_SHORT.get(art.get("unlock_achievement", ""), "成就解锁")
        d = ImageDraw.Draw(canvas)
        d.text((x0 + 14, ay0 + 76), f"★ {req_txt}", font=get_font(12, bold=True), fill=MYTHIC_COLOR)
        clean_desc = art["desc"].replace("（成就解锁）", "")
        draw_wrapped(d, x0 + 14, ay0 + 98, clean_desc, get_font(13, bold=False), TEXT_SUB, acw - 28, line_gap=3, max_lines=3)

    # BOTTOM SECTION: Remaining 12 Strategic & Stat Artifacts (3 cols × 4 rows)
    rem_ids = [
        "soul_furnace", "overload_grimoire", "refract_spear", "greed_banner",
        "arclyte_regalia", "phalanx_shield", "cyclone_mask", "gorehorn_mark",
        "ghost_azalea", "snow_piercer", "magnet_talisman", "swift_seal",
    ]
    grid_y = ach_y + ach_h + 22
    d = ImageDraw.Draw(canvas)
    d.text((44, grid_y), "策略特化与成长神器图鉴（12 件 · 含风险回报与可叠加核心面板；「唯一」标签项限持 1 件）", font=get_font(19, bold=True), fill=TEXT_MAIN)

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
        tag_str = f"{rmeta['label']} · 唯一 · {art['cost']}珠" if art.get("unique") else f"{rmeta['label']} · {art['cost']}珠"
        pill_w = 148 if art.get("unique") else 116
        draw_pill(canvas, x0 + cw - pill_w - 10, y0 + 13, tag_str, (14, 18, 30), col, col, font=get_font(12, bold=True), pad_x=9, pad_y=3)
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
        "58×36 辽阔 3D 透视斗技场（3712×2304）· 四大生态实景截取 + 3D 浮标充能环",
    )

    biomes = [
        {
            "fac": "lyonar",
            "title": "圣光金殿 · 云巅大圣堂 × 圣盾符阵",
            "wave": "阿杰恩主场 · 第 5 波轮换索尔菲斯特 · 第 8–9 波",
            "shot": RAW_DIR / "shot_07_vista_lyonar.png",
            "prop_name": "圣光金瓮",
            "rune_desc": "哥特玫瑰彩窗与 48m 圣剑巨构；充能 0.6s 获 +28 圣盾并释放 280px 圣光震退波",
        },
        {
            "fac": "songhai",
            "title": "绯红忍庭 · 血月鸟居圣域 × 影刃符阵",
            "wave": "凯莱奥斯主场 · 第 5 波轮换禅道",
            "shot": RAW_DIR / "shot_08_vista_songhai.png",
            "prop_name": "绯红灯笼坛",
            "rune_desc": "三重朱红鸟居、绯红巨樱与河灯；充能 0.6s 获 8s 暴击 +25%、爆伤 +35%、移速 +15%",
        },
        {
            "fac": "abyssian",
            "title": "暗影深渊 · 锁链裂隙祭坛 × 噬影符阵",
            "wave": "莉莉丝主场 · 第 6–7 波 · 第 10 波轮换暗影领主",
            "shot": RAW_DIR / "shot_09_vista_abyssian.png",
            "prop_name": "裂隙暗晶",
            "rune_desc": "断裂黑曜巨门与悬链浮空巨碑；充能 0.6s 铺 4 块暗影地砖 + 8s 击杀回血（每次 +3）",
        },
        {
            "fac": "vanar",
            "title": "极寒冰原 · 极光冻渊要塞 × 凛冬符阵",
            "wave": "菲丝主场 · 第 10 波轮换凛冬霸主",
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

        raw = load_rgba(b["shot"])
        crop = raw.crop((80, 96, 1520, 660))
        thumb = fit_cover(crop, bw - 16, 198, focus_y=0.14)
        canvas.alpha_composite(thumb, (x0 + 8, y0 + 8))

        draw_pill(canvas, x0 + 18, y0 + 18, b["wave"], (10, 14, 24), rgb, TEXT_MAIN, font=get_font(12, bold=True))
        crest = fit_contain(load_rgba(ART_DIR / "crests" / f"{fac}.png"), 44, 44)
        paste_centered(canvas, crest, x0 + bw - 34, y0 + 34)

        prop_img = scale_pixel_art(load_rgba(ART_DIR / "arena" / f"destructible_{fac}.png"), 48, 48)
        draw_rounded_panel(canvas, (x0 + bw - 168, y0 + 148, x0 + bw - 16, y0 + 198), fill=(12, 16, 28, 225), outline=rgb + (185,), radius=8, width=1)
        paste_centered(canvas, prop_img, x0 + bw - 140, y0 + 173)
        d = ImageDraw.Draw(canvas)
        d.text((x0 + bw - 114, y0 + 155), "可破坏遗物", font=get_font(11, bold=False), fill=TEXT_MUTED)
        d.text((x0 + bw - 114, y0 + 172), b["prop_name"], font=get_font(13, bold=True), fill=rgb)

        d.text((x0 + 18, y0 + 218), b["title"], font=get_font(19, bold=True), fill=rgb)
        draw_wrapped(d, x0 + 18, y0 + 248, b["rune_desc"], get_font(14, bold=False), TEXT_SUB, bw - 36, line_gap=4)

    bot_y = top_y + 14 + bh * 2 + gap_y + 18
    bot_h = H - bot_y - 26
    draw_rounded_panel(canvas, (40, bot_y, W - 40, bot_y + bot_h), fill=(16, 21, 36, 242), outline=GOLD + (170,), radius=14, width=2)
    d = ImageDraw.Draw(canvas)
    d.text((62, bot_y + 14), "通用战场互动点（3D 浮标 + 充能进度环 + 屏外距离雷达，每波沿 8 处仪式地标刷出 3 处） & 遗物掉落", font=get_font(17, bold=True), fill=GOLD_BRIGHT)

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

    bar_y = iy0 + 138
    bar_x = 62
    bar_w = W - 124
    d = ImageDraw.Draw(canvas)
    d.text((bar_x, bar_y), "可破坏遗物（冲刺穿行即可顺手震碎，每波最多刷新 7 个，波末 0.48s 全场灵珠自动吸纳）随机奖励概率：", font=get_font(14, bold=True), fill=TEXT_MAIN)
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
# PLATE 11: BESTIARY (12 MOBS + 4 BOSSES) & WAVE + DANGER CURVE
# =====================================================================
def build_11_bestiary_and_bosses() -> None:
    enemies = load_json("enemies.json")
    waves = load_json("waves.json")

    W, H = 1600, 2240
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "CHAPTER 08  ·  BESTIARY, 4 BOSSES & DANGER D0-D5 CURVE",
        "裂隙魔物图鉴、四大阵营霸主档案与危险 D0–D5 强度曲线",
        "12 类常规魔物（+噬影幼体 & 4 词缀精英）· 4 大轮换霸主 · 无尽 4 组双 Boss",
    )

    # SECTION 1: FOUR BOSS DOSSIERS (2 × 2)
    boss_cfgs = [
        {
            "id": "boss_shinkagezendo",
            "wave": "第 5 波轮换 Boss A · 绯红忍庭",
            "color": FACTION_META["songhai"]["rgb"],
            "skills": [
                "【蓄力瞬斩】0.72s 红线与 135px 落点预警，瞬移 400px 发动 1.25× 十字重斩",
                "【八向苦无 & 二阶连斩】落点迸射 8/10 向弹幕，HP < 50% 解锁二连瞬移斩",
                "【应对提示】见预警光环斜向交冲刺拉开，二阶段注意预留第二段冲刺充能",
            ],
        },
        {
            "id": "boss_solaris",
            "wave": "第 5 波轮换 Boss B · 圣光金殿",
            "color": FACTION_META["lyonar"]["rgb"],
            "skills": [
                "【圣光长廊激光】0.85s 地面十字预警，贯通全场 880px 审判射线（二阶三线交叉）",
                "【天降圣矛 & 圣盾环爆】为自身叠加敌方圣盾并引爆 215px 光环与 8/10 向弹幕",
                "【应对提示】切勿沿十字中轴线直线退后，优先破盾并斜穿安全象限输出",
            ],
        },
        {
            "id": "boss_borealjuggernaut",
            "wave": "第 10 波轮换终战 A · 极寒冰原",
            "color": FACTION_META["vanar"]["rgb"],
            "skills": [
                "【全技能前摇预警】5/7 联扇形冰弹(0.52s)、220px 冰霜新星(0.78s)、延迟冰环阵",
                "【半血凛冬狂暴】HP < 50% 移速 +28%、冷却缩短、冰环数与弹幕全面升级",
                "【应对提示】贴脸见红圈立刻冲刺外拉，可借扇形弹幕边缘擦弹触发精准闪避",
            ],
        },
        {
            "id": "boss_voidmother",
            "wave": "第 10 波轮换终战 B · 暗影深渊",
            "color": FACTION_META["abyssian"]["rgb"],
            "skills": [
                "【引力坍缩奇点】0.98s 持续拉扯玩家后引爆 255px 奇点并迸发 9/12 向螺旋弹幕",
                "【虚空母巢召唤】周期召唤裂隙爆虫与噬影幼体，并降下 3/5 处深渊腐蚀爆环",
                "【应对提示】引力拉扯期间勿贪站原地，反向冲刺逃出 255px 红圈并清掉爆虫",
            ],
        },
    ]

    pad_x, gap_x, gap_y = 38, 22, 18
    bw = (W - pad_x * 2 - gap_x) // 2
    bh = 368
    by0 = top_y + 14

    for idx, bcfg in enumerate(boss_cfgs):
        en = enemies[bcfg["id"]]
        col = bcfg["color"]
        c_i = idx % 2
        r_i = idx // 2
        x0 = pad_x + c_i * (bw + gap_x)
        y0 = by0 + r_i * (bh + gap_y)
        draw_rounded_panel(canvas, (x0, y0, x0 + bw, y0 + bh), fill=(19, 24, 42, 245), outline=col + (225,), radius=14, width=2, top_accent=col)

        pw, ph = 228, 212
        px0, py0 = x0 + 16, y0 + 18
        draw_rounded_panel(canvas, (px0, py0, px0 + pw, py0 + ph), fill=(10, 14, 24, 255), outline=col + (160,), radius=10, width=1)
        port = fit_cover(load_rgba(res_to_path(en["portrait"])), pw - 6, ph - 6, focus_y=0.28)
        canvas.alpha_composite(port, (px0 + 3, py0 + 3))

        spr_box_y = py0 + ph + 10
        spr_box_h = y0 + bh - spr_box_y - 14
        draw_rounded_panel(canvas, (px0, spr_box_y, px0 + pw, spr_box_y + spr_box_h), fill=(13, 17, 30, 245), outline=(66, 80, 118, 200), radius=10, width=1)
        bspr = scale_pixel_art(extract_unit_frame(en["unit_id"], "idle", 0), 96, 94)
        draw_glow_disc(canvas, px0 + 56, spr_box_y + spr_box_h // 2, 30, col, alpha=85)
        paste_centered(canvas, bspr, px0 + 56, spr_box_y + spr_box_h // 2)
        d = ImageDraw.Draw(canvas)
        d.text((px0 + 108, spr_box_y + 14), "击杀战利品", font=get_font(13, bold=True), fill=GOLD)
        d.text((px0 + 108, spr_box_y + 39), "• 升星残页 +2", font=get_font(13, bold=True), fill=MYTHIC_COLOR)
        d.text((px0 + 108, spr_box_y + 64), f"• 灵珠 ×6 ({en['orb_value']})", font=get_font(12, bold=False), fill=TEXT_SUB)

        rx = px0 + pw + 18
        rw = x0 + bw - rx - 16
        draw_pill(canvas, rx, y0 + 18, bcfg["wave"], (14, 18, 30), col, col, font=get_font(12, bold=True))
        d = ImageDraw.Draw(canvas)
        d.text((rx, y0 + 48), en["name"], font=get_font(22, bold=True), fill=TEXT_MAIN)

        stat_line = f"生命 {en['hp']} | 移速 {en['speed']} | 伤害 {en['damage']} | 抗退 {int(en['knockback_resist']*100)}%"
        draw_rounded_panel(canvas, (rx, y0 + 82, rx + rw, y0 + 114), fill=(13, 18, 32, 240), outline=col + (120,), radius=8, width=1)
        d = ImageDraw.Draw(canvas)
        d.text((rx + 10, y0 + 90), stat_line, font=get_font(12, bold=True), fill=GOLD_BRIGHT)

        sy = y0 + 124
        for sk in bcfg["skills"]:
            draw_rounded_panel(canvas, (rx, sy, rx + rw, sy + 70), fill=(16, 21, 36, 235), outline=(60, 74, 112, 180), radius=8, width=1)
            d = ImageDraw.Draw(canvas)
            draw_wrapped(d, rx + 10, sy + 9, sk, get_font(13, bold=False), TEXT_SUB, rw - 20, line_gap=4, max_lines=2)
            sy += 77

    # SECTION 2: 12 REGULAR ENEMIES PIXEL BESTIARY (4 cols × 3 rows)
    reg_y = by0 + bh * 2 + gap_y + 24
    d = ImageDraw.Draw(canvas)
    d.text((42, reg_y), "12 大常规魔物像素图鉴（含 4 种新机制敌兵 + 分裂体衍生物「噬影幼体」；精英怪带极速/闪现/霜环/复仇 4 词缀）", font=get_font(18, bold=True), fill=TEXT_MAIN)

    reg_ids = [
        "sentinel", "amu", "phantom", "azurite_lion",
        "archer", "whistler", "rhyno", "abomination",
        "bomber", "shielder", "splitter", "sniper",
    ]
    special_extra = {
        "phantom": "定期 1.48× 加速突袭",
        "azurite_lion": "定期 1.48× 加速突袭",
        "rhyno": f"冲撞预警·抗退{int(round(enemies['rhyno'].get('knockback_resist', 0.72)*100))}%",
        "abomination": f"冲撞预警·抗退{int(round(enemies['abomination'].get('knockback_resist', 0.78)*100))}%",
        "bomber": "118px 红圈自爆",
        "shielder": "为友军套能量护盾",
        "splitter": "死亡裂出 2 噬影幼体",
        "sniper": "0.95s 激光狙击",
    }
    ecols = 4
    egap_x, egap_y = 16, 14
    ecw = (W - pad_x * 2 - egap_x * (ecols - 1)) // ecols
    ech = 168
    ey0 = reg_y + 34

    for idx, eid in enumerate(reg_ids):
        en = enemies[eid]
        b_label, b_col = BEHAVIOR_CN[en["behavior"]]
        c = idx % ecols
        r = idx // ecols
        x0 = pad_x + c * (ecw + egap_x)
        y0 = ey0 + r * (ech + egap_y)

        draw_rounded_panel(canvas, (x0, y0, x0 + ecw, y0 + ech), fill=(19, 25, 42, 242), outline=b_col + (180,), radius=12, width=2)
        spr = scale_pixel_art(extract_unit_frame(en["unit_id"], "idle", 0), 100, 120)
        draw_glow_disc(canvas, x0 + 62, y0 + 88, 36, b_col, alpha=70)
        paste_centered(canvas, spr, x0 + 62, y0 + 88)

        d = ImageDraw.Draw(canvas)
        rx = x0 + 124
        d.text((rx, y0 + 14), en["name"], font=get_font(17, bold=True), fill=TEXT_MAIN)
        draw_pill(canvas, rx, y0 + 42, b_label, (14, 18, 30), b_col, b_col, font=get_font(12, bold=True), pad_x=9, pad_y=2)
        d = ImageDraw.Draw(canvas)
        f_st = get_font(13, bold=False)
        d.text((rx, y0 + 74), f"生命 {en['hp']}  |  移速 {en['speed']}", font=f_st, fill=TEXT_SUB)
        d.text((rx, y0 + 96), f"伤害 {en['damage']}  |  灵珠 +{en['orb_value']}", font=f_st, fill=TEXT_SUB)
        extra = special_extra.get(eid) or (f"射速 {en['shoot_interval']}s 远射" if en.get("shoot_interval") else "常规近战集群")
        d.text((rx, y0 + 122), f"特性：{extra}", font=get_font(13, bold=True), fill=GOLD_BRIGHT)

    # SECTION 3: 10-WAVE + ENDLESS PROGRESSION CHART + DANGER D0-D5 STRIP
    ch_y = ey0 + ech * 3 + egap_y * 2 + 24
    ch_h = H - ch_y - 26
    draw_rounded_panel(canvas, (38, ch_y, W - 38, ch_y + ch_h), fill=(15, 20, 34, 245), outline=GOLD + (175,), radius=14, width=2)
    d = ImageDraw.Draw(canvas)
    d.text((62, ch_y + 16), "10 波主线 + 裂隙无尽强度曲线（血量倍率 × 并发上限 × 危险等级 D0–D5）", font=get_font(19, bold=True), fill=GOLD_BRIGHT)

    px0, py0, px1, py1 = 110, ch_y + 62, W - 76, ch_y + ch_h - 134
    d.line([(px0, py1), (px1, py1)], fill=(120, 138, 178, 220), width=2)
    d.line([(px0, py0), (px0, py1)], fill=(120, 138, 178, 220), width=2)

    endless_w11_hp = round(8.80 * 1.22, 2)
    max_wave_hp = max([float(w["hp_scale"]) for w in waves] + [endless_w11_hp])
    max_hp_scale = max(4.5, math.ceil(max_wave_hp * 1.15 / 2.0) * 2.0)
    grid_step = 2.0 if max_hp_scale > 6.0 else 1.0
    val = grid_step
    while val <= max_hp_scale + 0.01:
        gy = int(py1 - (val / max_hp_scale) * (py1 - py0))
        d.line([(px0, gy), (px1, gy)], fill=(55, 68, 102, 120), width=1)
        d.text((px0 - 56, gy - 9), f"{val:.1f}×", font=get_font(13, bold=True, style="mono"), fill=TEXT_MUTED)
        val += grid_step

    plot_items = []
    for w in waves:
        tag = ""
        if w["wave"] == 4:
            tag = "D1+精英"
        elif w["wave"] == 5:
            tag = "禅道/索尔"
        elif w["wave"] == 6:
            tag = "D0精英开"
        elif w["wave"] == 10:
            tag = "凛冬/母巢"
        plot_items.append({
            "lbl": f"W{w['wave']}",
            "hp_scale": float(w["hp_scale"]),
            "max_alive": int(w["max_alive"]),
            "dur": f"{w['duration']}s",
            "tag": tag,
            "is_boss": "boss" in w,
            "is_endless": False,
        })
    plot_items.append({
        "lbl": "W11+",
        "hp_scale": endless_w11_hp,
        "max_alive": 80,
        "dur": "无尽",
        "tag": "4Boss双战",
        "is_boss": True,
        "is_endless": True,
    })

    step_x = (px1 - px0) / len(plot_items)
    pts_curve = []
    for i, item in enumerate(plot_items):
        cx = int(px0 + (i + 0.5) * step_x)
        bar_h = int((item["max_alive"] / 95.0) * (py1 - py0) * 0.85)
        bar_col = (187, 107, 217, 130) if item["is_endless"] else ((235, 87, 87, 145) if item["is_boss"] else (86, 204, 242, 115))
        bar_bd = MYTHIC_COLOR if item["is_endless"] else (FACTION_META["songhai"]["rgb"] if item["is_boss"] else CYAN_GLOW)
        overlay = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        od = ImageDraw.Draw(overlay)
        od.rounded_rectangle([cx - 24, py1 - bar_h, cx + 24, py1 - 1], radius=4, fill=bar_col, outline=bar_bd + (220,), width=1)
        canvas.alpha_composite(overlay)

        cy_pt = int(py1 - (item["hp_scale"] / max_hp_scale) * (py1 - py0))
        pts_curve.append((cx, cy_pt, item))

        d = ImageDraw.Draw(canvas)
        lbb = d.textbbox((0, 0), item["lbl"], font=get_font(14, bold=True, style="en"))
        d.text((cx - (lbb[2] - lbb[0]) // 2, py1 + 6), item["lbl"], font=get_font(14, bold=True, style="en"), fill=GOLD if item["is_boss"] else TEXT_MAIN)
        dbb = d.textbbox((0, 0), item["dur"], font=get_font(12, bold=False))
        d.text((cx - (dbb[2] - dbb[0]) // 2, py1 + 25), item["dur"], font=get_font(12, bold=False), fill=TEXT_MUTED)

    d = ImageDraw.Draw(canvas)
    for i in range(len(pts_curve) - 1):
        d.line([(pts_curve[i][0], pts_curve[i][1]), (pts_curve[i + 1][0], pts_curve[i + 1][1])], fill=GOLD_BRIGHT, width=3)
    for cx, cy_pt, item in pts_curve:
        col = MYTHIC_COLOR if item["is_endless"] else (FACTION_META["songhai"]["rgb"] if item["is_boss"] else GOLD)
        d.ellipse([cx - 6, cy_pt - 6, cx + 6, cy_pt + 6], fill=col, outline=(12, 16, 28), width=2)
        val_txt = f"{item['hp_scale']:.2f}×" if not item["is_endless"] else "×1.22^n+伤"
        f_val = get_font(12, bold=True)
        vbb = d.textbbox((0, 0), val_txt, font=f_val)
        d.text((cx - (vbb[2] - vbb[0]) // 2, cy_pt - 23), val_txt, font=f_val, fill=GOLD_BRIGHT)
        if item["tag"]:
            draw_pill(canvas, cx - 40, max(py0 - 12, cy_pt - 50), item["tag"], (22, 16, 36), col, col, font=get_font(11, bold=True), pad_x=7, pad_y=2)
            d = ImageDraw.Draw(canvas)

    d.rectangle([W - 430, ch_y + 20, W - 414, ch_y + 34], fill=CYAN_GLOW + (180,))
    d.text((W - 406, ch_y + 18), "柱状：同屏最大怪数", font=get_font(13, bold=False), fill=TEXT_SUB)
    d.line([(W - 245, ch_y + 27), (W - 218, ch_y + 27)], fill=GOLD_BRIGHT, width=3)
    d.text((W - 210, ch_y + 18), "折线：D0 敌人血量倍率", font=get_font(13, bold=False), fill=TEXT_SUB)

    # Danger D0-D5 Compact Ladder Bar at bottom of chart panel
    d_y = ch_y + ch_h - 76
    draw_rounded_panel(canvas, (62, d_y, W - 62, ch_y + ch_h - 14), fill=(24, 18, 42, 238), outline=MYTHIC_COLOR + (175,), radius=10, width=1)
    d = ImageDraw.Draw(canvas)
    d.text((80, d_y + 9), "裂隙危险等级 D0–D5 阶梯（零局外数值加成 · 逐级通关解锁）：", font=get_font(14, bold=True), fill=MYTHIC_COLOR)
    d_summary = "D0 标准裂隙   |   D1 第4波精英·血伤+15%   |   D2 精英双词缀·弹速+12%   |   D3 Boss血+25%·全敌血+12%/速+8%   |   D4 波间回血20%·伤害+12%·刷新+2   |   D5 第10波双终阶霸主！"
    d.text((80, d_y + 34), d_summary, font=get_font(13, bold=False), fill=TEXT_MAIN)

    canvas.convert("RGB").save(OUT_DIR / "11_bestiary_and_bosses.png", optimize=True)


# =====================================================================
# PLATE 12: FOUR-BOSS LIVE COMBAT GALLERY (2 × 2)
# =====================================================================
def build_12_boss_gallery() -> None:
    W, H = 1600, 1140
    canvas = make_bg_canvas(W, H)
    top_y = draw_header(
        canvas,
        "LIVE GAMEPLAY SHOWCASE  ·  ALL 4 FACTION BOSSES",
        "四大阵营霸主实机激战实录：第 5 波 / 第 10 波轮换全覆盖",
        "Godot 4.7 Forward+ 3D 舞台 · 双层高对比预警 · 16 法术全原型实机连发",
    )

    items = [
        (
            "shot_04_boss_zendo.png",
            "第 5 波轮换 A · 绯红忍庭激战「影刃剑圣 · 禅道」",
            FACTION_META["songhai"]["rgb"],
            "凯莱奥斯 4★ 十字裂斩 + 影雷弧链弹射 · 瞬移红线与 135px 落点预警",
        ),
        (
            "shot_11_boss_solaris.png",
            "第 5 波轮换 B · 圣光金殿激战「耀阳裁决官 · 索尔菲斯特」",
            FACTION_META["lyonar"]["rgb"],
            "阿杰恩 4★ 圣盾环刃 + 圣辉斩 · 高盾圣裁 Boss 迎战光轮轰炸",
        ),
        (
            "shot_05_boss_juggernaut.png",
            "第 10 波终战 A · 极寒冰原激战「冰原巨像 · 凛冬霸主」",
            FACTION_META["vanar"]["rgb"],
            "菲丝 5★ 神话寒霜急冻 + 4★ 极光折射炮 · 冰刺地裂与升星残页掉落",
        ),
        (
            "shot_12_boss_voidmother.png",
            "第 10 波终战 B · 暗影深渊激战「虚空母巢主宰 · 暗影领主」",
            FACTION_META["abyssian"]["rgb"],
            "莉莉丝 5★ 神话蚀魂魔灵 + 极光射线 · 引力奇点与词缀精英混战",
        ),
    ]
    pad_x, gap_x, gap_y = 38, 24, 22
    cw = (W - pad_x * 2 - gap_x) // 2
    img_h = int(cw * 9 / 16)
    card_h = img_h + 66

    for idx, (fname, title, col, sub) in enumerate(items):
        c_i = idx % 2
        r_i = idx // 2
        x0 = pad_x + c_i * (cw + gap_x)
        y0 = top_y + 14 + r_i * (card_h + gap_y)
        shot = load_rgba(RAW_DIR / fname).resize((cw - 8, img_h - 8), Image.Resampling.LANCZOS)
        draw_rounded_panel(canvas, (x0, y0, x0 + cw, y0 + card_h), fill=(18, 24, 40, 245), outline=col + (210,), radius=12, width=2)
        canvas.alpha_composite(shot, (x0 + 4, y0 + 4))
        d = ImageDraw.Draw(canvas)
        d.text((x0 + 16, y0 + img_h + 6), title, font=get_font(17, bold=True), fill=col)
        d.text((x0 + 16, y0 + img_h + 34), sub, font=get_font(13, bold=False), fill=TEXT_SUB)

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
        "IN-GAME UI  ·  HERO SELECTION & DANGER D0-D5",
        "实机主将出征界面实拍（危险 D0–D5 × 成就徽章 × 图鉴与设置）",
        "HD-2D 阵营石台橱窗 · 悬停挥武 · 裂隙大招总览 · 一键预览 ★重甲觉醒",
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
