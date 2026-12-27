extends RefCounted
## What lies behind the pier of a car ferry on the shore: a gravel lot on one side of the road, grass with tables, trees and a cart
## on the other (rows of data/landings.json). The ground itself is evened and strewn, nothing is paved; the rest are props.

const PATH := "res://data/landings.json"
const LOW := 0.12                  # m the ground lies under the road
const SOFT := 9.0                  # m it takes to become what it was

var name := ""
var row: Dictionary = {}
var shore := Vector2.ZERO          # where the road leaves the ground
var way := 1.0                     # 1: the water lies to the east
var top := 0.0                     # m the road stands at there
var slope := 0.0                   # and rises by, for each m inland
var _beds: Array = []              # [Rect2 in m from the shore and beside the road, the number of its surface]


## e: one end of a row of `crossings`, z known. from and y: where the last street crosses, and how high.
func _init(rows: Dictionary, e: Dictionary, from: float, y: float) -> void:
	name = String(e.name)
	row = rows.get(name, {})
	shore = Vector2(float(e.shore), float(e.z))
	way = signf(float(e.hinge) - float(e.shore))
	top = float(e.y)
	slope = (y - top) / absf(float(e.shore) - from)
	for b: Array in row.get("beds", []):
		_beds.append([Rect2(float(b[1]), float(b[2]), float(b[3]) - float(b[1]), float(b[4]) - float(b[2])), String(b[0])])


## [m inland, m to the right of somebody who walks to the water]
func _to(x: float, z: float) -> Vector2:
	return Vector2((shore.x - x) * way, (z - shore.y) * way)


func at(inland: float, right: float) -> Vector2:
	return Vector2(shore.x - inland * way, shore.y + right * way)


## The height of the ground there if it was y, and what it is made of ("" = as it was).
func ground(x: float, z: float, y: float) -> Array:
	var p := _to(x, z)
	var on := ""
	var least := SOFT
	for b: Array in _beds:
		var r: Rect2 = b[0]
		var gap := maxf(maxf(r.position.x - p.x, p.x - r.end.x), maxf(r.position.y - p.y, p.y - r.end.y))
		if gap <= 0.0:
			on = b[1]
		least = minf(least, maxf(gap, 0.0))
	return [lerpf(top + slope * p.x - LOW, y, smoothstep(0.0, SOFT, least)), on]


## Whether a tree of the woods would stand in it.
func covers(x: float, z: float) -> bool:
	var p := _to(x, z)
	return _beds.any(func(b: Array) -> bool: return (b[0] as Rect2).grow(3.0).has_point(p))


## city: src/bake/city.gd, once its ground is there.
func dress(city: Object) -> void:
	var turn := -PI * 0.5 * way        # 0 in the rows looks at the water
	for t: Array in row.get("things", []):
		var p := at(float(t[1]), float(t[2]))
		var here := Vector3(p.x, city.s.height(p.x, p.y) + float(t[4]), p.y)
		var yaw := turn + deg_to_rad(float(t[3]))
		if t[0] == "bench":
			city._seat(here, yaw)
			continue
		city._prop(String(t[0]), here, yaw)
		if t[0] == "lamp":             # it's even under its light
			var lamp: Array = city.s.places.props[-1]
			lamp[5] = 0.0
			lamp[6] = 0.0
	for t: Array in row.get("trees", []):
		var p := at(float(t[0]), float(t[1]))
		city.s.street_trees.append([p.x, city.s.height(p.x, p.y) - 0.03, p.y, float(t[2]), true])
	for c: Array in row.get("cars", []):
		var p := at(float(c[0]), float(c[1]))
		city.s.places.parking.append({"x": p.x, "y": city.s.height(p.x, p.y) + 0.04, "z": p.y, "yaw": turn + deg_to_rad(float(c[2])), "often": 0.75})
