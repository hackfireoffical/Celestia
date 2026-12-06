#version 120
/*
 * Celestia — shadow.fsh
 * Purpose : alpha-tested shadow casters. Opaque geometry only writes depth; the
 *           colour output goes to shadowcolor0 and carries the caster's hue so
 *           stained glass and water can tint the light they let through.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"

uniform sampler2D gtexture;
varying vec2 vTex;

void main() {
    vec4 t = texture2D(gtexture, vTex);
    if (t.a < 0.10) discard;
#if defined(COLORED_SHADOWS)
    vec3 tint = t.rgb * gl_Color.rgb;
    // Normalise by the brightest channel: keep the hue, drop the brightness, so a
    // dark red pane tints the shadow instead of deleting the light.
    float mx = max(max(tint.r, tint.g), max(tint.b, 0.08));
    gl_FragColor = vec4(tint / mx, 1.0);
#else
    gl_FragColor = vec4(1.0);
#endif
}
