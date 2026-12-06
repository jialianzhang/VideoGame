#!/usr/bin/env node
/**
 * Offline PixelFX Baker for Rift Survivor (Godot 4)
 * - Pulls patch-gg/pixelfx (MIT) into gitignored tools/.cache/pixelfx if missing
 * - Renders curated pixel-art VFX with custom 4-faction palettes directly onto transparency
 * - Uniformly tight-crops every animation, computes exact pivot offset for Godot AnimatedSprite2D,
 *   and writes PNG spritesheet + SpriteLoader-compatible JSON to assets/art/fx/pixelfx/
 */

import { existsSync, mkdirSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { execSync } from "node:child_process";

const __dirname = dirname(fileURLToPath(import.meta.url));
const PROJECT_ROOT = resolve(__dirname, "..");
const CACHE_DIR = join(__dirname, ".cache", "pixelfx");
const OUT_DIR = join(PROJECT_ROOT, "assets", "art", "fx", "pixelfx");

function ensurePixelfxRepo() {
  if (!existsSync(join(CACHE_DIR, "tools", "lib", "fxlib.mjs"))) {
    mkdirSync(dirname(CACHE_DIR), { recursive: true });
    console.log("[pixelfx] Cloning patch-gg/pixelfx into tools/.cache/pixelfx ...");
    execSync(`git clone --depth 1 https://github.com/patch-gg/pixelfx.git "${CACHE_DIR}"`, {
      stdio: "inherit",
    });
  }
}

// 4-faction curated dark-to-bright color ramps (matched to Rift Survivor biomes & units)
const PALETTES = {
  lyonar:   ["#241606", "#5c390c", "#996414", "#d49824", "#f2c94c", "#ffe680", "#fff7c8", "#ffffff"],
  songhai:  ["#24060d", "#5a1020", "#9c1b30", "#dc2f46", "#ff5e62", "#ff9b8a", "#ffd4c8", "#ffffff"],
  abyssian: ["#10051c", "#2b0d4c", "#521a8c", "#8334d6", "#b266ff", "#d7a6ff", "#f2ddff", "#ffffff"],
  vanar:    ["#061428", "#10325c", "#1d60a0", "#3398dc", "#56ccf2", "#9ceeff", "#dcfbff", "#ffffff"],
  heal:     ["#062014", "#0e4d2e", "#19874f", "#2ec976", "#5ef2a5", "#a8ffd0", "#e0ffef", "#ffffff"],
  frenzy:   ["#2a0904", "#6b1b0a", "#b53610", "#e85d18", "#ff8f2b", "#ffc452", "#ffebb0", "#ffffff"],
  gold:     ["#261404", "#5c3208", "#9e5c0c", "#d99116", "#f7c438", "#ffe47a", "#fff6c4", "#ffffff"],
  crit:     ["#2e0808", "#6e1810", "#b83614", "#eb681e", "#ffa92e", "#ffe066", "#fff6ba", "#ffffff"],
  hit:      ["#3a1410", "#8a2b1c", "#d65624", "#ff8f3a", "#ffd66b", "#fff2b2", "#ffffff"],
  poof:     ["#0e0918", "#241938", "#453166", "#6f5299", "#a382cc", "#d3bdf0", "#f2e8ff", "#ffffff"],
  dust:     ["#181520", "#322c40", "#554d69", "#7d7394", "#a99fc0", "#d4cce6", "#f2eefc", "#ffffff"],
};

// Curated Tier 1 / 2 / 3 PixelFX baking specs
const SPECS = [
  // ================= TIER 1: GAMEPLAY CRITICAL (HIGH READABILITY) =================
  {
    out: "pfx_proj_crimson",
    id: "projectiles/plasma-shot",
    sampleFps: 18,
    playFps: 18,
    loop: true,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.songhai, size: 7, seed: 3 },
  },
  {
    out: "pfx_proj_frost",
    id: "projectiles/plasma-shot",
    sampleFps: 18,
    playFps: 18,
    loop: true,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.vanar, size: 7, seed: 7 },
  },
  {
    out: "pfx_proj_shadow",
    id: "projectiles/plasma-shot",
    sampleFps: 18,
    playFps: 18,
    loop: true,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.abyssian, size: 7, seed: 11 },
  },
  {
    out: "pfx_portal_lyonar",
    id: "spawn/spawn-portal",
    sampleFps: 10,
    playFps: 24,
    tStart: 0.08,
    tEnd: 2.30,
    loop: false,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.lyonar, width: 26, seed: 2 },
  },
  {
    out: "pfx_portal_songhai",
    id: "spawn/spawn-portal",
    sampleFps: 10,
    playFps: 24,
    tStart: 0.08,
    tEnd: 2.30,
    loop: false,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.songhai, width: 26, seed: 4 },
  },
  {
    out: "pfx_portal_abyssian",
    id: "spawn/spawn-portal",
    sampleFps: 10,
    playFps: 24,
    tStart: 0.08,
    tEnd: 2.30,
    loop: false,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.abyssian, width: 26, seed: 6 },
  },
  {
    out: "pfx_portal_vanar",
    id: "spawn/spawn-portal",
    sampleFps: 10,
    playFps: 24,
    tStart: 0.08,
    tEnd: 2.30,
    loop: false,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.vanar, width: 26, seed: 8 },
  },
  {
    out: "pfx_boss_spawn",
    id: "shadow/dark-explosion",
    sampleFps: 12,
    playFps: 22,
    tStart: 0.05,
    tEnd: 2.40,
    loop: false,
    additive: false,
    anchorDelta: [0, -34],
    options: { palette: PALETTES.songhai, seed: 5 },
  },
  {
    out: "pfx_boss_ice_burst",
    id: "ice/frost-nova",
    sampleFps: 14,
    playFps: 22,
    tStart: 0.05,
    tEnd: 1.75,
    loop: false,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.vanar, seed: 3 },
  },

  // ================= TIER 2: HIGH IMPACT & FEEDBACK =================
  {
    // Replaces vector-white fx_crossslash with crisp Songhai pixel double-slash
    out: "pfx_cross_slash",
    id: "melee/double-slash",
    sampleFps: 24,
    playFps: 26,
    tStart: 0.04,
    tEnd: 0.65,
    loop: false,
    additive: false,
    anchorDelta: [34, -23],
    options: {
      palette: ["#2a0612", "#681028", "#b41d3c", "#f03a58", "#ff8496", "#ffd6dc", "#ffffff"],
      sparks: ["#fff3a6", "#ffe26b", "#ff8a2a", "#f2561d"],
      seed: 6,
    },
  },
  {
    out: "pfx_crit_hit",
    id: "impacts/crit-hit",
    sampleFps: 24,
    playFps: 26,
    tStart: 0.0,
    tEnd: 0.62,
    loop: false,
    additive: true,
    anchorDelta: [0, -26],
    options: { palette: PALETTES.crit, height: 26, aim: 0.15, seed: 3 },
  },
  {
    out: "pfx_death_poof",
    id: "spawn/poof",
    sampleFps: 18,
    playFps: 22,
    tStart: 0.0,
    tEnd: 0.95,
    loop: false,
    additive: false,
    anchorDelta: [0, -18],
    options: { palette: PALETTES.poof, seed: 4 },
  },
  {
    out: "pfx_boss_death",
    id: "explosions/plasma-explosion",
    sampleFps: 18,
    playFps: 20,
    tStart: 0.0,
    tEnd: 1.65,
    loop: false,
    additive: false,
    anchorDelta: [0, -32],
    options: { palette: PALETTES.frenzy, seed: 9 },
  },
  {
    out: "pfx_ice_crystal",
    id: "ice/ice-crystal",
    sampleFps: 10,
    playFps: 12,
    loop: true,
    additive: false,
    anchorDelta: [0, -28],
    options: { palette: PALETTES.vanar, seed: 2 },
  },
  {
    out: "pfx_ice_shatter",
    id: "ice/ice-shatter",
    sampleFps: 18,
    playFps: 24,
    tStart: 0.56,
    tEnd: 1.50,
    loop: false,
    additive: false,
    anchorDelta: [0, -16],
    options: { palette: PALETTES.vanar, seed: 6 },
  },
  {
    out: "pfx_dash_burst",
    id: "impacts/heavy-landing",
    sampleFps: 20,
    playFps: 26,
    tStart: 0.0,
    tEnd: 0.72,
    loop: false,
    additive: false,
    anchorDelta: [0, -4],
    options: { palette: PALETTES.dust, seed: 5 },
  },
  {
    out: "pfx_orb_gold",
    id: "pickups/gem-spin",
    sampleFps: 10,
    playFps: 12,
    loop: true,
    additive: false,
    anchorDelta: [0, -18],
    options: { palette: PALETTES.gold, seed: 6 },
  },
  {
    out: "pfx_collect_burst",
    id: "pickups/collect-burst",
    sampleFps: 20,
    playFps: 24,
    tStart: 0.0,
    tEnd: 0.72,
    loop: false,
    additive: true,
    anchorDelta: [0, -18],
    options: { palette: PALETTES.gold, seed: 3 },
  },
  {
    out: "pfx_shrine_holy",
    id: "holy/holy-pillar",
    sampleFps: 12,
    playFps: 20,
    tStart: 0.25,
    tEnd: 2.35,
    loop: false,
    additive: true,
    anchorDelta: [0, -10],
    options: { palette: PALETTES.lyonar, shafts: 7, seed: 3 },
  },
  {
    out: "pfx_shrine_heal",
    id: "holy/heal-aoe",
    sampleFps: 14,
    playFps: 20,
    tStart: 0.0,
    tEnd: 1.85,
    loop: false,
    additive: true,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.heal, seed: 4 },
  },
  {
    out: "pfx_shrine_frenzy",
    id: "fire/fire-ring",
    sampleFps: 14,
    playFps: 22,
    tStart: 0.0,
    tEnd: 1.85,
    loop: false,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.frenzy, seed: 5 },
  },
  {
    out: "pfx_shrine_shadow",
    id: "arcane/mana-burst",
    sampleFps: 18,
    playFps: 22,
    tStart: 0.0,
    tEnd: 1.35,
    loop: false,
    additive: false,
    anchorDelta: [0, -18],
    options: { palette: PALETTES.abyssian, seed: 7 },
  },
  {
    out: "pfx_rune_lyonar",
    id: "arcane/rune-circle",
    sampleFps: 8,
    playFps: 10,
    loop: true,
    additive: true,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.lyonar, seed: 2 },
  },
  {
    out: "pfx_rune_songhai",
    id: "arcane/rune-circle",
    sampleFps: 8,
    playFps: 10,
    loop: true,
    additive: true,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.songhai, seed: 4 },
  },
  {
    out: "pfx_rune_abyssian",
    id: "arcane/rune-circle",
    sampleFps: 8,
    playFps: 10,
    loop: true,
    additive: true,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.abyssian, seed: 6 },
  },
  {
    out: "pfx_rune_vanar",
    id: "arcane/rune-circle",
    sampleFps: 8,
    playFps: 10,
    loop: true,
    additive: true,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.vanar, seed: 8 },
  },
  {
    out: "pfx_destruct_break",
    id: "impacts/blunt-hit",
    sampleFps: 20,
    playFps: 24,
    tStart: 0.0,
    tEnd: 0.65,
    loop: false,
    additive: false,
    anchorDelta: [0, -18],
    options: { palette: PALETTES.gold, seed: 4 },
  },
  {
    out: "pfx_shield_block",
    id: "impacts/shield-block",
    sampleFps: 20,
    playFps: 24,
    tStart: 0.0,
    tEnd: 0.75,
    loop: false,
    additive: true,
    anchorDelta: [0, -28],
    options: { palette: PALETTES.lyonar, seed: 2 },
  },

  // ================= TIER 3: LOW-CLUTTER MICRO-FX & BRAZIERS =================
  {
    out: "pfx_hit_spark",
    id: "impacts/hit-spark",
    sampleFps: 24,
    playFps: 28,
    tStart: 0.0,
    tEnd: 0.34,
    loop: false,
    additive: false,
    anchorDelta: [0, -20],
    options: { palette: PALETTES.hit, height: 20, aim: 0.1, seed: 4 },
  },
  {
    out: "pfx_brazier_lyonar",
    id: "fire/brazier",
    sampleFps: 10,
    playFps: 12,
    loop: true,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.lyonar, seed: 2 },
  },
  {
    out: "pfx_brazier_songhai",
    id: "fire/brazier",
    sampleFps: 10,
    playFps: 12,
    loop: true,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.frenzy, seed: 4 },
  },
  {
    out: "pfx_brazier_abyssian",
    id: "fire/brazier",
    sampleFps: 10,
    playFps: 12,
    loop: true,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.abyssian, seed: 6 },
  },
  {
    out: "pfx_brazier_vanar",
    id: "fire/brazier",
    sampleFps: 10,
    playFps: 12,
    loop: true,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.vanar, seed: 8 },
  },

  // ================= TIER 5 MYTHIC ULTIMATE PIXELFX =================
  {
    out: "pfx_mythic_smite",
    id: "holy/smite",
    sampleFps: 16,
    playFps: 24,
    tStart: 0.36,
    tEnd: 1.90,
    loop: false,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.lyonar, seed: 9 },
  },
  {
    out: "pfx_mythic_flame_pillar",
    id: "fire/flame-pillar",
    sampleFps: 14,
    playFps: 22,
    tStart: 0.44,
    tEnd: 2.30,
    loop: false,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.frenzy, height: 135, seed: 5 },
  },
  {
    out: "pfx_mythic_black_hole",
    id: "shadow/black-hole",
    sampleFps: 8,
    playFps: 12,
    loop: true,
    additive: false,
    anchorDelta: [0, -70],
    options: { palette: PALETTES.abyssian, seed: 4 },
  },
  {
    out: "pfx_mythic_ice_spikes",
    id: "ice/ice-spikes",
    sampleFps: 14,
    playFps: 22,
    tStart: 0.04,
    tEnd: 1.72,
    loop: false,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.vanar, reach: 170, height: 56, seed: 3 },
  },
  {
    out: "pfx_mythic_thunder",
    id: "lightning/thunderclap",
    sampleFps: 18,
    playFps: 24,
    tStart: 0.08,
    tEnd: 1.40,
    loop: false,
    additive: false,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.lyonar, reach: 104, seed: 6 },
  },
  {
    out: "pfx_mythic_cleave",
    id: "melee/heavy-cleave",
    sampleFps: 18,
    playFps: 24,
    tStart: 0.24,
    tEnd: 1.32,
    loop: false,
    additive: false,
    anchorDelta: [44, -12],
    options: { palette: PALETTES.songhai, seed: 5 },
  },
  {
    out: "pfx_mythic_starfall",
    id: "arcane/star-fall",
    sampleFps: 14,
    playFps: 22,
    tStart: 0.06,
    tEnd: 1.80,
    loop: false,
    additive: true,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.gold, seed: 13 },
  },
];

