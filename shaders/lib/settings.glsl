/*
 * Celestia v2 — lib/settings.glsl
 * Purpose : pulls in the generated option list and derives the compile-time
 *           constants the rest of the pack uses. Nothing here is a GUI option.
 */
#ifndef CELESTIA_SETTINGS_GLSL
#define CELESTIA_SETTINGS_GLSL

#include "/lib/options.glsl"

/* ---- sky quality ladder: 0 fast, 1 balanced, 2 best ---- */
#if SKY_QUALITY == 0
  #define AURORA_LAYERS 3
  #define MW_OCTAVES 2
  #define STAR_LAYERS 2
  #define CLOUD_OCTAVES 2
#elif SKY_QUALITY == 1
  #define AURORA_LAYERS 5
  #define MW_OCTAVES 3
  #define STAR_LAYERS 3
  #define CLOUD_OCTAVES 3
#else
  #define AURORA_LAYERS 7
  #define MW_OCTAVES 4
  #define STAR_LAYERS 3
  #define CLOUD_OCTAVES 4
#endif

/* ---- shadow taps ---- */
#if SHADOW_QUALITY == 0
  #define SHADOW_TAPS 1
#elif SHADOW_QUALITY == 1
  #define SHADOW_TAPS 4
#else
  #define SHADOW_TAPS 8
#endif

/* ---- material ids written by block.properties (mc_Entity.x) ---- */
#define MAT_WATER    10001.0
#define MAT_LEAVES   10002.0
#define MAT_PLANT    10003.0
#define MAT_GLASS    10004.0
#define MAT_EMIT_HI  10010.0   /* lava, glowstone, fire ... */
#define MAT_EMIT_MID 10011.0   /* torches, lanterns, end rod ... */
#define MAT_PORTAL   10012.0
#define MAT_ORE      10020.0
#define MAT_METAL    10030.0
#define MAT_SMOOTH   10031.0

#endif
