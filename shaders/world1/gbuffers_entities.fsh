#version 120
/* DRAWBUFFERS:012 */
/*
 * Celestia — world1/gbuffers_entities.fsh
 * Purpose : dimension override. Defines DIM_END and includes the shared lit
 *           fragment stage, so lighting, ambient and emissive follow the
 *           dimension without a second copy of the code.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#define DIM_END
#define ENTITY
#include "/lib/lit.fsh"
