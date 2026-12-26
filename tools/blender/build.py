"""Builds models into assets/ and lists them in data/models.json.

    python tools/blender/build.py                      everything that changed
    python tools/blender/build.py bookcase "neon.*"    just these ids (whole names or patterns)
    python tools/blender/build.py --all --jobs 8       everything again

Starts several Blenders in the background; the one on the screen is left alone. BLENDER= names another one.
"""
import glob
import importlib
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
BLENDER = os.environ.get("BLENDER") or next(iter(sorted(glob.glob("C:/Program Files/Blender Foundation/Blender*/blender.exe"), reverse=True)), "blender")
TABLE = os.path.join(ROOT, "data", "models.json")
NOTE = "Every model in assets/, written by tools/blender/build.py: folder -> id -> [[how many triangles at each of the 3 detail levels], lowest corner, highest corner] per variant. src/render/models.gd reads it."


def inside(args):
    """In Blender: job number, out of how many, then patterns."""
    sys.path.insert(0, HERE)
    import models
    from kit import build
    for f in sorted(glob.glob(os.path.join(HERE, "models", "*.py"))):
        n = os.path.basename(f)[:-3]
        if n != "__init__":
            importlib.import_module("models." + n)
    me, of, want = int(args[0]), int(args[1]), args[2:]
    todo = [m for m in models.ALL if not want or any(re.fullmatch(w, m[1]) for w in want)]
    out = {}
    for folder, name, n, fn, opt in todo[me::of]:
        file = models.file_of(name, n)
        try:
            tris, lo, hi = build(lambda k: fn(k, n), os.path.join(ROOT, "assets", folder, file + ".glb.gz"), file)
        except Exception:
            import traceback
            print("BROKEN %s\n%s" % (file, traceback.format_exc()), flush=True)
            continue
        out["%s|%s|%d" % (folder, name, n)] = [tris, lo, hi]
        print("%-26s %6d %5d %5d   %s" % (file, *tris, " x ".join("%.2f" % (b - a) for a, b in zip(lo, hi))), flush=True)
    with open(os.path.join(ROOT, "build", "models_%d.json" % me), "w") as f:
        json.dump(out, f)
    os._exit(0)


def main(args):
    jobs = 8
    if "--jobs" in args:
        i = args.index("--jobs")
        jobs = int(args[i + 1])
        del args[i:i + 2]
    if any(a.startswith("-") and a != "--all" for a in args):
        print(__doc__)  # an unknown option must not build everything
        return 0
    want = [a for a in args if a != "--all"]
    os.makedirs(os.path.join(ROOT, "build"), exist_ok=True)
    for f in glob.glob(os.path.join(ROOT, "build", "models_*.json")):
        os.remove(f)
    if want and len(want) < 3:
        jobs = min(jobs, 4)
    run = [subprocess.Popen([BLENDER, "-b", "--factory-startup", "-P", os.path.abspath(__file__), "--", str(i), str(jobs), *want], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace") for i in range(jobs)]
    broken = 0
    for p in run:
        for line in p.communicate()[0].splitlines():
            if re.match(r"^\S+ +\d+ +\d+ +\d+ ", line) or line.startswith(("BROKEN", "Trace", "  File", "    ")) or "Error" in line:
                print(line)
                broken += line.startswith("BROKEN") or "Error:" in line
    old = {}
    if want and os.path.exists(TABLE):
        with open(TABLE, encoding="utf-8") as f:
            old = json.load(f)
    table = {k: v for k, v in old.items() if not k.startswith("_")}
    rows = {}
    for f in glob.glob(os.path.join(ROOT, "build", "models_*.json")):
        with open(f) as g:
            rows.update(json.load(g))
        os.remove(f)
    fresh = set()
    for key in sorted(rows, key=lambda k: (k.rsplit("|", 1)[0], int(k.rsplit("|", 1)[1]))):
        folder, name, _n = key.split("|")
        if (folder, name) not in fresh:
            table.setdefault(folder, {})[name] = []
            fresh.add((folder, name))
        table[folder][name].append(rows[key])
    with open(TABLE, "w", encoding="utf-8", newline="\n") as f:
        f.write('{\n\t"_schema": %s' % json.dumps(NOTE))
        for folder in sorted(table):
            f.write(',\n\t"%s": {\n' % folder + ",\n".join('\t\t"%s": %s' % (n, json.dumps(table[folder][n], separators=(",", ":"))) for n in sorted(table[folder])) + "\n\t}")
        f.write("\n}\n")
    print("%d built, %d broken" % (len(rows), broken))
    return 1 if broken else 0


if __name__ == "__main__":
    if "--" in sys.argv and "-b" in sys.argv:
        inside(sys.argv[sys.argv.index("--") + 1:])
    else:
        sys.exit(main(sys.argv[1:]))
