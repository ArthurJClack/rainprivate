extends Node3D
## Draws any number of people for what their distance is worth:
##   near (30 m): a Person posed every frame, feet on the real ground.
##   middle (80 m): the same Person, posed 30 times a second, moved every frame.
##   far (400 m): one draw call for all of them. The poses are baked once from the same rules into a texture of bone
##     positions, a row per frame; the shader looks its row up.
## Distances count as seen: through a scope someone 200 m off is near. Nobody changes over in the middle of a step: the
## phase goes along both ways.
## Every frame: begin(), show_one() for everyone there is, finish().

const Person := preload("res://src/view/person.gd")
const Mesh_ := preload("res://src/view/person_mesh.gd")
const Body := preload("res://src/actors/body.gd")
const NEAR := 30.0
const MIDDLE := 80.0
const FAR := 400.0
const SLACK := 2.0                 # m past a border before someone changes back
const FULL_MOST := 24              # posed every frame; the rest of the near ones 30 times a second
const NEW_MOST := 2                # Persons made in a frame, unless they are close
const FRAMES := 24
const ROOM := 1024                 # far people at once
## name -> what the pose rules are told
const CLIPS := {"stand": {}, "stroll": {"vel": 0.8}, "walk": {"vel": 1.5}, "jog": {"vel": 3.6}, "run": {"vel": 6.6}, "crouch": {"stance": 1}, "sneak": {"stance": 1, "vel": 1.6}, "sit": {"mode": Body.Mode.REST},
	"lean": {"mode": Body.Mode.REST, "lean": true}, "prone": {"stance": 2}, "crawl": {"stance": 2, "vel": 0.8}, "back": {"mode": Body.Mode.RISE, "back": true}, "front": {"mode": Body.Mode.RISE, "back": false},
	"hang": {"mode": Body.Mode.HANG}, "swim": {"mode": Body.Mode.SWIM, "vel": 2.0}, "ride": {"mode": Body.Mode.RIDE, "way": 1.0}}

## The umbrellas of src/view/person.gd from far off.
const CANOPY: Array[Color] = [Color("1c1d20"), Color("1c1d20"), Color("6a2a2c"), Color("5a8a72"), Color("b8c4c8"), Color("b02a26"), Color("c8643a")]

signal made(id: int, p: Person)

var umbrella := Callable()         # id -> which umbrella they have with them, -1: none

var near: Dictionary = {}          # id -> Person
var everyone: Dictionary = {}      # id -> its row: {seen, slot, phase, back, owed, full, wear}
var full := 0                      # posed this frame every way
var far := 0
var _eye := Vector3.ZERO
var _zoom := 1.0
var _delta := 0.0
var _frame := 0
var _new := 0
var _full_now := 0
var _far_now := 0
var _many: MultiMesh
var _looks: Image                  # row = slot, a texel per piece of clothing
var _looks_tex: ImageTexture
var _looks_new := false
var _moved := false                # the origin, since the umbrellas were put up
var _over: MultiMesh               # umbrellas over them
var _free: Array[int] = []         # rows of _looks nobody has
var _there: Array[Dictionary] = [] # who is drawn far off, in the order of _many: no holes, so only they are drawn
var _kept: Dictionary = {}         # id -> how far through a step whoever has just changed clothes was
static var _bones: ImageTexture
static var _row: Dictionary = {}   # clip -> first row


func _ready() -> void:
	if _bones == null:
		_bake()
	_many = MultiMesh.new()
	_many.transform_format = MultiMesh.TRANSFORM_3D
	_many.use_custom_data = true
	_many.use_colors = true            # without them the mesh's own colors come out as 0
	_many.mesh = Mesh_.build_far()
	_many.instance_count = ROOM
	_many.visible_instance_count = 0
	_many.custom_aabb = AABB(Vector3(-3500, -300, -3500), Vector3(7000, 600, 7000))
	for i in ROOM:
		_many.set_instance_color(i, Color.WHITE)
		_free.append(ROOM - 1 - i)
	_looks = Image.create(8, ROOM, false, Image.FORMAT_RGBAH)
	_looks_tex = ImageTexture.create_from_image(_looks)
	var n := MultiMeshInstance3D.new()
	n.multimesh = _many
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/render/crowd.gdshader")
	m.set_shader_parameter("bones", _bones)
	m.set_shader_parameter("looks", _looks_tex)
	n.material_override = m
	add_child(n)
	_over = MultiMesh.new()
	_over.transform_format = MultiMesh.TRANSFORM_3D
	_over.use_colors = true
	_over.mesh = _canopy()
	_over.instance_count = ROOM / 4
	_over.visible_instance_count = 0
	_over.custom_aabb = _many.custom_aabb
	var o := MultiMeshInstance3D.new()
	o.multimesh = _over
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(o)


static func _canopy() -> Mesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.10
	c.bottom_radius = 0.54
	c.height = 0.20
	c.radial_segments = 8
	c.rings = 0
	c.cap_bottom = false
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	c.material = m
	return c


