#version 120
#define DIM_NETHER
/* Celestia v2 — full-screen vertex stage shared by composite and final passes. */
varying vec2 texcoord;
void main() {
    gl_Position = ftransform();
    texcoord = gl_MultiTexCoord0.xy;
}
