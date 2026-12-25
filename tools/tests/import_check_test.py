"""One good asset passes; a bad one of every kind is turned away for the right reason. No Blender needed."""
import gzip
import json
import math
import os
import shutil
import struct
import sys
import tempfile
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import import_check  # noqa: E402

fails = checks = 0


def check(ok, what):
    global fails, checks
    checks += 1
    if not ok:
        fails += 1
        print("FAIL: " + what)


def png(w, h):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress((b"\0" + b"\x80" * w * 3) * h)) + chunk(b"IEND", b"")


def model(meshes, material="crate_wood", image=(512, 512), px_per_m=384.0):
    """meshes: name -> triangles. Every mesh is a 1 m wide strip of quads with its texture at px_per_m."""
    blob, views, access = b"", [], []

    def put(data, count, kind, comp):
        nonlocal blob
        blob += b"\0" * (-len(blob) % 4)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)})
        access.append({"bufferView": len(views) - 1, "count": count, "type": kind, "componentType": comp})
        blob += data
        return len(access) - 1

    doc = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": []}
    for name, tris in meshes.items():
        rows = math.ceil(tris / 2)
        pos, uv, idx = [], [], []
        for r in range(rows + 1):
            for x in (0.0, 1.0):
                pos += [x, 0.0, r * 0.05]
                uv += [x * px_per_m / image[0], r * 0.05 * px_per_m / image[1]]
        for r in range(rows):
            idx += [r * 2, r * 2 + 1, r * 2 + 2, r * 2 + 1, r * 2 + 3, r * 2 + 2]
        idx = idx[:tris * 3]
        prim = {"attributes": {"POSITION": put(struct.pack("<%df" % len(pos), *pos), len(pos) // 3, "VEC3", 5126),
                               "TEXCOORD_0": put(struct.pack("<%df" % len(uv), *uv), len(uv) // 2, "VEC2", 5126)},
                "indices": put(struct.pack("<%dI" % len(idx), *idx), len(idx), "SCALAR", 5125), "material": 0}
        doc["meshes"].append({"name": name, "primitives": [prim]})
        doc["nodes"].append({"name": name, "mesh": len(doc["meshes"]) - 1})
        doc["scenes"][0]["nodes"].append(len(doc["nodes"]) - 1)
    pic = png(*image)
    blob += b"\0" * (-len(blob) % 4)
    views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(pic)})
    blob += pic + b"\0" * (-len(pic) % 4)
    doc.update({"images": [{"name": "skin", "mimeType": "image/png", "bufferView": len(views) - 1}], "textures": [{"source": 0}],
                "materials": [{"name": material, "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}}}],
                "accessors": access, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]})
    text = json.dumps(doc).encode()
    text += b" " * (-len(text) % 4)
    return struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)) + struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(blob), b"BIN\0") + blob


def main():
    root = tempfile.mkdtemp()
    try:
        for d in ("data/assets", "data/audio", "data/materials", "assets/audio"):
            os.makedirs(os.path.join(root, d))
        for f in ("data/assets/budgets.json", "data/materials/world.json"):
            shutil.copy(os.path.join(import_check.ROOT, f), os.path.join(root, f))
        budgets = import_check.table(root, "data/assets/budgets.json")
        row = {"author": "a", "source": "b", "license": "own"}
        credits, sounds = {}, {}

        def problems(path, data, credit=row, table=None):
            table = credits if table is None else table
            full = os.path.join(root, path)
            os.makedirs(os.path.dirname(full), exist_ok=True)
            with open(full, "wb") as f:
                f.write(data)
            if credit is not None:
                table[path] = credit
            for name, t in (("assets", credits), ("audio", sounds)):
                with open(os.path.join(root, "data", name, "credits.json"), "w") as f:
                    json.dump(t, f)
            got = [why for p, why in import_check.check(root) if p == path]
            os.remove(full)
            table.pop(path, None)
            return got

        for kind, b in budgets.items():
            if "lod0" not in b:
                continue
            px = sum(b["density"]) / 2
            good = {"a_LOD0": 200, "a_LOD1": 80, "a_LOD2": 20, "a-col": 12}
            path = "assets/%s/thing.glb" % kind
            got = problems(path, model(good, px_per_m=px))
            check(got == [], "a good one of %s passes (%s)" % (kind, got))

            def turned_away(why, data, credit=row):
                got = problems(path, data, credit)
                check(len(got) == 1 and why in got[0], "%s: '%s' is the reason given (%s)" % (kind, why, got))

            turned_away("LOD0 has %d triangles" % (b["lod0"] + 2), model(dict(good, a_LOD0=b["lod0"] + 2), px_per_m=px))
            turned_away("has no _LOD2 mesh", model({k: v for k, v in good.items() if k != "a_LOD2"}, px_per_m=px))
            turned_away("texel density is %d px/m" % (b["density"][0] // 4), model(good, px_per_m=b["density"][0] / 4))
            turned_away("texel density is %d px/m" % (b["density"][1] * 3), model(good, px_per_m=b["density"][1] * 3))
            turned_away("powers of two", model(good, image=(500, 512), px_per_m=px))
            turned_away("px, %s may have" % kind, model(good, image=(4096, 16), px_per_m=px))
            turned_away("no real name", model(good, material="Material.001", px_per_m=px))
            turned_away("has no credits row", model(good, px_per_m=px), None)
            turned_away("license 'dunno'", model(good, px_per_m=px), dict(row, license="dunno"))
            turned_away("isn't called _LOD0", model(dict(good, Cube=12), px_per_m=px))
            turned_away("not a .glb", b"hello")
            if b["collider"]:
                turned_away("no -col mesh", model({k: v for k, v in good.items() if k != "a-col"}, px_per_m=px))
        chair = os.path.join(import_check.ROOT, "assets", "furniture", "chair.glb.gz")
        with open(chair, "rb") as f:
            whole = f.read()
        plain = gzip.decompress(whole)
        path = "assets/furniture/chair.glb.gz"
        check(problems(path, whole) == [], "a packed model passes")
        check(problems(path, whole, None) == ["has no credits row"], "not without a source")
        check("can't be read" in problems(path, whole[:400])[0], "nor half of one")
        check("no such kind" in problems("assets/spaceships/x.glb.gz", whole)[0], "nor one of a kind nobody planned")
        check("isn't one of" in problems(path, gzip.compress(plain.replace(b'"name":"kit:a"', b'"name":"kit:q"')))[0], "nor one that wears something unknown")
        check("in that order" in problems(path, gzip.compress(plain.replace(b"_LOD2", b"_LOD7")))[0], "nor one without its third level")
        check("no such kind" in problems("assets/spaceships/x.glb", model({"a_LOD0": 2}))[0], "a kind nobody planned is turned away")
        check(problems("assets/materials/x.png", png(256, 256)) == [], "a good texture passes")
        check("300 x 256" in problems("assets/materials/x.png", png(300, 256))[0], "a crooked one doesn't")
        check(problems("assets/audio/x.ogg", b"x", row, sounds) == [], "a sound with a source and a license passes")
        check(problems("assets/audio/x.ogg", b"x", None, sounds) == ["has no credits row"], "one without doesn't")
        check("no source" in problems("assets/audio/x.ogg", b"x", {"author": "a", "license": "CC0"}, sounds)[0], "nor one without a source")
    finally:
        shutil.rmtree(root)
    real = import_check.check()
    check(real == [], "everything in the repository passes (%s)" % real[:3])
    print("IMPORT_CHECK TEST: %s" % ("PASS (%d checks)" % checks if not fails else "FAIL (%d of %d)" % (fails, checks)))
    sys.exit(min(fails, 100))


main()
