#version 120
/*
 * Celestia — shadow.vsh
 * Purpose : the shadow map pass. Projects geometry into light space, applies the
 *           same radial distortion the receivers use (so near shadows get more
 *           texels) and snaps vertices to the shadow texel grid to stop the depth
 *           buffer from sliding between texels while the camera moves.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/shadow_distort.glsl"

/* Iris and OptiFine read this const and size the shadow texture to match. It is a
 * GLSL const directive, not a shaders.properties key, so it has to stay here. */
const int shadowMapResolution = SHADOW_RES;

varying vec2 vTex;

void main() {
    vTex = (gl_TextureMatrix[0] * gl_MultiTexCoord0).st;

    vec4 clip = gl_ProjectionMatrix * gl_ModelViewMatrix * gl_Vertex;
    if (clip.w <= 0.0) {
        gl_Position = clip;
        return;
    }
    vec3 ndc = clip.xyz / clip.w;
    ndc.xy = shadowDistortNDC(ndc.xy);

    // Texel snapping (see the file header).
    float grid = float(SHADOW_RES) * 0.5;
    ndc.xy = floor(ndc.xy * grid + 0.5) / grid;

    gl_Position = vec4(ndc.xyz * clip.w, clip.w);
}
