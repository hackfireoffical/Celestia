/*
 * Celestia — lib/sky.glsl
 * Purpose : the pack's analytic sky. One function produces the sky radiance for
 *           a world-space direction, so the sky dome, water reflections and the
 *           distance fog all agree by construction. Physically *inspired*
 *           (Rayleigh-ish zenith, Mie-ish sun halo, twilight band), not a real
 *           atmospheric model: it has to fit in a few dozen ALU ops.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#ifndef CELESTIA_SKY_GLSL
#define CELESTIA_SKY_GLSL

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/dimension.glsl"

/* Day / night / twilight palettes (linear-ish, they get tone mapped later). */
const vec3 DAY_ZENITH    = vec3(0.16, 0.36, 0.82);
const vec3 DAY_HORIZON   = vec3(0.58, 0.75, 0.95);
const vec3 NIGHT_ZENITH  = vec3(0.010, 0.022, 0.062);
const vec3 NIGHT_HORIZON = vec3(0.030, 0.055, 0.135);
const vec3 TWIL_ZENITH   = vec3(0.085, 0.16, 0.42);
const vec3 TWIL_HORIZON  = vec3(0.42, 0.34, 0.44);

// World-space directions of the celestial bodies.
vec3 sunWorldDir()        { return normalize(mat3(gbufferModelViewInverse) * sunPosition); }
vec3 moonWorldDir()       { return normalize(mat3(gbufferModelViewInverse) * moonPosition); }
vec3 shadowLightWorldDir(){ return normalize(mat3(gbufferModelViewInverse) * shadowLightPosition); }

// Fraction of the moon that is lit: 1 = full moon, 0 = new moon.
float moonBrightness() {
    float phase = float(moonPhase);
    float p = phase;
    if (p > 8.0) p = mod(p, 8.0);
    float b = (p <= 4.0) ? (1.0 - p / 4.0) : ((p - 4.0) / 4.0);
    return max(b, 0.04);
}

// One state computation shared by every consumer (sun height drives everything).
void skyGlobals(out float day, out float twil, out float night,
               out float sunVis, out float moonVis) {
    float sy = sunWorldDir().y;
    day   = smoothstep(-0.10, 0.22, sy);
    twil  = smoothstep(-0.30, -0.02, sy) * (1.0 - smoothstep(0.02, 0.38, sy));
    night = 1.0 - smoothstep(-0.30, 0.02, sy);
    float clear = 1.0 - 0.85 * rainStrength;
    sunVis  = smoothstep(-0.08, 0.08, sy) * clear;
    moonVis = night * moonBrightness() * clear * smoothstep(-0.05, 0.12, moonWorldDir().y);
}

// Sky dome colours (zenith + horizon) with weather applied.
void skyPalette(out vec3 zen, out vec3 hor) {
    float day, twil, night, sunVis, moonVis;
    skyGlobals(day, twil, night, sunVis, moonVis);
    zen = mix(NIGHT_ZENITH, DAY_ZENITH, day);
    hor = mix(NIGHT_HORIZON, DAY_HORIZON, day);
    zen = mix(zen, TWIL_ZENITH, twil * 0.85);
    hor = mix(hor, TWIL_HORIZON, twil * 0.85);

    // Overcast: everything collapses toward a flat grey lid as it rains.
    vec3 overcast = mix(vec3(0.028, 0.032, 0.045), vec3(0.47, 0.51, 0.57), day);
    zen = mix(zen, overcast * 0.90, rainStrength * 0.85);
    hor = mix(hor, overcast * 1.12, rainStrength * 0.85);

    // A little less blue at midday keeps the pack's warm identity.
    float sat = SKY_SATURATION;
    zen = mix(vec3(luma(zen)), zen, sat);
    hor = mix(vec3(luma(hor)), hor, mix(1.0, sat, 0.6));
}

// Sun disc with limb darkening; `sizeMul` scales the angular radius.
float sunDisc(vec3 dir, float sizeMul) {
    vec3 sd = sunWorldDir();
    float c = dot(dir, sd);
    float radius = cos(0.0075 * max(sizeMul, 0.05));
    float edge = smoothstep(radius - 0.00035, radius + 0.00035, c);
    float limb = 0.55 + 0.45 * smoothstep(radius, 1.0, c);
    return edge * limb;
}

// Moon disc with a real phase terminator (offset shadow circle, no LUT).
float moonDisc(vec3 dir, float sizeMul) {
    vec3 md = moonWorldDir();
    float ang = acos(clamp(dot(dir, md), -1.0, 1.0));
    float R = 0.0135 * max(sizeMul, 0.05);
    if (ang > R * 1.35) return 0.0;
    vec3 right = normalize(cross(md, vec3(0.0, 1.0, 0.0001)));
    vec3 up = cross(right, md);
    vec2 p = vec2(dot(dir, right), dot(dir, up)) / R;
    float r = length(p);
    if (r > 1.15) return 0.0;
    float disc = 1.0 - smoothstep(0.93, 1.02, r);

    float phase = mod(float(moonPhase), 8.0);
    float lit01 = (phase <= 4.0) ? (1.0 - phase / 4.0) : ((phase - 4.0) / 4.0);
    float dirSign = (phase <= 4.0) ? 1.0 : -1.0;
    float offset = (1.0 - lit01) * 2.05;
    float shadowCircle = length(p - vec2(dirSign * offset, 0.0));
    float lit = smoothstep(0.94, 1.04, shadowCircle);
    if (lit01 > 0.96) lit = 1.0;                 // full moon: no terminator
    float maria = 0.86 + 0.14 * vnoise2(p * 3.1 + 4.0);   // subtle surface mottling
    return disc * lit * maria;
}

