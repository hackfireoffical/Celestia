#version 330 core
/* RENDERTARGETS: 0,4 */
/*
 * Celestia — world1/composite.fsh
 * Purpose : dimension override for the first composite pass (DIM_END). Fog,
 *           water and light shafts follow the dimension.
 */
#define DIM_END
#include "/lib/composite_fs.glsl"
