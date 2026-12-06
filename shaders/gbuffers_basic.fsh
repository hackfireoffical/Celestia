#version 120
/* DRAWBUFFERS:012 */
/*
 * Celestia — gbuffers_basic.fsh
 * Purpose : pass the vertex colour through so the selection outline, the
 *           crosshair and debug geometry stay visible. No texture is bound for
 *           this pass, so nothing is sampled.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
varying vec4 vColor;
void main() {
    gl_FragData[0] = vec4(vColor.rgb, vColor.a);
    gl_FragData[1] = vec4(0.5, 1.0, 0.5, 0.0);   // flat normal, no emission
    gl_FragData[2] = vec4(0.0, 0.0, 0.0, 1.0);
}
