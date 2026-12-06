#version 120
/* DRAWBUFFERS:01 */
/*
 * Celestia — gbuffers_beaconbeam.fsh
 * Purpose : keep the beam additive and emissive so it blooms like vanilla.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
varying vec2 vTex;
varying vec4 vColor;
void main() {
    vec4 t = texture2D(gtexture, vTex) * vColor;
    gl_FragData[0] = vec4(t.rgb * 1.2, t.a * 0.55);
    gl_FragData[1] = vec4(0.5, 1.0, 0.5, 1.0);
}
