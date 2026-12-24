"""Turns an exported build into what Rainshadow.exe downloads: a .gz per file and manifest.json.

    python tools/launcher/package.py <build number> <url the files will be at> <exported folder> <Rainshadow.exe> <out folder> [RainshadowServer.exe]
"""
import gzip
import hashlib
import json
import os
import re
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def pack(path, url, out):
    raw = open(path, "rb").read()
    name = os.path.basename(path)
    with open(os.path.join(out, name + ".gz"), "wb") as f:
        f.write(gzip.compress(raw, 6, mtime=0))
    return {"name": name, "url": url + "/" + name + ".gz", "size": len(raw),
            "download": os.path.getsize(os.path.join(out, name + ".gz")), "sha256": hashlib.sha256(raw).hexdigest()}


def main():
    build, url, game, launcher, out = sys.argv[1:6]
    os.makedirs(out, exist_ok=True)
    source = open(os.path.join(HERE, "Launcher.cs"), encoding="utf-8").read()
    row = pack(launcher, url, out)
    row["version"] = int(re.search(r"const int Version = (\d+);", source).group(1))
    m = {"build": int(build), "launcher": row, "files": [pack(os.path.join(game, n), url, out) for n in sorted(os.listdir(game))]}
    with open(os.path.join(out, "manifest.json"), "w") as f:
        json.dump(m, f, indent=1)
    shutil.copy(launcher, os.path.join(out, "Rainshadow.exe"))
    for more in sys.argv[6:]:
        shutil.copy(more, out)
    print("build %s: %.1f MB to download" % (build, sum(f["download"] for f in m["files"]) / 1e6))


if __name__ == "__main__":
    main()
