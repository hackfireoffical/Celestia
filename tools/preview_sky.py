#!/usr/bin/env python3
"""Offline preview of the Celestia v2 sky + post chain (developer tool).

Runs the real lib/composite.fsh -> composite1 -> composite2 -> final.fsh sources on a
software OpenGL context (EGL/llvmpipe) for a synthetic camera, so sky changes can be
judged without launching Minecraft. GLSL 1.20 / 3.20 es sources are mechanically
converted to GLSL 3.30 core; the maths is unchanged. Needs: moderngl, numpy, pillow.

    python3 tools/preview_sky.py out.png [profile] [end]
"""
import math
import pathlib
import re
import sys

import moderngl
import numpy as np
from PIL import Image

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import validate_shaders as V  # noqa: E402

ROOT = V.ROOT
W, H = 540, 960

VERT = """#version 330 core
in vec2 in_pos; out vec2 texcoord;
void main(){ texcoord = in_pos*0.5+0.5; gl_Position = vec4(in_pos,0.0,1.0); }"""


def to_core(src):
    """Convert a 1.20 or 3.20 es pack source to GLSL 3.30 core for the desktop preview."""
    lines = src.splitlines()
    assert lines[0].startswith("#version"), lines[0]
    body = "\n".join(lines[1:])
    body = re.sub(r"^const int colortex\d+Format\s*=.*$", "", body, flags=re.M)
    if " es" in lines[0]:          # already uses `in` / explicit output / texture()
        return "#version 330 core\n" + body
    body = body.replace("varying ", "in ").replace("gl_FragData[0]", "fragColor")
    body = body.replace("texture2D(", "texture(")
    return "#version 330 core\nout vec4 fragColor;\n" + body


def load(stage, profile):
    return to_core(V.apply_profile(V.expand(ROOT / stage), V.PROFILES[profile]))


def perspective(fovy, aspect, n, f):
    t = 1.0 / math.tan(math.radians(fovy) / 2)
    m = np.zeros((4, 4))
    m[0, 0] = t / aspect
    m[1, 1] = t
    m[2, 2] = (f + n) / (n - f)
    m[2, 3] = 2 * f * n / (n - f)
    m[3, 2] = -1
    return m


