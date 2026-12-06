#!/usr/bin/env python3
"""Static-compile every Celestia shader stage for each quality profile.

The script mirrors what Iris/OptiFine do at load time:

  * ``#include "/lib/x.glsl"`` is root-relative, ``#include "../x.glsl"`` is
    file-relative (same rules as the GitHub compatibility workflow).
  * option defines are written as ``#define NAME value //[v0 v1 v2]``. Iris
    substitutes a saved value for ``value``; here we rewrite the value in a copy
    of the expanded source, so the repository files are never modified.

Every expanded stage is compiled with glslangValidator. Exit code is non-zero
when any stage of any profile fails.

Usage:
    python3 tools/validate_shaders.py [--verbose] [--profile NAME]
"""
from __future__ import annotations

import argparse
import os
import pathlib
import re
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent / "shaders"
INCLUDE_RE = re.compile(r'^\s*#include\s+["<]([^">]+)[">]\s*$')
# `#define OPTION value //[possible values]` — the Iris option syntax.
OPTION_RE = re.compile(r"^(#define\s+([A-Z0-9_]+)\s+)(\S+)(.*)$")

# Quality profiles. Values not listed are taken from lib/settings.glsl, so the
# profile only has to describe what it changes; `off` removes a flag define.
PROFILES: dict[str, dict] = {
    # values: option -> value, disable: flags forced off, enable: flags forced on.
    "potato": {
        "values": {
            "SHADOW_MODE": "0", "SSAO": "0", "CLOUD_MODE": "0", "VOLUMETRIC_LIGHT": "0",
            "WATER_MODE": "1", "WATER_WAVES": "0", "WATER_REFLECT": "0", "PBR": "0",
            "SHARPEN": "0", "VIGNETTE": "0.0", "FILM_GRAIN": "0.0", "EXPOSURE_MODE": "0",
            "FOG_MODE": "1", "SHADOW_RES": "512",
        },
        "disable": ["WAVING_PLANTS", "SSS", "GODRAYS", "BLOOM", "FXAA", "COLORED_SHADOWS",
                    "CLOUD_SHADOWS", "DITHER", "WET_SURFACES", "RAIN_RIPPLES", "THUNDER_FLASH",
                    "NIGHT_STARS", "GALAXY", "SHOOTING_STARS", "AURORA", "RAINBOW", "COZY_LAMPS",
                    "FIRE_WAVE", "WATER_CAUSTICS", "WATER_FOAM", "LIGHT_SHAFTS", "HAND_LIGHT",
                    "LIGHT_FLICKER", "COLORED_LIGHTS", "EMISSIVE_ORES", "NIGHT_VISION_FIX",
                    "UNDERWATER_DISTORTION", "WAVING_HAND", "WIND_GUSTS", "MOTION_BLUR"],
        "enable": [],
    },
    "mobile": {
        "values": {"SHADOW_MODE": "1", "SSAO": "0", "CLOUD_MODE": "1", "CLOUD_QUALITY": "1",
                   "VOLUMETRIC_LIGHT": "0", "WATER_MODE": "1", "WATER_REFLECT": "1",
                   "PBR": "0", "FOG_MODE": "2", "SHADOW_RES": "1024", "SHADOW_SAMPLES": "1"},
        "disable": ["GODRAYS", "BLOOM", "SSS", "COLORED_SHADOWS", "CLOUD_SHADOWS",
                    "MOTION_BLUR", "WATER_CAUSTICS", "LIGHT_SHAFTS"],
        "enable": [],
    },
    "low": {
        "values": {"SHADOW_MODE": "1", "SSAO": "0", "CLOUD_MODE": "1", "CLOUD_QUALITY": "1",
                   "VOLUMETRIC_LIGHT": "0", "WATER_MODE": "2", "WATER_REFLECT": "1",
                   "PBR": "0", "FOG_MODE": "2", "SHADOW_RES": "1024"},
        "disable": ["COLORED_SHADOWS", "CLOUD_SHADOWS", "MOTION_BLUR", "AURORA", "GALAXY"],
        "enable": [],
    },
    "medium": {
        "values": {"SHADOW_MODE": "2", "SSAO": "1", "CLOUD_MODE": "1", "CLOUD_QUALITY": "2",
                   "VOLUMETRIC_LIGHT": "1", "WATER_MODE": "2", "WATER_REFLECT": "2",
                   "PBR": "0", "FOG_MODE": "2", "SHADOW_RES": "2048"},
        "disable": ["MOTION_BLUR", "COLORED_SHADOWS"],
        "enable": [],
    },
    "high": {
        "values": {"SHADOW_MODE": "3", "SSAO": "2", "CLOUD_MODE": "2", "CLOUD_QUALITY": "3",
                   "VOLUMETRIC_LIGHT": "2", "WATER_MODE": "3", "WATER_REFLECT": "3",
                   "PBR": "1", "FOG_MODE": "3", "SHADOW_RES": "2048", "GODRAY_SAMPLES": "14"},
        "disable": ["MOTION_BLUR"],
        "enable": ["TAA"],
    },
    "ultra": {
        "values": {"SHADOW_MODE": "3", "SSAO": "3", "CLOUD_MODE": "2", "CLOUD_QUALITY": "4",
                   "VOLUMETRIC_LIGHT": "3", "WATER_MODE": "3", "WATER_REFLECT": "3",
                   "PBR": "2", "FOG_MODE": "3", "SHADOW_RES": "4096", "GODRAY_SAMPLES": "20",
                   "SHARPEN": "1", "FILM_GRAIN": "0.02"},
        "disable": [],
        "enable": ["TAA", "DOF", "MOTION_BLUR"],
    },
    "extreme": {
        "values": {"SHADOW_MODE": "4", "SSAO": "4", "CLOUD_MODE": "2", "CLOUD_QUALITY": "5",
                   "VOLUMETRIC_LIGHT": "3", "WATER_MODE": "3", "WATER_REFLECT": "3",
                   "PBR": "2", "FOG_MODE": "3", "SHADOW_RES": "8192", "GODRAY_SAMPLES": "20",
                   "SHARPEN": "2", "FILM_GRAIN": "0.05", "CLOUD_SHADOWS": "1"},
        "disable": [],
        "enable": ["TAA", "DOF", "MOTION_BLUR"],
    },
    "performance-mode": {
        "values": {},
        "disable": [],
        "enable": ["PERFORMANCE_MODE"],
    },
    "all-off": {
        "values": {},
        "disable": ["SHADOWS", "GODRAYS"],
        "enable": [],
    },
}


