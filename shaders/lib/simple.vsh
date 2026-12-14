/*
 * Celestia v2 — lib/simple.vsh
 * Purpose : vertex stage for the unlit / lightly lit programs (particles, rain,
 *           glints, beams, damage overlay, moon quad).
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/atmos.glsl"

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 sunLight;
varying vec3 ambSky;

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    glcolor = gl_Color;
    gl_Position = ftransform();
    vec3 groundUnused;
    computeLights(sunDirW(), moonDirW(), sunLight, ambSky, groundUnused);
}
