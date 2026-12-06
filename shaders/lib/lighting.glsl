/*
 * Celestia — lib/lighting.glsl
 * Purpose : how a surface reacts to light. Ambient sky term, colour-temperature
 *           block light, emissive material table, direct sun/moon with shadow,
 *           labPBR/OldPBR decode, GGX specular, subsurface scattering and the
 *           wet-surface response. Everything returns linear radiance.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#ifndef CELESTIA_LIGHTING_GLSL
#define CELESTIA_LIGHTING_GLSL

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/sky.glsl"
#include "/lib/clouds.glsl"

/* ------------------------------------------------------------------ helpers */

// Emissive colour of a material id (matches block.properties).
vec3 emissiveTint(float id) {
    if (id < 10001.5) return vec3(0.0);                       // not emissive
    if (id < 10002.5) return vec3(1.00, 0.55, 0.20);          // MAT_EMISSIVE
    if (id < 10008.5) return vec3(0.0);                       // leaves/plants/glass/ice/slime
    if (id < 10009.5) return vec3(0.62, 0.66, 0.74);          // MAT_METAL: dull reflection sheen
    if (id < 10010.5) return vec3(1.00, 0.42, 0.10);          // MAT_FIRE
    if (id < 10011.5) return vec3(1.00, 0.72, 0.36);          // MAT_LANTERN
    if (id < 10012.5) return vec3(0.30, 0.85, 1.00);          // MAT_SOUL
    if (id < 10013.5) return vec3(1.00, 0.16, 0.10);          // MAT_REDSTONE
    if (id < 10014.5) return vec3(0.86, 0.58, 1.00);          // MAT_ENDROD
    if (id < 10015.5) return vec3(0.38, 0.96, 0.94);          // MAT_SEA
    if (id < 10016.5) return vec3(1.00, 0.84, 0.54);          // MAT_GLOWSTONE
    if (id < 10017.5) return vec3(0.55, 0.62, 0.72);          // MAT_ORE
    if (id < 10018.5) return vec3(0.72, 0.36, 1.00);          // MAT_PORTAL
    if (id < 10019.5) return vec3(1.00, 0.92, 0.70);          // MAT_BEACON
    if (id < 10021.5) return vec3(1.00, 1.00, 1.00);          // MAT_WAX
    if (id < 10022.5) return vec3(1.00, 0.62, 0.30);          // MAT_GLOWMOB
    return vec3(1.00, 0.88, 0.62);                            // MAT_GLOWITEM
}

// How strongly a material glows (0..1) before albedo modulation.
float emissiveAmount(float id) {
    if (id < 10001.5) return 0.0;
    if (id < 10002.5) return 1.00;
    if (id < 10003.5) return 0.0;      // leaves
    if (id < 10004.5) return 0.0;      // plants
    if (id < 10005.5) return 0.0;      // vines
    if (id < 10006.5) return 0.0;      // glass
    if (id < 10007.5) return 0.0;      // ice
    if (id < 10008.5) return 0.0;      // slime
    if (id < 10009.5) return 0.0;      // metal
    if (id < 10010.5) return 1.20;     // fire
    if (id < 10011.5) return 1.00;     // lantern
    if (id < 10012.5) return 1.00;     // soul
    if (id < 10013.5) return 0.65;     // redstone
    if (id < 10014.5) return 1.00;     // end rod
    if (id < 10015.5) return 0.95;     // sea lantern
    if (id < 10016.5) return 1.00;     // glowstone
#if defined(EMISSIVE_ORES)
    if (id < 10017.5) return 0.10;     // ores: a faint glint, not a lamp
#else
    if (id < 10017.5) return 0.0;
#endif
    if (id < 10018.5) return 1.10;     // portal
    if (id < 10019.5) return 1.30;     // beacon
    if (id < 10021.5) return 0.35;     // wax
    if (id < 10022.5) return 0.55;     // glowing mob
    return 0.90;                       // glowing held item
}

/* Ambient sky light: hemisphere blend between the sky palette and a warm ground
 * bounce. Includes the dimension's own ambient so caves in the nether stay lit. */
vec3 skyAmbientLight(vec3 normal, float skyLight) {
    float day, twil, night, sunVis, moonVis;
    skyGlobals(day, twil, night, sunVis, moonVis);
    vec3 zen, hor;
    skyPalette(zen, hor);
    vec3 up = mix(hor, zen, 0.65);
    vec3 down = mix(hor * 0.55, vec3(0.30, 0.26, 0.20) * (0.35 + 0.65 * day), 0.75);
    float hemi = normal.y * 0.5 + 0.5;
    vec3 amb = mix(down, up, hemi);
    amb += dimensionAmbient() * 0.35;
    // Vanilla sky light curve, gently compressed so caves never go pitch black.
    float skyCurve = pow(clamp(skyLight, 0.0, 1.0), 2.4);
    return amb * skyCurve * AMBIENT_STRENGTH * SKY_AMBIENT;
}

