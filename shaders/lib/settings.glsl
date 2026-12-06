/*
 * Celestia — lib/settings.glsl
 * Purpose : every user-facing option (Iris value lists) plus the derived constants
 *           that the rest of the pack is allowed to assume.
 * Author  : Celestia contributors (HackFire). License: MIT.
 *
 * Conventions
 *   - "#define NAME value //[a b c]" is a user option; the value list is what the
 *     Iris/OptiFine GUI shows. Options without a list are checkboxes.
 *   - Anything after the "derived options" banner must not be given a value list:
 *     those defines are computed from user options and are not shown in the GUI.
 *   - Cells that cost GPU time say so in the lang description; everything disabled
 *     by a #define must also compile to nothing (guarded by #if / #ifdef).
 */
#ifndef CELESTIA_SETTINGS_GLSL
#define CELESTIA_SETTINGS_GLSL

/* ------------------------------------------------------------------ quality */
// The active profile is written by shaders.properties; these are the MEDIUM
// defaults so the pack also behaves sanely if a profile is missing.
//#define PERFORMANCE_MODE        // turns every expensive effect off at once (see bottom)
#define DEBUG_VIEW 0              //[0 1 2 3 4 5 6 7]

/* ------------------------------------------------------- lighting materials */
#define SUN_DIRECTIONAL 1.0       //[0.0 0.5 1.0 1.5 2.0]
#define MIN_LIGHT 0.045           //[0.0 0.02 0.045 0.07 0.10]
#define AMBIENT_STRENGTH 1.0      //[0.5 0.75 1.0 1.25 1.5]
#define SKY_AMBIENT 1.0           //[0.5 0.75 1.0 1.25 1.5]
#define SSS 1                     //[0 1 2]
#define PBR 0                     //[0 1 2]
#define PBR_NORMAL_STRENGTH 1.0   //[0.5 1.0 1.5 2.0]
#define EMISSIVE_STRENGTH 1.0     //[0.0 0.5 1.0 1.5 2.0]
#define EMISSIVE_ORES
#define COLORED_LIGHTS
#define LIGHT_FLICKER
#define HAND_LIGHT
#define HAND_LIGHT_STRENGTH 1.0   //[0.5 1.0 1.5 2.0]
#define NIGHT_VISION_FIX
#define TORCH_WARMTH 1.0          //[0.5 0.75 1.0 1.25 1.5]

/* ------------------------------------------------------------ shadows & AO */
#define SHADOW_MODE 2             //[0 1 2 3 4]
#define SHADOW_RES 2048           //[512 1024 2048 4096 8192]
#define SHADOW_DISTANCE 128.0     //[64.0 96.0 128.0 192.0 256.0]
#define SHADOW_SOFTNESS 1.0       //[0.5 1.0 1.5 2.0]
#define SHADOW_STRENGTH 0.85      //[0.5 0.7 0.85 1.0]
#define SHADOW_TINT 1.0           //[0.0 0.5 1.0]
#define SHADOW_DISTORT 0.35       //[0.0 0.2 0.35 0.5]
#define CLOUD_SHADOWS             // cloud shadows on the ground
//#define COLORED_SHADOWS         // stained glass / water tint the shadow
#define SSAO 1                    //[0 1 2 3 4]
#define SSAO_RADIUS 1.0           //[0.5 1.0 1.5 2.0]
#define SSAO_STRENGTH 1.0         //[0.5 1.0 1.5 2.0]

/* -------------------------------------------------------------- sky & clouds */
#define SKY_GLOW 1.0              //[0.5 0.75 1.0 1.25 1.5]
#define SKY_SATURATION 1.0        //[0.75 1.0 1.25]
#define SUN_SIZE 1.0              //[0.5 1.0 1.5 2.0]
#define MOON_SIZE 1.0             //[0.5 1.0 1.5 2.0]
#define NIGHT_STARS
#define STAR_DENSITY 1.0          //[0.5 0.75 1.0 1.5]
#define STAR_BRIGHTNESS 1.0       //[0.5 1.0 1.5 2.0]
#define CLOUD_MODE 1              //[0 1 2 3]
#define CLOUD_QUALITY 2           //[1 2 3 4 5]
#define CLOUD_AMOUNT 0.52         //[0.30 0.42 0.52 0.62 0.72]
#define CLOUD_CELL 16.0           //[10.0 16.0 24.0 32.0]
#define CLOUD_SPEED 1.0           //[0.0 0.5 1.0 1.5 2.0]
#define CLOUD_HEIGHT 120.0        //[100.0 120.0 160.0 200.0]
#define CLOUD_THICKNESS 24.0      //[16.0 24.0 40.0 60.0]