## In the rain whoever walks about far off with an umbrella holds it up, 30 times a second like themselves.
func _cover() -> void:
	if Person.rain < Person.RAINS:
		_over.visible_instance_count = 0
		return
	if _frame % 2 == 0 and not _moved:
		return
	_moved = false
	var n := 0
	for me in _there:
		if int(me.brolly) < 0 or not bool(me.walks) or n >= _over.instance_count:
			continue
		var xf: Transform3D = me.xf
		_over.set_instance_transform(n, Transform3D(Basis(), xf * Vector3(0.12, 0.0, -0.2) + Vector3.UP * (xf.basis.y.y * 1.8 + 0.25)))
		_over.set_instance_color(n, CANOPY[int(me.brolly) % CANOPY.size()])
		n += 1
	_over.visible_instance_count = n


func begin(delta: float, cam: Camera3D) -> void:
	_frame += 1
	_delta = delta
	_new = 0
	_full_now = 0
	_far_now = 0
	if cam != null:
		_eye = cam.global_position - global_position
		_zoom = minf(tan(deg_to_rad(cam.fov) * 0.5) / 0.7, 1.0)


## look: what Person.pose() reads. outfit: id -> what they wear, asked once. own: always drawn in full.
func show_one(id: int, look: Dictionary, outfit: Callable, own: bool = false) -> void:
	var me: Dictionary = everyone.get(id, {})
	if me.is_empty():
		me = {"slot": -1, "phase": float(_kept.get(id, fposmod(id * 0.37, 1.0))), "back": true, "owed": 0.0, "wear": outfit.call(id), "full": false, "walks": false,
			"brolly": int(umbrella.call(id)) if umbrella.is_valid() else -1}
		everyone[id] = me
		_kept.erase(id)
	me.seen = _frame
	var at: Vector3 = look.at
	var away := at.distance_to(_eye) * _zoom if not own else 0.0
	var p: Person = near.get(id)
	if away < (MIDDLE if p == null else MIDDLE + SLACK):
		if p == null and (own or away < 6.0 or Person.ready_for(me.wear) and _new < NEW_MOST):
			_new += 1
			p = Person.new()
			add_child(p)
			p.dress(me.wear)
			p.brolly = me.brolly
			p.enter(float(me.phase), bool(me.back))
			near[id] = p
			me.owed = 1.0 / 30.0
			made.emit(id, p)
		if p != null:
			_drop_slot(me)
			me.owed = float(me.owed) + _delta
			me.full = away < (NEAR + SLACK if bool(me.full) else NEAR) and (_full_now < FULL_MOST or own)
			if bool(me.full) or float(me.owed) >= 1.0 / 31.0 or (_frame + id) % 2 == 0 and _delta > 1.0 / 90.0:
				p.pose(float(me.owed), look)
				me.owed = 0.0
				_full_now += 1 if bool(me.full) else 0
			else:
				p.position = at
			return
	if p != null:
		me.phase = p.phase()
		me.owed = 0.0
		me.back = p.on_back()
		p.queue_free()
		near.erase(id)
	if away > FAR:
		_drop_slot(me)
		return
	_far_one(me, look)


## Leaves whoever is far off as they are for this frame: a few pixels need no news 60 times a second. Says how many frames'
## worth of time the next look has to make up for, or 0: they are left alone.
func pace(id: int) -> int:
	var me: Dictionary = everyone.get(id, {})
	if me.is_empty() or near.has(id):
		return 1
	var n := 3 if int(me.slot) >= 0 else 12
	if (_frame + id) % n == 0:
		return n
	me.seen = _frame
	me.owed = float(me.owed) + _delta
	return 0


## They have changed: drawn anew the next time, in the middle of whatever they do.
func redress(id: int) -> void:
	var me: Dictionary = everyone.get(id, {})
	if me.is_empty():
		return
	var p: Person = near.get(id)
	if p != null:
		me.phase = p.phase()
		me.back = p.on_back()
		p.queue_free()
		near.erase(id)
	_drop_slot(me)
	everyone.erase(id)
	_kept[id] = me.phase


