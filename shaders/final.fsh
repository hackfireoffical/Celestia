#version 320 es
/*
 * Celestia v2 — final.fsh
 * Purpose : exposure, tone mapping, colour grade, vignette and dither. The only
 *           pass that writes display-encoded colour.
 */
#define GLSL_ES
#include "/lib/compat.glsl"
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/post.glsl"

#include "/lib/raindrops.glsl"

uniform sampler2D colortex0;
varying vec2 texcoord;

void main() {
    vec2 uv = texcoord;
    float glint = 0.0;
#if SCREEN_DROPS == 1
    /* only out in the open, never under water */
    float lens = rainStrength * smoothstep(180.0, 232.0, float(eyeBrightnessSmooth.y));
    if (lens > 0.01 && isEyeInWater == 0) {
        vec3 dr = screenDrops(texcoord, aspectRatio, frameTimeCounter, SCREEN_DROPS_AMOUNT) * lens;
        uv = clamp(texcoord - dr.xy * 0.030, vec2(0.001), vec2(0.999));
        glint = saturate(dr.z) * (0.04 + 0.16 * smoothstep(0.2, 0.9, dr.y - dr.x));
    }
#endif
    vec3 c = texture2D(colortex0, uv).rgb * EXPOSURE;
    c += glint * (0.12 + luma(c));

    float sunH = normalize(mat3(gbufferModelViewInverse) * sunPosition).y;
    float night = 1.0 - smoothstep(-0.30, -0.06, sunH);

    vec3 o = gradeColor(tonemap(c), night);

    vec2 q = texcoord * 2.0 - 1.0;
    o *= 1.0 - VIGNETTE * dot(q, q) * 0.5;

    o += (ign(gl_FragCoord.xy + vec2(mod(float(frameCounter), 64.0) * 5.588)) - 0.5) / 255.0;
    FRAG_OUT = vec4(saturate(o), 1.0);
}
