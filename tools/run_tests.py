"""Runs the project's checks and says what failed.

    py tools/run_tests.py                everything: import, parse check, every tools/tests/*_test.tscn
    py tools/run_tests.py core save      import, parse check, just those tests
    RS_FULL=1 py tools/run_tests.py gate  the Phase 0 gate: all 10 km of the test road

Godot comes from $GODOT, tools/godot_path.txt, the PATH, or a Godot_v4.7* folder in Documents.
Full output of each step: build/test_logs/<step>.log. Exit code 0 = all passed.
"""
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
LOGS = os.path.join(ROOT, "build", "test_logs")
# Tests on simulated time run as fast as they can; the rest measure real frames.
FIXED_FPS = {"bumps": 60, "poles": 60, "tumble": 60, "first_hour": 60, "origin": 60, "player": 60, "moves": 60, "doors": 60, "car": 60, "auto_box": 60, "towing": 60, "still": 60, "ties": 60}
# These measure time or host on the game's port, so each runs with the machine to itself. The rest run three at once.
ALONE = {"guest", "races", "races_city", "stands", "fares", "afloat", "skiffs", "fishing", "slips", "encounters", "ward", "jail", "firms", "washers", "cards", "counting", "strongbox", "inn", "tunnels", "jeweler", "humps", "towing_net", "hauls", "armor", "gunsmith", "talk", "store", "generator", "lifecycle", "traffic_rules", "pickpocket", "car_life", "bike", "identity", "liquids", "impacts", "persist", "pop2k", "tempers", "phone", "interiors", "clothing", "join", "home", "slice", "city", "minds", "police_v0", "agencies", "stops", "cameras", "theft", "smuggle_v0", "market", "holdup", "hud", "weather", "water", "bags", "first_hour", "playtest_kit", "lock", "server", "moves_net", "car_net", "car_ram", "town", "props_net", "net", "stall", "puppet", "players", "shootout", "textures", "gate", "save", "roads", "skerrow", "streamer"}
# These compare pictures and need a window (or xvfb on a server); without either they skip that part.
WINDOW = {"merge"}
# Printed by the engine for a script or resource error that doesn't change the exit code.
# Not ours, as far as we can tell: without a screen the engine's stand-in renderer (servers/rendering/dummy) hands out meshes to several threads
# without a lock, and now and then one gets lost. Only its own lines, and only from there.
DUMMY = re.compile(r"^ERROR: (?:(?:Attempting to use an uninitialized RID|Attempting to initialize the wrong RID|Initializing already initialized RID)\n   at: get_or_null \(\./core/templates/rid_owner\.h|Parameter \"mem\" is null\.\n   at: initialize_rid \(\./core/templates/rid_owner\.h|Parameter \"(?:m|multimesh)\" is null\.\n   at: _?(?:multi)?mesh_\w+ \(servers/rendering/dummy/|"
                   r"unimplemented base type encountered in renderer scene cull\n   at: instance_set_base \(|[1-4] RID allocations of type 'N13RendererDummy(?:9DummyMesh|15MaterialStorage11DummyShader|11MeshStorage14DummyMultiMesh)E' were leaked).*$", re.M)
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


def command(window):
    if window and sys.platform.startswith("linux") and not os.environ.get("DISPLAY"):
        if not shutil.which("xvfb-run"):
            window = False
        else:
            return ["xvfb-run", "-a", "-s", "-screen 0 1280x720x24", godot(), "--rendering-driver", "opengl3", "--audio-driver", "Dummy"]
    return [godot()] if window else [godot(), "--headless"]


