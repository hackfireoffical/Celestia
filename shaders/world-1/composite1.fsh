#version 320 es
#define DIM_NETHER
/* RENDERTARGETS: 1 */
/*
 * Celestia v2 — composite1.fsh
 * Purpose : bloom pre-filter. Keeps only the part of the image above the bloom
 *           threshold (soft knee) in colortex1; composite2 reads its mip chain.
 */
#define GLSL_ES
#include "/lib/compat.glsl"
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"

uniform sampler2D colortex0;
varying vec2 texcoord;

void main() {
    vec3 bright = vec3(0.0);
#ifdef BLOOM
    vec3 c = texture2D(colortex0, texcoord).rgb;
    float l = max(max(c.r, c.g), c.b);
    float knee = BLOOM_THRESHOLD * 0.5;
    float soft = clamp(l - BLOOM_THRESHOLD + knee, 0.0, 2.0 * knee);
    soft = soft * soft / (4.0 * knee + 1.0e-4);
    float contrib = max(soft, l - BLOOM_THRESHOLD) / max(l, 1.0e-4);
    bright = c * contrib;
#endif
    FRAG_OUT = vec4(bright, 1.0);
}
