#version 120
/* DRAWBUFFERS:01 */
/*
 * Celestia — gbuffers_spidereyes.fsh
 * Purpose : eyes are pure emission, so they ignore lighting entirely.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
varying vec2 vTex;
varying vec4 vColor;
void main() {
    vec4 t = texture2D(gtexture, vTex) * vColor;
    if (t.a < 0.05) discard;
    gl_FragData[0] = vec4(t.rgb * 1.6, 1.0);
    gl_FragData[1] = vec4(0.5, 1.0, 0.5, 1.0);   // full emissive mask -> blooms
}