def rot_y(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def rot_x(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def setu(prog, name, value):
    if name in prog:
        u = prog[name]
        if isinstance(value, np.ndarray) and value.ndim == 2:
            u.write(value.T.astype("f4").tobytes())
        elif isinstance(value, (tuple, list, np.ndarray)):
            u.value = tuple(int(x) if name == "eyeBrightnessSmooth" else float(x) for x in value)
        else:
            u.value = value


def render(ctx, profile, sun_elev, sun_az, yaw, pitch, moon_disc=True, time=40.0, rain=0.0,
           composite="composite.fsh"):
    quad = ctx.buffer(np.array([-1, -1, 1, -1, -1, 1, 1, 1], dtype="f4").tobytes())
    proj = perspective(70.0, W / H, 0.05, 256.0)
    view_rot = rot_x(-pitch) @ rot_y(-yaw)
    view = np.eye(4)
    view[:3, :3] = view_rot
    view_inv = np.eye(4)
    view_inv[:3, :3] = view_rot.T
    el, az = math.radians(sun_elev), math.radians(sun_az)
    sun_w = np.array([math.cos(el) * math.sin(az), math.sin(el), -math.cos(el) * math.cos(az)])
    moon_w = -sun_w
    uni = {
        "gbufferModelView": view, "gbufferModelViewInverse": view_inv,
        "gbufferProjection": proj, "gbufferProjectionInverse": np.linalg.inv(proj),
        "gbufferPreviousModelView": view, "gbufferPreviousProjection": proj,
        "sunPosition": view_rot @ sun_w * 100.0, "moonPosition": view_rot @ moon_w * 100.0,
        "shadowLightPosition": view_rot @ (sun_w if sun_elev > -3 else moon_w) * 100.0,
        "cameraPosition": (0, 70, 0), "previousCameraPosition": (0, 70, 0),
        "fogColor": (0.7, 0.8, 1.0), "skyColor": (0.5, 0.7, 1.0),
        "viewWidth": float(W), "viewHeight": float(H), "aspectRatio": W / H,
        "frameTimeCounter": time, "rainStrength": rain, "wetness": rain,
        "near": 0.05, "far": 256.0, "fogStart": 100.0, "fogEnd": 200.0,
        "isEyeInWater": 0, "worldTime": 6000, "frameCounter": 7,
        "eyeBrightnessSmooth": (240, 240),
    }

    def mk(components=4, data=None, mip=False):
        t = ctx.texture((W, H), components, data=data, dtype="f4")
        t.filter = (moderngl.LINEAR_MIPMAP_LINEAR if mip else moderngl.LINEAR, moderngl.LINEAR)
        t.repeat_x = t.repeat_y = False
        return t

    black = np.zeros((H, W, 4), dtype="f4")
    if moon_disc:  # stand-in for the vanilla moon quad (linear light, premultiplied)
        m_view = view_rot @ moon_w
        if m_view[2] < 0:
            p = proj @ np.array([*(m_view * 100.0), 1.0])
            sx = (p[0] / p[3] * 0.5 + 0.5) * W
            sy = (p[1] / p[3] * 0.5 + 0.5) * H
            yy, xx = np.mgrid[0:H, 0:W]
            r = np.hypot(xx - sx, yy - sy)
            disc = (r < 46).astype("f4")
            crescent = (np.hypot(xx - sx - 22, yy - sy - 6) > 40).astype("f4")
            black[..., :3] = (disc * crescent)[..., None] * np.array([0.78, 0.80, 0.88], dtype="f4")
            black[..., 3] = disc * crescent
    depth = mk(1, np.ones((H, W), dtype="f4").tobytes())
    tex0 = mk(4, black.tobytes())
    out0 = mk(4)
    bright = mk(4, mip=True)
    out2 = mk(4)
    final = mk(4)

    def run(stage, fbo_tex, inputs):
        prog = ctx.program(vertex_shader=VERT, fragment_shader=load(stage, profile))
        for k, v in uni.items():
            setu(prog, k, v)
        for i, (name, tex) in enumerate(inputs.items()):
            tex.use(i)
            if name in prog:
                prog[name].value = i
        fbo = ctx.framebuffer(color_attachments=[fbo_tex])
        fbo.use()
        ctx.clear(0, 0, 0, 0)
        ctx.simple_vertex_array(prog, quad, "in_pos").render(moderngl.TRIANGLE_STRIP)

    run(composite, out0, {"colortex0": tex0, "depthtex0": depth})
    run("composite1.fsh", bright, {"colortex0": out0})
    bright.build_mipmaps()
    run("composite2.fsh", out2, {"colortex0": out0, "colortex1": bright, "depthtex1": depth})
    run("final.fsh", final, {"colortex0": out2})
    img = np.frombuffer(final.read(), dtype="f4").reshape(H, W, 4)[::-1, :, :3]
    return Image.fromarray((np.clip(img, 0, 1) * 255).astype("u1"))


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "sky_preview.png"
    profile = sys.argv[2] if len(sys.argv) > 2 else "medium"
    ctx = moderngl.create_standalone_context(backend="egl")
    if len(sys.argv) > 3 and sys.argv[3] == "end":
        views = [("saturn", 0.0, 0.20), ("black hole", 2.45, 0.22), ("up", 1.0, 1.2)]
        tiles = [render(ctx, profile, 30, 0, yaw, pitch, moon_disc=False, composite="world1/composite.fsh")
                 for _n, yaw, pitch in views]
        sheet = Image.new("RGB", (W * 3, H))
        for i, t in enumerate(tiles):
            sheet.paste(t, (i * W, 0))
        sheet.save(out)
        return
    scenes = [
        ("noon", 60, 20, 0.0, 0.25),
        ("sunset", 3, 0, 0.0, 0.12),
        ("dusk", -9, 0, 0.0, 0.25),
        ("night up", -45, 0, 0.0, 0.85),
        ("night horizon", -50, 100, 2.4, 0.15),
        ("moonrise", -20, 160, 0.0, 0.18),
    ]
    tiles = []
    for name, el, az, yaw, pitch in scenes:
        tiles.append(render(ctx, profile, el, az, yaw, pitch))
        print("rendered", name)
    sheet = Image.new("RGB", (W * 3, H * 2))
    for i, t in enumerate(tiles):
        sheet.paste(t, ((i % 3) * W, (i // 3) * H))
    sheet.save(out)


if __name__ == "__main__":
    main()
