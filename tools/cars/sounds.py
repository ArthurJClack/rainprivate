"""snd_dump.json (tools/cars/sound_dump.gd.txt, run in a Shitbox copy) -> data/car_sounds.json."""
import json
import pathlib
import sys

from convert import IDS

ROOT = pathlib.Path(__file__).resolve().parents[2]
NOTE = ("What each car's generated engine is told (src/view/car_sound.gd). config: cycle in degrees, cylinders, liters each, two pipes, 0, taps, "
        "diesel, exhaust length, then per cylinder: fires at, bank, ms of header, how strong. pipes and size: the exhaust, in the order "
        "of synth.h E_PIPE and E_PIPE_D. hicam: rpm of the second cam lobe or 0. ticks: how loud the valve gear is. engine_z: m from "
        "the middle, minus forward. sound: loud (dB over stock), rasp, open, pops, lumpy, intake.")


def short(x):
    if isinstance(x, float):
        return float(f"{x:.4g}")
    if isinstance(x, list):
        return [short(i) for i in x]
    if isinstance(x, dict):
        return {k: short(v) for k, v in x.items()}
    return x


def main() -> None:
    dump = json.load(open(sys.argv[1], encoding="utf-8"))
    rows = [f'\t"_schema": {json.dumps(NOTE)}']
    for theirs, ours in IDS.items():
        d = short(dump[theirs])
        d.pop("layout")
        rows.append(f'\t"{ours}": {json.dumps(d)}')
    (ROOT / "data/car_sounds.json").write_text("{\n" + ",\n".join(rows) + "\n}\n", encoding="utf-8")


if __name__ == "__main__":
    main()
