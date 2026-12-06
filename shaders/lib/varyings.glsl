/*
 * Celestia — lib/varyings.glsl
 * Purpose : the vertex -> fragment interface for every gbuffer program. Kept in
 *           one file so the vertex and fragment stages can never drift apart
 *           (a mismatch is a compile error in Iris, and a silent bug in some
 *           drivers). 24 floats in total, inside the GLSL 1.20 limit.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#ifndef CELESTIA_VARYINGS_GLSL
#define CELESTIA_VARYINGS_GLSL

varying vec2 vTex;          // texture coordinates
varying vec4 vColor;        // vertex colour (biome tint, hurt flash, glint)
varying vec2 vLight;        // lightmap coordinates (block, sky)
varying vec3 vNormal;       // view-space normal
varying vec3 vWorldNormal;  // world-space normal
varying vec3 vWorldPos;     // world position (camera relative)
varying vec4 vShadowPos;    // shadow-space clip position (pre-divide)
varying vec4 vSkyLight;     // x = day, y = twilight, z = light height, w = material class

#endif
