/*
 * Celestia v2 — lib/compat.glsl
 * Purpose : one source, two dialects. The four full-screen passes (composite,
 *           composite1, composite2, final) are written as `#version 320 es`: the
 *           GLES compiler on Android (via MobileGlues) rejects the `#version 330`
 *           that Iris upgrades `#version 120` sources to. Include this first in
 *           those passes and define GLSL_ES before it.
 *           FRAG_OUT is the single colour output of a pass.
 */
#ifndef CELESTIA_COMPAT_GLSL
#define CELESTIA_COMPAT_GLSL

#ifdef GLSL_ES
precision highp float;
precision highp int;
precision highp sampler2D;
#define texture2D texture
#define varying in
layout(location = 0) out vec4 celestiaOut0;
#define FRAG_OUT celestiaOut0
#else
#define FRAG_OUT gl_FragData[0]
#endif

#endif
