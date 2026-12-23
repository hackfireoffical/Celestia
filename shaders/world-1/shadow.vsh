#version 120
#define DIM_NETHER
/*
 * Celestia v2 — shadow.vsh
 * Purpose : shadow-map vertex stage. Applies the same wind as the visible pass and
 *           the shared shadow-map distortion.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/wind.glsl"
#include "/lib/shadow.glsl"

attribute vec4 mc_Entity;
attribute vec2 mc_midTexCoord;

varying vec2 texcoord;
varying vec4 glcolor;
varying float matId;

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    glcolor = gl_Color;
    matId = mc_Entity.x;

    vec4 p = gl_ModelViewMatrix * gl_Vertex;
#ifdef WAVING
    if (matId > MAT_LEAVES - 0.5 && matId < MAT_PLANT + 0.5) {
        vec3 wp = (shadowModelViewInverse * p).xyz + cameraPosition;
        float top = step(texcoord.y, mc_midTexCoord.y);
        wp += windOffset(wp, matId, top);
        p = shadowModelView * vec4(wp - cameraPosition, 1.0);
    }
#endif
    gl_Position = gl_ProjectionMatrix * p;
    gl_Position.xy = distortShadow(gl_Position.xy);
}
