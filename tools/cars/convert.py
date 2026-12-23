"""cars_dump.json (tools/cars/dump.gd.txt) -> data/car_specs/<our id>.json and the drives car_test compares with."""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
IDS = {
    "crownvic": "marquess", "corolla": "plover", "civic_ek": "wren", "wrx_wagon": "sleet", "s13_240sx": "kite",
    "sierra_04": "timberline", "astro_awd_99": "packmule", "camaro": "vandal", "volvo240": "estate22",
    "grand_cherokee_98": "overlook", "gtr_r35": "raijin", "datsun510": "sorano160",
}
TIRE = ["category", "tarmac", "wet", "gravel", "dirt", "sand", "mud", "snow", "ice", "stiff", "water", "tread_mm", "lat", "long", "studs"]


def short(v):
    if isinstance(v, float):
        return int(v) if v == int(v) and abs(v) < 1e6 else float(f"{v:.8g}")
    if isinstance(v, list):
        return [short(x) for x in v]
    if isinstance(v, dict):
        return {(k if k == "_schema" else k.lstrip("_")): short(x) for k, x in v.items()}
    return v


def main() -> None:
    dump = json.load(open(sys.argv[1], encoding="utf-8"))
    drives = {}
    for theirs, ours in IDS.items():
        d = dump[theirs]
        drives[ours] = [[round(x, 3) for x in row] for row in d.pop("trace")]
        shape = d.pop("def")
        for ax in ("front", "rear"):
            d[ax]["tyre"] = {k: v for k, v in d[ax]["tyre"].items() if k in TIRE}
        out = {
            "_schema": "Physics of one car, written by tools/cars/convert.py. SI units. car: the whole; drive / engine: "
                       "powertrain; front / rear: a wheel of that axle, kin = its links solved over travel and rack.",
            "size": shape["dimensions"], "boxes": shape["collision"], "wheelbase": shape["wheelbase"],
            "track": [shape["track_front"], shape["track_rear"]], "solid_rear": shape.get("rear_axle") == "solid",
            "kingpin": shape.get("kingpin_offset", 0.06),
        }
        out.update(d)
        out["cold_air"] = theirs == "datsun510"
        path = ROOT / "data" / "car_specs" / f"{ours}.json"
        path.write_text(json.dumps(short(out), separators=(",", ":")) + "\n", encoding="utf-8")
    note = ("Each car on a flat pad in Shitbox Rally at 60 Hz: a row every 0.5 s of x, y, z, speed, rpm, gear, load of the "
            "front left and rear right tire, heading in degrees.")
    (ROOT / "tools/tests/data/car_drives.json").write_text(json.dumps({"_schema": note, **drives}, separators=(",", ":")) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
