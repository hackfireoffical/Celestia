#version 120
/*
 * Celestia — gbuffers_skybasic.vsh
 * Purpose : the sky dome and star geometry. The view ray is rebuilt in the
 *           fragment stage from the screen position, which is robust on every
 *           driver (transforming the far-plane vertex gives a ~zero vector).
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
void main() { gl_Position = ftransform(); }