# ---------------------------------------------------------------------------
# shaders.properties render state
#
# Iris parses this file itself and ignores unknown keys without a word, so a
# typo, or a setting that actually belongs in the GLSL, silently does nothing
# and the pack renders with Iris' built-in defaults. A bad *value* is no better:
# Iris logs it and keeps the default. The tables below are the render-state keys
# Iris reads (common/.../shaderpack/properties/ShaderProperties.java, 1.21.11 /
# Iris 1.10.x) together with the value shapes it accepts.
# ---------------------------------------------------------------------------

# GL blend functions Iris accepts in a `blend.<pass>` directive. Anything else
# makes Iris call .get() on an empty Optional and abort the pack load with
# NoSuchElementException("No value present"), so every one is listed here.
BLEND_FUNCTIONS = {
    "ZERO", "ONE", "SRC_COLOR", "ONE_MINUS_SRC_COLOR", "DST_COLOR", "ONE_MINUS_DST_COLOR",
    "SRC_ALPHA", "ONE_MINUS_SRC_ALPHA", "DST_ALPHA", "ONE_MINUS_DST_ALPHA", "SRC_ALPHA_SATURATE",
}
# AlphaTestFunction names Iris understands. A directive needs two parts,
# `<function> <reference>`, or one of the `off`/`false` spellings that disable it.
ALPHA_TEST_FUNCTIONS = {
    "ALWAYS", "NEVER", "LESS", "EQUAL", "LEQUAL", "GREATER", "NOTEQUAL", "GEQUAL",
}

