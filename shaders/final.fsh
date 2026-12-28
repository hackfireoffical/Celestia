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
uniform sampler2D depthtex0;
#include "/lib/fun.glsl"
varying vec2 texcoord;

void main() {
    vec2 uv = funWarp(texcoord);
    float glint = 0.0;
#if SCREEN_DROPS == 1
    /* only out in the open, never under water */
    float lens = rainStrength * smoothstep(180.0, 232.0, float(eyeBrightnessSmooth.y));
    if (lens > 0.01 && isEyeInWater == 0) {
        vec3 dr = screenDrops(texcoord, aspectRatio, frameTimeCounter, SCREEN_DROPS_AMOUNT) * lens;
        uv = clamp(uv - dr.xy * 0.030, vec2(0.001), vec2(0.999));
        glint = saturate(dr.z) * (0.04 + 0.16 * smoothstep(0.2, 0.9, dr.y - dr.x));
    }
#endif
    vec3 c = texture2D(colortex0, uv).rgb;
#if BODYCAM == 1
    vec2 fr = (uv - 0.5) * 0.008;
    c.r = texture2D(colortex0, uv + fr).r;
    c.b = texture2D(colortex0, uv - fr).b;
#endif
    if (SHARPEN > 0.0) {
        vec2 px = 1.0 / vec2(viewWidth, viewHeight);
        vec3 nb = texture2D(colortex0, uv + vec2(px.x, 0.0)).rgb + texture2D(colortex0, uv - vec2(px.x, 0.0)).rgb
                + texture2D(colortex0, uv + vec2(0.0, px.y)).rgb + texture2D(colortex0, uv - vec2(0.0, px.y)).rgb;
        c = clamp(c + (c - nb * 0.25) * SHARPEN, c * 0.6, c * 1.5);
    }
    c *= EXPOSURE;
#if AUTO_EXPOSURE == 1
    /* eyes open up indoors and in caves */
    float openSky = saturate(float(eyeBrightnessSmooth.y) / 240.0);
    c *= mix(1.75, 1.0, smoothstep(0.0, 0.85, openSky));
    float sunUpE = normalize(mat3(gbufferModelViewInverse) * sunPosition).y;
    c *= 1.0 + 0.35 * (1.0 - smoothstep(-0.25, 0.0, sunUpE));
#endif
    c += glint * (0.12 + luma(c));

    float sunH = normalize(mat3(gbufferModelViewInverse) * sunPosition).y;
    float night = 1.0 - smoothstep(-0.30, -0.06, sunH);

#if NIGHT_EYES == 1
    {
        /* rod vision: dim light loses colour and leans blue */
        float scot = night * (1.0 - smoothstep(0.01, 0.20, luma(c)));
        c = mix(c, luma(c) * vec3(0.78, 0.93, 1.25), scot * 0.65);
    }
#endif
#if GOLDEN_LIGHT > 0
    {
        /* split tone: warm highlights, cool shade */
        float g = float(GOLDEN_LIGHT) * 0.5;
        float hi = smoothstep(0.03, 0.7, luma(c)) * (1.0 - night);
        c *= mix(vec3(1.0), mix(vec3(0.94, 1.0, 1.05), vec3(1.13, 1.04, 0.82), hi), g * (1.0 - night));
    }
#endif
    vec3 o = gradeColor(tonemap(c), night);

    vec2 q = texcoord * 2.0 - 1.0;
    o *= 1.0 - VIGNETTE * dot(q, q) * 0.5;

#if FROST_EDGE == 1
    {
        float open = smoothstep(150.0, 230.0, float(eyeBrightnessSmooth.y));
        vec2 fp = (texcoord - 0.5) * 2.0;
        float edge = smoothstep(0.95, 1.38, length(fp));
        if (open * edge > 0.0) {
            vec2 n = texcoord * vec2(aspectRatio, 1.0);
            float ice = vnoise2(n * 22.0) * 0.55 + vnoise2(n * 61.0) * 0.45;
            float frost = smoothstep(0.62 - edge * 0.45, 0.95, ice) * edge * open;
            o = mix(o, vec3(0.80, 0.89, 1.0) * mix(1.0, 0.35, night), frost * 0.55);
        }
    }
#endif
    o = funColor(o, texcoord, uv);

    o += (ign(gl_FragCoord.xy + vec2(mod(float(frameCounter), 64.0) * 5.588)) - 0.5) / 255.0;
    FRAG_OUT = vec4(saturate(o), 1.0);
}
