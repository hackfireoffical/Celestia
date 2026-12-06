#version 120
/*
 * Celestia — gbuffers_line.vsh
 * Purpose : line geometry (hit boxes with F3+B, village boundaries, lightning).
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
varying vec4 vColor;
void main() {
    gl_Position = ftransform();
    vColor = gl_Color;
}
