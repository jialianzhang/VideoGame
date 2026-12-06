#!/usr/bin/env node
/**
 * Dual-Buffer Offline PixelFX Baker for Rift Survivor (Godot 4.7 Forward+)
 * - Pulls patch-gg/pixelfx (MIT) into gitignored tools/.cache/pixelfx if missing
 * - Extracts TRUE Dual Buffers from fxlib:
 *     1) <id>.png       : Crisp unpremultiplied RGBA base color/smoke/dark-core layer (raw)
 *     2) <id>_light.png : Pure additive RGB glow layer (light) for blend_add + HDR Bloom
 *     3) <id>.json      : Frame grid, exact pixel pivot (pivot_u/v & offset_x/y), mode, impact_time
 * - Preserves pixelfx native multi-tone palettes (dark cores, ash/smoke, contrast sparks)
 * - Auto-fits every atlas strictly <= 4096x4096
 */

import { existsSync, mkdirSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { execSync } from "node:child_process";

const __dirname = dirname(fileURLToPath(import.meta.url));
const PROJECT_ROOT = resolve(__dirname, "..");
const CACHE_DIR = join(__dirname, ".cache", "pixelfx");
const OUT_DIR = join(PROJECT_ROOT, "assets", "art", "fx", "pixelfx");
const MAX_ATLAS_DIM = 4096;

function ensurePixelfxRepo() {
  if (!existsSync(join(CACHE_DIR, "tools", "lib", "fxlib.mjs"))) {
    mkdirSync(dirname(CACHE_DIR), { recursive: true });
    console.log("[pixelfx] Cloning patch-gg/pixelfx into tools/.cache/pixelfx ...");
    execSync(`git clone --depth 1 https://github.com/patch-gg/pixelfx.git "${CACHE_DIR}"`, {
      stdio: "inherit",
    });
  }
}

// Empty 1x1 dummy actor to suppress stock human silhouettes on standalone overlays (curse / freeze)
const EMPTY_ACTOR = {
  w: 1,
  h: 1,
  x: 0,
  y: 0,
  pixels: new Uint32Array(1),
  mask: { w: 1, h: 1, data: new Uint8Array(1) },
};

// High-contrast structural palettes (deep dark shadows/cores -> vivid midtones -> hot white rim)
// Used ONLY when re-theming an effect to a faction; effects that naturally match use their native palette.
const PALETTES = {
  // Warm golden-amber holy light with deep bronze shadow anchor
  holy_gold: ["#1a1008", "#4d2d0c", "#8f5414", "#d68d22", "#f7c438", "#ffe478", "#fff6c8", "#ffffff"],
  // Crimson-ember Songhai slash/lightning with pitch-wine shadow & warm flame highlight
  crimson_ember: ["#180610", "#4d0d22", "#961834", "#dc2846", "#ff5454", "#ff9978", "#ffdec2", "#ffffff"],
  // Crimson-violet shadow lightning
  crimson_volt: ["#140514", "#4a0c2a", "#8e1848", "#d8295c", "#ff5278", "#ff9cb5", "#ffe0e8", "#ffffff"],
  // Deep void black core + electric violet rim (matching pixelfx VOID structure)
  abyss_void: ["#090512", "#1c0b33", "#401770", "#6e28b5", "#a44ef0", "#d496ff", "#f1dbff", "#ffffff"],
  // Glacial deep navy -> vivid cyan -> snow white
  vanar_ice: ["#0b1430", "#162f66", "#2358a8", "#3590dc", "#5ec8f4", "#a6ecff", "#dcfbff", "#ffffff"],
  // Emerald-gold heal aura
  heal_emerald: ["#081e14", "#104c30", "#1c8552", "#32c478", "#6cf0a8", "#b2ffd4", "#e6fff0", "#ffffff"],
  // Burning hot fire (9-step fire ramp)
  fire_hot: ["#240906", "#5c140c", "#a82414", "#e84a18", "#ff8424", "#ffbe38", "#ffe26b", "#fff4b0", "#ffffff"],
  // Dash wind / cyan-indigo streaks
  dash_wind: ["#1c1638", "#3a2d78", "#4f62d6", "#66b2ff", "#a8e0ff", "#ddf6ff", "#ffffff"],
  // Neutral dark-smoke + warm-gold spark poof
  poof_shadow: ["#120c1c", "#261c38", "#453463", "#6e5299", "#a382d4", "#d6c2f5", "#f4ecff", "#ffffff"],
  poof_gold: ["#1c1410", "#423226", "#735842", "#ab865e", "#d9b478", "#f7dc9e", "#fff4d4", "#ffffff"],
};

// Complete Dual-Buffer PixelFX Manifest
// mode: "billboard" (-19 deg standing card), "directional" (3D 360 deg crossed flight/slash plane), "ground" (low ground projection)
const SPECS = [
  // ================= LYONAR (HOLY GOLD) =================
  {
    out: "pfx_holy_slash",
    id: "melee/sword-slash",
    mode: "directional",
    sampleFps: 26,
    playFps: 28,
    tStart: 0.0,
    tEnd: 0.68,
    loop: false,
    glowBoost: 1.85,
    scaleMult: 1.15,
    anchorDelta: [24, -22],
    options: {
      palette: PALETTES.holy_gold,
      sparks: ["#ffffff", "#fff3a6", "#ffbe38", "#e86a18"],
      seed: 4,
    },
  },
  {
    out: "pfx_holy_sunburst",
    id: "holy/sunburst",
    mode: "billboard",
    sampleFps: 18,
    playFps: 20,
    tStart: 0.0,
    tEnd: 1.45,
    loop: false,
    glowBoost: 2.0,
    scaleMult: 1.25,
    anchorDelta: [0, 0],
    options: { seed: 3 }, // native gold sunburst
  },
  {
    out: "pfx_holy_heal_aoe",
    id: "holy/heal-aoe",
    mode: "ground",
    sampleFps: 20,
    playFps: 22,
    tStart: 0.0,
    tEnd: 2.1,
    loop: false,
    glowBoost: 1.75,
    scaleMult: 1.15,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.holy_gold, seed: 4 },
  },
  {
    out: "pfx_proj_holy",
    id: "projectiles/laser-bolt",
    mode: "directional",
    sampleFps: 24,
    playFps: 26,
    loop: true,
    glowBoost: 2.1,
    scaleMult: 1.1,
    anchorDelta: [-10, 0],
    options: { palette: PALETTES.holy_gold, seed: 5 },
  },
  {
    out: "pfx_orbit_holy",
    id: "projectiles/energy-disc",
    mode: "directional",
    sampleFps: 24,
    playFps: 26,
    loop: true,
    glowBoost: 2.0,
    scaleMult: 1.0,
    anchorDelta: [-12, 0],
    options: { palette: PALETTES.holy_gold, seed: 3 },
  },
  {
    out: "pfx_mythic_smite",
    id: "holy/smite",
    mode: "billboard",
    sampleFps: 24,
    playFps: 24,
    tStart: 0.12,
    tEnd: 2.05,
    impactTime: 0.42,
    loop: false,
    glowBoost: 2.25,
    scaleMult: 1.35,
    anchorDelta: [0, 0],
    options: { seed: 9 }, // native GOLD + stone chips + floor cracks
  },
  {
    out: "pfx_mythic_lightning_holy",
    id: "lightning/lightning-strike",
    mode: "billboard",
    sampleFps: 22,
    playFps: 24,
    tStart: 0.30,
    tEnd: 2.15,
    impactTime: 0.46,
    stripDarkVeil: true,
    loop: false,
    glowBoost: 2.35,
    scaleMult: 1.35,
    anchorDelta: [0, 0],
    options: {
      palette: PALETTES.holy_gold,
      sparks: ["#ffffff", "#fff4b0", "#ffc23d", "#e87818"],
      seed: 5,
    },
  },
  {
    out: "pfx_mythic_starfall",
    id: "arcane/star-fall",
    mode: "billboard",
    sampleFps: 22,
    playFps: 24,
    tStart: 0.02,
    tEnd: 2.10,
    impactTime: 0.34,
    loop: false,
    glowBoost: 2.2,
    scaleMult: 1.35,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.holy_gold, seed: 13 },
  },
  {
    out: "pfx_shrine_holy",
    id: "holy/holy-pillar",
    mode: "billboard",
    sampleFps: 20,
    playFps: 22,
    tStart: 0.08,
    tEnd: 2.55,
    loop: false,
    glowBoost: 2.1,
    scaleMult: 1.25,
    anchorDelta: [0, 0],
    options: { shafts: 7, seed: 3 }, // native GOLD pillar
  },
  {
    out: "pfx_divine_shield",
    id: "holy/divine-shield",
    mode: "billboard",
    sampleFps: 16,
    playFps: 18,
    loop: true,
    glowBoost: 1.9,
    scaleMult: 1.05,
    anchorDelta: [0, -18],
    options: { seed: 2 }, // native gold divine shield bubble
  },

  // ================= SONGHAI (CRIMSON / FIRE / SHADOW LIGHTNING) =================
  {
    out: "pfx_cross_slash",
    id: "melee/double-slash",
    mode: "billboard",
    sampleFps: 28,
    playFps: 30,
    tStart: 0.0,
    tEnd: 0.72,
    loop: false,
    glowBoost: 2.0,
    scaleMult: 1.2,
    anchorDelta: [34, -24],
    options: {
      palette: PALETTES.crimson_ember,
      sparks: ["#ffffff", "#fff3a6", "#ffbe38", "#f2561d"],
      seed: 6,
    },
  },
  {
    out: "pfx_blade_storm",
    id: "melee/spin-slash",
    mode: "ground",
    sampleFps: 28,
    playFps: 30,
    tStart: 0.0,
    tEnd: 0.78,
    loop: false,
    glowBoost: 2.05,
    scaleMult: 1.25,
    anchorDelta: [0, -16],
    options: {
      palette: PALETTES.crimson_ember,
      sparks: ["#ffffff", "#ffe26b", "#ff8a2a", "#dc2846"],
      seed: 4,
    },
  },
  {
    out: "pfx_dagger_flurry",
    id: "melee/dagger-flurry",
    mode: "directional",
    sampleFps: 28,
    playFps: 30,
    tStart: 0.0,
    tEnd: 0.88,
    loop: false,
    glowBoost: 1.95,
    scaleMult: 1.15,
    anchorDelta: [28, -22],
    options: {
      palette: PALETTES.crimson_ember,
      sparks: ["#ffffff", "#ffe26b", "#ff8a2a", "#dc2846"],
      seed: 7,
    },
  },
  {
    out: "pfx_proj_fireball",
    id: "fire/fireball",
    mode: "directional",
    sampleFps: 24,
    playFps: 26,
    loop: true,
    glowBoost: 2.1,
    scaleMult: 1.15,
    anchorDelta: [-12, 0],
    options: { seed: 5 }, // native roaring fireball + smoke tail + embers
  },
  {
    out: "pfx_chain_lightning",
    id: "lightning/chain-lightning",
    mode: "directional",
    sampleFps: 26,
    playFps: 28,
    tStart: 0.0,
    tEnd: 1.05,
    loop: false,
    glowBoost: 2.25,
    scaleMult: 1.1,
    anchorDelta: [0, -24],
    options: {
      palette: PALETTES.crimson_volt,
      sparks: ["#ffffff", "#ffd6e6", "#ff5278", "#961834"],
      seed: 3,
    },
  },
  {
    out: "pfx_zap_hit",
    id: "lightning/zap-hit",
    mode: "billboard",
    sampleFps: 28,
    playFps: 30,
    tStart: 0.0,
    tEnd: 0.72,
    loop: false,
    glowBoost: 2.2,
    scaleMult: 1.15,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.crimson_volt, seed: 5 },
  },
  {
    out: "pfx_mythic_cleave",
    id: "melee/heavy-cleave",
    mode: "directional",
    sampleFps: 24,
    playFps: 26,
    tStart: 0.04,
    tEnd: 1.48,
    impactTime: 0.30,
    loop: false,
    glowBoost: 2.15,
    scaleMult: 1.35,
    anchorDelta: [36, -6],
    options: { seed: 5 }, // native ember heavy cleave + dark stone cracks + dust
  },
  {
    out: "pfx_mythic_meteor",
    id: "fire/meteor",
    mode: "billboard",
    sampleFps: 22,
    playFps: 24,
    tStart: 0.14,
    tEnd: 2.50,
    impactTime: 0.48,
    loop: false,
    glowBoost: 2.3,
    scaleMult: 1.45,
    anchorDelta: [0, 0],
    options: { seed: 9 }, // native meteor + dark rock + fire + crater + smoke
  },
  {
    out: "pfx_mythic_flame_pillar",
    id: "fire/flame-pillar",
    mode: "billboard",
    sampleFps: 20,
    playFps: 24,
    tStart: 0.12,
    tEnd: 2.55,
    impactTime: 0.43,
    loop: false,
    glowBoost: 2.2,
    scaleMult: 1.35,
    anchorDelta: [0, 0],
    options: { height: 140, seed: 5 }, // native flame pillar + floor cracks + rolling smoke
  },
  {
    out: "pfx_mythic_fire_tornado",
    id: "fire/fire-tornado",
    mode: "billboard",
    sampleFps: 20,
    playFps: 22,
    tStart: 0.0,
    tEnd: 1.50,
    loop: false,
    glowBoost: 2.1,
    scaleMult: 1.35,
    anchorDelta: [0, 0],
    options: { seed: 4 }, // native roaring fire tornado
  },
  {
    out: "pfx_mythic_thunder",
    id: "lightning/thunderclap",
    mode: "billboard",
    sampleFps: 24,
    playFps: 26,
    tStart: 0.0,
    tEnd: 1.55,
    impactTime: 0.14,
    loop: false,
    glowBoost: 2.25,
    scaleMult: 1.35,
    anchorDelta: [0, 0],
    options: {
      palette: PALETTES.crimson_volt,
      sparks: ["#ffffff", "#ffe26b", "#ff5e62", "#961834"],
      reach: 112,
      seed: 6,
    },
  },
  {
    out: "pfx_shrine_frenzy",
    id: "fire/fire-ring",
    mode: "ground",
    sampleFps: 20,
    playFps: 24,
    tStart: 0.0,
    tEnd: 2.15,
    loop: false,
    glowBoost: 2.0,
    scaleMult: 1.2,
    anchorDelta: [0, 0],
    options: { seed: 5 }, // native fire ring + scorch
  },

  // ================= ABYSSIAN (VOID BLACK + ELECTRIC VIOLET) =================
  {
    out: "pfx_shadow_nova",
    id: "shadow/dark-explosion",
    mode: "billboard",
    sampleFps: 22,
    playFps: 24,
    tStart: 0.36,
    tEnd: 2.15,
    impactTime: 0.16,
    loop: false,
    glowBoost: 2.15,
    scaleMult: 1.25,
    anchorDelta: [0, -24],
    options: { seed: 6 }, // native VOID black core + violet rim + smoke
  },
  {
    out: "pfx_shadow_implosion",
    id: "explosions/implosion",
    mode: "billboard",
    sampleFps: 24,
    playFps: 26,
    tStart: 0.0,
    tEnd: 1.55,
    impactTime: 0.48,
    loop: false,
    glowBoost: 2.15,
    scaleMult: 1.25,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.abyss_void, seed: 4 },
  },
  {
    out: "pfx_proj_void_orb",
    id: "shadow/void-orb",
    mode: "billboard",
    sampleFps: 16,
    playFps: 18,
    loop: true,
    glowBoost: 1.95,
    scaleMult: 0.95,
    anchorDelta: [0, -68],
    options: { seed: 4 }, // native pitch-black void orb + pale rim
  },
  {
    out: "pfx_shadow_curse",
    id: "shadow/curse",
    mode: "billboard",
    sampleFps: 22,
    playFps: 24,
    tStart: 0.32,
    tEnd: 2.15,
    emptyActor: true,
    loop: false,
    glowBoost: 2.05,
    scaleMult: 1.15,
    anchorDelta: [0, -34],
    options: { seed: 9 }, // native skull stamp + burning eyes + bone shards (zero dummy)
  },
  {
    out: "pfx_proj_wraith",
    id: "shadow/necro-skulls",
    mode: "billboard",
    sampleFps: 16,
    playFps: 18,
    loop: true,
    glowBoost: 1.95,
    scaleMult: 1.0,
    anchorDelta: [0, -40],
    options: { palette: PALETTES.abyss_void, seed: 5 },
  },
  {
    out: "pfx_creep_flames",
    id: "shadow/shadow-flames",
    mode: "billboard",
    sampleFps: 14,
    playFps: 16,
    loop: true,
    glowBoost: 1.85,
    scaleMult: 1.05,
    anchorDelta: [0, 0],
    options: { seed: 3 }, // native inside-out black heart + violet flame
  },
  {
    out: "pfx_creep_hands",
    id: "shadow/grasping-hands",
    mode: "billboard",
    sampleFps: 20,
    playFps: 22,
    tStart: 0.0,
    tEnd: 2.30,
    loop: false,
    glowBoost: 1.9,
    scaleMult: 1.15,
    anchorDelta: [0, 0],
    options: { seed: 5 }, // native shadow claws bursting from dark pool
  },
  {
    out: "pfx_shadow_tendrils",
    id: "shadow/shadow-tendrils",
    mode: "billboard",
    sampleFps: 20,
    playFps: 22,
    tStart: 0.0,
    tEnd: 2.35,
    loop: false,
    glowBoost: 1.95,
    scaleMult: 1.25,
    anchorDelta: [0, 0],
    options: { seed: 7 }, // native hooked void tentacles
  },
  {
    out: "pfx_mythic_black_hole",
    id: "shadow/black-hole",
    mode: "billboard",
    sampleFps: 16,
    playFps: 18,
    loop: true,
    glowBoost: 2.2,
    scaleMult: 1.45,
    anchorDelta: [0, -56],
    options: { seed: 4 }, // native Gargantua black hole accretion disk!
  },
  {
    out: "pfx_mythic_starfall_shadow",
    id: "arcane/star-fall",
    mode: "billboard",
    sampleFps: 22,
    playFps: 24,
    tStart: 0.02,
    tEnd: 2.10,
    impactTime: 0.34,
    loop: false,
    glowBoost: 2.2,
    scaleMult: 1.35,
    anchorDelta: [0, 0],
    options: { seed: 19 }, // native PAL.arcane violet-magenta starfall
  },
  {
    out: "pfx_shrine_shadow",
    id: "arcane/mana-burst",
    mode: "billboard",
    sampleFps: 22,
    playFps: 24,
    tStart: 0.0,
    tEnd: 1.55,
    loop: false,
    glowBoost: 2.05,
    scaleMult: 1.2,
    anchorDelta: [0, -18],
    options: { seed: 7 }, // native arcane rune burst
  },

  // ================= VANAR (GLACIAL ICE & AURORA) =================
  {
    out: "pfx_frost_nova",
    id: "ice/frost-nova",
    mode: "ground",
    sampleFps: 22,
    playFps: 24,
    tStart: 0.0,
    tEnd: 2.15,
    loop: false,
    glowBoost: 2.0,
    scaleMult: 1.25,
    anchorDelta: [0, 0],
    options: { seed: 3 }, // native 3-ring frost nova
  },
  {
    out: "pfx_boss_ice_burst",
    id: "ice/frost-nova",
    mode: "ground",
    sampleFps: 20,
    playFps: 24,
    tStart: 0.0,
    tEnd: 2.05,
    loop: false,
    glowBoost: 2.1,
    scaleMult: 1.3,
    anchorDelta: [0, 0],
    options: { seed: 8 },
  },
  {
    out: "pfx_ice_freeze",
    id: "ice/freeze",
    mode: "billboard",
    sampleFps: 20,
    playFps: 24,
    tStart: 0.56,
    tEnd: 2.72,
    emptyActor: true,
    loop: false,
    glowBoost: 2.0,
    scaleMult: 1.15,
    anchorDelta: [0, 0],
    options: { seed: 5 }, // pure 13-pane crystal encasement + glint + shatter
  },
  {
    out: "pfx_proj_ice_lance",
    id: "ice/ice-lance",
    mode: "directional",
    sampleFps: 24,
    playFps: 26,
    loop: true,
    glowBoost: 2.05,
    scaleMult: 1.15,
    anchorDelta: [-14, 0],
    options: { seed: 4 }, // native faceted ice spear + shear rings
  },
  {
    out: "pfx_blizzard_vortex",
    id: "ice/blizzard-vortex",
    mode: "billboard",
    sampleFps: 20,
    playFps: 22,
    tStart: 0.0,
    tEnd: 1.45,
    loop: false,
    glowBoost: 1.95,
    scaleMult: 1.25,
    anchorDelta: [0, 0],
    options: { seed: 3 }, // native swirling snow tornado
  },
  {
    out: "pfx_snowflake_burst",
    id: "ice/snowflake-burst",
    mode: "billboard",
    sampleFps: 22,
    playFps: 24,
    tStart: 0.0,
    tEnd: 1.75,
    loop: false,
    glowBoost: 2.0,
    scaleMult: 1.15,
    anchorDelta: [0, -16],
    options: { seed: 6 }, // native six-armed snowflakes
  },
  {
    out: "pfx_aurora_beam",
    id: "arcane/arcane-beam",
    mode: "directional",
    sampleFps: 24,
    playFps: 26,
    tStart: 0.0,
    tEnd: 0.90,
    loop: false,
    glowBoost: 2.25,
    scaleMult: 1.2,
    anchorDelta: [0, -24],
    options: { palette: PALETTES.vanar_ice, seed: 5 },
  },
  {
    out: "pfx_mythic_ice_spikes",
    id: "ice/ice-spikes",
    mode: "directional",
    sampleFps: 22,
    playFps: 24,
    tStart: 0.0,
    tEnd: 2.05,
    impactTime: 0.22,
    loop: false,
    glowBoost: 2.1,
    scaleMult: 1.3,
    anchorDelta: [0, 0],
    options: { reach: 176, height: 58, seed: 3 }, // native jagged ice wave
  },
  {
    out: "pfx_mythic_icicle_fall",
    id: "ice/icicle-fall",
    mode: "billboard",
    sampleFps: 24,
    playFps: 26,
    tStart: 0.06,
    tEnd: 1.85,
    impactTime: 0.40,
    loop: false,
    glowBoost: 2.1,
    scaleMult: 1.3,
    anchorDelta: [0, 0],
    options: { seed: 7 }, // native falling icicle impact & shards
  },
  {
    out: "pfx_ice_crystal",
    id: "ice/ice-crystal",
    mode: "billboard",
    sampleFps: 14,
    playFps: 16,
    loop: true,
    glowBoost: 1.9,
    scaleMult: 0.95,
    anchorDelta: [0, -26],
    options: { seed: 2 }, // native rotating faceted ice crystal
  },
  {
    out: "pfx_ice_shatter",
    id: "ice/ice-shatter",
    mode: "billboard",
    sampleFps: 24,
    playFps: 26,
    tStart: 0.54,
    tEnd: 1.75,
    loop: false,
    glowBoost: 2.05,
    scaleMult: 1.15,
    anchorDelta: [0, -14],
    options: { seed: 6 }, // native faceted shatter + tumbling shards + mist
  },

  // ================= COMBAT FEEDBACK, KILLS, STATUSES & TELEPORT =================
  {
    out: "pfx_hit_spark",
    id: "impacts/hit-spark",
    mode: "billboard",
    sampleFps: 30,
    playFps: 30,
    tStart: 0.0,
    tEnd: 0.42,
    loop: false,
    glowBoost: 2.15,
    scaleMult: 1.0,
    anchorDelta: [0, -20],
    options: { height: 20, aim: 0.1, seed: 4 }, // native warm hit cross + bounce chips
  },
  {
    out: "pfx_crit_hit",
    id: "impacts/crit-hit",
    mode: "billboard",
    sampleFps: 30,
    playFps: 30,
    tStart: 0.0,
    tEnd: 0.72,
    loop: false,
    glowBoost: 2.35,
    scaleMult: 1.2,
    anchorDelta: [0, -26],
    options: { height: 26, aim: 0.15, seed: 3 }, // native starburst + flying arcs + big flare
  },
  {
    out: "pfx_shield_block",
    id: "impacts/shield-block",
    mode: "billboard",
    sampleFps: 26,
    playFps: 28,
    tStart: 0.0,
    tEnd: 0.85,
    loop: false,
    glowBoost: 2.1,
    scaleMult: 1.1,
    anchorDelta: [0, -24],
    options: { palette: PALETTES.holy_gold, seed: 2 },
  },
  {
    out: "pfx_dash_burst",
    id: "impacts/heavy-landing",
    mode: "ground",
    sampleFps: 24,
    playFps: 26,
    tStart: 0.0,
    tEnd: 0.90,
    loop: false,
    glowBoost: 1.65,
    scaleMult: 1.15,
    anchorDelta: [0, 0],
    options: { seed: 5 }, // native dust rings + hopping pebbles
  },
  {
    out: "pfx_dash_haste",
    id: "melee/thrust",
    mode: "directional",
    sampleFps: 28,
    playFps: 30,
    tStart: 0.0,
    tEnd: 0.50,
    loop: false,
    glowBoost: 2.1,
    scaleMult: 1.05,
    anchorDelta: [12, -20],
    options: { palette: PALETTES.dash_wind, seed: 4 },
  },
  {
    out: "pfx_blink_out",
    id: "arcane/blink-out",
    mode: "billboard",
    sampleFps: 26,
    playFps: 28,
    tStart: 0.36,
    tEnd: 1.05,
    loop: false,
    glowBoost: 2.2,
    scaleMult: 1.15,
    anchorDelta: [0, -22],
    options: { seed: 5 },
  },
  {
    out: "pfx_destruct_break",
    id: "impacts/blunt-hit",
    mode: "billboard",
    sampleFps: 24,
    playFps: 26,
    tStart: 0.0,
    tEnd: 0.78,
    loop: false,
    glowBoost: 1.85,
    scaleMult: 1.1,
    anchorDelta: [0, -18],
    options: { palette: PALETTES.holy_gold, seed: 4 },
  },
  {
    out: "pfx_death_poof",
    id: "spawn/poof",
    mode: "billboard",
    sampleFps: 24,
    playFps: 26,
    tStart: 0.0,
    tEnd: 1.10,
    loop: false,
    glowBoost: 1.8,
    scaleMult: 1.05,
    anchorDelta: [0, -18],
    options: { palette: PALETTES.poof_gold, seed: 4 },
  },
  {
    out: "pfx_kill_burn",
    id: "explosions/small-explosion",
    mode: "billboard",
    sampleFps: 22,
    playFps: 26,
    tStart: 0.0,
    tEnd: 1.55,
    loop: false,
    glowBoost: 2.1,
    scaleMult: 0.95,
    anchorDelta: [0, 0],
    options: { seed: 7 }, // native crisp fiery puff + smoke + sparks
  },
  {
    out: "pfx_kill_soul",
    id: "spawn/poof",
    mode: "billboard",
    sampleFps: 24,
    playFps: 26,
    tStart: 0.0,
    tEnd: 1.15,
    loop: false,
    glowBoost: 1.95,
    scaleMult: 1.05,
    anchorDelta: [0, -18],
    options: { palette: PALETTES.poof_shadow, seed: 9 },
  },
  {
    out: "pfx_boss_spawn",
    id: "shadow/dark-explosion",
    mode: "billboard",
    sampleFps: 20,
    playFps: 22,
    tStart: 0.04,
    tEnd: 2.45,
    loop: false,
    glowBoost: 2.25,
    scaleMult: 1.45,
    anchorDelta: [0, -28],
    options: { palette: PALETTES.crimson_ember, seed: 5 },
  },
  {
    out: "pfx_boss_death",
    id: "explosions/big-explosion",
    mode: "billboard",
    sampleFps: 18,
    playFps: 20,
    tStart: 0.0,
    tEnd: 3.10,
    impactTime: 0.04,
    loop: false,
    glowBoost: 2.35,
    scaleMult: 1.65,
    anchorDelta: [0, 0],
    options: { seed: 11 }, // native 3-beat epic mushroom explosion + flying rocks
  },
  {
    out: "pfx_status_burn",
    id: "fire/spirit-flame",
    mode: "billboard",
    sampleFps: 14,
    playFps: 16,
    loop: true,
    glowBoost: 2.0,
    scaleMult: 0.85,
    anchorDelta: [0, -14],
    options: { palette: PALETTES.fire_hot, seed: 7 },
  },
  {
    out: "pfx_status_cursed",
    id: "shadow/shadow-flames",
    mode: "billboard",
    sampleFps: 14,
    playFps: 16,
    loop: true,
    glowBoost: 1.9,
    scaleMult: 0.85,
    anchorDelta: [0, 0],
    options: { seed: 11 }, // native dark-violet hex flame
  },

  // ================= WORLD, INTERACTABLES, PICKUPS & ENEMY FALLBACKS =================
  {
    out: "pfx_orb_gold",
    id: "pickups/gem-spin",
    mode: "billboard",
    sampleFps: 14,
    playFps: 16,
    loop: true,
    glowBoost: 2.15,
    scaleMult: 0.85,
    anchorDelta: [0, -16],
    options: { palette: PALETTES.holy_gold, seed: 6 },
  },
  {
    out: "pfx_collect_burst",
    id: "pickups/collect-burst",
    mode: "billboard",
    sampleFps: 26,
    playFps: 28,
    tStart: 0.0,
    tEnd: 0.80,
    loop: false,
    glowBoost: 2.2,
    scaleMult: 1.0,
    anchorDelta: [0, -16],
    options: { palette: PALETTES.holy_gold, seed: 3 },
  },
  {
    out: "pfx_shrine_heal",
    id: "holy/heal-aoe",
    mode: "ground",
    sampleFps: 20,
    playFps: 22,
    tStart: 0.0,
    tEnd: 2.05,
    loop: false,
    glowBoost: 1.9,
    scaleMult: 1.15,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.heal_emerald, seed: 4 },
  },
  {
    out: "pfx_portal_lyonar",
    id: "spawn/spawn-portal",
    mode: "ground",
    sampleFps: 16,
    playFps: 22,
    tStart: 0.08,
    tEnd: 2.55,
    loop: false,
    glowBoost: 2.0,
    scaleMult: 1.1,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.holy_gold, width: 28, seed: 2 },
  },
  {
    out: "pfx_portal_songhai",
    id: "spawn/spawn-portal",
    mode: "ground",
    sampleFps: 16,
    playFps: 22,
    tStart: 0.08,
    tEnd: 2.55,
    loop: false,
    glowBoost: 2.0,
    scaleMult: 1.1,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.crimson_ember, width: 28, seed: 4 },
  },
  {
    out: "pfx_portal_abyssian",
    id: "spawn/spawn-portal",
    mode: "ground",
    sampleFps: 16,
    playFps: 22,
    tStart: 0.08,
    tEnd: 2.55,
    loop: false,
    glowBoost: 2.0,
    scaleMult: 1.1,
    anchorDelta: [0, 0],
    options: { width: 28, seed: 6 }, // native violet rift portal
  },
  {
    out: "pfx_portal_vanar",
    id: "spawn/spawn-portal",
    mode: "ground",
    sampleFps: 16,
    playFps: 22,
    tStart: 0.08,
    tEnd: 2.55,
    loop: false,
    glowBoost: 2.0,
    scaleMult: 1.1,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.vanar_ice, width: 28, seed: 8 },
  },
  {
    out: "pfx_brazier_lyonar",
    id: "fire/brazier",
    mode: "billboard",
    sampleFps: 14,
    playFps: 16,
    loop: true,
    glowBoost: 2.0,
    scaleMult: 1.0,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.holy_gold, seed: 2 },
  },
  {
    out: "pfx_brazier_songhai",
    id: "fire/brazier",
    mode: "billboard",
    sampleFps: 14,
    playFps: 16,
    loop: true,
    glowBoost: 2.0,
    scaleMult: 1.0,
    anchorDelta: [0, 0],
    options: { seed: 4 }, // native roaring orange-red brazier
  },
  {
    out: "pfx_brazier_abyssian",
    id: "fire/brazier",
    mode: "billboard",
    sampleFps: 14,
    playFps: 16,
    loop: true,
    glowBoost: 2.0,
    scaleMult: 1.0,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.abyss_void, seed: 6 },
  },
  {
    out: "pfx_brazier_vanar",
    id: "fire/brazier",
    mode: "billboard",
    sampleFps: 14,
    playFps: 16,
    loop: true,
    glowBoost: 2.0,
    scaleMult: 1.0,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.vanar_ice, seed: 8 },
  },
  {
    out: "pfx_rune_lyonar",
    id: "arcane/rune-circle",
    mode: "ground",
    sampleFps: 12,
    playFps: 14,
    loop: true,
    glowBoost: 1.95,
    scaleMult: 1.05,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.holy_gold, seed: 2 },
  },
  {
    out: "pfx_rune_songhai",
    id: "arcane/rune-circle",
    mode: "ground",
    sampleFps: 12,
    playFps: 14,
    loop: true,
    glowBoost: 1.95,
    scaleMult: 1.05,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.crimson_ember, seed: 4 },
  },
  {
    out: "pfx_rune_abyssian",
    id: "arcane/rune-circle",
    mode: "ground",
    sampleFps: 12,
    playFps: 14,
    loop: true,
    glowBoost: 1.95,
    scaleMult: 1.05,
    anchorDelta: [0, 0],
    options: { seed: 6 }, // native arcane violet rune circle
  },
  {
    out: "pfx_rune_vanar",
    id: "arcane/rune-circle",
    mode: "ground",
    sampleFps: 12,
    playFps: 14,
    loop: true,
    glowBoost: 1.95,
    scaleMult: 1.05,
    anchorDelta: [0, 0],
    options: { palette: PALETTES.vanar_ice, seed: 8 },
  },
  // Back-compat plasma bolts
  {
    out: "pfx_proj_crimson",
    id: "projectiles/plasma-shot",
    mode: "directional",
    sampleFps: 24,
    playFps: 26,
    loop: true,
    glowBoost: 2.05,
    scaleMult: 1.0,
    anchorDelta: [-10, 0],
    options: { palette: PALETTES.crimson_ember, size: 7, seed: 3 },
  },
  {
    out: "pfx_proj_frost",
    id: "projectiles/plasma-shot",
    mode: "directional",
    sampleFps: 24,
    playFps: 26,
    loop: true,
    glowBoost: 2.05,
    scaleMult: 1.0,
    anchorDelta: [-10, 0],
    options: { palette: PALETTES.vanar_ice, size: 7, seed: 7 },
  },
  {
    out: "pfx_proj_shadow",
    id: "projectiles/plasma-shot",
    mode: "directional",
    sampleFps: 24,
    playFps: 26,
    loop: true,
    glowBoost: 2.05,
    scaleMult: 1.0,
    anchorDelta: [-10, 0],
    options: { palette: PALETTES.abyss_void, size: 7, seed: 11 },
  },
];

