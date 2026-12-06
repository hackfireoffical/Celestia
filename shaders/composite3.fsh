#version 120
/* DRAWBUFFERS:0 */
/*
 * Celestia — composite3.fsh
 * Purpose : bloom. Two jittered rings (tight + wide) fed by the emissive mask in
 *           colortex1.a and by bright pixels above BLOOM_THRESHOLD. Single pass,
 *           12 taps, no extra buffers.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/uniforms.glsl"

varying vec2 texcoord;

vec3 bloomTap(vec2 uv) {
    uv = clamp(uv, vec2(0.001), vec2(0.999));
    vec3 c = texture2D(colortex0, uv).rgb;
    float emis = texture2D(colortex1, uv).a;
    float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
    float bright = smoothstep(BLOOM_THRESHOLD, BLOOM_THRESHOLD + 0.25, l) * 0.65;
    float k = max(bright, emis * emis);
    return c * k;
}

void main() {
    vec3 base = texture2D(colortex0, texcoord).rgb;
#if defined(BLOOM)
    vec2 px = 1.0 / vec2(viewWidth, viewHeight);
    float sc = viewHeight / 1080.0;
    float rot = ign(gl_FragCoord.xy) * 6.2831853;
    vec3 acc = bloomTap(texcoord) * 0.22;
    for (int i = 0; i < 6; i++) {
        float a = rot + float(i) * 1.0471976;
        vec2 dir = vec2(cos(a), sin(a)) * px * max(sc, 0.6);
        acc += bloomTap(texcoord + dir * 4.0) * 0.10;
        acc += bloomTap(texcoord + dir * 12.0) * 0.0333;
    }
    base += acc * BLOOM_STRENGTH * 2.4;
#endif
    gl_FragData[0] = vec4(base, 1.0);
}
