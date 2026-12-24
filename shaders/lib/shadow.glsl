/*
 * Celestia v2 — lib/shadow.glsl
 * Purpose : shadow-map distortion (used by shadow.vsh and the lit fragment stage)
 *           and soft shadow lookup. Define SHADOW_SAMPLING before including it to
 *           get the sampler and getShadow().
 */
#ifndef CELESTIA_SHADOW_GLSL
#define CELESTIA_SHADOW_GLSL

/* Spend more shadow texels near the player. Must be identical on both sides. */
vec2 distortShadow(vec2 xy) {
    float f = length(xy) * 0.85 + 0.15;
    return xy / f;
}

#ifdef SHADOW_SAMPLING
uniform sampler2D shadowtex1;

/* viewPos: fragment position in view space, normalW: geometric normal in world
 * space, nl: dot(normal, light direction). Returns 1 lit .. 0 fully shadowed. */
float getShadow(vec3 viewPos, vec3 normalW, float nl) {
    nl = saturate(nl);
    vec3 wp = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
#if PIXEL_SHADOWS > 0
    /* one shadow value per block texel, like Vibrant Visuals: snap along the face only */
    vec3 ap = wp + cameraPosition;
    vec3 snapped = (floor(ap * float(PIXEL_SHADOWS) + normalW * 0.01) + 0.5) / float(PIXEL_SHADOWS);
    snapped += normalW * dot(ap - snapped, normalW);
    wp = snapped - cameraPosition;
#endif
    wp += normalW * (0.05 + (1.0 - nl) * 0.20);
    vec4 sp = shadowProjection * (shadowModelView * vec4(wp, 1.0));
    sp.xy = distortShadow(sp.xy);
    vec3 sc = sp.xyz * 0.5 + 0.5;
    float fd = length(viewPos) / shadowDistance;
    float fade = smoothstep(0.80, 1.0, fd);
    if (sc.x < 0.0 || sc.x > 1.0 || sc.y < 0.0 || sc.y > 1.0 || sc.z > 1.0) return 1.0;

    float z = sc.z - (0.0004 + 0.0010 * (1.0 - nl)) * SHADOW_BIAS;
    float lit = 0.0;
#if SHADOW_TAPS == 1
    lit = step(z, texture2D(shadowtex1, sc.xy).r);
#else
    float texel = SHADOW_SOFTNESS * 1.6 / float(shadowMapResolution);
  #if PIXEL_SHADOWS > 0
    float rot = 0.7;   /* per-pixel noise would break the flat texels */
  #else
    float rot = ign(gl_FragCoord.xy) * TAU;
  #endif
    for (int i = 0; i < SHADOW_TAPS; i++) {
        float a = rot + float(i) * 2.39996323;
        float r = sqrt((float(i) + 0.5) / float(SHADOW_TAPS));
        vec2 o = vec2(cos(a), sin(a)) * (r * texel);
        lit += step(z, texture2D(shadowtex1, sc.xy + o).r);
    }
    lit /= float(SHADOW_TAPS);
#endif
    return mix(lit, 1.0, fade);
}
#endif

#endif