func _far_one(me: Dictionary, look: Dictionary) -> void:
	if int(me.slot) < 0:
		if _free.is_empty():
			return
		me.slot = _free.pop_back()
		var w: Dictionary = me.wear
		for i in Mesh_.PIECES.size():
			var piece: String = Mesh_.PIECES[i]
			if piece == "hair" and w.has("scalp") or piece == "hat_color" and String(w.get("hat", "")) == "":
				piece = "scalp" if w.has("scalp") else "hair"
			_looks.set_pixel(i, me.slot, w.get(piece, Color.BLACK))
		_looks_new = true
		me.owed = 1.0
		me.place = _there.size()
		_there.append(me)
		_many.visible_instance_count = _there.size()
	_far_now += 1
	me.owed = float(me.owed) + _delta
	if (_frame + int(me.slot)) % 2 == 0 and float(me.owed) < 0.03:
		return                         # 30 times a second is plenty for a dozen pixels
	var dt := minf(float(me.owed), 0.1)
	me.owed = 0.0
	var vel: Vector3 = look.vel
	var speed := Vector2(vel.x, vel.z).length()
	var clip := clip_of(look, speed, bool(me.back))
	me.walks = clip in ["stroll", "walk"]
	var beat := 0.3                    # turns a second of what doesn't go anywhere
	if speed > 0.3 and not int(look.mode) in [Body.Mode.DOWN, Body.Mode.RIDE]:
		beat = speed / (Person.stride(speed, 1.0 if int(look.stance) == 1 else 0.0) if int(look.stance) < 2 else 0.9)
	me.phase = fposmod(float(me.phase) + beat * dt, 1.0)
	var f := float(me.phase) * FRAMES
	var row := int(_row[clip])
	var tall := float((me.wear as Dictionary).get("tall", 1.0))
	var wide := tall * lerpf(1.0, float((me.wear as Dictionary).get("bulk", 1.0)), 0.7)
	me.xf = Transform3D((look.get("tilt", Basis()) as Basis) * Basis(Vector3.UP, float(look.yaw)) * Basis.from_scale(Vector3(wide, tall, wide)), look.at)
	me.step = Color(row + int(f) % FRAMES, row + (int(f) + 1) % FRAMES, fposmod(f, 1.0), me.slot)
	_many.set_instance_transform(me.place, me.xf)
	_many.set_instance_custom_data(me.place, me.step)


static func clip_of(look: Dictionary, speed: float, on_back: bool) -> String:
	match int(look.mode):
		Body.Mode.DOWN: return "back" if on_back or int(look.get("gesture", 0)) == Person.MORE else "front"
		Body.Mode.REST: return "lean" if bool(look.get("lean", false)) else "sit"
		Body.Mode.SWIM: return "swim"
		Body.Mode.HANG: return "hang"
		Body.Mode.RIDE: return "ride"
	match int(look.stance):
		Body.Stance.CROUCH: return "sneak" if speed > 0.3 else "crouch"
		Body.Stance.PRONE: return "crawl" if speed > 0.2 else "prone"
	return "stand" if speed < 0.3 else ("stroll" if speed < 1.15 else ("walk" if speed < 2.4 else ("jog" if speed < 5.0 else "run")))


## Whoever wasn't shown since begin() is gone. Gives their ids.
func finish() -> Array:
	var gone: Array = []
	for id: int in everyone:
		var me: Dictionary = everyone[id]
		if int(me.seen) != _frame:
			gone.append(id)
			_drop_slot(me)
			if near.has(id):
				(near[id] as Person).queue_free()
				near.erase(id)
	for id: int in gone:
		everyone.erase(id)
	_cover()
	if _looks_new:
		_looks_new = false
		_looks_tex.update(_looks)
	full = _full_now
	far = _far_now
	return gone


func shift(by: Vector3) -> void:
	for p: Person in near.values():
		p.position += by
		p.shift(by)
	_moved = true
	for me in _there:                  # they are sent every other frame, too late for the one that jumps
		me.xf = (me.xf as Transform3D).translated(by)
		_many.set_instance_transform(me.place, me.xf)


func _drop_slot(me: Dictionary) -> void:
	if int(me.slot) >= 0:
		var last: Dictionary = _there.pop_back()
		if not is_same(last, me):      # the last one takes the place
			last.place = me.place
			_there[me.place] = last
			_many.set_instance_transform(last.place, last.xf)
			_many.set_instance_custom_data(last.place, last.step)
		_many.visible_instance_count = _there.size()
		_free.append(int(me.slot))
		me.slot = -1


## Every clip once round, by the same rules that pose the near ones. Three texels a bone: the rows of its matrix.
func _bake() -> void:
	var p := Person.new()
	add_child(p)
	p.dress(Person.outfit(0))
	var bones := Mesh_.B.size()
	var img := Image.create(bones * 3, CLIPS.size() * FRAMES, false, Image.FORMAT_RGBAF)
	var row := 0
	for clip: String in CLIPS:
		_row[clip] = row
		var c: Dictionary = CLIPS[clip]
		var speed := float(c.get("vel", 0.0))
		var look := {"at": Vector3.ZERO, "yaw": 0.0, "look_yaw": 0.0, "pitch": 0.0, "vel": Vector3(0, 0, -speed), "mode": c.get("mode", 0), "stance": c.get("stance", 0), "aiming": false, "high": false, "stun": false,
			"gesture": 0, "way": c.get("way", 0.0), "lean": c.get("lean", false)}
		p.enter(0.0, bool(c.get("back", true)))
		for i in 60:
			p.pose(1.0 / 30.0, look)
		for f in FRAMES:
			p.enter(float(f) / FRAMES, bool(c.get("back", true)))
			p.pose(0.0, look)
			for b in bones:
				var t := p.bone(b)
				for k in 3:
					img.set_pixel(b * 3 + k, row, Color(t.basis.x[k], t.basis.y[k], t.basis.z[k], t.origin[k]))
			row += 1
	_bones = ImageTexture.create_from_image(img)
	p.queue_free()