# boolean directives: `true`/`false`, and Iris also takes `1`/`0`.
BOOLEAN_KEYS = frozenset({
    "oldHandLight", "dynamicHandLight", "oldLighting", "shadowTerrain",
    "shadowTranslucent", "shadowEntities", "shadowPlayer", "shadowBlockEntities",
    "shadowLightBlockEntities", "underwaterOverlay", "sun", "moon", "stars", "sky",
    "vignette", "backFace.solid", "backFace.cutout", "backFace.cutoutMipped",
    "backFace.translucent", "rain.depth", "allowConcurrentCompute",
    "beacon.beam.depth", "separateAo", "breaksAnisotropy", "voxelizeLightBlocks",
    "separateEntityDraws", "frustum.culling", "endFlashShadows", "occlusion.culling",
    "shadow.enabled", "skipAllRendering", "dhShadow.enabled",
    "particles.before.deferred", "prepareBeforeShadow", "supportsColorCorrection",
})
BOOLEAN_VALUES = frozenset({"true", "false", "1", "0"})

# directives with a fixed set of spellings.
ENUM_KEYS = {
    "clouds": frozenset({"off", "fast", "fancy"}),
    "dhClouds": frozenset({"off", "on", "fancy"}),
    "shadow.culling": frozenset({"true", "false", "reversed", "safe_zone"}),
}
# Iris upper-cases this one before parsing, so the spelling is not case critical.
PARTICLE_ORDERINGS = frozenset({"before", "mixed", "after", "unset"})

# plain integer values.
INT_KEYS = frozenset({"fallbackTex", "screen.columns"})

# whitespace-separated lists of option names; generate_lang.py checks the names.
LIST_KEYS = frozenset({
    "screen", "sliders", "profiles", "iris.features.required", "iris.features.optional",
})

# `<prefix><pass> = <value>` directives, and the shape of `<value>`.
PASS_KEYS = {
    "blend.": "blend",
    "alphaTest.": "alphaTest",
    "scale.": "scale",
    "size.buffer.": "size.buffer",
}

# Iris takes these verbatim: conditions, custom uniforms/textures and the
# screen layout tree.
FREE_KEYS = frozenset({"texture.noise", "weather"})
FREE_PREFIXES = (
    "program.", "texture.", "customTexture.", "image.", "flip.", "variable.",
    "uniform.", "indirect.", "bufferObject.", "screen.", "profile.",
)

# Not shaders.properties keys at all: Iris and OptiFine read these from
# `const <type> <name> = ...;` directives inside the shader sources. Listed so
# the error can say where the setting belongs instead of just "unknown key".
GLSL_CONST_KEYS = frozenset({
    "shadowMapResolution", "shadowDistance", "shadowDistanceRenderMul",
    "shadowIntervalSize", "shadowHardwareFiltering", "shadowHardwareFiltering0",
    "shadowHardwareFiltering1", "shadowtexNearest", "shadowtex1Nearest",
    "shadowtexMipmap", "shadowcolor0Nearest", "shadowcolor1Nearest",
    "shadowcolor0Mipmap", "shadowcolor1Mipmap", "sunPathRotation",
    "generateShadowMipmap", "generateShadowColorMipmap",
})


def _is_number(text: str) -> bool:
    try:
        float(text)
    except ValueError:
        return False
    return True


def _check_pass_value(kind: str, key: str, value: str, lineno: int) -> list[str]:
    """Check one `<prefix><pass> = <value>` directive against Iris' rules."""
    tokens = value.split()
    where = f"shaders.properties:{lineno}"
    if kind == "blend":
        if value == "off":
            return []
        if len(tokens) != 4:
            return [f"{where} {key} needs `off` or four blend functions "
                    f"(srcRgb dstRgb srcAlpha dstAlpha), got {value!r}"]
        return [f"{where} {key}: {token!r} is not a GL blend function"
                for token in tokens if token not in BLEND_FUNCTIONS]
    if kind == "alphaTest":
        # `off` and `false` map to AlphaTest.ALWAYS; anything else is a function
        # and a reference, in that order.
        if value in ("off", "false"):
            return []
        if len(tokens) != 2 or tokens[0] not in ALPHA_TEST_FUNCTIONS:
            return [f"{where} {key} needs `off`, `false` or `<function> <reference>` "
                    f"(e.g. `GREATER 0.1`), got {value!r}"]
        if not _is_number(tokens[1]):
            return [f"{where} {key}: alpha test reference {tokens[1]!r} is not a number"]
        return []
    if kind == "scale":
        if len(tokens) not in (1, 3) or not all(_is_number(token) for token in tokens):
            return [f"{where} {key} needs `<scale>` or `<scale> <offsetX> <offsetY>`, "
                    f"got {value!r}"]
        return []
    # size.buffer.<pass> = <width> <height>
    if len(tokens) != 2:
        return [f"{where} {key} needs two tokens (width and height), got {value!r}"]
    return []


