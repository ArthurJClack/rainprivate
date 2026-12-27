"""Pictures of tools/windows/studio.gd -> assets/windows/: sheets of 2 x 8 fields of 512 x 256, depth in alpha, and
data/interiors/window_index.json, which says where each set begins. Corners get darker here: the renderer of the studio can't do that.

    python tools/windows/pack.py [folder with the pictures]          needs Pillow and numpy

A field holds one picture of a wide room (512 x 256), two of a narrow one, or four of a shop (256 x 128).
Four fields are one layer of the texture array: src/render/window_rooms.gd.
"""
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.realpath(__file__)), "..", ".."))
FROM = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "windows")
TO = os.path.join(ROOT, "assets", "windows")
INDEX = os.path.join(ROOT, "data", "interiors", "window_index.json")
SIZES = {"wide": (512, 256, 1), "narrow": (256, 256, 2), "shop": (256, 128, 4)}
W, H, ROWS = 512, 256, 8


def picture(job):
    name, size = job
    # Depth takes the nearest of what falls together, or edges would hang in the air between two things.
    z = Image.open(os.path.join(FROM, name + "_z.png")).convert("L")
    c = Image.open(os.path.join(FROM, name + ".png")).convert("RGB").resize(size, Image.BOX)
    k = max(z.width // size[0] | 1, 3)
    near = np.asarray(z.filter(ImageFilter.MedianFilter(3)).resize((size[0] * 2, size[1] * 2), Image.NEAREST))
    near = near.reshape(size[1], 2, size[0], 2).min(axis=(1, 3))
    dark = np.zeros(size[::-1], np.float32)
    d = near.astype(np.float32)
    for r, weight in ((2, 0.4), (5, 0.35), (11, 0.25)):
        around = np.asarray(Image.fromarray(near).filter(ImageFilter.GaussianBlur(r)), np.float32)
        dark += weight * np.clip((d - around) / 26.0, 0.0, 1.0)
    out = np.asarray(c, np.float32) / 255.0
    out = np.clip(out, 0, 1) ** 0.9 * (1.0 - 0.45 * dark[..., None])
    return name, (np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), near


def main():
    table = json.load(open(os.path.join(ROOT, "data", "interiors", "window_rooms.json")))
    kits = json.load(open(os.path.join(ROOT, "data", "interiors", "kits.json")))
    index, jobs, layer = {}, [], 0
    todo = [(k, r["n"], "wide" if r.get("wide") else "narrow", k) for k, r in table["rooms"].items()]
    todo += [("shop_" + k, len(kits["palettes"]), "shop", "shop_" + k) for k, row in kits["kinds"].items() if "seen" not in row]
    for kind in ("wide", "narrow", "shop"):
        w, h, per = SIZES[kind]
        slot = 0
        for key, n, _, name in [t for t in todo if t[2] == kind]:
            index[key] = [kind, layer * per + slot, n]            # counted in pictures of that size
            for i in range(n):
                at = layer + slot // per
                x, y = {"wide": (0, 0), "narrow": (slot % 2 * 256, 0), "shop": (slot % 2 * 256, slot % 4 // 2 * 128)}[kind]
                jobs.append(("%s_%d" % (name, i), (w, h), at, x, y))
                slot += 1
        layer += -(-slot // per)
    color = np.zeros((layer, H, W, 3), np.uint8)
    depth = np.zeros((layer, H, W), np.uint8)
    with ProcessPoolExecutor() as pool:
        for (name, c, z), (_, (w, h), at, x, y) in zip(pool.map(picture, [(j[0], j[1]) for j in jobs], chunksize=8), jobs):
            color[at, y:y + h, x:x + w] = c
            depth[at, y:y + h, x:x + w] = z
    os.makedirs(TO, exist_ok=True)
    for f in os.listdir(TO):
        if f.startswith("sheet_"):
            os.remove(os.path.join(TO, f))
    per = ROWS * 2
    sheets = -(-layer // per)
    for s in range(sheets):
        img = np.zeros((ROWS * H, 2 * W, 4), np.uint8)
        for i in range(s * per, min((s + 1) * per, layer)):
            x, y = i % 2 * W, i % per // 2 * H
            img[y:y + H, x:x + W, :3] = color[i]
            img[y:y + H, x:x + W, 3] = depth[i]
        Image.fromarray(img).save(os.path.join(TO, "sheet_%02d.webp" % s), quality=88, alpha_quality=90, method=4, exact=True)
    with open(INDEX, "w", newline="\n") as f:
        f.write('{\n\t"_schema": "Written by tools/windows/pack.py. sets: size, number of its first picture counted in pictures of that size, how many.",\n')
        f.write('\t"layers": %d, "sheets": %d,\n\t"sets": {\n' % (-(-layer // 4), sheets) + ",\n".join("\t\t%s: %s" % (json.dumps(k), json.dumps(v)) for k, v in index.items()) + "\n\t}\n}\n")
    print("%d pictures on %d layers, %.1f MB" % (len(jobs), layer, sum(os.path.getsize(os.path.join(TO, f)) for f in os.listdir(TO)) / 1e6))


if __name__ == "__main__":
    main()
