extends Node
## Boats at the piers and on the beach, and what stands on the floating docks (data/water/moored.json). They ride on
## src/world/sea.gd, so they lie the same on every machine; nothing about them is sent or saved. One can climb aboard.

const Sea := preload("res://src/world/sea.gd")
const Origin := preload("res://src/world/origin.gd")
const Docks := preload("res://src/world/docks.gd")
const Kit := preload("res://src/render/kit_models.gd")
const TABLE := "res://data/water/moored.json"
const EVERY := 4                   # ticks between two looks at the water, each boat in its turn
const SIDE := 0.12                 # m, how thick its sides are

class Boat:
	var folder := "boats"
	var id := ""
	var look := 0
	var x := 0.0                   # world
	var z := 0.0
	var turn := 0.0
	var deep := 0.0                # m it sits deeper than its model says
	var long := 1.0
	var wide := 1.0
	var heavy := 1.0
	var aground := false
	var body: AnimatableBody3D
	var y := 0.0
	var lean := Vector2.ZERO       # radians: bow up, starboard up
	var to := Vector3.ZERO         # y and lean the water asks for

var world: Origin
var boats: Array[Boat] = []
var aboard: Array = []             # [dock, folder, id, which, place on its deck]
var _tick := 0


func setup(p_world: Origin, map: String, docks: Docks) -> void:
	world = p_world
	var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	var maps: Dictionary = t.maps
	var here: Variant = maps.get(map, {})
	if here is String:
		here = maps[here]
	var m: Dictionary = here
	for list: String in ["boats", "aground"]:
		for r: Array in m.get(list, []):
			boats.append(_boat(r, t.hulls, list == "aground"))
	for r: Array in m.get("strewn", []):
		if Kit.count("props", String(r[0])) > int(r[1]):
			boats.append(_strewn(r))
	for r: Array in m.get("aboard", []):
		var n := int(r[3])
		if n < docks.list.size() and Kit.count(String(r[0]), String(r[1])) > int(r[2]):
			_aboard(docks.list[n], r)


func _boat(r: Array, hulls: Dictionary, aground: bool) -> Boat:
	var b := Boat.new()
	b.id = String(r[0])
	b.look = int(r[1])
	b.x = float(r[2])
	b.z = float(r[3])
	b.turn = deg_to_rad(float(r[4]))
	b.deep = float(r[5])
	b.aground = aground
	var row: Dictionary = hulls.get("%s_%d" % [b.id, b.look + 1], hulls[b.id])
	b.heavy = float(row.heavy)
	b.long = float(row.hull[0])
	b.wide = float(row.hull[1])
	b.body = Docks._body(solid(row))
	return b


## Something the sea left on the beach. Soft or flat things are only seen.
func _strewn(r: Array) -> Boat:
	var b := Boat.new()
	b.folder = "props"
	b.id = String(r[0])
	b.look = int(r[1])
	b.x = float(r[2])
	b.z = float(r[3])
	b.turn = deg_to_rad(float(r[4]))
	b.deep = float(r[5])
	b.aground = true
	var box := Kit.box(b.folder, b.id, b.look)
	b.long = maxf(box.size.z, 1.0)
	b.wide = maxf(box.size.x, 1.0)
	b.body = Docks._body([[box.size * 0.8, box.get_center()]] if bool(r[6]) else [])
	return b


## [[size, middle], ...]: a floor, four sides with a narrower bow, and what is built on it.
static func solid(row: Dictionary) -> Array:
	var l := float(row.hull[0])
	var w := float(row.hull[1])
	var high := float(row.hull[2])
	var low := -float(row.hull[3])
	var sole := float(row.hull[4])
	var out: Array = [[Vector3(w, sole - low, l * 0.7), Vector3(0, (sole + low) * 0.5, l * 0.15)], [Vector3(w * 0.55, sole - low, l * 0.27), Vector3(0, (sole + low) * 0.5, -l * 0.335)]]
	if high - sole > 0.1:
		var mid := (high + sole) * 0.5
		for k: float in [-1.0, 1.0]:
			out.append([Vector3(SIDE, high - sole, l * 0.7), Vector3(k * (w - SIDE) * 0.5, mid, l * 0.15)])
			out.append([Vector3(SIDE, high - sole, l * 0.27), Vector3(k * w * 0.3, mid, -l * 0.335)])
		out.append([Vector3(w, high - sole, SIDE), Vector3(0, mid, l * 0.5 - SIDE * 0.5)])
		out.append([Vector3(w * 0.6, high - sole, SIDE), Vector3(0, mid, -l * 0.47)])
	for a: Array in row.get("more", []):
		out.append([Vector3(a[0][0], a[0][1], a[0][2]), Vector3(a[1][0], a[1][1], a[1][2])])
	return out


func _aboard(d: Docks.Dock, r: Array) -> void:
	var at := Transform3D(Basis(Vector3.UP, deg_to_rad(float(r[6]))), Vector3(float(r[4]), 0.0, float(r[5])))
	var box := Kit.box(String(r[0]), String(r[1]), int(r[2]))
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = box.size
	c.shape = s
	c.transform = at * Transform3D(Basis(), box.get_center())
	d.deck.add_child(c)
	aboard.append([d, String(r[0]), String(r[1]), int(r[2]), at])


func _ready() -> void:
	process_physics_priority = -20     # before whoever stands on them
	for b in boats:
		_ask(b)
		b.y = b.to.x
		b.lean = Vector2(b.to.y, b.to.z)
		world.add_child(b.body)
		_put(b)
		b.body.reset_physics_interpolation()


func _physics_process(dt: float) -> void:
	_tick += 1
	for i in boats.size():
		var b := boats[i]
		if not b.aground:
			if (_tick + i) % EVERY == 0:
				_ask(b)
			var k := minf(dt / b.heavy, 1.0)
			b.y = lerpf(b.y, b.to.x, k)
			b.lean = b.lean.lerp(Vector2(b.to.y, b.to.z), k)
			_put(b)


## What the water under its four ends would like: a long boat bridges the short waves.
func _ask(b: Boat) -> void:
	var fore := Vector2(-sin(b.turn), -cos(b.turn)) * b.long * 0.35
	var star := Vector2(cos(b.turn), -sin(b.turn)) * b.wide * 0.45
	var at := Sea.ground if b.aground else Sea.height
	var f: float = at.call(b.x + fore.x, b.z + fore.y)
	var a: float = at.call(b.x - fore.x, b.z - fore.y)
	var s: float = at.call(b.x + star.x, b.z + star.y)
	var p: float = at.call(b.x - star.x, b.z - star.y)
	b.to = Vector3((f + a + s + p) * 0.25 - b.deep, atan2(f - a, b.long * 0.7), atan2(s - p, b.wide * 0.9) * (1.0 if b.aground else 0.6))


func _put(b: Boat) -> void:
	b.body.transform = Transform3D(Basis(Vector3.UP, b.turn) * Basis(Vector3.RIGHT, b.lean.x) * Basis(Vector3.BACK, b.lean.y), world.from_world(b.x, b.y, b.z))
