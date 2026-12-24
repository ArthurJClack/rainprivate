#!/usr/bin/env python3
"""Bots on many seeds, each with a world of its own: python tools/bots.py [--seeds 1-6] [--minutes 5] [--goals drive,rob]
What they broke comes out as a list, and for every one of those a replay that does it again (build/bots/<seed>.replay):
  godot --headless --fixed-fps 60 --path . res://tools/bots/replay.tscn -- build/bots/3.replay
--check plays every replay back and wants the same world. Exit code 1: errors, or a replay that went another way."""
import argparse, json, os, shutil, subprocess, sys
from collections import Counter
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from run_tests import godot as find_godot
OUT = os.path.join(ROOT, "build", "bots")


def env_of(n):
    # Each one its own user folder and port, so they can run side by side.
    home = os.path.join(OUT, "home%d" % n)
    os.makedirs(home, exist_ok=True)
    e = dict(os.environ, RAINSHADOW_PORT=str(27900 + n), RAINSHADOW_STILL="1")
    e["APPDATA" if os.name == "nt" else "XDG_DATA_HOME"] = home
    return e


def godot(n, minutes, scene, *args):
    log = os.path.join(OUT, "%d.%s.log" % (n, os.path.basename(scene).split(".")[0]))
    with open(log, "w") as f:
        try:
            return subprocess.call([find_godot(), "--headless", "--fixed-fps", "60", "--path", ROOT, scene, "--", *args], stdout=f, stderr=f, env=env_of(n), timeout=240 + minutes * 400)
        except subprocess.TimeoutExpired:
            return -9


def one(n, a):
    base = os.path.join(OUT, str(n)).replace("\\", "/")
    for end in (".json", ".replay", ".check.json"):
        if os.path.exists(base + end):
            os.remove(base + end)
    code = godot(n, a.minutes, "res://tools/bots/run.tscn", str(n), str(a.minutes), base, *([a.goals] if a.goals else []))
    if not os.path.exists(base + ".json"):
        return n, {"crash": code}
    r = json.load(open(base + ".json"))
    if a.check:
        godot(n, a.minutes, "res://tools/bots/replay.tscn", base + ".replay", base + ".check.json")
        r["check"] = json.load(open(base + ".check.json"))["verdict"] if os.path.exists(base + ".check.json") else "playback broke off"
    return n, r


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--seeds", default="1-6")
    p.add_argument("--minutes", type=float, default=5)
    p.add_argument("--goals", default="")
    p.add_argument("--jobs", type=int, default=max((os.cpu_count() or 2) - 1, 1))
    p.add_argument("--check", action="store_true")
    a = p.parse_args()
    lo, _, hi = a.seeds.partition("-")
    seeds = range(int(lo), int(hi or lo) + 1)
    os.makedirs(OUT, exist_ok=True)
    bad = 0
    goals, went = Counter(), Counter()
    with ThreadPoolExecutor(a.jobs) as pool:
        for n, r in pool.map(lambda n: one(n, a), seeds):
            if "crash" in r:
                print("seed %d: DIED (code %s), see build/bots/%d.run.log" % (n, r["crash"], n))
                bad += 1
                continue
            for _, g, how, _s in r["goals"]:
                goals[g] += 1
                went[g] += how.startswith("ok")
            same = r.get("check", "")
            wrong = bool(r["errors"]) or (a.check and not same.startswith("the same"))
            bad += wrong
            print("seed %d: %d goals, %d failed, stuck %d times, %d kinds of error, heat %d, %.1f%% of steps too slow%s" % (
                n, len(r["goals"]), r["failed"], len(r["stuck"]), len(r["errors"]), r["heat"], r["slow"] * 100, "  REPLAY: " + same if same else ""))
            for l in r["goals"]:
                if not l[2].startswith("ok"):
                    print("    at %d s, %s: %s" % (l[0], l[1], l[2]))
            for s in r["stuck"]:
                print("    stuck at %d s, %s, at %s, prompt '%s'" % tuple(s))
            for e in r["errors"]:
                print("    ERROR " + e)
            sys.stdout.flush()
    print("  ".join("%s %d/%d" % (g, went[g], goals[g]) for g in goals))
    return int(bad > 0)


if __name__ == "__main__":
    sys.exit(main())
