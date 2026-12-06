#version 330 compatibility
#ifdef MG_MOBILEGLUES
precision highp float;
precision highp int;
#endif
#define texture2D texture
/* RENDERTARGETS: 0,4 */
/*
 * Celestia — world-1/composite.fsh
 * Purpose : dimension override for the first composite pass (DIM_NETHER). Fog,
 *           water and light shafts follow the dimension.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#define DIM_NETHER
#include "/lib/composite_fs.glsl"
