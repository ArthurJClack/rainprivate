extends Node3D
## The light of the nearest street lamps on people and cars. What it does to the ground is painted on (light_pool.gdshader),
## walls keep the glow of the town: only what carries LAYER is lit, so eight lights a mesh are never too many.
## Child of the floating origin. Looks only.

const Origin := preload("res://src/world/origin.gd")
const Things := preload("res://src/view/things.gd")
const Lamps := preload("res://src/world/lamps.gd")
const Underfoot := preload("res://src/world/underfoot.gd")
const Mats := preload("res://src/view/materials.gd")
const LAYER := 1 << 16             # visual layer of whoever a lamp shines on, next to the ones of src/view/feeds.gd
const DEEP := 1 << 15              # what lies under a street: lights up there leave it out, they would shine through
const CABIN := 1 << 14             # the inside of a car: only the light that falls in through its windows (car_view.gd)
const OWN := 1 << 17 | 1 << 18     # our own body while the cameras see another one
const LAMPS := 5
const FULL := 26.0                 # m from the eye to a lamp: as bright as it gets until here,
const FAR := 40.0                  #   nothing from here on, so none of them pops up
const SHOWN := 12                  # lamps wet ground shows, as many as src/render/lamp_mirror.gdshaderinc has room for
const SEEN := 95.0                 # m from which it does
const MOVES := 75.0                # m, the same for cars and traffic lights
const LOOK := 0.25                 # s between two looks for the nearest
const ENERGY := 6.5

var world: Origin
var things: Things
var fixed: Array = []              # lamps that are no things: [x, y, z] in the world, under the roof of a gas station
var _lights: Array[SpotLight3D] = []
var _of := PackedInt32Array()      # which lamp each stands in for, -1: none, from -2 down: one of `fixed`
var _due := 0.0
var _mirrored := 0
var _moving := 0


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
		l.spot_range = 16.0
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
		_mirror([])
		return
	if _due <= 0.0:
		_due = LOOK
		_choose(k, eye)
	for i in LAMPS:
		var l := _lights[i]
		l.visible = _of[i] != -1
		if l.visible:
			l.light_energy = ENERGY * Mats.night_now * _how(_of[i]) * (1.0 - smoothstep(FULL, FAR, Vector2(l.position.x - eye.x, l.position.z - eye.z).length()))


func _choose(k: Things.Kind, eye: Vector3) -> void:
	var near: Array = []
	var wet := maxf(Underfoot.wetness, Underfoot.pools) > 0.05
	var reach := SEEN if wet else FAR
	for i: int in k.slot:
		if things.shines(i) < 0.02:
			continue
		var at := things.spot_of(i, k.head)
		var d := Vector2(at.x - eye.x, at.z - eye.z).length()
		if d < reach:
			near.append([d, i, at])
	for i in fixed.size():
		var p: Array = fixed[i]
		var at := world.from_world(float(p[0]), float(p[1]), float(p[2]))
		var d := Vector2(at.x - eye.x, at.z - eye.z).length()
		if d < reach:
			near.append([d, -2 - i, at])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_mirror(near if wet else [])
	near = near.filter(func(a: Array) -> bool: return a[0] < FAR)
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
		_lights[i].light_color = _color(id).lerp(Color.WHITE, 0.25 if id >= 0 else 0.0)


func _color(id: int) -> Color:
	return (Lamps.color(things.lamps.all[id], things.shines(id)) if things.lamps != null and things.lamps.all.has(id) else Lamps.WARM) if id >= 0 else Color(0.96, 0.97, 0.90)


## 0 .. 1: those under a gas station's roof just burn.
func _how(id: int) -> float:
	return things.shines(id) if id >= 0 else 1.0


## Wet ground shows the nearest of them. near: [m, which, where], nearest first.
func _mirror(near: Array) -> void:
	var n := mini(near.size(), SHOWN)
	if n == 0 and _mirrored == 0:
		return
	_mirrored = n
	var at := PackedVector4Array()
	var colors := PackedVector3Array()
	at.resize(SHOWN)
	colors.resize(SHOWN)
	for i in n:
		var p: Vector3 = near[i][2]
		var hue := _color(int(near[i][1]))
		at[i] = Vector4(p.x, p.y, p.z, Mats.night_now * _how(int(near[i][1])) * (1.0 - smoothstep(SEEN * 0.6, SEEN, float(near[i][0]))))
		colors[i] = Vector3(hue.r, hue.g, hue.b)
	Mats.set_lamps(at, colors, n)


## Is there anything for wet ground to show?
static func shows() -> bool:
	return Mats.night_now > 0.05 and maxf(Underfoot.wetness, Underfoot.pools) > 0.05


## Every frame: cars and traffic lights in wet ground. lit: [m away, where (local), color, how bright].
func movers(lit: Array) -> void:
	if lit.is_empty() and _moving == 0:
		return
	lit.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_moving = mini(lit.size(), SHOWN)
	var at := PackedVector4Array()
	var colors := PackedVector3Array()
	at.resize(SHOWN)
	colors.resize(SHOWN)
	for i in _moving:
		var p: Vector3 = lit[i][1]
		var hue: Color = lit[i][2]
		at[i] = Vector4(p.x, p.y, p.z, float(lit[i][3]) * Mats.night_now * (1.0 - smoothstep(MOVES * 0.6, MOVES, float(lit[i][0]))))
		colors[i] = Vector3(hue.r, hue.g, hue.b)
	Mats.set_lamps(at, colors, _moving, true)
