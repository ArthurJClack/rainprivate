"""Counts docs/assets/wishlist.txt and what of it is made (assets/**/*.glb.gz).

    python tools/blender/wishlist.py            per group
    python tools/blender/wishlist.py --json     everything, for the page that shows it
"""
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))


def groups():
    out = []
    with open(os.path.join(ROOT, "docs", "assets", "wishlist.txt"), encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            if line.startswith("=="):
                name, folder, tints = (x.strip() for x in line[2:].split("|"))
                out.append({"name": name, "folder": folder, "tints": int(tints), "items": []})
                continue
            key, _, rest = line.partition(":")
            out[-1]["items"].append({"id": key.strip(), "want": [v.strip() for v in rest.split(",") if v.strip()] or ["plain"]})
    return out


def made():
    """id -> how many models there are of it. <id>.glb, <id>_2.glb, <id>__anything.glb count for <id>."""
    out = {}
    for at, _, names in os.walk(os.path.join(ROOT, "assets")):
        for n in names:
            if n.endswith(".glb.gz"):
                key = re.sub(r"(_\d+|__.*)$", "", n[:-7])
                out[key] = out.get(key, 0) + 1
    return out


def main():
    have = made()
    all_ = groups()
    for g in all_:
        for i in g["items"]:
            i["made"] = have.get(i["id"], 0)
    if "--json" in sys.argv:
        print(json.dumps(all_, separators=(",", ":")))
        return
    models = looks = done = 0
    for g in all_:
        n = sum(len(i["want"]) for i in g["items"])
        d = sum(min(i["made"], len(i["want"])) for i in g["items"])
        models, looks, done = models + n, looks + n * g["tints"], done + d
        print("%-26s %4d things %5d models %6d looks   made %d" % (g["name"], len(g["items"]), n, n * g["tints"], d))
    print("%-26s %4d things %5d models %6d looks   made %d" % ("ALL", sum(len(g["items"]) for g in all_), models, looks, done))


if __name__ == "__main__":
    main()
