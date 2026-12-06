#version 120
/* DRAWBUFFERS:0 */
/*
 * Celestia — gbuffers_skytextured.fsh
 * Purpose : the pack draws its own sun and moon (with phases) in skybasic, so the
 *           vanilla sprites are discarded in every dimension except the End,
 *           where this pass carries the End sky and gets the nebula tint.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/sky.glsl"
#include "/lib/dimension.glsl"

varying vec2 vTex;
varying vec4 vColor;

void main() {
#if defined(DIM_END)
    vec2 uv = gl_FragCoord.xy / vec2(viewWidth, viewHeight);
    vec3 ndc = vec3(uv * 2.0 - 1.0, 1.0);
    vec3 viewPos = (gbufferProjectionInverse * vec4(ndc, 1.0)).xyz;
    vec3 dir = normalize(mat3(gbufferModelViewInverse) * viewPos);
    vec3 base = skyRadiance(dir, 0.0);
    vec4 texel = texture2D(gtexture, vTex) * vColor;
    // Keep the End's own texture, but pull it toward the pack's violet void.
    vec3 col = base + texel.rgb * 0.55;
    col += vec3(0.30, 0.10, 0.55) * galaxyBand(dir) * 0.5;
    gl_FragColor = vec4(col, 1.0);
#else
    discard;
#endif
}
