"""Turns typefaces into flat triangles for the signs: data/sign_letters.json, read by src/bake/sign_kit.gd.

    pip install fonttools mapbox_earcut numpy
    python tools/sign_letters.py <folder with the .ttf files>

Only needed to add or change a typeface: put its row into FACES, run this, and add it to data/assets/credits.json. Only typefaces under an
open license (SIL OFL or Apache 2.0). Capital letters are 1 high. A glyph is [advance, [x, y, ...], [corners of triangles], [points in each outline]].
"""
import json
import os
import sys

import mapbox_earcut as earcut
import numpy as np
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.ttLib import TTFont

FACES = {"lobster": "Lobster-Regular", "pacifico": "Pacifico-Regular", "bebas": "BebasNeue-Regular", "slab": "AlfaSlabOne-Regular", "monoton": "Monoton-Regular", "rye": "Rye-Regular",
         "limelight": "Limelight-Regular", "bungee": "Bungee-Regular", "righteous": "Righteous-Regular", "marker": "PermanentMarker-Regular", "stencil": "StardosStencil-Bold",
         "abril": "AbrilFatface-Regular", "yellowtail": "Yellowtail-Regular", "bowlby": "BowlbyOneSC-Regular", "cinzel": "CinzelDecorative-Bold", "archivo": "ArchivoBlack-Regular",
         "oleo": "OleoScript-Bold", "ops": "BlackOpsOne-Regular"}
CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 &'.,-!$%/+#:"
NEAR = 0.006        # how far a straight piece may be from the curve, capitals being 1 high


def flat(points, out, depth=0):
    """A curve of any degree, cut into straight pieces."""
    a, b = np.array(points[0]), np.array(points[-1])
    d = b - a
    size = np.hypot(*d)
    far = max((abs(d[0] * (p[1] - a[1]) - d[1] * (p[0] - a[0])) / size if size > 1e-9 else np.hypot(*(np.array(p) - a))) for p in points[1:-1])
    if far * 0.6 < NEAR or depth > 6:
        out.append(tuple(b))
        return
    left, right, row = [points[0]], [points[-1]], [np.array(p) for p in points]
    while len(row) > 1:
        row = [(row[i] + row[i + 1]) / 2 for i in range(len(row) - 1)]
        left.append(tuple(row[0]))
        right.append(tuple(row[-1]))
    flat(left, out, depth + 1)
    flat(right[::-1], out, depth + 1)


def outlines(glyphs, name, k):
    pen = DecomposingRecordingPen(glyphs)
    glyphs[name].draw(pen)
    loops, at = [], None
    for op, args in pen.value:
        args = [None if a is None else (a[0] * k, a[1] * k) for a in args]
        if op == "moveTo":
            loops.append([args[0]])
        elif op == "lineTo":
            loops[-1].append(args[0])
        elif op == "curveTo":
            flat([loops[-1][-1]] + args, loops[-1])
        elif op == "qCurveTo":
            if args[-1] is None:                                    # all points off the curve
                args = args[:-1]
                start = ((args[0][0] + args[-1][0]) / 2, (args[0][1] + args[-1][1]) / 2)
                loops.append([start])
                args = args + [start]
            for i in range(len(args) - 1):
                c = args[i]
                e = args[i + 1] if i == len(args) - 2 else ((c[0] + args[i + 1][0]) / 2, (c[1] + args[i + 1][1]) / 2)
                flat([loops[-1][-1], c, e], loops[-1])
    clean = []
    for l in loops:
        o = []
        for p in l:
            if not o or np.hypot(p[0] - o[-1][0], p[1] - o[-1][1]) > 0.002:
                o.append(p)
        if len(o) > 1 and np.hypot(o[0][0] - o[-1][0], o[0][1] - o[-1][1]) < 0.002:
            o.pop()
        if len(o) > 2 and abs(area(o)) > 0.0002:
            clean.append(o)
    return clean


def area(l):
    return sum(l[i - 1][0] * l[i][1] - l[i][0] * l[i - 1][1] for i in range(len(l))) / 2


def inside(p, l):
    odd = False
    for i in range(len(l)):
        (x0, y0), (x1, y1) = l[i - 1], l[i]
        if (y0 > p[1]) != (y1 > p[1]) and p[0] < (x1 - x0) * (p[1] - y0) / (y1 - y0) + x0:
            odd = not odd
    return odd


def glyph(loops):
    """Outer lines clockwise, holes the other way, and the triangles clockwise seen from the front."""
    around = [[j for j in range(len(loops)) if j != i and inside(loops[i][0], loops[j])] for i in range(len(loops))]
    points, tris, counts = [], [], []
    for i, l in enumerate(loops):
        if len(around[i]) % 2:
            continue
        group = [l if area(l) < 0 else l[::-1]]
        for j in range(len(loops)):
            if len(around[j]) == len(around[i]) + 1 and i in around[j]:
                group.append(loops[j] if area(loops[j]) > 0 else loops[j][::-1])
        verts = np.array([p for g in group for p in g], dtype=np.float64)
        rings = np.cumsum([len(g) for g in group]).astype(np.uint32)
        t = earcut.triangulate_float64(verts, rings).reshape(-1, 3)
        for a, b, c in t:
            (ax, ay), (bx, by), (cx, cy) = verts[a], verts[b], verts[c]
            turn = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
            tris += [int(x) + len(points) for x in ((a, b, c) if turn < 0 else (a, c, b))]
        points += [tuple(p) for p in verts]
        counts += [len(g) for g in group]
    return [round(float(v), 3) for p in points for v in p], tris, counts


def main():
    out = {}
    for face, file in FACES.items():
        f = TTFont(os.path.join(sys.argv[1], file + ".ttf"))
        cmap, glyphs = f.getBestCmap(), f.getGlyphSet()
        top = max(p[1] for l in outlines(glyphs, cmap[ord("H")], 1.0 / f["head"].unitsPerEm) for p in l)
        k = 1.0 / f["head"].unitsPerEm / top
        rows = {}
        for ch in CHARS:
            if ord(ch) not in cmap:
                continue
            name = cmap[ord(ch)]
            rows[ch] = [round(glyphs[name].width * k, 3)] + list(glyph(outlines(glyphs, name, k)))
        out[face] = rows
        print("%-10s %d glyphs, %d triangles" % (face, len(rows), sum(len(r[2]) for r in rows.values()) // 3))
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "sign_letters.json"), "w", newline="\n") as f:
        f.write('{\n"_schema": "Letters for signs as triangles, made by tools/sign_letters.py. Capitals are 1 high. A glyph is [advance, [x, y, ...], [corners of triangles], [points in each outline]].",\n')
        f.write(",\n".join('"%s": {\n%s\n}' % (a, ",\n".join("%s: %s" % (json.dumps(c), json.dumps(g, separators=(",", ":"))) for c, g in rows.items())) for a, rows in out.items()) + "\n}\n")


main()