/* ------------------------------------------------------------------ weather */
#define WET_SURFACES
#define WET_STRENGTH 1.0          //[0.5 1.0 1.5]
#define RAIN_RIPPLES
#define THUNDER_FLASH
#define WEATHER_SMOOTH 1.0        //[0.5 1.0 1.5]

/* -------------------------------------------------------------------- water */
#define WATER_MODE 2              //[1 2 3]
#define WATER_WAVES 2             //[0 1 2 3]
#define WATER_WAVE_SPEED 1.0      //[0.5 1.0 1.5 2.0]
#define WATER_WAVE_SCALE 1.0      //[0.5 1.0 1.5 2.0]
#define WATER_REFLECT 2           //[0 1 2 3]
#define WATER_ABSORPTION 1.0      //[0.5 1.0 1.5 2.0]
#define WATER_CAUSTICS
#define WATER_FOAM
#define WATER_FOG_DENSITY 1.0     //[0.5 1.0 1.5 2.0]
#define LIGHT_SHAFTS

/* ------------------------------------------------------------------ terrain */
#define WAVING_PLANTS
#define WAVE_STRENGTH 1.0         //[0.5 1.0 1.5 2.0]
#define WIND_GUSTS
#define FIRE_WAVE                 // animated fire and lava surfaces (fun)
#define WAVING_HAND               // held items bob gently with the wind

/* --------------------------------------------------------------------- post */
#define EXPOSURE_MODE 1           //[0 1]
#define EXPOSURE 1.0              //[0.5 0.75 1.0 1.25 1.5 2.0]
#define TONEMAP 1                 //[0 1 2 3 4 5]
#define CONTRAST 0.15             //[0.0 0.15 0.3 0.45]
#define SATURATION 1.0            //[0.6 0.8 0.9 1.0 1.1 1.2 1.4]
#define VIBRANCE 1.0              //[0.0 0.5 1.0 1.5]
#define GAMMA 2.2                 //[1.8 2.0 2.2 2.4]
#define TEMPERATURE 1.0           //[0.85 0.95 1.0 1.05 1.15]
#define COLOR_SCHEME 0            //[0 1 2 3 4 5 6 7]
#define BLOOM
#define BLOOM_STRENGTH 0.28       //[0.0 0.15 0.28 0.4 0.55]
#define BLOOM_THRESHOLD 0.80      //[0.60 0.70 0.80 0.90]
#define GODRAYS
#define GODRAY_STRENGTH 0.55      //[0.0 0.25 0.55 0.8 1.0]
#define GODRAY_SAMPLES 10         //[6 10 14 20]
#define VOLUMETRIC_LIGHT 1        //[0 1 2 3]
#define FXAA
//#define TAA                     // needs the extra history buffer, off by default
#define TAA_BLEND 0.25            //[0.1 0.25 0.4]
#define SHARPEN 0                 //[0 1 2]
#define VIGNETTE 0.2              //[0.0 0.2 0.4 0.6]
#define FILM_GRAIN 0.0            //[0.0 0.02 0.05]
#define CHROMATIC_ABERRATION
//#define DOF                     // depth of field, off by default
#define DOF_STRENGTH 1.0          //[0.5 1.0 1.5 2.0]
#define DOF_FOCUS 0.5             //[0.1 0.3 0.5 0.7 1.0]
//#define MOTION_BLUR             // camera-only blur, off by default
#define MOTION_BLUR_STRENGTH 0.25 //[0.25 0.5 0.75 1.0]
#define DITHER
#define UNDERWATER_DISTORTION
#define FOG_MODE 2                //[1 2 3]
#define FOG_DENSITY 1.0           //[0.5 1.0 1.5 2.0]
#define FOG_HEIGHT 1.0            //[0.5 1.0 1.5 2.0]

/* ------------------------------------------------------------------ fun bits */
#define GALAXY                    // milky-way band on the night sky
#define SHOOTING_STARS
#define AURORA                    // polar lights, overworld night + the End
#define RAINBOW                   // appears opposite the sun while drying off
#define COZY_LAMPS                // soft halo around lanterns and torches

/* ================================================================== derived */
#ifndef CELESTIA_DERIVED_GLSL
#define CELESTIA_DERIVED_GLSL

#define CELESTIA_VERSION 300

/* Water is deferred only in the cheap modes' fallback; keep the id table in one
 * place so block.properties and the shader can never drift apart. */
