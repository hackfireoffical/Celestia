/*
 * Celestia v2 — lib/uniforms.glsl
 * Purpose : every Iris uniform the pack reads, declared once, plus the buffer and
 *           shadow `const` directives (Iris reads these from the program sources).
 */
#ifndef CELESTIA_UNIFORMS_GLSL
#define CELESTIA_UNIFORMS_GLSL

uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferPreviousModelView;
uniform mat4 gbufferPreviousProjection;
uniform mat4 shadowModelView;
uniform mat4 shadowModelViewInverse;
uniform mat4 shadowProjection;

uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 shadowLightPosition;
uniform vec3 fogColor;
uniform vec3 skyColor;

uniform float viewWidth;
uniform float viewHeight;
uniform float aspectRatio;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform float wetness;
uniform float thunderStrength;       /* Iris only, stays 0 elsewhere */
uniform vec4 lightningBoltPosition;  /* Iris only */
uniform float fogStart;
uniform float fogEnd;
uniform float near;
uniform float far;

uniform int isEyeInWater;
uniform int heldBlockLightValue;
uniform int heldBlockLightValue2;
uniform int worldTime;
uniform int frameCounter;
uniform ivec2 eyeBrightnessSmooth;

/* ---- Iris const directives (read from the source text, not compiled) ---- */
const int   shadowMapResolution = SHADOW_RES;
const float shadowDistance      = SHADOW_DISTANCE;
const float shadowIntervalSize  = 2.0;
/* do not draw shadow casters beyond the shadow distance */
const float shadowDistanceRenderMul = 1.0;
const float sunPathRotation     = -20.0;
/* slow "wetness" drives the storm cloud break-up */
const float wetnessHalflife     = 300.0;
const float drynessHalflife     = 300.0;
/* shadow depth is compared by hand in lib/shadow.glsl, so no hardware filtering */
const bool shadowHardwareFiltering = false;
const bool shadowtexNearest     = true;
const bool shadowtex1Nearest    = true;
const bool shadowtex0Nearest    = true;

/* Buffer formats. Iris reads these directives from the source text. They sit in a
 * comment on purpose: compiled, the RGBA16F token is the only thing in the pack that
 * looks like a float literal with an `f` suffix, and a GLES compiler that falls back to
 * GLSL ES 1.00 (MobileGlues on Mali) reports it as "Undeclared variable 'f'".
const int colortex0Format = RGBA16F;
const int colortex1Format = RGBA16F;
const int colortex4Format = R11F_G11F_B10F;
*/
/* colortex0 must start black: the sky is drawn in the composite pass and the
 * vanilla moon quad is read back from this buffer. */
const vec4 colortex0ClearColor = vec4(0.0, 0.0, 0.0, 0.0);

/* Rebuild a view-space position from a depth sample. */
vec3 viewPosFromDepth(vec2 uv, float depth) {
    vec4 ndc = vec4(uv * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
    vec4 v = gbufferProjectionInverse * ndc;
    return v.xyz / v.w;
}

#endif
