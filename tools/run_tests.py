"""Runs the project's checks and says what failed.

    py tools/run_tests.py                everything: import, parse check, every tools/tests/*_test.tscn
    py tools/run_tests.py core save      import, parse check, just those tests

Godot comes from $GODOT, tools/godot_path.txt, the PATH, or a Godot_v4.7* folder in Documents.
Full output of each step: build/test_logs/<step>.log. Exit code 0 = all passed.
"""
import glob
import os
import re
import shutil
import subprocess
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
LOGS = os.path.join(ROOT, "build", "test_logs")
# Tests on simulated time run as fast as they can; the rest measure real frames.
FIXED_FPS = {"origin": 60}
# Printed by the engine for a script or resource error that doesn't change the exit code.
ERRORS = re.compile(r"^(SCRIPT ERROR|USER ERROR|ERROR|Parse Error)", re.M)


def godot():
    if os.environ.get("GODOT"):
        return os.environ["GODOT"]
    saved = os.path.join(ROOT, "tools", "godot_path.txt")
    if os.path.exists(saved):
        return open(saved).read().strip()
    for name in ("godot", "godot4"):
        if shutil.which(name):
            return shutil.which(name)
    docs = os.path.join(os.path.expanduser("~"), "Documents")
    found = glob.glob(os.path.join(docs, "Godot_v4.7*", "*_console.exe")) + glob.glob(os.path.join(docs, "Godot_v4.7*_console.exe"))
    if found:
        return found[0]
    raise SystemExit("no Godot 4.7 found: put its path in tools/godot_path.txt")


def step(name, args, timeout, must_say=None):
    os.makedirs(LOGS, exist_ok=True)
    t0 = time.time()
    try:
        r = subprocess.run([godot(), "--headless", "--path", ROOT] + args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
        out, code = r.stdout.decode(errors="replace"), r.returncode
    except subprocess.TimeoutExpired as e:
        out, code = (e.stdout or b"").decode(errors="replace") + "\nFAIL: timed out after %d s" % timeout, 99
    with open(os.path.join(LOGS, name + ".log"), "w", encoding="utf-8") as f:
        f.write(out)
    lines = [l for l in out.splitlines() if l.startswith(("FAIL", "SCRIPT ERROR", "ERROR", "USER ERROR"))]
    # A test that dies on a script error can still exit 0, so it also has to say it passed, and stay clean.
    ok = code == 0 and not ERRORS.search(out) and (must_say is None or must_say in out)
    said = [l for l in out.splitlines() if " TEST: " in l or l.startswith("SCRIPT_CHECK")]
    print("%-14s %s %5.0f s  %s" % (name, "ok  " if ok else "FAIL", time.time() - t0, said[-1] if said else ""), flush=True)
    for l in [l for l in out.splitlines() if l.startswith("  ") and " TEST" not in l and ok]:
        print("  " + l, flush=True)
    if not ok:
        for l in lines[:40]:
            print("    " + l, flush=True)
    return ok


def main():
    have = sorted(os.path.basename(p)[:-len("_test.tscn")] for p in glob.glob(os.path.join(ROOT, "tools", "tests", "*_test.tscn")))
    want = sys.argv[1:] or have
    unknown = [w for w in want if w not in have]
    if unknown:
        raise SystemExit("no such test: %s (have: %s)" % (", ".join(unknown), ", ".join(have)))
    bad = 0
    step("import", ["--import"], 1800)      # its result says little: the parse check is the judge
    bad += not step("script_check", ["res://tools/script_check.tscn"], 600)
    for t in want:
        fixed = ["--fixed-fps", str(FIXED_FPS[t])] if t in FIXED_FPS else []
        bad += not step(t, fixed + ["res://tools/tests/%s_test.tscn" % t], 1800, must_say=" TEST: PASS")
    print("ALL PASSED" if bad == 0 else "%d STEP%s FAILED (logs: build/test_logs/)" % (bad, "" if bad == 1 else "S"))
    sys.exit(1 if bad else 0)


main()
