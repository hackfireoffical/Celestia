#version 120
/*
 * Celestia — composite.vsh
 * Purpose : full-screen triangle-pair vertex stage; Iris upgrades this legacy
 *           vertex shader to its supported desktop GLSL version.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
varying vec2 texcoord;
void main() {
    gl_Position = ftransform();
    texcoord = gl_MultiTexCoord0.st;
}
