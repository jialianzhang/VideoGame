"""
Duelyst CC0 Asset Importer for Godot 4 (Rift Survivor - HD-2D Remaster)
- Converts selected Cocos2d Format-2 .plist/.png atlases (units, tier2 generals,
  animated obelisk/crystal structures, treasure chest, FX) into clean un-rotated
  grid spritesheets + JSON metadata with automatic foot-anchor detection.
- Extracts crisp 48x48 icons & copies @2x HD portraits, hex avatars, crests, bgs.
- Composites 4 non-repeating HD coliseum floor plates (1120x680 -> crisp 2x on
  2240x1360 arena) directly from Counterplay Games' real 4K (3840x2160) Duelyst
  hand-painted battlemaps + glowing fissure overlays + subtle temple masonry!
- Generates a buttery soft 256x256 PointLight2D radial light texture.
- Batch-converts .m4a audio via ffmpeg.
"""

import json
import math
import plistlib
import re
import shutil
import subprocess
from collections import defaultdict
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance

PROJECT_ROOT = Path(__file__).resolve().parent.parent
MANIFEST_PATH = Path(__file__).resolve().parent / "asset_manifest.json"
FFMPEG_BIN = shutil.which("ffmpeg") or r"C:\ffmpeg\bin\ffmpeg.exe"

NUM_PAIR_RE = re.compile(r"\{(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)\}")
RECT_RE = re.compile(
    r"\{\{(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)\},\{(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)\}\}"
)


def parse_pair(s: str):
    m = NUM_PAIR_RE.search(s)
    return (int(round(float(m.group(1)))), int(round(float(m.group(2)))))


def parse_rect(s: str):
    m = RECT_RE.search(s)
    return tuple(int(round(float(m.group(i)))) for i in range(1, 5))


def extract_frame_image(atlas: Image.Image, info: dict) -> Image.Image:
    x, y, w, h = parse_rect(info["frame"])
    src_w, src_h = parse_pair(info["sourceSize"])
    rotated = bool(info.get("rotated", False))
    scx, scy, _, _ = parse_rect(info.get("sourceColorRect", f"{{{{0,0}},{{{w},{h}}}}}"))

    if rotated:
        crop = atlas.crop((x, y, x + h, y + w)).transpose(Image.Transpose.ROTATE_90)
    else:
        crop = atlas.crop((x, y, x + w, y + h))

    canvas = Image.new("RGBA", (src_w, src_h), (0, 0, 0, 0))
    canvas.paste(crop, (scx, scy))
    return canvas