/* Block light: warm torch light. The colour temperature drops toward orange as
 * the level falls, which is roughly how a torch-lit room reads. */
vec3 blockLightColor(float blockLight) {
    float b = clamp(blockLight, 0.0, 1.0);
#if defined(COLORED_LIGHTS)
    // Colour temperature follows the light level: candle orange up close to the
    // lamp, pale warm white where several torches overlap.
    vec3 warm = mix(vec3(1.00, 0.46, 0.18), vec3(1.00, 0.86, 0.62), saturate(b * 1.35));
#else
    vec3 warm = vec3(1.0, 0.82, 0.64);
#endif
    warm = mix(vec3(1.0, 0.72, 0.48), warm, TORCH_WARMTH);
    // Vanilla-ish falloff, slightly steeper so light pools under the lamp.
    float curve = pow(b, 1.7);
#if defined(LIGHT_FLICKER)
    // Subtle candle flicker, keyed to a slow noise so all torches breathe together.
    float flick = 0.94 + 0.06 * vnoise2(vec2(frameTimeCounter * 2.7, 13.0));
    curve *= flick;
#endif
    return warm * curve;
}

/* GGX specular highlight for the direct light (single lobe, no LUT). */
float specularGGX(vec3 n, vec3 v, vec3 l, float roughness) {
    vec3 h = safeNormalize(v + l);
    float nh = max(dot(n, h), 0.0);
    float a = max(roughness * roughness, 0.0025);
    float a2 = a * a;
    float d = nh * nh * (a2 - 1.0) + 1.0;
    return a2 / max(PI * d * d, 1e-4);
}

/* Schlick fresnel. */
vec3 fresnel(vec3 f0, float cosTheta) {
    return f0 + (vec3(1.0) - f0) * pow(1.0 - saturate(cosTheta), 5.0);
}

#if PBR > 0
/* labPBR 1.3 / OldPBR decode. Returns a tangent-space normal, roughness, F0 as a
 * colour and the extra channels. Falls back to "no data" when the resource pack
 * ships nothing (Iris then returns a flat 0.5/1.0 sample). */
void decodePBR(vec4 rawNormal, vec4 rawSpec, float hasNormal,
               out vec3 nTangent, out float roughness, out vec3 f0,
               out float porosity, out float sssAmount, out float emission) {
    nTangent = vec3(0.0, 0.0, 1.0);
    roughness = 0.85;
    f0 = vec3(0.04);
    porosity = 0.0;
    sssAmount = 0.0;
    emission = 0.0;

    if (hasNormal > 0.5) {
        vec3 n = rawNormal.xyz * 2.0 - 1.0;
        n.xy *= PBR_NORMAL_STRENGTH;
        n = normalize(vec3(n.xy, max(n.z, 0.15)));
        nTangent = n;
    }
    // Perceptual smoothness -> perceptual roughness.
    float smoothness = rawSpec.r;
    roughness = clamp(1.0 - smoothness, 0.05, 1.0);
    // G channel: 0..1 dielectric F0, 255 hints at the hardcoded metal table.
    float f0Raw = rawSpec.g;
    f0 = (f0Raw > 0.996) ? vec3(0.95) : vec3(clamp(f0Raw, 0.0, 0.16));
    porosity = rawSpec.b;
    // A channel: below 64 is SSS, at/above 65 it encodes emission (labPBR 1.2+).
    float aRaw = rawSpec.a * 255.0;
    if (aRaw < 64.0) sssAmount = saturate(aRaw / 64.0);
    else emission = saturate((aRaw - 65.0) / 190.0);
}

/* Hardcoded metal reflectance (labPBR convention): iron, gold, copper, etc. */
vec3 metalF0(float id, vec3 albedo) {
    // Only iron/gold/copper-ish blocks reach here through METAL; approximate path.
    return mix(vec3(0.56, 0.57, 0.58), albedo, 0.35);
}
#endif

/* Wet surfaces: darker albedo, sharper response, tiny puddle sheen on tops. */
vec3 applyWetness(vec3 albedo, float upFacing, float wetnessAmount) {
#if defined(WET_SURFACES)
    float w = saturate(wetnessAmount * WET_STRENGTH) * upFacing;
    // Snow and ice should not darken; sand and stone should.
    vec3 wet = albedo * (1.0 - 0.35 * w) + vec3(0.01) * w;
    return mix(albedo, wet, 0.85);
#else
    return albedo;
#endif
}

#endif
