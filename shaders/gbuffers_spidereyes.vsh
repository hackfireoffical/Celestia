#version 120
/*
 * Celestia — gbuffers_spidereyes.vsh
 * Purpose : glowing spider/enderman eyes (their own pass in newer versions).
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
varying vec2 vTex;
varying vec4 vColor;
void main() {
    gl_Position = ftransform();
    vTex = (gl_TextureMatrix[0] * gl_MultiTexCoord0).st;
    vColor = gl_Color;
}