function stripDarkVeilInPlace(rawBuf) {
  for (let i = 0; i < rawBuf.length; i++) {
    const c = rawBuf[i];
    if (!c) continue;
    const a = c >>> 24;
    if (a < 235) {
      const r = c & 255;
      const g = (c >>> 8) & 255;
      const b = (c >>> 16) & 255;
      if (r <= 14 && g <= 14 && b <= 28) {
        rawBuf[i] = 0;
      }
    }
  }
}

function findDualBounds(frames, w, h) {
  let x0 = w, y0 = h, x1 = -1, y1 = -1;
  let hasLight = false;
  for (const f of frames) {
    const raw = f.raw;
    const light = f.light;
    for (let y = 0; y < h; y++) {
      const row = y * w;
      for (let x = 0; x < w; x++) {
        const idx = row + x;
        const ra = raw[idx] >>> 24;
        const lv = light[idx] & 0xffffff;
        let vis = ra > 4;
        if (lv) {
          const lr = lv & 255, lg = (lv >>> 8) & 255, lb = (lv >>> 16) & 255;
          if (lr > 5 || lg > 5 || lb > 5) {
            vis = true;
            hasLight = true;
          }
        }
        if (vis) {
          if (x < x0) x0 = x;
          if (x > x1) x1 = x;
          if (y < y0) y0 = y;
          if (y > y1) y1 = y;
        }
      }
    }
  }
  if (x1 < x0 || y1 < y0) return { x0: 0, y0: 0, cw: w, ch: h, hasLight };
  x0 = Math.max(0, x0 - 2);
  y0 = Math.max(0, y0 - 2);
  x1 = Math.min(w - 1, x1 + 2);
  y1 = Math.min(h - 1, y1 + 2);
  return { x0, y0, cw: x1 - x0 + 1, ch: y1 - y0 + 1, hasLight };
}

