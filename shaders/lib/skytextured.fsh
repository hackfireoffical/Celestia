/*
 * Celestia v2 — lib/skytextured.fsh
 * Purpose : the vanilla moon quad. Stored in linear light on black so the composite
 *           pass can read it back and add it to the procedural sky. The End's
 *           vanilla sky texture is dropped; the End sky is procedural.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"

uniform sampler2D gtexture;
varying vec2 texcoord;
varying vec4 glcolor;

void main() {
#ifdef DIM_END
    discard;
#endif
    vec4 c = texture2D(gtexture, texcoord) * glcolor;
    gl_FragData[0] = vec4(toLinear(c.rgb), c.a);
}
