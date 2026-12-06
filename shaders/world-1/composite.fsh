#version 330 core
/* RENDERTARGETS: 0,4 */
/*
 * Celestia — world-1/composite.fsh
 * Purpose : dimension override for the first composite pass (DIM_NETHER). Fog,
 *           water and light shafts follow the dimension.
 */
#define DIM_NETHER
#include "/lib/composite_fs.glsl"
