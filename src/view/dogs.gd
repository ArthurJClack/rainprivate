extends Node3D
## Dogs out with whoever they live with: at their side on a leash, and gone home on their own when something happens.
## Nothing but looks: the host only says who has one along (a bit of src/pop/residents.gd looks()). Which dog it is comes from
## the number of the person, like everything else about them. Child of the floating origin; src/view/people.gd moves it along.

const DogMesh := preload("res://src/view/dog_mesh.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const FURS := [Color(0.16, 0.095, 0.045), Color(0.03, 0.028, 0.026), Color(0.42, 0.33, 0.21), Color(0.45, 0.43, 0.40), Color(0.24, 0.12, 0.05), Color(0.12, 0.12, 0.125)]
const RUNS := 6.5                  # m/s, when it bolts

class Dog:
	var node: Node3D
	var legs: Array[Node3D] = []
	var at := Vector3.ZERO         # local to this node, which is where the floating origin is
	var yaw := 0.0
	var step := 0.0
	var size := 1.0
	var seen := 0
	var loose := 0.0               # s since it ran
	var way := Vector3.ZERO
	var leash: MeshInstance3D

var all: Dictionary = {}           # person id -> Dog
var _n := 0
var _time := 0.0
static var _rope: StandardMaterial3D = null


func begin() -> void:
	_n += 1


## at: where they stand, local. hand: the left one, or INF when nobody drew it.
func show_one(id: int, at: Vector3, yaw: float, vel: Vector3, hand: Vector3, delta: float) -> void:
	var d: Dog = all.get(id)
	if d == null:
		d = _make(id)
		d.at = at + Basis(Vector3.UP, yaw) * Vector3(-0.6, 0, -0.2)
		d.yaw = yaw
		all[id] = d
	d.seen = _n
	d.loose = 0.0
	var side := Basis(Vector3.UP, yaw)
	var speed := vel.length()
	# At heel while they walk; when they stand, it looks around within reach of the leash.
	var nose := fposmod(_time * 0.11 + id * 0.37, 1.0)
	var to := at + (side * Vector3(-0.55, 0, -0.45 - 0.25 * sin(_time * 0.6 + id)) if speed > 0.3 else side * Vector3(-0.35 - 0.6 * absf(sin(nose * TAU)), 0, -0.75 * cos(nose * TAU)))
	var gap := (to - d.at) * Vector3(1, 0, 1)
	var go := gap * minf(delta * 3.5, 1.0) + vel * delta * 0.55 * float(speed > 0.3)
	if gap.length() < 0.12 and speed < 0.3:
		go = Vector3.ZERO
	_step(d, go, at.y, delta)
	d.leash.visible = hand != Vector3.INF
	if d.leash.visible:
		var neck := d.at + Basis(Vector3.UP, d.yaw) * Vector3(0, 0.66, -0.31) * d.size
		_string(d.leash, hand, neck)


## The rest: whoever is gone from sight takes the dog along, whoever got into something lets go of it.
func finish(delta: float, there: Callable) -> void:
	_time += delta
	for id: int in all.keys():
		var d: Dog = all[id]
		if d.seen == _n:
			continue
		if d.loose == 0.0 and not there.call(id):
			d.loose = 99.0
		d.loose += delta
		d.leash.visible = false
		if d.way == Vector3.ZERO:
			d.way = Vector3.FORWARD.rotated(Vector3.UP, d.yaw)
		if d.loose > 4.0:
			d.node.queue_free()
			all.erase(id)
			continue
		_step(d, d.way * RUNS * delta, d.at.y, delta)


func shift(by: Vector3) -> void:
	for d: Dog in all.values():
		d.at += by


func _step(d: Dog, go: Vector3, y: float, delta: float) -> void:
	var speed := go.length() / maxf(delta, 0.001)
	d.at += go
	d.at.y = lerpf(d.at.y, y, 1.0 - exp(-10.0 * delta))
	if speed > 0.25:
		d.yaw = lerp_angle(d.yaw, atan2(-go.x, -go.z), 1.0 - exp(-7.0 * delta))
	d.step += speed * delta / (0.62 * d.size) * TAU
	var trot := smoothstep(0.2, 1.4, speed)
	var run := smoothstep(3.5, 5.5, speed)
	d.node.position = d.at + Vector3.UP * (0.02 * trot + 0.09 * run) * absf(sin(d.step * 0.5))
	d.node.rotation = Vector3(sin(d.step) * 0.11 * run, d.yaw, 0.02 * trot * sin(d.step))
	for k in 4:                        # a trot goes crosswise, a gallop in pairs
		var p := lerpf(0.0 if k == 0 or k == 3 else PI, 0.0 if k < 2 else 2.6, run)
		d.legs[k].rotation.x = sin(d.step + p) * lerpf(0.42, 0.95, run) * trot


func _make(id: int) -> Dog:
	var d := Dog.new()
	var r := Outfit.Gen.dice("dog", Outfit.number_of(id))
	d.size = r.randf_range(0.5, 1.0)
	var fur: Color = FURS[r.randi() % FURS.size()]
	d.node = DogMesh.build(DogMesh.KINDS[r.randi() % DogMesh.KINDS.size()], fur, FURS[r.randi() % FURS.size()], false, d.legs)
	d.node.scale = Vector3.ONE * d.size
	add_child(d.node)
	d.leash = MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.006
	m.bottom_radius = 0.006
	m.height = 1.0
	m.radial_segments = 4
	m.rings = 0
	d.leash.mesh = m
	if _rope == null:
		_rope = StandardMaterial3D.new()
		_rope.albedo_color = Color(0.35, 0.05, 0.04)
	d.leash.material_override = _rope
	d.leash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(d.leash)
	d.node.tree_exiting.connect(d.leash.queue_free)
	return d


func _string(n: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var along := b - a
	var l := maxf(along.length(), 0.01)
	var y := along / l
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	n.transform = Transform3D(Basis(x, y * l, x.cross(y)), (a + b) * 0.5)
