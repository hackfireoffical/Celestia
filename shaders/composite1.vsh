#version 120
/*
 * Celestia — composite1.vsh
 * Purpose : full-screen triangle-pair vertex stage; the fragment stage rebuilds
 *           its ray from the screen position, so only the quad is transformed.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
varying vec2 texcoord;
void main() {
    gl_Position = ftransform();
    texcoord = gl_MultiTexCoord0.st;
}
