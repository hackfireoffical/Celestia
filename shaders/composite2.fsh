#version 120
/* DRAWBUFFERS:0 */
/*
 * Celestia — composite2.fsh
 * Purpose : bilateral blur of the SSAO buffer (depth weighted, so edges of
 *           blocks and entities keep their AO contour) and application to the
 *           scene colour.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/post.glsl"

varying vec2 texcoord;

void main() {
    vec3 color = texture2D(colortex0, texcoord).rgb;
#if SSAO_TAPS > 0
    float depth = texture2D(depthtex1, texcoord).r;
    vec2 px = 1.0 / vec2(viewWidth, viewHeight);
    float sum = 0.0;
    float wsum = 0.0;
    // Center + 4 diagonal taps, weighted by depth similarity (bilateral).
    for (int i = 0; i < 5; i++) {
        vec2 o = vec2(i == 1 ? -1.0 : (i == 2 ? 1.0 : 0.0),
                      i == 3 ? -1.0 : (i == 4 ? 1.0 : 0.0)) * px * 1.6;
        vec2 uv = clamp(texcoord + o, vec2(0.001), vec2(0.999));
        float d = texture2D(depthtex1, uv).r;
        float ao = texture2D(colortex3, uv).r;
        float w = 1.0 / (1.0 + abs(d - depth) * 900.0);
        sum += ao * w;
        wsum += w;
    }
    float ao = sum / max(wsum, 1e-4);
    color *= mix(1.0, ao, saturate(SSAO_STRENGTH) * 0.85);
#endif
    gl_FragData[0] = vec4(color, 1.0);
}
