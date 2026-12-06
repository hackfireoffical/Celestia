#version 320 es
precision highp float;
precision highp int;
#define texture2D texture
/* RENDERTARGETS: 0,4 */
/*
 * Celestia — world1/composite.fsh
 * Purpose : dimension override for the first composite pass (DIM_END). Fog,
 *           water and light shafts follow the dimension.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#define DIM_END
#include "/lib/composite_fs.glsl"
