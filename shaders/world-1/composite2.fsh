#version 320 es
#define DIM_NETHER
/* RENDERTARGETS: 0 */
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

varying vec2 texcoord;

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

#ifdef BLOOM
    vec3 bloom = bloomLevel(texcoord, 2.0) * 0.30
               + bloomLevel(texcoord, 4.0) * 0.35
               + bloomLevel(texcoord, 6.0) * 0.35;
    color += bloom * BLOOM_STRENGTH * 1.6;
#endif

    FRAG_OUT = vec4(color, 1.0);
}
