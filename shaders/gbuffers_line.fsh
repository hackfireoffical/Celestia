#version 120
/* DRAWBUFFERS:012 */
/*
 * Celestia — gbuffers_line.fsh
 * Purpose : keep debug lines and hit boxes visible and unlit.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
varying vec4 vColor;
void main() {
    gl_FragData[0] = vec4(vColor.rgb, 1.0);
    gl_FragData[1] = vec4(0.5, 1.0, 0.5, 0.0);
    gl_FragData[2] = vec4(0.0, 0.0, 0.0, 1.0);
}