#define MAT_WATER      10001.0
#define MAT_EMISSIVE   10002.0
#define MAT_LEAVES     10003.0
#define MAT_PLANT      10004.0
#define MAT_VINE       10005.0
#define MAT_GLASS      10006.0
#define MAT_ICE        10007.0
#define MAT_SLIME      10008.0
#define MAT_METAL      10009.0
#define MAT_FIRE       10010.0
#define MAT_LANTERN    10011.0
#define MAT_SOUL       10012.0
#define MAT_REDSTONE   10013.0
#define MAT_ENDROD     10014.0
#define MAT_SEA        10015.0
#define MAT_GLOWSTONE  10016.0
#define MAT_ORE        10017.0
#define MAT_PORTAL     10018.0
#define MAT_BEACON     10019.0
#define MAT_WAX        10020.0
#define MAT_GLOWMOB    10021.0   /* entity.properties: blaze, enderman, ... */
#define MAT_GLOWITEM   10022.0   /* item.properties: held torches, glowstone, ... */

/* Shadow filter sample counts. SHADOW_SAMPLES is a compile-time constant so the
 * PCF loop is fully unrolled; PCSS blocker samples stay low on purpose. */
#if SHADOW_MODE <= 0
  #define SHADOW_SAMPLES 1
  #define SHADOW_PCSS 0
#elif SHADOW_MODE == 1
  #define SHADOW_SAMPLES 1
  #define SHADOW_PCSS 0
#elif SHADOW_MODE == 2
  #define SHADOW_SAMPLES 4
  #define SHADOW_PCSS 0
#elif SHADOW_MODE == 3
  #define SHADOW_SAMPLES 8
  #define SHADOW_PCSS 1
#else
  #define SHADOW_SAMPLES 12
  #define SHADOW_PCSS 1
#endif

/* Cloud ray-march length per quality tier (kept small: this is the costliest
 * per-pixel loop in the pack). */
#if CLOUD_QUALITY == 1
  #define CLOUD_STEPS 10
#elif CLOUD_QUALITY == 2
  #define CLOUD_STEPS 16
#elif CLOUD_QUALITY == 3
  #define CLOUD_STEPS 24
#elif CLOUD_QUALITY == 4
  #define CLOUD_STEPS 32
#else
  #define CLOUD_STEPS 44
#endif

/* SSAO tap count: 0 = off. */
#if SSAO == 0
  #define SSAO_TAPS 0
#elif SSAO == 1
  #define SSAO_TAPS 6
#elif SSAO == 2
  #define SSAO_TAPS 10
#elif SSAO == 3
  #define SSAO_TAPS 16
#else
  #define SSAO_TAPS 24
#endif

/* Wave octaves for water normals. */
#if WATER_WAVES == 0
  #define WATER_OCTAVES 0
#elif WATER_WAVES == 1
  #define WATER_OCTAVES 1
#elif WATER_WAVES == 2
  #define WATER_OCTAVES 2
#else
  #define WATER_OCTAVES 3
#endif

/* Cheap shared constants. */
#define PI 3.14159265358979
#define GOLDEN_ANGLE 2.39996323
#define EPSILON 1e-5
#define MAX_LIGHT 1.0

/* --- performance mode: one switch that removes every expensive path ---------- */
#ifdef PERFORMANCE_MODE
  #undef SSAO
  #define SSAO 0
  #undef SSAO_TAPS
  #define SSAO_TAPS 0
  #undef GODRAYS
  #undef BLOOM
  #undef VOLUMETRIC_LIGHT
  #define VOLUMETRIC_LIGHT 0
  #undef TAA
  #undef DOF
  #undef MOTION_BLUR
  #undef SHADOW_PCSS
  #define SHADOW_PCSS 0
  #undef FIRE_WAVE
  #undef WATER_CAUSTICS
  #undef LIGHT_SHAFTS
  #undef AURORA
  #undef RAINBOW
  #undef COZY_LAMPS
  #undef CLOUD_SHADOWS
  #undef WIND_GUSTS
  #undef WATER_REFLECT
  #define WATER_REFLECT 1
#endif

#endif /* CELESTIA_DERIVED_GLSL */

/* -------------------------------------------------------------- shadow state */
// Iris and OptiFine read these from `const` directives in the program sources;
// they are not shaders.properties keys, so putting them there does nothing.
// Declared once here (shadowMapResolution lives in shadow.vsh because SHADOW_RES
// drives it) so the validator can prove every shadow setting actually applies.
const float shadowDistance = 128.0;
const float shadowIntervalSize = 2.0;
const float sunPathRotation = -24.0;
const bool shadowHardwareFiltering = false;
const bool shadowtexNearest = true;
const bool shadowtex1Nearest = true;
const bool shadowcolor0Nearest = false;
const bool shadowcolor0Mipmap = false;

#endif /* CELESTIA_SETTINGS_GLSL */