def find_foot_y(images: list[Image.Image], default_y: int) -> int:
    bottoms = []
    for img in images:
        bbox = img.getbbox()
        if bbox:
            bottoms.append(bbox[3])
    if not bottoms:
        return default_y
    bottoms.sort()
    return bottoms[len(bottoms) // 2]


def pack_frames_to_grid(frames: list[Image.Image], cell_w: int, cell_h: int, max_cols: int = 16):
    total = len(frames)
    cols = min(max(total, 1), max_cols)
    rows = math.ceil(total / cols)
    sheet = Image.new("RGBA", (cols * cell_w, rows * cell_h), (0, 0, 0, 0))
    for idx, img in enumerate(frames):
        c = idx % cols
        r = idx // cols
        if img.size != (cell_w, cell_h):
            ox = (cell_w - img.width) // 2
            oy = cell_h - img.height
            sheet.paste(img, (c * cell_w + ox, r * cell_h + oy))
        else:
            sheet.paste(img, (c * cell_w, r * cell_h))
    return sheet, cols, rows


def import_unit_from_dir(src_dir: Path, unit_id: str, out_dir: Path):
    plist_path = src_dir / f"{unit_id}.plist"
    png_path = src_dir / f"{unit_id}.png"
    with open(plist_path, "rb") as fp:
        pl = plistlib.load(fp)
    atlas = Image.open(png_path).convert("RGBA")

    grouped = defaultdict(list)
    for key, info in pl["frames"].items():
        m = re.search(r"_([a-zA-Z]+?)_(\d+)\.png$", key)
        if m:
            anim_name = m.group(1).lower()
            frame_num = int(m.group(2))
        else:
            m2 = re.search(r"(\d+)\.png$", key)
            anim_name = "idle"
            frame_num = int(m2.group(1)) if m2 else 0
        grouped[anim_name].append((frame_num, key, info))

    keep_order = ["idle", "breathing", "run", "attack", "hit", "death", "open", "opening"]
    ordered_anims = [a for a in keep_order if a in grouped]
    for k in sorted(grouped.keys()):
        if k not in ordered_anims:
            ordered_anims.append(k)

    all_frames = []
    anim_meta = {}
    anchor_samples = []
    max_w, max_h = 0, 0

    for anim_name in ordered_anims:
        entries = sorted(grouped[anim_name], key=lambda item: item[0])
        start_idx = len(all_frames)
        for _, _, info in entries:
            img = extract_frame_image(atlas, info)
            max_w = max(max_w, img.width)
            max_h = max(max_h, img.height)
            all_frames.append(img)
            if anim_name in ("idle", "breathing", "run"):
                anchor_samples.append(img)
        fps = 12.0 if anim_name in ("attack", "death", "hit") else 10.0
        loop = anim_name in ("idle", "breathing", "run")
        anim_meta[anim_name] = {
            "start": start_idx,
            "count": len(entries),
            "fps": fps,
            "loop": loop,
        }

    if "idle" not in anim_meta and "breathing" in anim_meta:
        anim_meta["idle"] = dict(anim_meta["breathing"])
    elif "idle" not in anim_meta and ordered_anims:
        anim_meta["idle"] = dict(anim_meta[ordered_anims[0]])
    if "run" not in anim_meta and "idle" in anim_meta:
        anim_meta["run"] = dict(anim_meta["idle"])

    foot_y = find_foot_y(anchor_samples or all_frames, max_h - 6)
    sheet, cols, rows = pack_frames_to_grid(all_frames, max_w, max_h, max_cols=16)

    out_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(out_dir / f"{unit_id}.png", optimize=True)
    meta = {
        "id": unit_id,
        "cell_w": max_w,
        "cell_h": max_h,
        "cols": cols,
        "rows": rows,
        "foot_y": foot_y,
        "animations": anim_meta,
    }
    with open(out_dir / f"{unit_id}.json", "w", encoding="utf-8") as fp:
        json.dump(meta, fp, indent=2)
    return len(all_frames), (max_w, max_h), foot_y


def import_fx(src_root: Path, fx_id: str, out_dir: Path):
    plist_path = src_root / "fx" / f"{fx_id}.plist"
    png_path = src_root / "fx" / f"{fx_id}.png"
    with open(plist_path, "rb") as fp:
        pl = plistlib.load(fp)
    atlas = Image.open(png_path).convert("RGBA")

    entries = []
    for key, info in pl["frames"].items():
        m = re.search(r"(\d+)\.png$", key)
        idx = int(m.group(1)) if m else 0
        entries.append((idx, key, info))
    entries.sort(key=lambda item: (item[0], item[1]))

    frames = []
    max_w, max_h = 0, 0
    for _, _, info in entries:
        img = extract_frame_image(atlas, info)
        max_w = max(max_w, img.width)
        max_h = max(max_h, img.height)
        frames.append(img)

    sheet, cols, rows = pack_frames_to_grid(frames, max_w, max_h, max_cols=12)
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(out_dir / f"{fx_id}.png", optimize=True)
    meta = {
        "id": fx_id,
        "cell_w": max_w,
        "cell_h": max_h,
        "cols": cols,
        "rows": rows,
        "count": len(frames),
        "fps": 18.0,
    }
    with open(out_dir / f"{fx_id}.json", "w", encoding="utf-8") as fp:
        json.dump(meta, fp, indent=2)
    return len(frames), (max_w, max_h)


def import_icon(src_root: Path, icon_id: str, out_dir: Path):
    plist_path = src_root / "icons" / f"{icon_id}.plist"
    png_path = src_root / "icons" / f"{icon_id}.png"
    with open(plist_path, "rb") as fp:
        pl = plistlib.load(fp)
    atlas = Image.open(png_path).convert("RGBA")

    entries = sorted(pl["frames"].items(), key=lambda kv: kv[0])
    best_img = None
    best_score = -1
    for _, info in entries[:5]:
        img = extract_frame_image(atlas, info)
        alpha = img.getchannel("A")
        pixels = alpha.get_flattened_data() if hasattr(alpha, "get_flattened_data") else alpha.getdata()
        score = sum(1 for px in pixels if px > 32)
        if score > best_score:
            best_score = score
            best_img = img

    out_dir.mkdir(parents=True, exist_ok=True)
    best_img.save(out_dir / f"{icon_id}.png", optimize=True)


def build_painted_coliseum_floors(src_root: Path, out_dir: Path):
    """
    Build 4 full non-repeating HD coliseum floor plates (1120x680) composited from
    Counterplay Games' real 4K Duelyst battlemap terrain + glowing fissure layers
    + subtle engraved temple grid & edge vignette for top-notch readability.
    """
    out_dir.mkdir(parents=True, exist_ok=True)
    maps_root = src_root / "maps"

    specs = {
        "lyonar": {
            "bg": "battlemap0_background@2x.png",
            "mid": "battlemap0_middleground@2x.png",
            "glow": None,
            "crop": (180, 780, 3660, 2080),
            "tint": (0.62, 0.56, 0.44),
            "brightness": 0.62,
            "contrast": 1.18,
            "grid_col": (165, 138, 72, 26),
        },
        "songhai": {
            "bg": "redrock/background@2x.jpg",
            "mid": "redrock/midground@2x.png",
            "glow": "redrock/midground_glow@2x.png",
            "crop": (180, 760, 3660, 2060),
            "tint": (0.68, 0.44, 0.46),
            "brightness": 0.60,
            "contrast": 1.24,
            "grid_col": (190, 72, 78, 28),
        },
        "abyssian": {
            "bg": "abyssian/background@2x.jpg",
            "mid": "abyssian/midground@2x.png",
            "glow": "abyssian/midground_cracks_glow@2x.png",
            "crop": (180, 740, 3660, 2060),
            "tint": (0.58, 0.46, 0.72),
            "brightness": 0.64,
            "contrast": 1.25,
            "grid_col": (148, 86, 205, 30),
        },
        "vanar": {
            "bg": "vanar/background@2x.jpg",
            "mid": "vanar/midground@2x.png",
            "glow": None,
            "crop": (180, 720, 3660, 2060),
            "tint": (0.46, 0.60, 0.74),
            "brightness": 0.56,
            "contrast": 1.22,
            "grid_col": (90, 178, 215, 28),
        },
    }

    target_size = (1120, 680)
    for biome, cfg in specs.items():
        bg_im = Image.open(maps_root / cfg["bg"]).convert("RGBA")
        mid_im = Image.open(maps_root / cfg["mid"]).convert("RGBA")
        if bg_im.size != mid_im.size:
            bg_im = bg_im.resize(mid_im.size, Image.Resampling.LANCZOS)
        comp = Image.alpha_composite(bg_im, mid_im)

        # Crop solid hand-painted terrain plane and resize cleanly to 1120x680
        cropped = comp.crop(cfg["crop"]).resize(target_size, Image.Resampling.LANCZOS)

        # Apply moody dark coliseum grade so sprites & PointLight2D glow dramatically
        cropped = ImageEnhance.Contrast(cropped).enhance(cfg["contrast"])
        cropped = ImageEnhance.Brightness(cropped).enhance(cfg["brightness"])
        cropped = ImageEnhance.Color(cropped).enhance(0.82)

        # Subtle color mood tint
        r_m, g_m, b_m = cfg["tint"]
        r, g, b, a = cropped.split()
        r = r.point(lambda v: min(255, int(v * r_m * 1.45)))
        g = g.point(lambda v: min(255, int(v * g_m * 1.45)))
        b = b.point(lambda v: min(255, int(v * b_m * 1.45)))
        graded = Image.merge("RGBA", (r, g, b, a))

        # Overlay real Duelyst hand-painted glowing ground cracks on top (un-darkened!)
        if cfg["glow"]:
            glow_im = Image.open(maps_root / cfg["glow"]).convert("RGBA")
            glow_crop = glow_im.crop(cfg["crop"]).resize(target_size, Image.Resampling.LANCZOS)
            # Soften glow opacity to ~65% so it looks like smoldering ancient veins
            ga = glow_crop.getchannel("A").point(lambda v: int(v * 0.68))
            glow_crop.putalpha(ga)
            graded = Image.alpha_composite(graded, glow_crop)

        # Add delicate architectural temple flagstone grid & subtle dark edge rim
        overlay = Image.new("RGBA", target_size, (0, 0, 0, 0))
        draw = ImageDraw.Draw(overlay)
        w, h = target_size
        gc = cfg["grid_col"]
        step = 56
        for x in range(0, w, step):
            draw.line([(x, 0), (x, h)], fill=gc, width=1)
        for y in range(0, h, step):
            draw.line([(0, y), (w, y)], fill=gc, width=1)

        # Subtle temple border framing inside the plate
        draw.rectangle([10, 10, w - 11, h - 11], outline=(gc[0], gc[1], gc[2], 70), width=2)
        draw.rectangle([18, 18, w - 19, h - 19], outline=(0, 0, 0, 95), width=2)

        # Soft inset border shadow around all 4 edges for 3D coliseum wall depth
        for inset in range(28):
            alpha_s = int((1.0 - inset / 28.0) ** 2 * 135)
            draw.rectangle([inset, inset, w - 1 - inset, h - 1 - inset], outline=(4, 5, 10, alpha_s), width=1)

        final_img = Image.alpha_composite(graded, overlay).convert("RGB")
        final_img.save(out_dir / f"floor_{biome}.png", optimize=True)
        if biome == "abyssian":
            final_img.save(out_dir / "arena_floor_tile.png", optimize=True)
        print(f"  baked 4K-sourced floor_{biome}.png {target_size}")


def generate_soft_point_light(out_path: Path, size: int = 256):
    """Generate a smooth quadratic radial light texture for Godot PointLight2D."""
    out_path.parent.mkdir(parents=True, exist_ok=True)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    half = size / 2.0
    for y in range(size):
        dy = (y - half + 0.5) / half
        for x in range(size):
            dx = (x - half + 0.5) / half
            d = math.sqrt(dx * dx + dy * dy)
            if d < 1.0:
                v = ((1.0 - d) ** 2.2)
                c = int(round(v * 255))
                px[x, y] = (c, c, c, c)
    img.save(out_path, optimize=True)


def convert_audio(src_path: Path, dst_path: Path, is_music: bool):
    if dst_path.exists() and dst_path.stat().st_size > 0:
        return
    dst_path.parent.mkdir(parents=True, exist_ok=True)
    if is_music:
        cmd = [FFMPEG_BIN, "-y", "-loglevel", "error", "-i", str(src_path), "-c:a", "libvorbis", "-q:a", "4", str(dst_path)]
    else:
        cmd = [FFMPEG_BIN, "-y", "-loglevel", "error", "-i", str(src_path), "-ar", "44100", "-ac", "1", "-c:a", "pcm_s16le", str(dst_path)]
    subprocess.run(cmd, check=True)


def main():
    with open(MANIFEST_PATH, "r", encoding="utf-8") as fp:
        manifest = json.load(fp)
    src_root = Path(manifest["source_root"])
    art_root = PROJECT_ROOT / "assets" / "art"
    audio_root = PROJECT_ROOT / "assets" / "audio"

    print(f"[1/7] Checking/importing {len(manifest['units'])} unit & structure spritesheets...")
    for uid in manifest["units"]:
        if not (art_root / "units" / f"{uid}.png").exists():
            cnt, sz, fy = import_unit_from_dir(src_root / "units", uid, art_root / "units")
            print(f"  imported unit {uid}: {cnt} frames, cell={sz}, foot_y={fy}")

    print(f"[2/7] Checking/importing {len(manifest.get('props', []))} animated props...")
    for prop in manifest.get("props", []):
        pid = prop["id"]
        if not (art_root / "units" / f"{pid}.png").exists():
            cnt, sz, fy = import_unit_from_dir(src_root / prop["src_dir"], pid, art_root / "units")
            print(f"  imported prop {pid}: {cnt} frames, cell={sz}, foot_y={fy}")

    print(f"[3/7] Checking/importing {len(manifest['fx'])} spell FX spritesheets...")
    for fid in manifest["fx"]:
        if not (art_root / "fx" / f"{fid}.png").exists():
            import_fx(src_root, fid, art_root / "fx")

    print(f"[4/7] Checking/extracting {len(manifest['icons'])} icons...")
    for iid in manifest["icons"]:
        if not (art_root / "icons" / f"{iid}.png").exists():
            import_icon(src_root, iid, art_root / "icons")

    print("[5/7] Copying @2x HD portraits, hex avatars, faction crests & backgrounds...")
    (art_root / "portraits").mkdir(parents=True, exist_ok=True)
    for item in manifest["portraits"]:
        shutil.copy2(src_root / item["src"], art_root / "portraits" / item["dst"])
    (art_root / "crests").mkdir(parents=True, exist_ok=True)
    for item in manifest.get("crests", []):
        shutil.copy2(src_root / item["src"], art_root / "crests" / item["dst"])
    (art_root / "backgrounds").mkdir(parents=True, exist_ok=True)
    for item in manifest["backgrounds"]:
        shutil.copy2(src_root / item["src"], art_root / "backgrounds" / item["dst"])

    print("[6/7] Baking 4 HD hand-painted coliseum floor plates from 4K Duelyst maps + PointLight2D cookie...")
    build_painted_coliseum_floors(src_root, art_root / "arena")
    generate_soft_point_light(art_root / "arena" / "point_light_soft.png", 256)

    print(f"[7/7] Ensuring {len(manifest['sfx'])} SFX & {len(manifest['music'])} Music tracks exist...")
    for name, rel in manifest["sfx"].items():
        convert_audio(src_root / "sfx" / rel, audio_root / "sfx" / f"{name}.wav", is_music=False)
    for name, rel in manifest["music"].items():
        convert_audio(src_root / "music" / rel, audio_root / "music" / f"{name}.ogg", is_music=True)

    print("HD-2D REMASTERED ASSETS IMPORTED SUCCESSFULLY!")


if __name__ == "__main__":
    main()
