/*
 * Celestia v2 — lib/simple.fsh
 * Purpose : fragment stage for the unlit / lightly lit programs. Wrapper defines:
 *           USE_TEXTURE, ALPHA_TEST, USE_LIGHTSCALE, BRIGHT (float literal),
 *           DIM_END, DIM_NETHER.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"

#ifndef BRIGHT
  #define BRIGHT 1.0
#endif

uniform sampler2D gtexture;

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 sunLight;
varying vec3 ambSky;

void main() {
    vec4 c = glcolor;
#ifdef USE_TEXTURE
    c *= texture2D(gtexture, texcoord);
#endif
#if defined(WEATHER) && RAIN_EFFECTS == 1
    /* rain is blue, snow is white: rain is redrawn as individual falling drops */
    vec4 base = texture2D(gtexture, texcoord);
    if (base.b - base.r > 0.08 || base.a < 0.05) {
        float across = texcoord.x * 7.0;
        float lane = floor(across);
        float h = hash11(lane * 7.31 + 2.0);
        float y = fract(texcoord.y * (1.6 + h) + h * 13.0 + frameTimeCounter * h * 0.6);
        float x = fract(across) - 0.3 - 0.4 * hash11(lane + 19.0);
        float tail = smoothstep(0.30, 0.70, y) * (1.0 - smoothstep(0.70, 0.74, y));
        float bead = 1.0 - smoothstep(0.4, 1.0, length(vec2(x * 9.0, (y - 0.71) * 28.0)));
        float streak = smoothstep(0.07, 0.0, abs(x)) * tail * 0.7;
        c = vec4(mix(vec3(0.62, 0.72, 0.90), vec3(0.92, 0.96, 1.0), bead), max(streak, bead) * glcolor.a);
    }
#endif
#ifdef ALPHA_TEST
    if (c.a < 0.1) discard;
#endif
    c.rgb = toLinear(c.rgb);
#ifdef USE_LIGHTSCALE
    float sl = saturate((lmcoord.y - 0.03125) / 0.9375);
    float bl = saturate((lmcoord.x - 0.03125) / 0.9375);
    vec3 ls = ambSky * (0.15 + 0.85 * sl) + sunLight * 0.35 * sl
            + vec3(1.0, 0.55, 0.24) * bl * bl * 1.5 + vec3(MIN_LIGHT);
  #if defined(DIM_END)
    ls = vec3(0.25, 0.18, 0.40) + vec3(1.0, 0.55, 0.24) * bl * bl * 1.5;
  #elif defined(DIM_NETHER)
    ls = vec3(0.40, 0.20, 0.12) + vec3(1.0, 0.55, 0.24) * bl * bl * 1.5;
  #endif
    #if FULLBRIGHT == 1
        ls = max(ls, vec3(1.0));
    #endif
    c.rgb *= ls;
#endif
    c.rgb *= BRIGHT;
#if defined(WEATHER) && RAIN_EFFECTS == 1
    c.rgb = max(c.rgb, toLinear(vec3(0.62, 0.70, 0.84)) * clamp(luma(ambSky) * 1.6, 0.12, 0.85));
    c.a *= 0.75;
#endif
    gl_FragData[0] = c;
}