def check_properties() -> list[str]:
    """Reject render-state directives Iris/OptiFine cannot parse.

    Covers every key Iris reads from ``shaders.properties``: an unparsable value
    is at best ignored, and a bad ``blend.*`` value aborts the whole pack load
    with a bare "No value present" the player cannot act on.
    """
    problems: list[str] = []
    path = ROOT / "shaders.properties"
    if not path.is_file():
        return [f"{path} is missing"]
    for lineno, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        stripped = line.strip()
        if not stripped or stripped.startswith("#") or "=" not in stripped:
            continue
        key, _, value = stripped.partition("=")
        key, value = key.strip(), value.strip()
        where = f"shaders.properties:{lineno}"

        pass_kind = next((kind for prefix, kind in PASS_KEYS.items()
                          if key.startswith(prefix)), None)
        if pass_kind:
            problems.extend(_check_pass_value(pass_kind, key, value, lineno))
            continue
        if key in BOOLEAN_KEYS:
            if value not in BOOLEAN_VALUES:
                problems.append(f"{where} {key} needs true or false (Iris also takes 1/0), "
                                f"got {value!r}")
            continue
        if key in ENUM_KEYS:
            allowed = ENUM_KEYS[key]
            if value not in allowed:
                problems.append(f"{where} {key} needs one of "
                                f"{', '.join(sorted(allowed))}, got {value!r}")
            continue
        if key == "particles.ordering":
            if value.lower() not in PARTICLE_ORDERINGS:
                problems.append(f"{where} {key} needs one of "
                                f"{', '.join(sorted(PARTICLE_ORDERINGS))}, got {value!r}")
            continue
        if key in INT_KEYS or (key.startswith("screen.") and key.endswith(".columns")):
            try:
                int(value)
            except ValueError:
                problems.append(f"{where} {key} needs an integer, got {value!r}")
            continue
        if key == "weather":
            # `weather = <true|false> [<particles true|false>]`
            if not 1 <= len(value.split()) <= 2 or not all(
                    token in BOOLEAN_VALUES for token in value.split()):
                problems.append(f"{where} {key} needs one or two booleans, got {value!r}")
            continue
        if key in FREE_KEYS or key in LIST_KEYS:
            continue
        if key in GLSL_CONST_KEYS:
            problems.append(
                f"{where} {key} is not read from shaders.properties; declare it as "
                f"`const ... {key} = ...;` in a shader source instead"
            )
            continue
        if any(key.startswith(prefix) for prefix in FREE_PREFIXES):
            continue
        problems.append(
            f"{where} {key} is not a directive Iris or OptiFine reads from "
            f"shaders.properties, so it has no effect"
        )
    return problems


def expand(path: pathlib.Path, stack: tuple[pathlib.Path, ...] = ()) -> str:
    """Return the source of *path* with every #include expanded recursively."""
    path = path.resolve()
    if path in stack:
        raise RuntimeError("circular GLSL include: " + " -> ".join(str(p) for p in stack + (path,)))
    out: list[str] = []
    for line in path.read_text(encoding="utf-8").splitlines():
        match = INCLUDE_RE.match(line)
        if match:
            inc = match.group(1)
            target = (ROOT / inc.lstrip("/")) if inc.startswith("/") else (path.parent / inc)
            if not target.is_file():
                raise FileNotFoundError(f"{path}: missing include '{inc}'")
            out.append(expand(target, stack + (path,)))
        else:
            out.append(line)
    return "\n".join(out) + "\n"


