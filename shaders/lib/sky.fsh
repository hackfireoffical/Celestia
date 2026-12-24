/*
 * Celestia v2 — lib/sky.fsh
 * Purpose : deferred pass. Draws the sky into empty pixels BEFORE glass, water and
 *           rain are blended, so they sit on top of it.
 */
#include "/lib/compat.glsl"
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/atmos.glsl"
#include "/lib/endsky.glsl"

uniform sampler2D colortex0;
uniform sampler2D depthtex0;

varying vec2 texcoord;

void main() {
    vec3 color = texture2D(colortex0, texcoord).rgb;
    float depth = texture2D(depthtex0, texcoord).r;
    if (depth >= 1.0) {
        vec3 dirW = mat3(gbufferModelViewInverse) * normalize(viewPosFromDepth(texcoord, depth));
#if defined(DIM_END)
        color = renderSkyEnd(dirW);
#elif defined(DIM_NETHER)
        color = toLinear(fogColor);
#else
        color = renderSky(dirW, color);
#endif
    }
    FRAG_OUT = vec4(color, 1.0);
}