function chooseAtlasGrid(count, cw, ch) {
  let bestCols = Math.min(count, Math.max(1, Math.ceil(Math.sqrt((count * ch) / Math.max(1, cw)))));
  let bestRows = Math.ceil(count / bestCols);
  if (bestCols * cw <= MAX_ATLAS_DIM && bestRows * ch <= MAX_ATLAS_DIM) {
    return { cols: bestCols, rows: bestRows, fits: true };
  }
  const maxCols = Math.floor(MAX_ATLAS_DIM / Math.max(1, cw));
  const maxRows = Math.floor(MAX_ATLAS_DIM / Math.max(1, ch));
  if (maxCols < 1 || maxRows < 1 || maxCols * maxRows < count) {
    return { cols: maxCols, rows: maxRows, fits: false };
  }
  const cols = Math.min(count, maxCols);
  const rows = Math.ceil(count / cols);
  return { cols, rows, fits: cols * cw <= MAX_ATLAS_DIM && rows * ch <= MAX_ATLAS_DIM };
}

async function main() {
  ensurePixelfxRepo();
  const fxlibUrl = pathToFileURL(join(CACHE_DIR, "tools", "lib", "fxlib.mjs")).href;
  const pngUrl = pathToFileURL(join(CACHE_DIR, "tools", "lib", "png.mjs")).href;
  const { loadEffect, renderFrames } = await import(fxlibUrl);
  const { encodePNG } = await import(pngUrl);

  mkdirSync(OUT_DIR, { recursive: true });
  const filterArg = process.argv.slice(2).find((a) => !a.startsWith("-"));
  const targetSpecs = filterArg ? SPECS.filter((s) => s.out.includes(filterArg) || s.id.includes(filterArg)) : SPECS;
  console.log(`[pixelfx] Dual-buffer baking ${targetSpecs.length} specs to ${OUT_DIR}`);

  let totalBytes = 0;
  for (const spec of targetSpecs) {
    const fx = await loadEffect(spec.id);
    let sampleFps = spec.sampleFps;
    let rendered, kept, bounds, grid;

    // Auto step-down sampleFps only if needed to strictly fit <= 4096x4096
    for (let attempt = 0; attempt < 5; attempt++) {
      const opts = { ...(spec.options ?? {}) };
      if (spec.emptyActor) {
        opts.actor = EMPTY_ACTOR;
      }
      rendered = renderFrames(fx, {
        fps: sampleFps,
        bg: "none",
        actor: false,
        options: opts,
      });

      kept = rendered.frames;
      if (spec.tStart !== undefined || spec.tEnd !== undefined) {
        const t0 = spec.tStart ?? 0;
        const t1 = spec.tEnd ?? 9999;
        kept = kept.filter((f) => f.t >= t0 - 1e-4 && f.t <= t1 + 1e-4);
        if (kept.length === 0) kept = rendered.frames;
      }

      if (spec.stripDarkVeil) {
        for (const f of kept) stripDarkVeilInPlace(f.raw);
      }

      bounds = findDualBounds(kept, rendered.w, rendered.h);
      grid = chooseAtlasGrid(kept.length, bounds.cw, bounds.ch);
      if (grid.fits) break;
      sampleFps = Math.max(8, Math.floor(sampleFps * 0.78));
    }

    if (!grid.fits) {
      throw new Error(`[pixelfx] ${spec.out} (${spec.id}) still exceeds ${MAX_ATLAS_DIM}px atlas!`);
    }

    const { x0, y0, cw, ch, hasLight } = bounds;
    const count = kept.length;
    const { cols, rows } = grid;
    const sheetW = cols * cw;
    const sheetH = rows * ch;

    const colorSheet = new Uint8ClampedArray(sheetW * sheetH * 4);
    const lightSheet = hasLight ? new Uint8ClampedArray(sheetW * sheetH * 4) : null;

    for (let i = 0; i < count; i++) {
      const raw = kept[i].raw;
      const light = kept[i].light;
      const gx = (i % cols) * cw;
      const gy = Math.floor(i / cols) * ch;
      for (let yy = 0; yy < ch; yy++) {
        const sy = y0 + yy;
        const srcRow = sy * rendered.w;
        const dstRow = (gy + yy) * sheetW + gx;
        for (let xx = 0; xx < cw; xx++) {
          const si = srcRow + (x0 + xx);
          const di = (dstRow + xx) * 4;
          const c = raw[si];
          if (c) {
            colorSheet[di] = c & 255;
            colorSheet[di + 1] = (c >>> 8) & 255;
            colorSheet[di + 2] = (c >>> 16) & 255;
            colorSheet[di + 3] = c >>> 24;
          }
          if (lightSheet) {
            const lv = light[si] & 0xffffff;
            if (lv) {
              const lr = lv & 255;
              const lg = (lv >>> 8) & 255;
              const lb = (lv >>> 16) & 255;
              if (lr > 1 || lg > 1 || lb > 1) {
                lightSheet[di] = lr;
                lightSheet[di + 1] = lg;
                lightSheet[di + 2] = lb;
                lightSheet[di + 3] = 255;
              }
            }
          }
        }
      }
    }

    // Exact pixel pivot inside trimmed cell
    const [ox, oy] = fx.meta.origin;
    const [adx, ady] = spec.anchorDelta ?? [0, 0];
    const pivotInCellX = ox + adx - x0;
    const pivotInCellY = oy + ady - y0;
    const offsetX = Math.round((cw * 0.5 - pivotInCellX) * 10) / 10;
    const offsetY = Math.round((ch * 0.5 - pivotInCellY) * 10) / 10;
    const pivotU = Math.round((pivotInCellX / Math.max(1, cw)) * 10000) / 10000;
    const pivotV = Math.round((pivotInCellY / Math.max(1, ch)) * 10000) / 10000;

    const colorBuf = encodePNG(sheetW, sheetH, colorSheet);
    writeFileSync(join(OUT_DIR, `${spec.out}.png`), colorBuf);
    totalBytes += colorBuf.length;

    let lightBytes = 0;
    if (lightSheet) {
      const lightBuf = encodePNG(sheetW, sheetH, lightSheet);
      writeFileSync(join(OUT_DIR, `${spec.out}_light.png`), lightBuf);
      lightBytes = lightBuf.length;
      totalBytes += lightBytes;
    }

    const playFps = Math.round((spec.playFps ?? sampleFps) * (sampleFps / spec.sampleFps) * 10) / 10;
    const meta = {
      id: spec.out,
      source: spec.id,
      cell_w: cw,
      cell_h: ch,
      cols,
      rows,
      count,
      fps: playFps,
      loop: Boolean(spec.loop ?? fx.meta.loop),
      additive: false,
      has_light: hasLight,
      mode: spec.mode ?? "billboard",
      impact_time: spec.impactTime ?? 0.0,
      glow_boost: spec.glowBoost ?? 1.95,
      scale_mult: spec.scaleMult ?? 1.0,
      offset_x: offsetX,
      offset_y: offsetY,
      pivot_u: pivotU,
      pivot_v: pivotV,
    };
    writeFileSync(join(OUT_DIR, `${spec.out}.json`), JSON.stringify(meta, null, 2));
    console.log(
      `  ✓ ${spec.out.padEnd(26)} (${spec.id.padEnd(26)}) ${String(count).padStart(2)}f @${String(playFps).padEnd(4)} cell=${cw}x${ch} sheet=${sheetW}x${sheetH} mode=${meta.mode.padEnd(11)} C=${(colorBuf.length / 1024).toFixed(0)}K L=${(lightBytes / 1024).toFixed(0)}K`
    );
  }
  console.log(`[pixelfx] Done! Baked ${SPECS.length} dual-buffer packs (${(totalBytes / 1024 / 1024).toFixed(2)} MB total).`);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
