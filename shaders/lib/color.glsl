/*
 * Celestia — lib/color.glsl
 * Purpose : colour space conversions, tone mapping curves, grading and the
 *           per-profile look of the pack. All lighting happens in linear space;
 *           this is the only place that touches display-encoded values.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#ifndef CELESTIA_COLOR_GLSL
#define CELESTIA_COLOR_GLSL

#include "/lib/settings.glsl"
#include "/lib/common.glsl"

// sRGB <-> linear. The 2.2 approximation is deliberate: pow() is cheaper than
// the piecewise curve and the difference is invisible after tonemapping.
vec3 srgbToLinear(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }
vec3 linearToSrgb(vec3 c) { return pow(max(c, vec3(0.0)), vec3(1.0 / max(GAMMA, 1.1))); }

// ---- tone map curves -------------------------------------------------------
// ACES (Narkowicz fit): neutral, filmic shoulder, keeps saturated highlights.
vec3 tonemapAces(vec3 x) {
    const float a = 2.51, b = 0.03, c = 2.43, d = 0.59, e = 0.14;
    return clamp((x * (a * x + b)) / (x * (c * x + d) + e), 0.0, 1.0);
}

// Uncharted 2 filmic: warmer highlights, gentle toe.
vec3 uncharted2(vec3 x) {
    const float A = 0.15, B = 0.50, C = 0.10, D = 0.20, E = 0.02, F = 0.30;
    vec3 v = ((x * (A * x + C * B) + D * E) / (x * (A * x + B) + D * F)) - E / F;
    float w = 11.2;
    float white = ((w * (A * w + C * B) + D * E) / (w * (A * w + B) + D * F)) - E / F;
    return clamp(v / max(white, 1e-4), 0.0, 1.0);
}

// Reinhard with a luminance-only shoulder (does not desaturate bright skies).
vec3 tonemapReinhardLum(vec3 x) {
    float l = luma(x);
    float t = l / (1.0 + l);
    return x * (t / max(l, 1e-4));
}

// AgX-like: log-space contrast with hue-preserving desaturation of highlights.
// Not the real AgX LUT, but it shares the "punchy mids, rolled whites" feel.
vec3 tonemapAgxApprox(vec3 x) {
    x = max(x, vec3(0.0));
    vec3 logx = log2(x + 1e-4) * 0.35 + 0.5;
    logx = clamp(logx, 0.0, 1.0);
    vec3 shaped = logx * logx * (3.0 - 2.0 * logx);
    float l = luma(shaped);
    shaped = mix(vec3(l), shaped, 0.92 - 0.25 * saturate(l * 2.0));
    return clamp(shaped, 0.0, 1.0);
}

// Vanilla-like: linear clip with a soft knee so clouds do not blow out.
vec3 tonemapVanilla(vec3 x) {
    return clamp(x / (vec3(1.0) + max(x - vec3(0.85), vec3(0.0)) * 0.9), 0.0, 1.0);
}

vec3 applyTonemap(vec3 c) {
#if TONEMAP == 0
    return clamp(c, 0.0, 1.0);
#elif TONEMAP == 1
    return tonemapAces(c);
#elif TONEMAP == 2
    return uncharted2(c);
#elif TONEMAP == 3
    return tonemapReinhardLum(c);
#elif TONEMAP == 4
    return tonemapAgxApprox(c);
#else
    return tonemapVanilla(c);
#endif
}

// ---- grading ---------------------------------------------------------------
// Colour scheme parameters: tint, shadow lift, saturation and contrast.
void gradeParams(out vec3 tint, out vec3 lift, out float sat, out float con) {
    tint = vec3(1.0); lift = vec3(0.0); sat = 1.0; con = 0.0;
#if COLOR_SCHEME == 1        // Warm Golden
    tint = vec3(1.07, 1.00, 0.89); lift = vec3(0.010, 0.004, 0.000); sat = 1.18; con = 0.05;
#elif COLOR_SCHEME == 2      // Cool Moonlit
    tint = vec3(0.92, 0.99, 1.10); lift = vec3(0.000, 0.005, 0.014); sat = 0.95; con = 0.07;
#elif COLOR_SCHEME == 3      // Pastel Cozy
    tint = vec3(1.04, 0.99, 1.02); lift = vec3(0.030, 0.022, 0.030); sat = 0.88; con = -0.06;
#elif COLOR_SCHEME == 4      // Vivid
    tint = vec3(1.02, 1.00, 1.00); lift = vec3(0.0); sat = 1.38; con = 0.12;
#elif COLOR_SCHEME == 5      // Cinematic (teal shadows, warm skin)
    tint = vec3(1.05, 1.00, 0.96); lift = vec3(0.000, 0.006, 0.016); sat = 1.02; con = 0.16;
#elif COLOR_SCHEME == 6      // Dark Fantasy
    tint = vec3(0.98, 0.99, 1.08); lift = vec3(0.004, 0.006, 0.020); sat = 0.82; con = 0.22;
#elif COLOR_SCHEME == 7      // Realistic
    tint = vec3(1.01, 1.00, 0.99); lift = vec3(0.002); sat = 1.04; con = 0.04;
#endif
}

// Vibrance: lift saturation more where it is low (protects fire and lava).
vec3 vibrance(vec3 c, float amount) {
    float l = luma(c);
    float mx = max(max(c.r, c.g), c.b);
    float mn = min(min(c.r, c.g), c.b);
    float s = saturate(mx - mn);
    float k = 1.0 + amount * (1.0 - s) * 0.6;
    return mix(vec3(l), c, k);
}

// White balance: <1 cooler (more blue), >1 warmer.
vec3 whiteBalance(vec3 c, float temp) {
    return c * mix(vec3(0.93, 0.98, 1.08), vec3(1.07, 1.00, 0.92), saturate((temp - 0.85) / 0.3));
}

// S-curve contrast that keeps 0 and 1 fixed.
vec3 applyContrast(vec3 c, float amount) {
    if (abs(amount) < 0.001) return c;
    vec3 t = saturate(c);
    vec3 s = t * t * (3.0 - 2.0 * t);
    // Blend towards or away from the S-curve around mid grey.
    vec3 out0 = mix(c, s, saturate(amount) * 1.0);
    if (amount < 0.0) out0 = mix(c, vec3(0.5) + (c - vec3(0.5)) * 1.14, -amount);
    return out0;
}

// Full display pipeline: exposure -> tonemap -> grade -> gamma encode.
vec3 presentColor(vec3 hdr, float exposureMul, float whiteBalanceTemp) {
    vec3 c = hdr * exposureMul;
    c = applyTonemap(c);

    vec3 tint, lift; float sat, con;
    gradeParams(tint, lift, sat, con);
    c = c * tint + lift;
    c = mix(vec3(luma(c)), c, sat * SATURATION);
    c = vibrance(c, VIBRANCE);
    c = applyContrast(c, con + CONTRAST);
    c = whiteBalance(c, whiteBalanceTemp * TEMPERATURE);
    c = linearToSrgb(c);

#if defined(DITHER)
    // Hide 8-bit gradient banding with a tiny ordered dither.
    c += (bayer4(gl_FragCoord.xy) - 0.5) / 255.0;
#endif
    return saturate3(c);
}

#endif
