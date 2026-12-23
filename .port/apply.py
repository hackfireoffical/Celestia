import pathlib

p = pathlib.Path('shaders/lib/atmos.glsl')
a = p.read_text(encoding='utf-8')


def between(start, end, new):
    global a
    s = a.index(start)
    e = a.index(end, s)
    a = a[:s] + new + a[e:]


mark = '/* ------------------------------------------------------------ light terms */'
a = a.replace(mark, '#include "/lib/nightsky.glsl"\n\n' + mark)
between('vec3 skyNightColor', '/* Sky gradient only',
        'vec3 skyNightColor(vec3 d) {\n    return cmToScene(cmNightGradient(d)) * NIGHT_VISIBILITY;\n}\n\n')
between('    vec3 nightStuff = vec3(0.0);', '    /* sun disc and glow */',
        '    float nightAmt = night * open * horizonFade * rainDim;\n    if (nightAmt > 0.003) col += cmNightExtras(d, sunD, moonD) * nightAmt;\n\n')
between('#ifdef STARS\n    col += starField(d) * night', '    float cs = max(dot(d, sunD), 0.0);',
        '    if (night > 0.003) col += cmNightExtras(d, sunD, moonD) * (night * 0.8 * (1.0 - rainStrength));\n')
p.write_text(a, encoding='utf-8')

p = pathlib.Path('tools/make_programs.py')
a = p.read_text(encoding='utf-8')
a = a.replace('def wr(path, text):\n', 'WRITTEN = set()\n\n\ndef wr(path, text):\n    WRITTEN.add(path)\n')
a = a.replace('''

if __name__ == "__main__":''', '''
    mirror_dimensions()


def mirror_dimensions():
    """Iris does not fall back to the root for a dimension folder, so copy the rest."""
    programs = sorted([*ROOT.glob("*.vsh"), *ROOT.glob("*.fsh")])
    for folder, dim in DIMS.items():
        for src in programs:
            dst = ROOT / folder / src.name
            if dst in WRITTEN:
                continue
            lines = src.read_text().split("\\n")
            i = next(n for n, line in enumerate(lines) if line.startswith("#version"))
            lines.insert(i + 1, f"#define {dim}")
            wr(dst, "\\n".join(lines))


if __name__ == "__main__":''')
p.write_text(a, encoding='utf-8')
