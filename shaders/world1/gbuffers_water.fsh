#version 120
/* DRAWBUFFERS:012 */
/*
 * Celestia — world1/gbuffers_water.fsh
 * Purpose : dimension override. Defines DIM_END and includes the shared lit
 *           fragment stage, so lighting, ambient and emissive follow the
 *           dimension without a second copy of the code.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#define DIM_END
#define WATER
#include "/lib/lit.fsh"
