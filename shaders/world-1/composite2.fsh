#version 320 es
#define DIM_NETHER
/* RENDERTARGETS: 0,5 */
/*
 * Celestia v2 — composite2.fsh
 * Purpose : optional motion blur, then bloom from the mip chain of colortex1.
 */
#define GLSL_ES
#include "/lib/compat.glsl"
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"

const bool colortex1MipmapEnabled = true;

uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D depthtex1;
#if DEPTH_OF_FIELD == 1
uniform float centerDepthSmooth;
const float centerDepthHalflife = 2.0;
float linDepth(float d) { return (2.0 * near * far) / (far + near - (d * 2.0 - 1.0) * (far - near)); }
#endif

varying vec2 texcoord;
layout(location = 1) out vec4 historyOut;
#if TAA == 1
uniform sampler2D colortex5;
/*
const int colortex5Format = RGBA16F;
*/
const bool colortex5Clear = false;
#endif

#ifdef BLOOM
/* Five bilinear taps per mip level. The LOD is chosen with the texture bias: in a
 * full-screen pass the derivative LOD is 0. */
vec3 bloomLevel(vec2 uv, float lod) {
    vec2 o = exp2(lod) * 0.75 / vec2(viewWidth, viewHeight);
    vec3 s = texture2D(colortex1, uv, lod).rgb * 0.40;
    s += texture2D(colortex1, uv + vec2( o.x,  o.y), lod).rgb * 0.15;
    s += texture2D(colortex1, uv + vec2(-o.x,  o.y), lod).rgb * 0.15;
    s += texture2D(colortex1, uv + vec2( o.x, -o.y), lod).rgb * 0.15;
    s += texture2D(colortex1, uv + vec2(-o.x, -o.y), lod).rgb * 0.15;
    return s;
}
#endif

void main() {
    vec3 color = texture2D(colortex0, texcoord).rgb;

#if MOTION_BLUR == 1
    float depth = texture2D(depthtex1, texcoord).r;
    if (depth > 0.56) {                         /* skip the held item */
        vec3 vp = viewPosFromDepth(texcoord, depth);
        vec3 wp = (gbufferModelViewInverse * vec4(vp, 1.0)).xyz + cameraPosition;
        vec4 prev = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(wp - previousCameraPosition, 1.0));
        vec2 puv = prev.xy / prev.w * 0.5 + 0.5;
        vec2 vel = (texcoord - puv) * MOTION_BLUR_STRENGTH * 0.5;
        float len = length(vel);
        vel *= min(len, 0.03) / max(len, 1.0e-5);
        vec3 acc = color;
        for (int i = 0; i < 5; i++) {
            vec2 uv = clamp(texcoord + vel * (float(i + 1) / 5.0 - 0.5), vec2(0.001), vec2(0.999));
            acc += texture2D(colortex0, uv).rgb;
        }
        color = acc / 6.0;
    }
#endif

#if DEPTH_OF_FIELD == 1
    float dz = texture2D(depthtex1, texcoord).r;
    if (dz > 0.56) {
        float z = linDepth(dz);
        float zc = linDepth(centerDepthSmooth);
        float coc = saturate(abs(z - zc) / max(z, 1.0) - 0.15) * 0.009;
        if (coc > 0.0004) {
            vec3 acc = color;
            for (int i = 0; i < 12; i++) {
                float a = float(i) * 2.39996323;
                float r = sqrt((float(i) + 0.5) / 12.0) * coc;
                acc += textureLod(colortex0, clamp(texcoord + vec2(cos(a) / aspectRatio, sin(a)) * r,
                                                   vec2(0.001), vec2(0.999)), 0.0).rgb;
            }
            color = acc / 13.0;
        }
    }
#endif

#if TAA == 1
    {
        float dt = texture2D(depthtex1, texcoord).r;
        vec3 vpt = viewPosFromDepth(texcoord, dt);
        vec3 wpt = (gbufferModelViewInverse * vec4(vpt, 1.0)).xyz;
        if (dt < 1.0) wpt += cameraPosition - previousCameraPosition;
        vec4 pv = gbufferPreviousModelView * vec4(wpt, dt < 1.0 ? 1.0 : 0.0);
        vec4 pc = gbufferPreviousProjection * pv;
        vec2 puv = pc.xy / pc.w * 0.5 + 0.5;
        if (dt > 0.56 && pc.w > 0.0 && puv.x > 0.0 && puv.x < 1.0 && puv.y > 0.0 && puv.y < 1.0) {
            vec2 px = 1.0 / vec2(viewWidth, viewHeight);
            vec3 lo = color;
            vec3 hi = color;
            for (int i = 0; i < 4; i++) {
                vec2 o = (i < 2) ? vec2(i == 0 ? px.x : -px.x, 0.0) : vec2(0.0, i == 2 ? px.y : -px.y);
                vec3 s = textureLod(colortex0, texcoord + o, 0.0).rgb;
                lo = min(lo, s);
                hi = max(hi, s);
            }
            vec3 hist = clamp(textureLod(colortex5, puv, 0.0).rgb, lo, hi);
            float keep = 0.88 - min(length((puv - texcoord) / px) * 0.012, 0.25);
            color = mix(color, hist, keep);
        }
    }
#endif
    historyOut = vec4(color, 1.0);

#ifdef BLOOM
    vec3 bloom = bloomLevel(texcoord, 2.0) * 0.30
               + bloomLevel(texcoord, 4.0) * 0.35
               + bloomLevel(texcoord, 6.0) * 0.35;
    color += bloom * BLOOM_STRENGTH * 1.6;
#endif

    FRAG_OUT = vec4(color, 1.0);
}
