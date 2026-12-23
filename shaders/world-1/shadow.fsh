#version 120
#define DIM_NETHER
/*
 * Celestia v2 — shadow.fsh
 * Purpose : shadow-map fragment stage. Cut-out alpha test; water does not cast a
 *           shadow so lakes do not tint the ground.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"

uniform sampler2D gtexture;

varying vec2 texcoord;
varying vec4 glcolor;
varying float matId;

void main() {
    vec4 c = texture2D(gtexture, texcoord) * glcolor;
    if (c.a < 0.2) discard;
    if (matId > MAT_WATER - 0.5 && matId < MAT_WATER + 0.5) discard;
    gl_FragData[0] = c;
}
