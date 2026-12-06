/*
 * Celestia — lib/shadows.glsl
 * Purpose : shadow-map distortion (shared with shadow.vsh so writer and reader
 *           agree), PCF / PCSS filtering, distance + grazing fade, and the
 *           coloured-glass tint read from shadowcolor0.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#ifndef CELESTIA_SHADOWS_GLSL
#define CELESTIA_SHADOWS_GLSL

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/shadow_distort.glsl"

/* Disc offset for sample i of n on a golden-angle spiral (no array lookups). */
vec2 shadowDisk(int i, int n, float rot) {
    float a = rot + float(i) * GOLDEN_ANGLE;
    float r = sqrt((float(i) + 0.5) / float(n));
    return vec2(cos(a), sin(a)) * r;
}

/* Returns 1 when the fragment is lit, 0 when fully shadowed.
 * shadowClip: the value interpolated from the vertex shader (pre-divide).
 * ndl:        N dot L, used for the slope-scaled bias.
 * tint:       coloured-shadow transmission from shadowcolor0 (rgb, 1 = white). */
float shadowVisibility(vec4 shadowClip, float ndl, out vec3 tint) {
    tint = vec3(1.0);
#if SHADOW_MODE <= 0
    return 1.0;
#else
    if (shadowClip.w <= 0.0) return 1.0;
    vec3 ndc = shadowClip.xyz / shadowClip.w;
    // Fade the shadow out over the last 20% of the map instead of clipping it.
    float edge = 1.0 - smoothstep(0.80, 0.99, length(ndc.xy) / SHADOW_DISTORT_R);
    if (edge <= 0.0) return 1.0;

    vec2 dist = shadowDistortNDC(ndc.xy);
    vec2 uv = dist * 0.5 + 0.5;
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return 1.0;
    float z = ndc.z * 0.5 + 0.5;

    // Normal-offset bias (done in the vertex shader) + slope bias here.
    float bias = 0.00035 + 0.0022 * (1.0 - clamp(ndl, 0.0, 1.0));
    float rot = ign(gl_FragCoord.xy) * 6.2831853;

#if SHADOW_PCSS
    // --- blocker search (8 taps on a wide disk) ---
    float searchRadius = 5.0 * SHADOW_SOFTNESS * SHADOW_TEXEL;
    float blockerSum = 0.0;
    float blockerCount = 0.0;
    for (int i = 0; i < 8; i++) {
        vec2 o = shadowDisk(i, 8, rot) * searchRadius;
        float d = texture2D(shadowtex1, uv + o).r;
        if (d < z - bias) { blockerSum += d; blockerCount += 1.0; }
    }
    if (blockerCount < 0.5) return mix(1.0, 1.0, edge);
    float avgBlocker = blockerSum / blockerCount;
    // Penumbra grows with the blocker distance, sample count stays constant.
    float penumbra = clamp((z - avgBlocker) * 34.0 * SHADOW_SOFTNESS, SHADOW_TEXEL, 0.06);
    float radius = penumbra;
#else
    float radius = SHADOW_SOFTNESS * 1.9 * SHADOW_TEXEL * float(SHADOW_SAMPLES > 1 ? 1 : 0);
    radius = max(radius, SHADOW_TEXEL * 0.5);
#endif

    float vis = 0.0;
    for (int i = 0; i < SHADOW_SAMPLES; i++) {
        vec2 o = shadowDisk(i, SHADOW_SAMPLES, rot) * radius;
        float d = texture2D(shadowtex1, uv + o).r;
        vis += step(z - bias, d);
    }
    vis /= float(SHADOW_SAMPLES);

#if defined(COLORED_SHADOWS)
    // Glass and water only tint the light: they must not darken it (they are not
    // in shadowtex1), so this is a pure multiply on the direct sun term.
    tint = texture2D(shadowcolor0, uv).rgb;
    tint = mix(vec3(1.0), tint, 0.85);
#endif

    return mix(1.0, vis, edge);
#endif
}

#endif