// The full sky for a world direction. `discs` = 1 on the sky pass only so the
// fog and the water reflections never draw suns.
vec3 skyRadiance(vec3 dir, float discs) {
#if defined(DIM_NETHER)
    // No sky in the nether: a lava-lit haze that darkens toward the ceiling.
    float up = saturate(dir.y * 0.5 + 0.5);
    vec3 deep = vec3(0.30, 0.075, 0.030);
    vec3 glow = vec3(0.68, 0.24, 0.075);
    vec3 c = mix(glow, deep, up * 0.85);
    c *= 0.85 + 0.15 * vnoise2(dir.xz * 2.7 + frameTimeCounter * 0.02);
    return c;
#elif defined(DIM_END)
    // Void with a purple nebula and a slow drifting dust sheet.
    float band = galaxyBand(dir);
    vec3 nebula = vec3(0.16, 0.09, 0.30) * band * 1.4;
    nebula += vec3(0.06, 0.03, 0.14) * vnoise3(dir * 2.1 + frameTimeCounter * 0.005);
    vec3 base = vec3(0.020, 0.016, 0.040);
    return base + nebula + vec3(0.02, 0.015, 0.05) * (1.0 - saturate(dir.y));
#else
    float day, twil, night, sunVis, moonVis;
    skyGlobals(day, twil, night, sunVis, moonVis);
    vec3 zen, hor;
    skyPalette(zen, hor);

    vec3 d = vec3(dir.x, max(dir.y, 0.0) + 1e-4, dir.z);
    d = normalize(d);
    float inv = 1.0 - d.y;
    float inv2 = inv * inv;
    float t = inv2 * inv2 * inv;                      // (1-y)^5 hugs the horizon
    vec3 col = mix(zen, hor, t);

    vec3 sd = sunWorldDir();
    float sp = max(dot(d, sd), 0.0);
    float s2 = sp * sp, s4 = s2 * s2, s8 = s4 * s4;
    float s16 = s8 * s8, s32 = s16 * s16;
    float m4 = inv2 * inv2;

    // Mie-ish forward scatter near the sun, stronger around sunrise/sunset.
    vec3 haloCol = mix(vec3(1.00, 0.94, 0.80), vec3(1.00, 0.62, 0.30), twil);
    col += haloCol * ((s32 * 0.45 + s8 * 0.10 + s2 * 0.04) * sunVis * SKY_GLOW);

    // Twilight band: warm arc on the sun side, purple belt opposite.
    vec3 glowCol = mix(vec3(1.00, 0.47, 0.18), vec3(1.00, 0.70, 0.42),
                       saturate(d.y * 3.0));
    float glow = twil * m4 * (0.22 + 0.78 * s2) * 0.9 * SKY_GLOW;
    col = mix(col, glowCol, saturate(glow));
    float om = max(-sp, 0.0);
    col = mix(col, vec3(0.58, 0.42, 0.72), saturate(twil * m4 * om * om * 0.38));

    // Moon halo.
    float mp = max(dot(d, moonWorldDir()), 0.0);
    float p2 = mp * mp, p4 = p2 * p2, p8 = p4 * p4, p16 = p8 * p8, p32 = p16 * p16;
    col += vec3(0.48, 0.62, 1.00) * ((p32 * 0.30 + p8 * 0.08 + p2 * 0.02) * moonVis * SKY_GLOW);

#if defined(GALAXY)
    col += vec3(0.42, 0.46, 0.66) * galaxyBand(d) * night * 0.55 * (1.0 - rainStrength);
#endif

#if defined(AURORA)
    // Fun feature: polar lights, only on a clear night with a dark sky.
    float aur = auroraBands(d, frameTimeCounter);
    vec3 auroraCol = mix(vec3(0.10, 0.85, 0.45), vec3(0.45, 0.18, 0.95),
                         saturate(d.y * 1.4));
    col += auroraCol * aur * night * 0.85 * (1.0 - rainStrength * 0.9);
#endif

    if (discs > 0.0) {
        col += haloCol * sunDisc(d, SUN_SIZE) * 14.0 * sunVis;
        col += vec3(0.92, 0.95, 1.06) * moonDisc(d, MOON_SIZE) * 3.2 * moonVis;
    }
    return col;
#endif
}

// Cheap fog colour: same palette, no discs, no stars, no aurora.
vec3 skyFogColor(vec3 dir) {
    return skyRadiance(dir, 0.0);
}

// Sun/moon light colour used for direct lighting and godrays.
vec3 celestialLightColor() {
    float day, twil, night, sunVis, moonVis;
    skyGlobals(day, twil, night, sunVis, moonVis);
    vec3 sunC = mix(vec3(1.07, 1.00, 0.90), vec3(1.00, 0.58, 0.30), twil);
    vec3 moonC = vec3(0.55, 0.68, 1.00);
    return mix(moonC, sunC, saturate(day * 1.2));
}

#endif
