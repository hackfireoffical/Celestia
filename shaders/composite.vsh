#version 330 compatibility
/*
 * Celestia — composite.vsh
 * Purpose : full-screen triangle-pair vertex stage; the fragment stage rebuilds
 *           its ray from the screen position, so only the quad is transformed.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
out vec2 texcoord;
void main() {
    gl_Position = ftransform();
    texcoord = gl_MultiTexCoord0.st;
}
