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
#if COLORED_SHADOWS == 1
uniform sampler2D shadowtex0;    /* everything, glass included */
uniform sampler2D shadowcolor0;
#endif

/* one tap: white = lit, black = shadowed, tinted = light came through glass */
vec3 shadowTap(vec2 uv, float z) {
    float solid = step(z, texture2D(shadowtex1, uv).r);
#if COLORED_SHADOWS == 1
    if (solid > 0.0 && texture2D(shadowtex0, uv).r < z) {
        vec4 g = texture2D(shadowcolor0, uv);
        return mix(vec3(1.0), toLinear(g.rgb) * 1.5, saturate(g.a * 1.6));
    }
#endif
    return vec3(solid);
}

/* viewPos: fragment position in view space, normalW: geometric normal in world
 * space, nl: dot(normal, light direction). Returns 1 lit .. 0 fully shadowed. */
vec3 getShadow(vec3 viewPos, vec3 normalW, float nl) {
    nl = saturate(nl);
    /* past the shadow distance everything is lit: skip all the texture reads */
    float fd = length(viewPos) / shadowDistance;
    if (fd >= 1.0) return vec3(1.0);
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
    float fade = smoothstep(0.80, 1.0, fd);
    if (sc.x < 0.0 || sc.x > 1.0 || sc.y < 0.0 || sc.y > 1.0 || sc.z > 1.0) return vec3(1.0);

    float z = sc.z - (0.0004 + 0.0010 * (1.0 - nl)) * SHADOW_BIAS;
    vec3 lit = vec3(0.0);
#if SHADOW_TAPS == 1
    lit = shadowTap(sc.xy, z);
#else
    float texel = SHADOW_SOFTNESS * 1.6 / float(shadowMapResolution);
  #if PIXEL_SHADOWS > 0
    float rot = 0.7;   /* per-pixel noise would break the flat texels */
  #else
    float rot = ign(gl_FragCoord.xy) * TAU;
  #endif
  #if SOFT_PENUMBRA == 1
    float bSum = 0.0;
    float bN = 0.0;
    for (int i = 0; i < 6; i++) {
        float a = rot + float(i) * 2.39996323;
        float r = sqrt((float(i) + 0.5) / 6.0);
        float bz = texture2D(shadowtex1, sc.xy + vec2(cos(a), sin(a)) * (r * texel * 4.0)).r;
        if (bz < z) { bSum += bz; bN += 1.0; }
    }
    if (bN > 0.0) texel *= clamp((z - bSum / bN) * 450.0, 0.45, 4.0);
  #endif
    for (int i = 0; i < SHADOW_TAPS; i++) {
        float a = rot + float(i) * 2.39996323;
        float r = sqrt((float(i) + 0.5) / float(SHADOW_TAPS));
        vec2 o = vec2(cos(a), sin(a)) * (r * texel);
        lit += shadowTap(sc.xy + o, z);
    }
    lit /= float(SHADOW_TAPS);
#endif
    return mix(lit, vec3(1.0), fade);
}
#endif

#endif
