#version 320 es
#define DIM_NETHER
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

uniform sampler2D colortex0;
varying vec2 texcoord;

void main() {
    vec3 c = texture2D(colortex0, texcoord).rgb * EXPOSURE;

    float sunH = normalize(mat3(gbufferModelViewInverse) * sunPosition).y;
    float night = 1.0 - smoothstep(-0.30, -0.06, sunH);

    vec3 o = gradeColor(tonemap(c), night);

    vec2 q = texcoord * 2.0 - 1.0;
    o *= 1.0 - VIGNETTE * dot(q, q) * 0.5;

    o += (ign(gl_FragCoord.xy + vec2(mod(float(frameCounter), 64.0) * 5.588)) - 0.5) / 255.0;
    FRAG_OUT = vec4(saturate(o), 1.0);
}
