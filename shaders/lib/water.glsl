/*
 * Celestia — lib/water.glsl
 * Purpose : everything that makes water read as water — procedural wave normals
 *           (no texture, so no tiling seams), depth absorption, shore foam, rain
 *           ripples, caustics and the fresnel mix against the analytic sky.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#ifndef CELESTIA_WATER_GLSL
#define CELESTIA_WATER_GLSL

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/sky.glsl"

// Wave normals for a world-space position. Returns a world-space normal around +Y.
vec3 waterNormal(vec3 worldPos, float time, float scaleMul) {
#if WATER_OCTAVES == 0
    return vec3(0.0, 1.0, 0.0);
#else
    vec2 p = worldPos.xz * (0.42 * WATER_WAVE_SCALE * scaleMul);
    float t = time * WATER_WAVE_SPEED;
    vec2 grad = vec2(0.0);
    float amp = 0.55;
    float freq = 1.0;
    // Fixed octave count: the loop bound is a compile-time constant.
    for (int i = 0; i < WATER_OCTAVES; i++) {
        vec2 q = p * freq + vec2(t * 0.30, -t * 0.22) * (0.7 + 0.5 * freq);
        grad += noiseGrad2(q, 0.06) * amp;
        amp *= 0.55;
        freq *= 2.03;
    }
    // Small scale chop so the surface never looks like a smooth sheet.
    grad += noiseGrad2(p * 7.3 + vec2(-t * 0.9, t * 0.7), 0.15) * 0.06;
    return normalize(vec3(-grad.x, 1.0, -grad.y));
#endif
}

// Approximate water-surface height (0..1) for foam edges and wave crests.
float waterWaveHeight(vec3 worldPos, float time) {
    vec2 p = worldPos.xz * (0.42 * WATER_WAVE_SCALE);
    float t = time * WATER_WAVE_SPEED;
    float h = vnoise2(p + vec2(t * 0.30, -t * 0.22));
    h += vnoise2(p * 2.1 - vec2(t * 0.18, t * 0.26)) * 0.5;
    return h / 1.5;
}

// Beer-Lambert-ish absorption. `thickness` is in blocks.
vec3 applyWaterAbsorption(vec3 color, vec3 waterTint, float thickness) {
    float t = max(thickness, 0.0) * 0.16 * WATER_ABSORPTION;
    // Red dies first, which is what makes deep water look blue-green.
    vec3 absorb = exp(-vec3(1.55, 0.62, 0.42) * t);
    return mix(color * absorb, waterTint * (1.0 - absorb), saturate(t * 0.55));
}

// Shore foam: fades in over the first block of water depth, plus wave crests.
float waterFoam(float thickness, vec3 worldPos, float time) {
#if defined(WATER_FOAM)
    float shore = 1.0 - smoothstep(0.0, 1.15, thickness);
    float crest = smoothstep(0.72, 0.95, waterWaveHeight(worldPos, time));
    // Break the foam line up so it is not a clean contour.
    float n = vnoise2(worldPos.xz * 1.7 + time * 0.15);
    return saturate(shore * (0.55 + 0.65 * n) + crest * 0.35 * n);
#else
    return 0.0;
#endif
}

// Overlapping caustic network, sampled on underwater surfaces.
float caustics(vec3 worldPos, float time) {
#if defined(WATER_CAUSTICS)
    vec2 p = worldPos.xz * 0.55;
    float t = time * 0.55;
    float a = vnoise2(p * 2.0 + vec2(t, t * 0.7));
    float b = vnoise2(p * 2.0 + vec2(-t * 0.8, t * 0.4) + 11.3);
    float c = vnoise2(p * 2.0 + vec2(t * 0.5, -t * 0.9) + 27.7);
    float v = (a + b + c) / 3.0;
    return pow(saturate(v * 1.35 - 0.28), 3.0);
#else
    return 0.0;
#endif
}

// Rain ripple normal offset: two expanding rings per noise cell.
vec2 rainRipple(vec2 uv, float time, float strength) {
#if defined(RAIN_RIPPLES)
    vec2 p = uv * 9.0;
    vec2 i = floor(p);
    vec2 f = fract(p) - 0.5;
    float h = hash12(i);
    float phase = fract(time * 0.9 + h);
    float d = length(f);
    float ring = sin((d - phase * 0.7) * 34.0) * (1.0 - phase) * smoothstep(0.5, 0.1, d);
    return normalize(f + vec2(1e-4)) * ring * strength * 0.02;
#else
    return vec2(0.0);
#endif
}

/* Fresnel-weighted mix of the water body colour and the reflected sky. Used by
 * gbuffers_water and by the SSR pass in composite. */
vec3 waterSurfaceColor(vec3 baseColor, vec3 normalW, vec3 viewDirW, vec3 waterTint,
                       vec3 sunDir, float sunSpec, float foam) {
    float ndv = saturate(dot(normalW, -viewDirW));
    float fresnelTerm = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);

    vec3 reflected = skyFogColor(reflect(viewDirW, normalW));
#if WATER_REFLECT == 0
    reflected = waterTint * 0.4;
#endif
    vec3 col = mix(baseColor, reflected, fresnelTerm * 0.85);

    // Sun/moon glint on the wave facets.
    vec3 spec = celestialLightColor() * sunSpec;
    col += spec;

    // Foam is white-ish and gets the direct light colour.
    col = mix(col, vec3(0.92, 0.96, 1.0) * (0.35 + 0.65 * sunSpec * 4.0), foam * 0.85);
    return col;
}

#endif
