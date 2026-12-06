/*
 * Celestia — lib/shadow_distort.glsl
 * Purpose : the shadow-map distortion, shared by the writer (shadow.vsh) and the
 *           readers (fragment stages). Kept separate from lib/shadows.glsl because
 *           the filter code uses gl_FragCoord, which a vertex shader cannot touch.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#ifndef CELESTIA_SHADOW_DISTORT_GLSL
#define CELESTIA_SHADOW_DISTORT_GLSL

#include "/lib/settings.glsl"
#include "/lib/common.glsl"

#define SHADOW_TEXEL (1.0 / float(SHADOW_RES))
#define SHADOW_DISTORT_R 1.41421356

/* Compresses shadow-space NDC radially so that the area around the camera gets
 * more texels. Normalised so the corner of the map still maps exactly onto the
 * corner: no part of the shadow map is wasted. */
vec2 shadowDistortNDC(vec2 ndc) {
    float r = length(ndc);
    if (r < 1e-5) return ndc;
    float k = SHADOW_DISTORT;
    float c = 1.0 + k * SHADOW_DISTORT_R;
    float nr = r / (1.0 + k * r) * c;
    return ndc * (nr / r);
}

#endif
