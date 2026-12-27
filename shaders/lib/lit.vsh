/*
 * Celestia v2 — lib/lit.vsh
 * Purpose : shared vertex stage of every lit geometry program (terrain, water,
 *           entities, block entities, hand). Wind, view position, normals and the
 *           per-vertex sun/ambient light colours.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/atmos.glsl"
#include "/lib/wind.glsl"

attribute vec4 mc_Entity;
attribute vec2 mc_midTexCoord;

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 normalV;
varying vec3 viewPos;
varying float matId;
varying vec3 sunLight;
varying vec3 ambSky;
varying vec3 ambGround;

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    glcolor = gl_Color;
    matId = mc_Entity.x;

    vec4 vp = gl_ModelViewMatrix * gl_Vertex;
    normalV = normalize(gl_NormalMatrix * gl_Normal);

#ifdef TERRAIN
    bool isPlant = (matId > MAT_PLANT - 0.5 && matId < MAT_PLANT + 0.5);
  #ifdef WAVING
    if (matId > MAT_LEAVES - 0.5 && matId < MAT_PLANT + 0.5) {
        vec3 wp = (gbufferModelViewInverse * vp).xyz + cameraPosition;
        float top = step(texcoord.y, mc_midTexCoord.y);
        wp += windOffset(wp, matId, top);
        vp = gbufferModelView * vec4(wp - cameraPosition, 1.0);
    }
  #endif
    /* crossed-quad plants have no meaningful normal: light them from above */
    if (isPlant) normalV = normalize(mat3(gbufferModelView) * vec3(0.0, 1.0, 0.0));
#endif

#if defined(WATER) && defined(WATER_WAVES)
    if (matId > MAT_WATER - 0.5 && matId < MAT_WATER + 0.5) {
        vec3 wp = (gbufferModelViewInverse * vp).xyz + cameraPosition;
        float f = fract(wp.y);
        if (f > 0.05 && f < 0.95) {
            float w = sin(wp.x * 1.1 + frameTimeCounter * 1.6) * sin(wp.z * 0.9 + frameTimeCounter * 1.2);
            wp.y -= (0.5 + 0.5 * w) * 0.07 * WATER_WAVE_STRENGTH;
            vp = gbufferModelView * vec4(wp - cameraPosition, 1.0);
        }
    }
#endif

    viewPos = vp.xyz;
    gl_Position = gl_ProjectionMatrix * vp;
    computeLights(sunDirW(), moonDirW(), sunLight, ambSky, ambGround);
}