def step(name, args, timeout, must_say=None, window=False, cmd=None):
    os.makedirs(LOGS, exist_ok=True)
    t0 = time.time()
    try:
        r = subprocess.run(cmd or command(window) + ["--path", ROOT] + args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
        out, code = r.stdout.decode(errors="replace").replace("\r\n", "\n"), r.returncode
    except subprocess.TimeoutExpired as e:
        out, code = (e.stdout or b"").decode(errors="replace") + "\nFAIL: timed out after %d s" % timeout, 99
    with open(os.path.join(LOGS, name + ".log"), "w", encoding="utf-8") as f:
        f.write(out)
    if not window and "servers/rendering/dummy/" in out:
        out = DUMMY.sub("", out)
    lines = [l for l in out.splitlines() if l.startswith(("FAIL", "SCRIPT ERROR", "ERROR", "USER ERROR"))]
    # A test that dies on a script error can still exit 0, so it also has to say it passed, and stay clean.
    ok = code == 0 and not ERRORS.search(out) and (must_say is None or must_say in out)
    said = [l for l in out.splitlines() if " TEST: " in l or l.startswith(("SCRIPT_CHECK", "IMPORT_CHECK"))]
    print("%-14s %s %5.0f s  %s" % (name, "ok  " if ok else "FAIL", time.time() - t0, said[-1] if said else ""), flush=True)
    for l in [l for l in out.splitlines() if l.startswith("  ") and " TEST" not in l and ok]:
        print("  " + l, flush=True)
    if not ok:
        for l in lines[:40]:
            print("    " + l, flush=True)
    return ok


def twice(pairs):
    """A key that is in an object twice: the first one would silently be gone."""
    keys = [k for k, _ in pairs]
    if len(set(keys)) != len(keys):
        raise ValueError("twice in one object: %s" % sorted({k for k in keys if keys.count(k) > 1}))
    return dict(pairs)


def data_check():
    ok = True
    for p in sorted(glob.glob(os.path.join(ROOT, "data", "**", "*.json"), recursive=True)):
        try:
            with open(p, encoding="utf-8") as f:
                json.load(f, object_pairs_hook=twice)
        except ValueError as e:
            ok = False
            print("data           FAIL  %s: %s" % (os.path.relpath(p, ROOT), e), flush=True)
    return ok


os.environ["RAINSHADOW_STILL"] = "1"     # the same dry noon every time; weather_test lets the weather change by itself


def main():
    have = sorted(os.path.basename(p)[:-len("_test.tscn")] for p in glob.glob(os.path.join(ROOT, "tools", "tests", "*_test.tscn"))) + ["gate", "import_check"]
    want = sys.argv[1:] or have
    unknown = [w for w in want if w not in have]
    if unknown:
        raise SystemExit("no such test: %s (have: %s)" % (", ".join(unknown), ", ".join(have)))
    bad = 0
    bad += not data_check()
    step("import", ["--import"], 1800)      # its result says little: the parse check is the judge
    bad += not step("script_check", ["res://tools/script_check.tscn"], 600)

    def run(t):
        if t == "import_check":     # the assets, and the check itself
            py = [sys.executable, os.path.join(ROOT, "tools")]
            return step(t, None, 300, "TEST: PASS", cmd=[py[0], os.path.join(py[1], "tests", "import_check_test.py")])
        if t == "gate":             # needs a real window to judge frame rates; without a screen it judges the rest
            seen = not sys.platform.startswith("linux") or bool(os.environ.get("DISPLAY"))
            full = ["--", "full"] if os.environ.get("RS_FULL") == "1" else []
            return step(t, ["res://tools/perf/gate.tscn"] + full, 1800, must_say=" TEST: PASS", window=seen)
        fixed = ["--fixed-fps", str(FIXED_FPS[t])] if t in FIXED_FPS else []
        return step(t, fixed + ["res://tools/tests/%s_test.tscn" % t], 1800, must_say=" TEST: PASS", window=t in WINDOW)

    with ThreadPoolExecutor(3) as pool:
        bad += list(pool.map(run, [t for t in want if t not in ALONE])).count(False)
    bad += [run(t) for t in want if t in ALONE].count(False)
    print("ALL PASSED" if bad == 0 else "%d STEP%s FAILED (logs: build/test_logs/)" % (bad, "" if bad == 1 else "S"))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
