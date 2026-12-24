#!/usr/bin/env python3
"""Write the thin per-program wrapper files of the Celestia v2 pack.

Every wrapper sets a few #defines and includes a shared body from shaders/lib.
Dimension folders (world-1 = Nether, world1 = End) get their own fragment wrappers
that add DIM_NETHER / DIM_END, so one body serves every dimension.

    python3 tools/make_programs.py
"""
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent / "shaders"

HDR = "#version 120\n"
FULLSCREEN_VSH = (
    "#version 120\n"
    "/* Celestia v2 — full-screen vertex stage shared by composite and final passes. */\n"
    "varying vec2 texcoord;\n"
    "void main() {\n"
    "    gl_Position = ftransform();\n"
    "    texcoord = gl_MultiTexCoord0.xy;\n"
    "}\n"
)

# name -> (defines, body, dimension-aware?)
LIT = {
    "terrain": (["TERRAIN"], True),
    "water": (["WATER", "TRANSLUCENT"], True),
    "entities": (["ENTITY"], True),
    "block": ([], True),
    "hand": ([], True),
    "hand_water": (["TRANSLUCENT"], True),
}
SIMPLE = {
    # name: (defines, dim-aware)
    "textured": (["USE_TEXTURE", "ALPHA_TEST", "USE_LIGHTSCALE"], True),
    "textured_lit": (["USE_TEXTURE", "ALPHA_TEST", "USE_LIGHTSCALE"], True),
    "weather": (["WEATHER", "USE_TEXTURE", "USE_LIGHTSCALE"], True),
    "basic": ([], False),
    "beaconbeam": (["USE_TEXTURE", "BRIGHT 2.2"], False),
    "spidereyes": (["USE_TEXTURE", "ALPHA_TEST", "BRIGHT 2.5"], False),
    "armor_glint": (["USE_TEXTURE", "BRIGHT 1.6"], False),
    "damagedblock": (["USE_TEXTURE", "ALPHA_TEST"], False),
    "entities_glowing": (["USE_TEXTURE", "ALPHA_TEST", "USE_LIGHTSCALE"], False),
}
DIMS = {"world1": "DIM_END", "world-1": "DIM_NETHER"}


WRITTEN = set()


def wr(path, text):
    WRITTEN.add(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


def frag(defs, body, dim=None, es=False):
    lines = ["#version 320 es\n" if es else HDR,
             "/* RENDERTARGETS: 0 */\n" if es else "/* DRAWBUFFERS:0 */\n"]
    lines.append("/* Celestia v2 — thin wrapper; the code lives in " + body + " */\n")
    if es:
        lines.append("#define GLSL_ES\n")
    if dim:
        lines.append(f"#define {dim}\n")
    lines += [f"#define {d}\n" for d in defs]
    lines.append(f'#include "{body}"\n')
    return "".join(lines)


def vert(defs, body):
    lines = [HDR, "/* Celestia v2 — thin wrapper; the code lives in " + body + " */\n"]
    lines += [f"#define {d}\n" for d in defs]
    lines.append(f'#include "{body}"\n')
    return "".join(lines)


def main():
    for name, (defs, dimaware) in LIT.items():
        wr(ROOT / f"gbuffers_{name}.vsh", vert(defs, "/lib/lit.vsh"))
        wr(ROOT / f"gbuffers_{name}.fsh", frag(defs, "/lib/lit.fsh"))
        if dimaware:
            for folder, dim in DIMS.items():
                wr(ROOT / folder / f"gbuffers_{name}.fsh", frag(defs, "/lib/lit.fsh", dim))
    for name, (defs, dimaware) in SIMPLE.items():
        wr(ROOT / f"gbuffers_{name}.vsh", vert(["WEATHER"] if name == "weather" else [], "/lib/simple.vsh"))
        wr(ROOT / f"gbuffers_{name}.fsh", frag(defs, "/lib/simple.fsh"))
        if dimaware:
            for folder, dim in DIMS.items():
                wr(ROOT / folder / f"gbuffers_{name}.fsh", frag(defs, "/lib/simple.fsh", dim))

    # sky: the geometry sky is dropped; the composite pass draws it
    wr(ROOT / "gbuffers_skybasic.fsh", HDR + "/* Celestia v2 — the sky is drawn per pixel in composite.fsh. */\nvoid main() {\n    discard;\n}\n")
    wr(ROOT / "gbuffers_skybasic.vsh", HDR + "void main() {\n    gl_Position = ftransform();\n}\n")
    wr(ROOT / "gbuffers_skytextured.vsh", vert([], "/lib/simple.vsh"))
    wr(ROOT / "gbuffers_skytextured.fsh", frag([], "/lib/skytextured.fsh"))
    wr(ROOT / "world1" / "gbuffers_skytextured.fsh", frag([], "/lib/skytextured.fsh", "DIM_END"))

    # composites: the first pass is a wrapper written as GLSL ES 3.20 (see lib/compat.glsl);
    # composite1, composite2 and final are hand-written files with the same header.
    for n in ("deferred", "composite", "composite1", "composite2", "final"):
        wr(ROOT / f"{n}.vsh", FULLSCREEN_VSH)
    wr(ROOT / "composite.fsh", frag([], "/lib/composite.fsh", es=True))
    wr(ROOT / "deferred.fsh", frag([], "/lib/sky.fsh", es=True))
    for folder, dim in DIMS.items():
        wr(ROOT / folder / "composite.fsh", frag([], "/lib/composite.fsh", dim, es=True))
        wr(ROOT / folder / "deferred.fsh", frag([], "/lib/sky.fsh", dim, es=True))

    mirror_dimensions()


def mirror_dimensions():
    """Iris does not fall back to the root for a dimension folder, so copy the rest."""
    programs = sorted([*ROOT.glob("*.vsh"), *ROOT.glob("*.fsh")])
    for folder, dim in DIMS.items():
        for src in programs:
            dst = ROOT / folder / src.name
            if dst in WRITTEN:
                continue
            lines = src.read_text().split("\n")
            i = next(n for n, line in enumerate(lines) if line.startswith("#version"))
            lines.insert(i + 1, f"#define {dim}")
            wr(dst, "\n".join(lines))


if __name__ == "__main__":
    main()