function findBounds(frames, w, h) {
  let x0 = w, y0 = h, x1 = -1, y1 = -1;
  for (const f of frames) {
    const d = f.clear;
    for (let y = 0; y < h; y++) {
      for (let x = 0; x < w; x++) {
        if (d[(y * w + x) * 4 + 3] > 6) {
          if (x < x0) x0 = x;
          if (x > x1) x1 = x;
          if (y < y0) y0 = y;
          if (y > y1) y1 = y;
        }
      }
    }
  }
  if (x1 < x0 || y1 < y0) return { x0: 0, y0: 0, cw: w, ch: h };
  // Pad by 2px safely inside frame bounds
  x0 = Math.max(0, x0 - 2);
  y0 = Math.max(0, y0 - 2);
  x1 = Math.min(w - 1, x1 + 2);
  y1 = Math.min(h - 1, y1 + 2);
  return { x0, y0, cw: x1 - x0 + 1, ch: y1 - y0 + 1 };
}

async function main() {
  ensurePixelfxRepo();
  const fxlibUrl = pathToFileURL(join(CACHE_DIR, "tools", "lib", "fxlib.mjs")).href;
  const pngUrl = pathToFileURL(join(CACHE_DIR, "tools", "lib", "png.mjs")).href;
  const { loadEffect, renderFrames } = await import(fxlibUrl);
  const { encodePNG } = await import(pngUrl);

  mkdirSync(OUT_DIR, { recursive: true });
  console.log(`[pixelfx] Baking ${SPECS.length} spritesheets to ${OUT_DIR}`);

  let totalBytes = 0;
  for (const spec of SPECS) {
    const fx = await loadEffect(spec.id);
    const rendered = renderFrames(fx, {
      fps: spec.sampleFps,
      bg: "none",
      actor: false,
      options: spec.options ?? {},
    });

    let kept = rendered.frames;
    if (spec.tStart !== undefined || spec.tEnd !== undefined) {
      const t0 = spec.tStart ?? 0;
      const t1 = spec.tEnd ?? 9999;
      kept = kept.filter((f) => f.t >= t0 - 1e-4 && f.t <= t1 + 1e-4);
      if (kept.length === 0) kept = rendered.frames;
    }

    const { x0, y0, cw, ch } = findBounds(kept, rendered.w, rendered.h);
    const count = kept.length;
    const cols = Math.min(count, 10);
    const rows = Math.ceil(count / cols);
    const sheetW = cols * cw;
    const sheetH = rows * ch;
    const sheet = new Uint8ClampedArray(sheetW * sheetH * 4);

    for (let i = 0; i < count; i++) {
      const src = kept[i].clear;
      const gx = (i % cols) * cw;
      const gy = Math.floor(i / cols) * ch;
      for (let yy = 0; yy < ch; yy++) {
        const sy = y0 + yy;
        for (let xx = 0; xx < cw; xx++) {
          const sx = x0 + xx;
          const si = (sy * rendered.w + sx) * 4;
          const di = ((gy + yy) * sheetW + (gx + xx)) * 4;
          sheet[di] = src[si];
          sheet[di + 1] = src[si + 1];
          sheet[di + 2] = src[si + 2];
          sheet[di + 3] = src[si + 3];
        }
      }
    }

    // Pivot inside trimmed cell so AnimatedSprite2D (centered=true) places anchor at node (0,0)
    const [ox, oy] = fx.meta.origin;
    const [adx, ady] = spec.anchorDelta ?? [0, 0];
    const pivotInCellX = ox + adx - x0;
    const pivotInCellY = oy + ady - y0;
    const offsetX = Math.round((cw * 0.5 - pivotInCellX) * 10) / 10;
    const offsetY = Math.round((ch * 0.5 - pivotInCellY) * 10) / 10;

    const pngBuf = encodePNG(sheetW, sheetH, sheet);
    const pngPath = join(OUT_DIR, `${spec.out}.png`);
    const jsonPath = join(OUT_DIR, `${spec.out}.json`);
    writeFileSync(pngPath, pngBuf);

    const meta = {
      id: spec.out,
      source: spec.id,
      cell_w: cw,
      cell_h: ch,
      cols,
      rows,
      count,
      fps: spec.playFps ?? spec.sampleFps,
      loop: Boolean(spec.loop ?? fx.meta.loop),
      additive: Boolean(spec.additive),
      offset_x: offsetX,
      offset_y: offsetY,
    };
    writeFileSync(jsonPath, JSON.stringify(meta, null, 2));
    totalBytes += pngBuf.length;
    console.log(
      `  ✓ ${spec.out.padEnd(22)} (${spec.id.padEnd(28)}) ${count}f @${meta.fps}fps cell=${cw}x${ch} off=(${offsetX},${offsetY}) ${(pngBuf.length / 1024).toFixed(1)}KB`
    );
  }
  console.log(`[pixelfx] Done! Baked ${SPECS.length} sheets (${(totalBytes / 1024).toFixed(1)} KB total).`);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
