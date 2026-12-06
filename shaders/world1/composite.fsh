#version 120
/* DRAWBUFFERS:04 */
/*
 * Celestia — world1/composite.fsh
 * Purpose : dimension override for the first composite pass (DIM_END). Fog,
 *           water and light shafts follow the dimension.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#define DIM_END
#include "/lib/composite_fs.glsl"
