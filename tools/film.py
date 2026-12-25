#!/usr/bin/env python3
"""Films a scene of tools/shots/film.gd: python tools/film.py walk [--every 3] [--cols 6] [--from 0 --to 99]
Writes build/film/<scene>.mp4 with sound, and <scene>.png, a sheet of its frames. Needs ffmpeg, and xvfb on a server."""
import argparse, os, re, shutil, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from run_tests import godot
OUT = os.path.join(ROOT, "build", "film")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("scene")
    p.add_argument("--every", type=int, default=3)
    p.add_argument("--cols", type=int, default=6)
    p.add_argument("--width", type=int, default=320)
    p.add_argument("--full", action="store_true", help="every frame, full size: slow without a graphics card")
    p.add_argument("--start", type=float, default=0.0)
    p.add_argument("--end", type=float, default=99.0)
    a = p.parse_args()
    os.makedirs(OUT, exist_ok=True)
    raw = os.path.join(OUT, a.scene + ".avi")
    cmd = [godot(), "--rendering-driver", "opengl3", "--path", ROOT, "--write-movie", raw, "--fixed-fps", "30"] + ([] if a.full else ["--resolution", "768x432"]) + ["res://tools/shots/film.tscn", "--", a.scene]
    if sys.platform.startswith("linux") and not os.environ.get("DISPLAY") and shutil.which("xvfb-run"):
        cmd = ["xvfb-run", "-a", "-s", "-screen 0 1280x720x24" if a.full else "-screen 0 768x432x24"] + cmd
    r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=900, env=dict(os.environ, RAINSHADOW_STILL="1", FILM_STEP=str(1 if a.full else a.every)))
    said = r.stdout.decode(errors="replace")
    open(os.path.join(OUT, a.scene + ".log"), "w").write(said)
    m = re.search(r"film from (\d+)[\s\S]*film to (\d+)", said)
    if not m:
        raise SystemExit("no film:\n" + said[-1500:])
    t0, t1 = int(m[1]) / 30.0, int(m[2]) / 30.0
    base = os.path.join(OUT, a.scene)
    sec = ["-ss", "%.3f" % t0, "-t", "%.3f" % (t1 - t0)]
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error"] + sec + ["-i", raw, "-c:v", "libx264", "-preset", "veryfast", "-pix_fmt", "yuv420p", base + ".mp4"], check=True)
    os.remove(raw)
    n = int((min(a.end, t1 - t0) - a.start) * 30 / a.every)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-ss", str(a.start), "-i", base + ".mp4", "-vf", "select=not(mod(n\\,%d)),scale=%d:-1,tile=%dx%d" % (a.every, a.width, a.cols, max(1, min(-(-n // a.cols), 12))), "-frames:v", "1", base + ".png"], check=True)
    print(base + ".mp4", "%.1f s" % (t1 - t0))


main()
