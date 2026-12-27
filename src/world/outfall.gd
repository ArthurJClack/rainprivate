extends Node
## Where a storm drain comes out over the water (`mouth` of a row in places.json `sewers`: {z: the face of the wall, top: m, the ground
## behind it}): a ledge before the opening, stairs up to the street on one side, a gangway down to a float on the other. The wall, the
## ledge and the stairs are baked (src/bake/outfall_bake.gd); the float goes with the tide, on every machine the same.
## Everything is measured from the middle of the tunnel and the face of the wall. docs/systems/sewers.md

const Origin := preload("res://src/world/origin.gd")
const Sea := preload("res://src/world/sea.gd")
const Docks := preload("res://src/world/docks.gd")
const OUT := 2.2                   # m the ledge sticks out
const LEDGE := [-12.6, 3.6]        # x of its ends: the stairs, and the gangway
const LANE := 1.1                  # z of the middle of all of it: stairs, ledge and gangway lie in one line
const STEP := 0.32                 # m a stair is deep,
const RISE := 0.18                 #   and about how high
const LANDING := 2.4               # m of flat ground at the top of the stairs
const GANGWAY := 11.0
const FLOAT := Rect2(12.6, 0.75, 10.0, 2.8)      # x, z
const HIGH := 0.42                 # m the float stands out of the water
const DEEP := 0.5

class Float:
	var row: Dictionary
	var y := 0.0
	var lean := Vector2.ZERO
	var deck: AnimatableBody3D
	var gangway: AnimatableBody3D

var world: Origin
var list: Array[Float] = []


func setup(p_world: Origin, rows: Array) -> void:
	world = p_world
	for r: Dictionary in rows:
		if not r.has("mouth"):
			continue
		var f := Float.new()
		f.row = r
		f.deck = Docks._body([[Vector3(FLOAT.size.x, DEEP, FLOAT.size.y), Vector3(0, -DEEP * 0.5, 0)]])
		f.gangway = Docks._body([[Vector3(GANGWAY, 0.12, 1.3), Vector3(GANGWAY * 0.5, -0.06, 0)],
			[Vector3(GANGWAY, 1.0, 0.06), Vector3(GANGWAY * 0.5, 0.5, 0.65)], [Vector3(GANGWAY, 1.0, 0.06), Vector3(GANGWAY * 0.5, 0.5, -0.65)]])
		list.append(f)


func _ready() -> void:
	process_physics_priority = -20     # before whoever stands on them
	for f in list:
		_move(f, 1.0)
		for b: AnimatableBody3D in [f.deck, f.gangway]:
			world.add_child(b)
		_put(f)
		for b: AnimatableBody3D in [f.deck, f.gangway]:
			b.reset_physics_interpolation()


func _physics_process(dt: float) -> void:
	for f in list:
		_move(f, minf(dt * 2.0, 1.0))
		_put(f)


func _move(f: Float, k: float) -> void:
	var mid := middle(f.row)
	var a := Sea.height(mid.x - 4.0, mid.z) - Sea.level
	var b := Sea.height(mid.x + 4.0, mid.z) - Sea.level
	f.y = lerpf(f.y, Sea.level + HIGH + (a + b) * 0.25, k)
	f.lean = f.lean.lerp(Vector2((a + b) * 0.03, (b - a) * 0.05), k)


func _put(f: Float) -> void:
	var mid := middle(f.row)
	f.deck.transform = Transform3D(Basis.from_euler(Vector3(f.lean.x, 0.0, f.lean.y)), world.from_world(mid.x, f.y, mid.z))
	var down := asin(clampf((float(f.row.y) - f.y - 0.1) / GANGWAY, -0.9, 0.9))
	f.gangway.transform = Transform3D(Basis(Vector3.BACK, -down), world.from_world(float(f.row.x) + float(LEDGE[1]), float(f.row.y) + 0.02, float(f.row.mouth.z) + LANE))


## The middle of the float, world, without its height.
static func middle(r: Dictionary) -> Vector3:
	var c := FLOAT.get_center()
	return Vector3(float(r.x) + c.x, 0.0, float(r.mouth.z) + c.y)


## The floats as rows like those of src/world/docks.gd, for whoever wants to know if a boat lies beside one (berths.gd).
static func docks(rows: Array) -> Array:
	return rows.filter(func(r: Dictionary) -> bool: return r.has("mouth")).map(func(r: Dictionary) -> Dictionary:
		return {"x": float(r.x) + FLOAT.end.x, "z": float(r.mouth.z) + FLOAT.get_center().y, "long": FLOAT.size.x, "wide": FLOAT.size.y, "fingers": []})


## How many stairs lead up, and how long they are.
static func stairs(r: Dictionary) -> int:
	return maxi(roundi((float(r.mouth.top) - float(r.y)) / RISE), 1)


## x of the top of the stairs, from the middle of the tunnel.
static func top(r: Dictionary) -> float:
	return float(LEDGE[0]) - stairs(r) * STEP


## Does somebody stand on the stairs, the ledge, the gangway or the float?
static func on(r: Dictionary, p: Vector3) -> bool:
	if not r.has("mouth"):
		return false
	var x := p.x - float(r.x)
	var z := p.z - float(r.mouth.z)
	return x > top(r) - LANDING and x < FLOAT.end.x + 0.4 and z > 0.0 and z < FLOAT.end.y + 0.4 and p.y > -3.0 and p.y < float(r.mouth.top) + 2.2


## Along the way in: up on the ground, on top of the stairs, on the ledge before the opening. Feet, world.
static func way(r: Dictionary) -> Array[Vector3]:
	var x := float(r.x) + top(r) - LANDING * 0.5
	var z := float(r.mouth.z)
	return [Vector3(x, float(r.mouth.top), z - 3.0), Vector3(x, float(r.mouth.top), z + LANE), Vector3(float(r.x) - 1.1, float(r.y), z + LANE)]
