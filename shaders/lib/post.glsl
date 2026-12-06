/*
 * Celestia — lib/post.glsl
 * Purpose : the screen-space maths shared by the composite passes and final:
 *           SSAO hemisphere kernel, circle of confusion, lens effects (vignette,
 *           grain, chromatic aberration), CAS sharpening weights and the adaptive
 *           exposure estimate.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#ifndef CELESTIA_POST_GLSL
#define CELESTIA_POST_GLSL

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/sky.glsl"

/* Golden-angle disk offset (no arrays, GLES friendly). */
vec2 diskOffset(int i, int n, float rot) {
    float a = rot + float(i) * GOLDEN_ANGLE;
    float r = sqrt((float(i) + 0.5) / float(n));
    return vec2(cos(a), sin(a)) * r;
}

/* --------------------------------------------------------------- SSAO ----- */
/* One hemisphere tap. Returns 1 (no occlusion) .. 0 (occluded).
 * posView/normalView are view space; the tap is projected back to the screen
 * with the real projection matrix so it works at any FOV. */
float aoTap(vec3 posView, vec3 normalView, vec3 viewOffset, mat4 projInv, float kernelRadius) {
    vec4 clip = gbufferProjection * vec4(posView + viewOffset, 1.0);
    if (clip.w <= 0.0) return 1.0;
    vec2 suv = (clip.xy / clip.w) * 0.5 + 0.5;
    if (suv.x < 0.0 || suv.x > 1.0 || suv.y < 0.0 || suv.y > 1.0) return 1.0;
    float sd = texture2D(depthtex1, suv).r;
    if (sd >= 0.9999) return 1.0;                       // sky never occludes
    vec3 spos = viewPosFromDepth(suv, sd, projInv);
    vec3 diff = spos - posView;
    float len = length(diff);
    if (len > kernelRadius * 1.7 || len < 1e-4) return 1.0;
    float ndl = dot(normalView, diff / len);
    // Only samples in front of the surface count, fading out at the radius.
    return saturate(ndl * 1.5) * (1.0 - saturate(len / (kernelRadius * 1.7)));
}

/* Raw SSAO for one pixel: 1 = open, 0 = fully occluded. */
float computeSSAO(vec3 posView, vec3 normalView, mat4 projInv) {
#if SSAO_TAPS == 0
    return 1.0;
#else
    float radius = clamp(0.45 * SSAO_RADIUS * min(abs(posView.z), 12.0), 0.06, 3.0);
    float rot = ign(gl_FragCoord.xy) * 6.2831853;
    float occ = 0.0;
    for (int i = 0; i < SSAO_TAPS; i++) {
        vec2 o = diskOffset(i, SSAO_TAPS, rot) * radius;
        vec3 tapPos = posView + vec3(o, radius * 0.35);
        occ += 1.0 - aoTap(posView, normalView, tapPos - posView, projInv, radius);
    }
    float ao = 1.0 - occ / float(SSAO_TAPS);
    return saturate(pow(ao, 1.0 + SSAO_STRENGTH * 0.6));
#endif
}

/* ---------------------------------------------------------------- DOF ----- */
/* Circle of confusion: 0 in focus, ->1 away from the focus plane. */
float circleOfConfusion(float depth, float focusDepth, float strength) {
    float coc = (depth - focusDepth) / max(focusDepth, 0.05);
    return saturate(abs(coc) * 2.2 * strength);
}

/* ------------------------------------------------------------- lens ------- */
float vignetteFactor(vec2 uv, float amount) {
    vec2 p = (uv - 0.5) * vec2(1.0, max(aspectRatio, 0.5));
    float r = length(p) * 1.42;
    return 1.0 - amount * saturate(r * r);
}

float filmGrain(vec2 uv, float amount, float frame) {
    float n = hash13(vec3(uv * vec2(viewWidth, viewHeight), frame));
    return (n - 0.5) * amount;
}

/* Radial chromatic aberration offset in UV space. */
vec2 chromaticOffset(vec2 uv, float amount) {
    vec2 d = uv - 0.5;
    return d * dot(d, d) * amount;
}

/* Contrast Adaptive Sharpening weight (AMD CAS fitted, 5-tap). */
float casWeight(float a, float b, float c, float d, float e) {
    float mn = min(min(min(a, b), min(c, d)), e);
    float mx = max(max(max(a, b), max(c, d)), e);
    return mx > 1e-4 ? saturate(-min(mn, 2.0 - mx) / max(mx, 1e-4)) : 0.0;
}

/* --------------------------------------------------------- exposure ------- */
/* Adaptive exposure reads the ambient sky light at the camera plus the sun
 * height: no histogram buffer, no readback, and it can never oscillate. */
float adaptiveExposure(float base) {
#if EXPOSURE_MODE == 1
    float skyLight = float(eyeBrightnessSmooth.y) / 240.0;
    float day, twil, night, sunVis, moonVis;
    skyGlobals(day, twil, night, sunVis, moonVis);
    float indoor = 1.0 - smoothstep(0.25, 0.75, skyLight);
    float target = mix(1.35, 0.72, saturate(day * skyLight));
    target *= mix(1.0, 1.6, indoor);
    return base * target;
#else
    return base;
#endif
}

#endif
