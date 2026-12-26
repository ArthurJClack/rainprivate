extends RefCounted
## Where boats lie at the floating docks (places.json `docks`): between their fingers, and along the side the water taxis don't
## use. Worked out from the same rows as src/world/docks.gd.

const GAP := 0.14                  # m between a hull and the dock: the fenders
const PILES := 0.62                # m the piles take on the side of a dock without fingers

const Models := preload("res://src/vehicles/models.gd")
const PUMP_IN := 0.34                # m from the edge of the dock to the middle of a pump
const PUMP_OFF := 0.78               # m from there to where one stands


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


static func big(model: String) -> bool:
	var s: Dictionary = Models.row(model).shape
	return float(s.back) - float(s.nose) > 10.0


## The big ones only go along the side of a dock that has no fingers.
static func fits(model: String, b: Dictionary) -> bool:
	return not big(model) or b.on == "dock"


## The gas pumps on them: [{x, z: where one stands, yaw, high: m over the sea}, ...], the pump itself PUMP_OFF ahead of that. In
## between the berths, at the edge the boats are on.
static func pumps(docks: Array) -> Array:
	var out: Array = []
	for d: Dictionary in docks:
		var z := float(d.z) + float(d.wide) * 0.5 - PUMP_IN - PUMP_OFF
		var x := float(d.x) - float(d.long) * 0.37
		if (d.fingers as Array).size() > 1:
			x = (float(d.fingers[0][0]) + float(d.fingers[1][0])) * 0.5
		out.append({"x": x, "z": z, "yaw": PI, "high": float(d.high)})
	return out


## Rods, bait, and somebody's scale: [{x, z: where one stands, yaw}, ...], a step from the gangway. The counter is PUMP_OFF ahead.
static func stalls(docks: Array) -> Array:
	return docks.map(func(d: Dictionary) -> Dictionary: return {"x": float(d.x) - 4.6, "z": float(d.z) + float(d.wide) * 0.5 - PUMP_IN - PUMP_OFF, "yaw": PI})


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
