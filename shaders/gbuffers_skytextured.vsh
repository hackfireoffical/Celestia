#version 120
/*
 * Celestia — gbuffers_skytextured.vsh
 * Purpose : vanilla sun, moon and End-sky textures.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
varying vec2 vTex;
varying vec4 vColor;
void main() {
    gl_Position = ftransform();
    vTex = (gl_TextureMatrix[0] * gl_MultiTexCoord0).st;
    vColor = gl_Color;
}
