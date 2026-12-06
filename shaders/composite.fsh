#version 330 compatibility
#ifdef MG_MOBILEGLUES
precision highp float;
precision highp int;
#endif
#define texture2D texture
/* RENDERTARGETS: 0,4 */
/*
 * Celestia — composite.fsh
 * Purpose : thin entry point. The composite body lives in lib/composite_fs.glsl so
 *           the world-1 / world1 folders can reuse it with a dimension define.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#include "/lib/composite_fs.glsl"
