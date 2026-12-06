#version 120
/* DRAWBUFFERS:0 */
/*
 * Celestia — composite4.fsh
 * Purpose : anti-aliasing and sharpening on the (still HDR) composite image:
 *           FXAA 3.11-lite plus optional contrast-adaptive sharpening, both of
 *           which have to happen before the tone mapper so edge detection works
 *           on scene luminance instead of display values.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/post.glsl"

varying vec2 texcoord;

vec3 sampleAt(vec2 uv) { return texture2D(colortex0, clamp(uv, vec2(0.0015), vec2(0.9985))).rgb; }

vec3 applyFXAA(vec2 uv, vec3 center) {
    vec2 px = 1.0 / vec2(viewWidth, viewHeight);
    float lNW = luma(sampleAt(uv + vec2(-px.x, -px.y)));
    float lNE = luma(sampleAt(uv + vec2( px.x, -px.y)));
    float lSW = luma(sampleAt(uv + vec2(-px.x,  px.y)));
    float lSE = luma(sampleAt(uv + vec2( px.x,  px.y)));
    float lM = luma(center);
    float lMin = min(lM, min(min(lNW, lNE), min(lSW, lSE)));
    float lMax = max(lM, max(max(lNW, lNE), max(lSW, lSE)));
    // No edge: cheaper than every AA pass that follows.
    if (lMax - lMin < max(0.035, lMax * 0.12)) return center;

    vec2 dir = vec2(-((lNW + lNE) - (lSW + lSE)), ((lNW + lSW) - (lNE + lSE)));
    float dirReduce = max((lNW + lNE + lSW + lSE) * 0.03125, 1.0 / 128.0);
    float rcpMin = 1.0 / (min(abs(dir.x), abs(dir.y)) + dirReduce);
    dir = clamp(dir * rcpMin, vec2(-8.0), vec2(8.0)) * px;

    vec3 a = 0.5 * (sampleAt(uv + dir * (1.0 / 3.0 - 0.5)) + sampleAt(uv + dir * (2.0 / 3.0 - 0.5)));
    vec3 b = a * 0.5 + 0.25 * (sampleAt(uv + dir * -0.5) + sampleAt(uv + dir * 0.5));
    float lB = luma(b);
    return (lB < lMin || lB > lMax) ? a : b;
}

void main() {
    vec2 uv = texcoord;
    vec3 color = sampleAt(uv);

#if defined(FXAA)
    color = applyFXAA(uv, color);
#endif

#if SHARPEN > 0
    {
        vec2 px = 1.0 / vec2(viewWidth, viewHeight);
        vec3 n = sampleAt(uv + vec2(0.0, px.y));
        vec3 s = sampleAt(uv - vec2(0.0, px.y));
        vec3 e = sampleAt(uv + vec2(px.x, 0.0));
        vec3 w = sampleAt(uv - vec2(px.x, 0.0));
        vec3 mn = min(color, min(min(n, s), min(e, w)));
        vec3 mx = max(color, max(max(n, s), max(e, w)));
        float weight = casWeight(luma(mx), luma(mn), luma(color), luma(s), luma(e));
        float sharpness = SHARPEN == 1 ? 0.25 : 0.45;
        color += (n + s + e + w - 4.0 * color) * weight * sharpness * 0.5;
    }
#endif

#if defined(CHROMATIC_ABERRATION)
    {
        // Radial channel split on the HDR image; cheap (two taps) and off by default.
        vec2 off = chromaticOffset(uv, 0.0022);
        color.r = sampleAt(uv + off).r;
        color.b = sampleAt(uv - off).b;
    }
#endif

    gl_FragData[0] = vec4(max(color, vec3(0.0)), 1.0);
}
