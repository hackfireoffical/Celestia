/*
 * Celestia v2 — lib/simple.vsh
 * Purpose : vertex stage for the unlit / lightly lit programs (particles, rain,
 *           glints, beams, damage overlay, moon quad).
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/atmos.glsl"

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 sunLight;
varying vec3 ambSky;

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    glcolor = gl_Color;
#if defined(WEATHER) && RAIN_EFFECTS == 1
    /* slanted, gusting rain */
    vec4 vp = gl_ModelViewMatrix * gl_Vertex;
    vec3 rp = (gbufferModelViewInverse * vp).xyz;
    float gust = 0.7 + 0.3 * sin(frameTimeCounter * 0.9 + (rp.x + cameraPosition.x) * 0.15);
    rp.xz += vec2(0.16, 0.06) * rp.y * gust * RAIN_SLANT * (1.0 + 0.8 * thunderStrength);
    gl_Position = gl_ProjectionMatrix * (gbufferModelView * vec4(rp, 1.0));
#else
    gl_Position = ftransform();
#endif
#if TAA == 1
    gl_Position.xy += (fract(vec2(0.7548777, 0.5698403) * mod(float(frameCounter), 8.0) + 0.5) - 0.5)
                      * 2.0 / vec2(viewWidth, viewHeight) * gl_Position.w;
#endif
    vec3 groundUnused;
    computeLights(sunDirW(), moonDirW(), sunLight, ambSky, groundUnused);
}
