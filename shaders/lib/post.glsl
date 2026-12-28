/*
 * Celestia v2 — lib/post.glsl
 * Purpose : tone mapping, colour grading and display encoding for final.fsh.
 */
#ifndef CELESTIA_POST_GLSL
#define CELESTIA_POST_GLSL

/* All tone mappers return display-referred LINEAR colour. */
vec3 tonemapFilmic(vec3 x) {                       /* Hejl-Dawson, gamma baked in */
    x = max(vec3(0.0), x - 0.004);
    vec3 g = (x * (6.2 * x + 0.5)) / (x * (6.2 * x + 1.7) + 0.06);
    return pow(g, vec3(2.2));
}
vec3 tonemapACES(vec3 x) {                         /* Narkowicz fit */
    x *= 0.85;
    return saturate((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14));
}
vec3 tonemapReinhard(vec3 x) {
    float l = luma(x);
    float lm = l / (1.0 + l * 0.35);
    return saturate(x * (lm / max(l, 1e-4)));
}

vec3 tonemapNatural(vec3 x) {                      /* gentle toe, long highlight shoulder */
    vec3 y = pow(max(x * 0.82, vec3(0.0)), vec3(1.18));
    y = saturate(y / (y + 0.55) * 1.10);
    /* very bright light turns white, as on a camera sensor */
    return mix(y, vec3(luma(y)), smoothstep(1.2, 6.0, luma(x)) * 0.55);
}

vec3 tonemap(vec3 x) {
#if TONEMAP == 3
    return tonemapNatural(x);
#elif TONEMAP == 1
    return tonemapACES(x);
#elif TONEMAP == 2
    return tonemapReinhard(x);
#else
    return tonemapFilmic(x);
#endif
}

vec3 encodeSRGB(vec3 c) {
    c = saturate(c);
    vec3 lo = c * 12.92;
    vec3 hi = 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055;
    return mix(lo, hi, step(vec3(0.0031308), c));
}

/* Display-linear in, display-encoded out. `night` darkens and cools shadows. */
vec3 gradeColor(vec3 lin, float night) {
    lin *= vec3(1.0 + TEMPERATURE * 0.4, 1.0, 1.0 - TEMPERATURE * 0.4);
    lin = mix(vec3(luma(lin)), lin, SATURATION);
    float mx = max(lin.r, max(lin.g, lin.b));
    float mn = min(lin.r, min(lin.g, lin.b));
    lin = max(mix(vec3(luma(lin)), lin, 1.0 + VIBRANCE * (1.0 - saturate(mx - mn))), vec3(0.0));
    vec3 c = encodeSRGB(lin);
#if COLOR_SCHEME > 0
    float y = saturate(luma(c));
    float dk = (1.0 - y) * (1.0 - y);
    float hi = y * y;
  #if COLOR_SCHEME == 1
    vec3 tint = vec3(-0.012, 0.008, 0.050) * dk + vec3(0.045, 0.018, -0.032) * hi;
    c += vec3(0.022, -0.012, 0.018) * y * (1.0 - y) * SCHEME_STRENGTH;   /* rose midtones */
  #elif COLOR_SCHEME == 2
    vec3 tint = vec3(0.035, 0.005, -0.015) * dk + vec3(0.065, 0.030, -0.045) * hi;
  #elif COLOR_SCHEME == 3
    vec3 tint = vec3(-0.020, 0.010, 0.050) * dk + vec3(-0.030, 0.005, 0.035) * hi;
  #else
    vec3 tint = vec3(0.060, 0.040, 0.070) * dk + vec3(0.010, -0.005, 0.010) * hi;
  #endif
    /* fade out at pure black and white so neither gets washed */
    c += tint * SCHEME_STRENGTH * smoothstep(0.0, 0.12, y) * (1.0 - smoothstep(0.92, 1.0, y));
#endif
    c = (c - 0.5) * CONTRAST + 0.5;
    /* a trace of violet in the darks at night */
    c += vec3(0.010, 0.006, 0.026) * night * (1.0 - saturate(c * 2.0));
    return c;
}

#endif
