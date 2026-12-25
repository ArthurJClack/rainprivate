extends Node3D
## The light of the nearest street lamps on people and cars. What it does to the ground is painted on (light_pool.gdshader),
## walls keep the glow of the town: only what carries LAYER is lit, so eight lights a mesh are never too many.
## Child of the floating origin. Looks only.

const Origin := preload("res://src/world/origin.gd")
const Things := preload("res://src/view/things.gd")
const Mats := preload("res://src/view/materials.gd")
const LAYER := 1 << 16             # visual layer of whoever a lamp shines on, next to the ones of src/view/feeds.gd
const OWN := 1 << 17 | 1 << 18     # our own body while the cameras see another one
const LAMPS := 5
const FULL := 26.0                 # m from the eye to a lamp: as bright as it gets until here,
const FAR := 40.0                  #   nothing from here on, so none of them pops up
const LOOK := 0.25                 # s between two looks for the nearest
const ENERGY := 6.5

var world: Origin
var things: Things
var fixed: Array = []              # lamps that are no things: [x, y, z] in the world, under the roof of a gas station
var _lights: Array[SpotLight3D] = []
var _of := PackedInt32Array()      # which lamp each stands in for, -1: none, from -2 down: one of `fixed`
var _due := 0.0


static func touch(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).layers |= LAYER
	for c: Node in n.get_children():
		touch(c)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		_due = 0.0)
	for i in LAMPS:
		var l := SpotLight3D.new()
		l.light_cull_mask = LAYER | OWN
		l.rotation.x = -PI * 0.5
		l.spot_range = 13.0
		l.spot_angle = 66.0
		l.spot_angle_attenuation = 0.7
		l.spot_attenuation = 1.0
		l.light_specular = 0.35
		l.visible = false
		add_child(l)
		_lights.append(l)
		_of.append(-1)


## After things.update(), which knows where the lamps are. eye: local.
func update(delta: float, eye: Vector3) -> void:
	_due -= delta
	var k: Things.Kind = things.by_id.get("lamp")
	if Mats.night_now < 0.02 or k == null:
		for i in LAMPS:
			_lights[i].visible = false
			_of[i] = -1
		return
	if _due <= 0.0:
		_due = LOOK
		_choose(k, eye)
	for i in LAMPS:
		var l := _lights[i]
		l.visible = _of[i] != -1
		if l.visible:
			l.light_energy = ENERGY * Mats.night_now * (1.0 - smoothstep(FULL, FAR, Vector2(l.position.x - eye.x, l.position.z - eye.z).length()))


func _choose(k: Things.Kind, eye: Vector3) -> void:
	var near: Array = []
	var arm := float(k.row.pool[0])
	var c: Array = k.row.pool[2]
	for i: int in k.slot:
		if not things.stands(i):
			continue
		var xf := things.place_of(i)
		var at := xf * Vector3(0, 6.9, arm)
		var d := Vector2(at.x - eye.x, at.z - eye.z).length()
		if d < FAR:
			near.append([d, i, at])
	for i in fixed.size():
		var p: Array = fixed[i]
		var at := world.from_world(float(p[0]), float(p[1]), float(p[2]))
		var d := Vector2(at.x - eye.x, at.z - eye.z).length()
		if d < FAR:
			near.append([d, -2 - i, at])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	near.resize(mini(near.size(), LAMPS))
	# Who has a light keeps it.
	var want: Dictionary = {}
	for n: Array in near:
		want[n[1]] = n[2]
	for i in LAMPS:
		if want.has(_of[i]):
			_lights[i].position = want[_of[i]]
			want.erase(_of[i])
		else:
			_of[i] = -1
	for id: int in want:
		var i := _of.find(-1)
		_of[i] = id
		_lights[i].position = want[id]
		_lights[i].light_color = Color(float(c[0]), float(c[1]), float(c[2])).lerp(Color.WHITE, 0.25) if id >= 0 else Color(0.96, 0.97, 0.90)
