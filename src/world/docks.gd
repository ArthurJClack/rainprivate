extends Node
## Floating docks (places.json `docks`): a deck that goes up and down with the tide and stirs with the waves, and a
## gangway from the quay that gets steeper as the water falls. The same on every machine, from src/world/sea.gd.

const Sea := preload("res://src/world/sea.gd")
const Origin := preload("res://src/world/origin.gd")
const Berths := preload("res://src/vehicles/boat/berths.gd")
const STALL := Vector3(1.5, 0.95, 0.5)
const PUMP := Vector3(0.62, 1.5, 0.42)      # m, the gas pump
const QUAY := 3.74
const DEEP := 0.5                  # m of the float
const EDGE := -240.75              # x where a gangway starts

class Dock:
	var row: Dictionary
	var mid := Vector3.ZERO        # world, of the main float
	var deck: AnimatableBody3D
	var gangway: AnimatableBody3D
	var y := 0.0                   # its top
	var lean := Vector2.ZERO       # radians about x and z
	var boxes: Array = []          # [size, place], of the deck: for the view too
	var pump := Vector3.INF        # on the deck, where the gas pump stands
	var stall := Vector3.INF       # and the counter with rods and bait

var world: Origin
var list: Array[Dock] = []


func setup(p_world: Origin, rows: Array) -> void:
	world = p_world
	for r: Dictionary in rows:
		var d := Dock.new()
		d.row = r
		var long := float(r.long)
		d.mid = Vector3(float(r.x) - long * 0.5, 0.0, float(r.z))
		d.boxes = [[Vector3(long, DEEP, float(r.wide)), Vector3(0, -DEEP * 0.5, 0)]]
		for f: Array in r.fingers:
			d.boxes.append([Vector3(1.6, DEEP, float(f[1])), Vector3(float(f[0]) - d.mid.x, -DEEP * 0.5, float(r.wide) * 0.5 + float(f[1]) * 0.5)])
		var p: Dictionary = Berths.pumps([r])[0]
		d.pump = Vector3(float(p.x) - d.mid.x, 0.0, float(p.z) + Berths.PUMP_OFF - d.mid.z)
		var c: Dictionary = Berths.stalls([r])[0]
		d.stall = Vector3(float(c.x) - d.mid.x, 0.0, float(c.z) + Berths.PUMP_OFF - d.mid.z)
		d.deck = _body(d.boxes + [[PUMP, d.pump + Vector3.UP * PUMP.y * 0.5], [STALL, d.stall + Vector3.UP * STALL.y * 0.5]])
		d.gangway = _body([[Vector3(float(r.gangway), 0.12, 1.5), Vector3(-float(r.gangway) * 0.5, -0.06, 0)],
			[Vector3(float(r.gangway), 1.0, 0.06), Vector3(-float(r.gangway) * 0.5, 0.5, 0.75)], [Vector3(float(r.gangway), 1.0, 0.06), Vector3(-float(r.gangway) * 0.5, 0.5, -0.75)]])
		list.append(d)


static func _body(boxes: Array) -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.set_meta(&"material", "wood")
	for x: Array in boxes:
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = x[0]
		c.shape = s
		c.position = x[1]
		b.add_child(c)
	return b


func _ready() -> void:
	process_physics_priority = -20     # before whoever stands on them
	for d in list:
		_move(d, 1.0)
		world.add_child(d.deck)
		world.add_child(d.gangway)
		_put(d)
		d.deck.reset_physics_interpolation()
		d.gangway.reset_physics_interpolation()


func _physics_process(dt: float) -> void:
	for d in list:
		_move(d, minf(dt * 2.0, 1.0))
		_put(d)


## A long float lies on several waves at once: it feels a third of them, slowly.
func _move(d: Dock, k: float) -> void:
	var a := Sea.height(d.mid.x - 14.0, d.mid.z) - Sea.level
	var b := Sea.height(d.mid.x + 14.0, d.mid.z) - Sea.level
	d.y = lerpf(d.y, Sea.level + float(d.row.high) + (a + b) * 0.17, k)
	d.lean = d.lean.lerp(Vector2((a + b) * 0.03, (b - a) * 0.012), k)


func _put(d: Dock) -> void:
	d.deck.transform = Transform3D(Basis.from_euler(Vector3(d.lean.x, 0.0, d.lean.y)), world.from_world(d.mid.x, d.y, d.mid.z))
	var down := asin(clampf((QUAY - d.y - 0.1) / float(d.row.gangway), -0.9, 0.9))
	d.gangway.transform = Transform3D(Basis(Vector3.BACK, down), world.from_world(EDGE, QUAY + 0.02, d.mid.z))
