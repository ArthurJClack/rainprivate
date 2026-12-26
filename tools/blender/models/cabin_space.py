"""Where things are inside each car: the numbers of src/vehicles/models.gd and src/view/car_mesh.gd over again. m, y above the road."""
import json
import os
from types import SimpleNamespace

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
CLEAR = {"pickup": 0.42, "suv": 0.36, "van": 0.30}
HIP = 0.24


def cars():
    with open(os.path.join(ROOT, "data", "cars.json"), encoding="utf-8") as f:
        return {k: v for k, v in json.load(f).items() if k[0] != "_"}


def of(row):
    s = row["shape"]
    c = SimpleNamespace(shape=s, row=row, ride=s["ride"], half=s["width"] / 2, floor=CLEAR.get(row["class"], 0.21) + 0.09)
    c.w = c.half * 0.88
    c.cowl, c.cowl_y = s["cowl"]
    c.belt = s["belt"]
    d = s["doors"]
    two = len(d) == 3
    z = d[0] + (d[1] - d[0]) * (0.72 if two else 0.56)
    c.back_row = z + (0.86 if two else 0.74) if row["seats"] >= 4 else None
    c.bench = row["seats"] == 3
    c.me = (-c.half * 0.43, c.floor, z)
    c.hub = (c.me[0], c.floor + HIP + 0.36, z - 0.44)
    c.rim = 0.185
    c.tilt = 0.42
    c.edge = max(c.hub[2] - 0.15, c.cowl + 0.2)
    c.top = min(c.belt, c.hub[1] + 0.17)
    c.face = (c.me[0], c.top - 0.03, c.edge + 0.03)
    c.rear = min(s["deck"][0] + (0.0 if "bed" in s else 0.05), s["back"] - 0.18)
    return c


if __name__ == "__main__":
    for k, r in cars().items():
        if "shape" in r and "cowl" in r["shape"]:
            c = of(r)
            print("%-11s cowl %.2f hub z %.2f y %.2f edge-cowl %.2f edge-hub %.2f top %.2f floor %.2f seat %.2f back %s rear %.2f roof %s w %.2f" % (k, c.cowl, c.hub[2], c.hub[1], c.edge - c.cowl, c.edge - c.hub[2], c.top, c.floor, c.me[2], c.back_row and round(c.back_row, 2), c.rear, r["shape"]["roof"], c.w))
