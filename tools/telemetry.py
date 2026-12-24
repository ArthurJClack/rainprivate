#!/usr/bin/env python3
"""Adds up what src/telemetry/ wrote: python tools/telemetry.py <file or folder> ..."""
import glob, json, os, sys
from collections import Counter


def rows(path):
    for line in open(path, encoding="utf-8"):
        try:
            yield json.loads(line)
        except ValueError:
            pass                       # the last line of a session that died


def main():
    files = []
    for a in sys.argv[1:]:
        files += glob.glob(os.path.join(a, "*.jsonl")) if os.path.isdir(a) else [a]
    if not files:
        sys.exit(__doc__)
    first, chases, deaths, quits, menus, counts, long_ = [], [], Counter(), Counter(), Counter(), Counter(), []
    for f in files:
        l = list(rows(f))
        if not l:
            continue
        long_.append(l[-1]["t"])
        run = [r["t"] for r in l if r["what"] == "job"]
        first += run[:1]
        for r in l:
            counts[r["what"]] += 1
            if r["what"] == "chase_over":
                chases.append(r["s"])
            elif r["what"] == "death":
                deaths[r["by"]] += 1
            elif r["what"] == "quit":
                quits["in a chase" if r["chase"] else "on a job" if r["job"] else "story: " + r["step"] if r["step"] else "roaming"] += 1
            elif r["what"] == "menu" and r["quick"]:
                menus[r["which"]] += 1
    mid = lambda x: sorted(x)[len(x) // 2] if x else 0
    print("%d sessions, %.0f min usually" % (len(long_), mid(long_) / 60))
    print("first job after %.1f min usually, in %d of them" % (mid(first) / 60, len(first)))
    print("%d chases, %.0f s usually, %.0f s at most" % (len(chases), mid(chases), max(chases or [0])))
    print("deaths: %s   arrests: %d" % (", ".join("%s %d" % d for d in deaths.most_common()) or "none", counts["police_arrested"]))
    print("they stopped: %s" % ", ".join("%s %d" % q for q in quits.most_common()))
    print("menus shut within 2 s: %s" % (", ".join("%s %d" % m for m in menus.most_common()) or "none"))


main()
