#version 120
/* DRAWBUFFERS:012 */
/*
 * Celestia — world-1/gbuffers_terrain.fsh
 * Purpose : dimension override. Defines DIM_NETHER and includes the shared lit
 *           fragment stage, so lighting, ambient and emissive follow the
 *           dimension without a second copy of the code.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#define DIM_NETHER
#define TERRAIN
#include "/lib/lit.fsh"
