#version 120
/*
 * Celestia — gbuffers_basic.vsh
 * Purpose : untextured geometry (block selection box, leashes, debug lines).
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
varying vec4 vColor;
void main() {
    gl_Position = ftransform();
    vColor = gl_Color;
}
