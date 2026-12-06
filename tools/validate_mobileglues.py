#!/usr/bin/env python3
"""Exercise the desktop-GLSL 330 -> GLSL ES 320 path used by MobileGlues.

Iris raises shader-pack stages to desktop GLSL 330 before submitting them.
MobileGlues is expected to translate that desktop source to ESSL 320. This
checks the three composite fragment variants, every quality profile, and
vertex/fragment interface linking. It uses glslangValidator + SPIRV-Cross,
then removes binding qualifiers the MobileGlues layer removes itself.

This is an offline translation regression test, not a substitute for testing
on an actual Android device with the target MobileGlues build.
"""
from __future__ import annotations

import importlib.util
import pathlib
import re
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location("validate_shaders", HERE / "validate_shaders.py")
if SPEC is None or SPEC.loader is None:
    raise SystemExit("Cannot load validate_shaders.py")
VALIDATOR = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(VALIDATOR)

SHADERS = VALIDATOR.ROOT
FRAGMENT_STAGES = [
    SHADERS / "composite.fsh",
    SHADERS / "world-1" / "composite.fsh",
    SHADERS / "world1" / "composite.fsh",
]
# Iris converts the legacy composite vertex shader's varying to this core
# interface. The full-screen position inputs are irrelevant to interface link.
VERTEX_SOURCE = """#version 330 core
layout(location = 0) in vec4 Position;
layout(location = 1) in vec2 UV0;
out vec2 texcoord;
void main() {
    gl_Position = Position;
    texcoord = UV0;
}
"""


def run(args: list[str]) -> str:
    result = subprocess.run(args, text=True, capture_output=True)
    if result.returncode:
        raise RuntimeError((result.stdout + result.stderr).strip())
    return result.stdout


def remove_mobileglues_binding_qualifiers(source: str) -> str:
    source = re.sub(r"layout\s*\(\s*binding\s*=\s*\d+\s*\)\s*", "", source)
    return re.sub(
        r"layout\s*\(\s*location\s*=\s*(\d+)\s*,\s*binding\s*=\s*\d+\s*\)",
        r"layout(location = \1)",
        source,
    )


def main() -> int:
    for tool in ("glslangValidator", "spirv-cross"):
        try:
            subprocess.run([tool, "--help" if tool == "spirv-cross" else "--version"], capture_output=True, check=True)
        except (OSError, subprocess.CalledProcessError):
            print(f"error: {tool} is required", file=sys.stderr)
            return 2

    cases = [(stage, name, profile) for stage in FRAGMENT_STAGES
             for name, profile in VALIDATOR.PROFILES.items()]
    count = 0

    with tempfile.TemporaryDirectory(prefix="celestia-mg-") as directory:
        temp = pathlib.Path(directory)
        vertex = temp / "composite.vert"
        vertex.write_text(VERTEX_SOURCE, encoding="utf-8")

        for fragment_stage, profile_name, profile in cases:
            source = VALIDATOR.apply_profile(VALIDATOR.expand(fragment_stage), profile)
            # Iris rewrites texture2D() calls to texture() in its desktop GLSL pass.
            source = re.sub(r"\btexture2D\s*\(", "texture(", source)
            lines = source.splitlines()
            if not lines or not lines[0].startswith("#version"):
                raise SystemExit(f"{fragment_stage}: missing first-line version directive")
            lines[0] = "#version 330 core"
            fragment_source = VALIDATOR.inject_iris_tokens("\n".join(lines) + "\n")

            fragment = temp / "composite.frag"
            vertex_spv = temp / "composite-vertex.spv"
            fragment_spv = temp / "composite-fragment.spv"
            fragment.write_text(fragment_source, encoding="utf-8")

            common = ["-G", "--auto-map-locations", "--auto-map-bindings"]
            run(["glslangValidator", *common, "-S", "vert", str(vertex), "-o", str(vertex_spv)])
            run(["glslangValidator", *common, "-S", "frag", str(fragment), "-o", str(fragment_spv)])
            run(["glslangValidator", *common, "-l", str(vertex), str(fragment)])

            vertex_es = run(["spirv-cross", str(vertex_spv), "--es", "--version", "320"])
            fragment_es = run(["spirv-cross", str(fragment_spv), "--es", "--version", "320"])
            vertex_es_path = temp / "composite-es.vert"
            fragment_es_path = temp / "composite-es.frag"
            vertex_es_path.write_text(remove_mobileglues_binding_qualifiers(vertex_es), encoding="utf-8")
            fragment_es_path.write_text(remove_mobileglues_binding_qualifiers(fragment_es), encoding="utf-8")

            if not fragment_es.startswith("#version 320 es"):
                raise RuntimeError(f"{fragment_stage}: SPIRV-Cross did not emit #version 320 es")
            run(["glslangValidator", "-S", "vert", str(vertex_es_path)])
            run(["glslangValidator", "-S", "frag", str(fragment_es_path)])
            run(["glslangValidator", "-l", str(vertex_es_path), str(fragment_es_path)])

            count += 1
            print(f"PASS {count:02d}/{len(cases)}: {fragment_stage.relative_to(SHADERS)} / "
                  f"{profile_name}: desktop 330 -> ESSL 320, linked")

    print(f"PASS: all {count} MobileGlues translation/link cases")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