def apply_profile(source: str, profile: dict) -> str:
    """Emulate the Iris option system on already-expanded source.

    * ``#define NAME value //[...]``  -> value substituted
    * ``#define FLAG``                -> dropped when disabled
    * ``//#define FLAG``               -> turned into ``#define FLAG`` when enabled
    """
    values = profile["values"]
    disabled = set(profile["disable"])
    enabled = set(profile["enable"])
    out: list[str] = []
    for line in source.splitlines():
        stripped = line.strip()
        m_off = re.match(r"^//\s*#define\s+([A-Z0-9_]+)\b", stripped)
        if m_off:
            name = m_off.group(1)
            if name in enabled or ("PERFORMANCE_MODE" in enabled and name == "PERFORMANCE_MODE"):
                out.append(f"#define {name}")
            continue
        m = OPTION_RE.match(line)
        if m:
            name = m.group(2)
            if name in disabled:
                continue
            if name in values:
                out.append(f"{m.group(1)}{values[name]}{m.group(4)}")
                continue
        out.append(line)
    return "\n".join(out) + "\n"


def stages(root: pathlib.Path) -> list[pathlib.Path]:
    return sorted(
        p
        for p in root.rglob("*")
        if p.is_file() and p.suffix in (".vsh", ".fsh") and "lib" not in p.relative_to(root).parts
    )


# Iris defines these buffer-format tokens itself; glslangValidator does not, so the
# validator injects integer stubs to keep the `const int colortexNFormat = ...`
# declarations compiling. The pack must never define them.
IRIS_TOKENS = ("RGBA32F", "RGBA16F", "RGBA16", "RGBA8", "RGB16F", "RGB8",
               "RG11B10F", "R11F_G11F_B10F", "RGBA8_SNORM", "R8", "R16F", "R32F")


def inject_iris_tokens(source: str) -> str:
    lines = source.split("\n")
    defines = "\n".join(f"#define {name} 0" for name in IRIS_TOKENS)
    # after the #version line
    if lines and lines[0].lstrip().startswith("#version"):
        return lines[0] + "\n" + defines + "\n" + "\n".join(lines[1:])
    return defines + "\n" + source


def validate_one(source: str, stage: pathlib.Path, tmp: pathlib.Path) -> str | None:
    source = inject_iris_tokens(source)
    ext = ".vert" if stage.suffix == ".vsh" else ".frag"
    temp = tmp / (stage.name + ext)
    temp.write_text(source, encoding="utf-8")
    result = subprocess.run(
        ["glslangValidator", "-S", ext[1:], str(temp)], text=True, capture_output=True
    )
    if result.returncode:
        return (result.stdout + result.stderr).strip()
    return None


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--verbose", action="store_true")
    parser.add_argument("--profile", help="only validate one profile")
    args = parser.parse_args()

    if not ROOT.is_dir():
        print(f"error: {ROOT} not found", file=sys.stderr)
        return 2
    try:
        subprocess.run(["glslangValidator", "--version"], capture_output=True, check=True)
    except (OSError, subprocess.CalledProcessError):
        print("error: glslangValidator is not on PATH", file=sys.stderr)
        return 2

    problems = check_properties()
    if problems:
        for problem in problems:
            print(f"FAIL {problem}", file=sys.stderr)
        print(f"\n{len(problems)} properties problem(s)", file=sys.stderr)
        return 1

    all_stages = stages(ROOT)
    profiles = {args.profile: PROFILES[args.profile]} if args.profile else PROFILES
    failures = 0
    with tempfile.TemporaryDirectory() as tmpdir:
        tmp = pathlib.Path(tmpdir)
        for name, profile in profiles.items():
            ok = 0
            for stage in all_stages:
                try:
                    source = apply_profile(expand(stage), profile)
                except (RuntimeError, FileNotFoundError) as exc:
                    print(f"FAIL [{name}] {stage.relative_to(ROOT)}: {exc}")
                    failures += 1
                    continue
                error = validate_one(source, stage, tmp)
                if error:
                    failures += 1
                    print(f"FAIL [{name}] {stage.relative_to(ROOT)}\n{error}\n")
                else:
                    ok += 1
                    if args.verbose:
                        print(f"pass [{name}] {stage.relative_to(ROOT)}")
            print(f"profile {name}: {ok}/{len(all_stages)} stages compiled")
    if failures:
        print(f"\n{failures} failure(s)")
        return 1
    print("\nshaders.properties render state is valid")
    print("all stages compiled for every profile")
    return 0


if __name__ == "__main__":
    sys.exit(main())
