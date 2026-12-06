#version 120
/* DRAWBUFFERS:3 */
/*
 * Celestia — composite1.fsh
 * Purpose : raw SSAO. Screen-space ambient occlusion from the opaque depth buffer
 *           and the world normals stored in colortex1. Result goes to colortex3.r,
 *           which composite2 blurs and applies. Costs nothing when SSAO is off.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/post.glsl"

varying vec2 texcoord;

void main() {
#if SSAO_TAPS == 0
    gl_FragData[0] = vec4(1.0, 1.0, 1.0, 1.0);
#else
    float depth = texture2D(depthtex1, texcoord).r;
    if (depth >= 0.9999) {
        gl_FragData[0] = vec4(1.0, 1.0, 1.0, 1.0);
    } else {
        vec3 nWorld = decodeNormal(texture2D(colortex1, texcoord).rgb);
        vec3 nView = normalize(mat3(gbufferModelView) * nWorld);
        vec3 posView = viewPosFromDepth(texcoord, depth, gbufferProjectionInverse);
        float ao = computeSSAO(posView, nView, gbufferProjectionInverse);
        gl_FragData[0] = vec4(ao, ao, ao, 1.0);
    }
#endif
}
