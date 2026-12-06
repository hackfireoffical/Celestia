/*
 * Celestia — lib/uniforms.glsl
 * Purpose : the single declaration site for every uniform the pack reads. Having
 *           one list avoids duplicate-declaration errors when several includes
 *           need the same uniform, and makes it obvious which Iris features the
 *           pack depends on. Samplers for optional passes are guarded so that a
 *           disabled feature also stops the buffer from being allocated.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#ifndef CELESTIA_UNIFORMS_GLSL
#define CELESTIA_UNIFORMS_GLSL

#include "/lib/settings.glsl"

/* ---- matrices ---- */
uniform mat4 gbufferModelView;          // view space (camera relative world)
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
uniform mat4 shadowProjectionInverse;
uniform mat4 shadowModelViewInverse;

/* ---- camera & time ---- */
uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;
uniform float frameTimeCounter;         // seconds, wraps
uniform float frameTime;                // seconds, last frame
uniform int frameCounter;
uniform float viewWidth;
uniform float viewHeight;
uniform float aspectRatio;              // == viewWidth / viewHeight

/* ---- celestial ---- */
uniform vec3 sunPosition;               // view space, length 100
uniform vec3 moonPosition;
uniform vec3 shadowLightPosition;       // sun or moon, whichever is active
uniform float sunAngle;                 // 0..1 through the day
uniform int moonPhase;                  // 0 full .. 4 new .. 8 full
uniform int worldTime;
uniform int worldDay;

/* ---- weather & environment ---- */
uniform float rainStrength;
uniform float wetness;
uniform vec3 fogColor;                  // vanilla (biome) fog colour
uniform ivec2 eyeBrightnessSmooth;      // x block light, y sky light, 0..240
uniform int isEyeInWater;               // 0 none, 1 water, 2 lava, 3 powder snow
uniform float heldBlockLightValue;      // main hand light level 0..15
uniform float heldBlockLightValue2;     // off hand light level 0..15
uniform float centerDepthSmooth;        // DOF focus aid

/* ---- textures ---- */
uniform sampler2D gtexture;             // block/entity atlas. Not named "texture": after Iris rewrites texture2D() to texture() for GLSL 330, a variable called texture shadows the builtin and the shader fails to compile (seen on Android GL translators)
uniform sampler2D lightmap;
uniform sampler2D depthtex0;            // all geometry
uniform sampler2D depthtex1;            // opaque geometry only
uniform sampler2D shadowtex1;           // opaque shadow casters
uniform sampler2D noisetex;
uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex3;

#if defined(COLORED_SHADOWS)
uniform sampler2D shadowcolor0;         // tinted shadow attachments
#endif

#if PBR
// labPBR 1.3 / OldPBR channels. Iris returns a neutral value when the resource
// pack has no PBR data, so reading these is always safe.
uniform sampler2D normals;
uniform sampler2D specular;
#endif

/* Previous-frame matrices: TAA reprojection and camera motion blur. */
uniform mat4 gbufferPreviousModelView;
uniform mat4 gbufferPreviousProjection;

#if defined(TAA)
uniform sampler2D colortex4;            // temporal history (never cleared)
#endif

#endif
