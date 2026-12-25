extends RefCounted
## Where boats lie at the floating docks (places.json `docks`): between their fingers, and along the side the water taxis don't
## use. Worked out from the same rows as src/world/docks.gd.

const GAP := 0.14                  # m between a hull and the dock: the fenders
const PILES := 0.62                # m the piles take on the side of a dock without fingers


## [{x, z, side: which way from here to the dock, on: "finger" or "dock", long: m of it, dock}]; x and z of the dock's edge.
static func all(docks: Array) -> Array:
	var out: Array = []
	for n in docks.size():
		var d: Dictionary = docks[n]
		var edge := float(d.z) + float(d.wide) * 0.5
		for f: Array in d.fingers:
			for k: float in [-1.0, 1.0]:
				out.append({"x": float(f[0]) + k * 0.8, "z": edge + float(f[1]) * 0.5 + 0.5, "side": k, "on": "finger", "long": float(f[1]), "dock": n})
		if (d.fingers as Array).is_empty():
			for k: float in [0.22, 0.52, 0.82]:
				out.append({"x": float(d.x) - float(d.long) * k, "z": edge + PILES, "side": 1.0, "on": "dock", "long": float(d.long) * 0.3, "dock": n})
	return out


## Where a boat of that model lies there: [place on the water, yaw]. Bow out, ready to go.
static func lay(b: Dictionary, shape: Dictionary) -> Array:
	var half := float(shape.width) * 0.5 + GAP
	var mid := (float(shape.nose) + float(shape.back)) * 0.5
	if b.on == "finger":
		return [Vector3(float(b.x) + float(b.side) * half, 0.0, float(b.z) + mid), PI]
	return [Vector3(float(b.x) + mid, 0.0, float(b.z) + half), PI * 0.5]


## Is there a dock beside that place, near enough to step over or throw a line?
static func beside(docks: Array, at: Vector3, reach: float = 3.2) -> bool:
	for d: Dictionary in docks:
		var from := Vector2(float(d.x) - float(d.long), float(d.z) - float(d.wide) * 0.5)
		if Rect2(from, Vector2(float(d.long), float(d.wide))).grow(reach).has_point(Vector2(at.x, at.z)):
			return true
		for f: Array in d.fingers:
			if Rect2(float(f[0]) - 0.8, float(d.z) + float(d.wide) * 0.5, 1.6, float(f[1])).grow(reach).has_point(Vector2(at.x, at.z)):
				return true
	return false
