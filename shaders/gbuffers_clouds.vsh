#version 120
/*
 * Celestia — gbuffers_clouds.vsh
 * Purpose : vanilla cloud quads. Clouds are drawn analytically by the pack
 *           (shaders.properties sets clouds=off), this keeps the pass safe.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
varying vec2 vTex;
varying vec4 vColor;
void main() {
    gl_Position = ftransform();
    vTex = (gl_TextureMatrix[0] * gl_MultiTexCoord0).st;
    vColor = gl_Color;
}
