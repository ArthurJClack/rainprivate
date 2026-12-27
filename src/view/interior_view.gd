extends Node3D
## Draws the rooms of src/interiors/interiors.gd: one mesh each, made on a worker thread, and real lamps in the closest few.
## Also the dogs in there, the light on the alarm's panel, its beeping and its siren (src/interiors/burglary.gd).
## Up close only: from further away src/render/backdrop.gdshader paints something behind the windows.

const Interiors := preload("res://src/interiors/interiors.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Materials := preload("res://src/view/materials.gd")
const Walls := preload("res://src/interiors/walls.gd")
const KitRoom := preload("res://src/render/kit_room.gd")
const Kit := preload("res://src/render/kit_models.gd")
const Origin := preload("res://src/world/origin.gd")
const Burglary := preload("res://src/interiors/burglary.gd")
const Pursuit := preload("res://src/view/pursuit_view.gd")
const Locks := preload("res://src/view/locks_view.gd")
const Body := preload("res://src/actors/body.gd")
const Garden := preload("res://src/bake/garden.gd")
const LIT := 18.0                  # m from the camera to the room
const SHARP := 9.0                 # m to the middle of its lamps from where their simpler models do
const MOST := 3                    # rooms with real lamps
const SEEN := 60.0                 # m, for what stands in a room made by hand: one sees all of it through the windows

const SHY := 0.03                  # m: walls and ceilings end this far behind the face of the front, or their ends flicker through it
var world: Origin
var inside: Interiors
var burglary: Burglary = null
var _dogs: Dictionary = {}         # Room -> {node, legs, at, t}
var _panels: Dictionary = {}       # Room -> its light
var _sirens: Dictionary = {}       # Room -> AudioStreamPlayer3D
var _beep: AudioStreamPlayer3D
var _bark: AudioStreamPlayer3D
var _wail: AudioStreamWAV
var _time := 0.0
var _shown: Dictionary = {}        # Room -> {node, bulbs, lamps, more: [{mesh, lamps, of: its row in `more` of plan.gd}, ...]}
var _jobs: Dictionary = {}         # Room -> [task, box]
var _since := 0.0
var _turn := 0


func _ready() -> void:
	Materials.prepare()
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for r: Rooms.Room in _shown:
			_stand(r))
	inside.came.connect(_came)
	inside.went.connect(_went)
	for r: Rooms.Room in inside.live:
		_came(r)
	_beep = _speaker(Locks._wav(0.09, Locks._beep), 2.0, 25.0)
	_bark = _speaker(Locks._wav(0.24, Locks._woof), 4.0, 60.0)
	_wail = Locks._wav(0.8, func(t: float, _d: RandomNumberGenerator) -> float:
		return signf(sin(t * TAU * (1050.0 if t < 0.4 else 820.0))) * 0.22 + sin(t * TAU * (1050.0 if t < 0.4 else 820.0)) * 0.4)
	_wail.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_wail.loop_end = int(0.8 * Locks.RATE)
	if burglary != null:
		burglary.woof.connect(func(r: Rooms.Room) -> void:
			var s := burglary.state(r)
			var p := s.dog if s != null and s.dog != Vector3.INF else r.at
			_bark.position = world.from_world(p.x, p.y + 0.6, p.z)
			_bark.pitch_scale = 0.85 + 0.35 * float(int(r.of.seed) % 7) / 7.0
			_bark.play())


func _speaker(of: AudioStream, unit: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = of
	p.bus = &"SFX"
	p.unit_size = unit
	p.max_distance = far
	add_child(p)
	return p


func _exit_tree() -> void:
	for r: Rooms.Room in _jobs:
		WorkerThreadPool.wait_for_task_completion(int(_jobs[r][0]))
	_jobs.clear()


func _came(r: Rooms.Room) -> void:
	var box := {}
	var row := r.row
	var by_hand := r.kind != "plan"    # its walls are part of the map
	_jobs[r] = [WorkerThreadPool.add_task(func() -> void:
		box.room = _surfaces(_unmodeled(row.boxes)) if not by_hand else []
		box.more = (row.get("more", []) as Array).map(func(m: Dictionary) -> Array: return _surfaces(_unmodeled(m.boxes), float(m.at[2])))
		var colors := {}
		for k: String in row.get("colors", {}):
			var c: Array = row.colors[k]
			colors[k] = Color(c[0], c[1], c[2])
		box.shade = _surfaces(_shade(row.boxes)) if not by_hand else []
		box.kit = [KitRoom.plan(row.get("models", []), colors)] + (row.get("more", []) as Array).map(func(m: Dictionary) -> RefCounted: return KitRoom.plan(m.get("models", []), colors))
		box.lamps = _surfaces(_unmodeled(row.lamps)) if not by_hand else [], false, "room meshes"), box]


## The boxes that aren't drawn as a model (those have a sixth entry).
static func _unmodeled(boxes: Array) -> Array:
	return boxes.filter(func(b: Array) -> bool: return b.size() < 6)


## The bigger ones of those that are: they throw the shadow, a little smaller than they are, so that it doesn't fall on the model.
static func _shade(boxes: Array) -> Array:
	var out: Array = []
	for b: Array in boxes:
		var size: Array = b[1]
		if b.size() >= 6 and b[0] != "glass" and float(size[0]) + float(size[1]) + float(size[2]) > 0.7:
			out.append(["paint", size.map(func(x: float) -> float: return maxf(x - 0.05, 0.01)), b[2], b[3], 0.0])
	return out


func _went(r: Rooms.Room) -> void:
	if _jobs.has(r):
		WorkerThreadPool.wait_for_task_completion(int(_jobs[r][0]))
		_jobs.erase(r)
	if _shown.has(r):
		(_shown[r].node as Node).queue_free()
		_shown.erase(r)
	_panels.erase(r)
	for d: Dictionary in [_dogs, _sirens]:
		if d.has(r):
			((d[r].node if d == _dogs else d[r]) as Node).queue_free()
			d.erase(r)


## ground = how high the floor of these lies.
static func _surfaces(boxes: Array, ground: float = 0.0) -> Array:
	var m := Merge.new()
	for b: Array in boxes:
		var c: Array = b[3]
		if b[0] == "sheet":            # src/interiors/loft.gd: [material, corners, uv, uv2]
			var p: Array[Vector3] = []
			var uv: Array[Vector2] = []
			for k in 4:
				p.append(Vector3(b[1][1][k][0], float(b[1][1][k][1]) + float(b[2][1]), b[1][1][k][2]))
				uv.append(Vector2(b[1][2][k][0], b[1][2][k][1]))
			m.quad(StringName(b[1][0]), Merge.Class.PROPS, p, uv, Color(c[0], c[1], c[2]), Vector2(b[1][3][0], b[1][3][1]) if b[1][0] == "inner" else Vector2(0.0, -1.0))
			continue
		var size := Vector3(b[1][0], b[1][1], b[1][2])
		var at := Vector3(b[2][0], b[2][1], b[2][2])
		if b[0] == "leaves":           # a box full of them
			Garden.potted(m, at, size, Color(c[0], c[1], c[2]))
			continue
		if b[0] == "flowers":
			Garden.bunch(m, at, size, Color(c[0], c[1], c[2]))
			continue
		var out := at.z + size.z * 0.5 + SHY
		if out > 0.0 and out < SHY * 2.0 and size.z > 0.2:
			size.z -= out
			at.z -= out * 0.5
		if b[0] == "inner":
			m.box(&"inner", Merge.Class.PROPS, size, Transform3D(Basis(), at), Color(c[0], c[1], c[2]), Walls.info(size, at, float(b[4]), ground))
			continue
		m.box(StringName(b[0]), Merge.Class.PROPS, size, Transform3D(Basis(), at), Color(c[0], c[1], c[2]), Vector2(float(b[4]), -1.0 if Materials.PLAIN.has(b[0]) else 0.0))      # -1: under a roof
	return m.commit()


## The lamps of a room that are models (assets/furniture/room_light): those of one look are drawn together, near and far.
static func fixtures(lamps: Array) -> Array:
	var by: Dictionary = {}
	for b: Array in lamps:
		if b.size() >= 7:
			(by.get_or_add(int(b[5]), []) as Array).append(Transform3D(Basis(Vector3.UP, float(b[6])), Vector3(b[2][0], b[2][1], b[2][2])))
	var out: Array = []
	for look: int in by:
		var levels := Kit.meshes("furniture", "room_light", look)
		for lod in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = levels[lod][0][0]
			mm.instance_count = (by[look] as Array).size()
			for k in mm.instance_count:
				mm.set_instance_transform(k, by[look][k])
				mm.set_instance_color(k, Color.WHITE)
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.material_override = Kit.material("")
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.visibility_range_begin = SHARP * lod
			n.visibility_range_end = SHARP * (1 - lod)
			out.append(n)
	return out


static func _mesh(parts: Array) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for part: Dictionary in parts:
		for s: Array in part.surfaces:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[1])
			mesh.surface_set_material(mesh.get_surface_count() - 1, Materials.named(s[0]))
	var n := MeshInstance3D.new()
	n.mesh = mesh
	return n


func _stand(r: Rooms.Room) -> void:
	(_shown[r].node as Node3D).transform = Transform3D(Basis(Vector3.UP, r.yaw), world.from_world(r.at.x, r.at.y, r.at.z))


func _process(delta: float) -> void:
	for r: Rooms.Room in _jobs.keys():
		if WorkerThreadPool.is_task_completed(int(_jobs[r][0])):
			WorkerThreadPool.wait_for_task_completion(int(_jobs[r][0]))
			var box: Dictionary = _jobs[r][1]
			_jobs.erase(r)
			var n := Node3D.new()
			n.add_child(_mesh(box.room))
			var more: Array = []
			for k in (box.more as Array).size():         # apart: a mesh takes only so many lamps
				var part := _mesh(box.more[k])
				part.visible = false
				n.add_child(part)
				(box.kit[k + 1] as KitRoom).hang(part)
				more.append({"mesh": part, "lamps": [], "of": r.row.more[k]})
			var bulbs := _mesh(box.lamps)
			bulbs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(bulbs)
			var hung := fixtures(r.row.lamps) if r.kind == "plan" else []
			for m: MultiMeshInstance3D in hung:
				n.add_child(m)
			(box.kit[0] as KitRoom).hang(n)
			if not (box.shade as Array).is_empty():
				var shade := _mesh(box.shade)
				shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				shade.visibility_range_end = 14.0
				n.add_child(shade)
			add_child(n)
			_shown[r] = {"node": n, "bulbs": bulbs, "hung": hung, "lit": true, "lamps": [], "more": more, "kit": box.kit}
			_stand(r)
			break                      # one a frame
	_time += delta
	if burglary != null:
		for r: Rooms.Room in _shown:
			if r.kind == "plan":
				_guarded(r, delta)
	_furnish()
	_since += delta
	if _since > 0.2:
		_since = 0.0
		_by_hand()
		_light()


## m from the outside of a room, 0 = in it.
static func _off(r: Rooms.Room, eye: Vector3) -> float:
	var p := Basis(Vector3.UP, -r.yaw) * (eye - r.at)
	var size: Array = r.row.size
	var o := Vector3(maxf(absf(p.x) - float(size[0]) * 0.5, 0.0), maxf(maxf(-p.y, p.y - float(r.row.get("top", size[1]))), 0.0), maxf(maxf(p.z, -p.z - float(size[2])), 0.0))
	return o.length()


## The furniture of one room a frame looks where we are.
func _furnish() -> void:
	var cam := get_viewport().get_camera_3d()
	if _shown.is_empty() or cam == null:
		return
	_turn = (_turn + 1) % _shown.size()
	var here: Dictionary = _shown.values()[_turn]
	var eye: Vector3 = (here.node as Node3D).global_transform.affine_inverse() * cam.global_position
	(here.kit[0] as KitRoom).look(eye)
	for k in (here.more as Array).size():
		if (here.more[k].mesh as Node3D).visible:
			(here.kit[k + 1] as KitRoom).look(eye)


func _by_hand() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position + Vector3(world.offset_x, 0.0, world.offset_z)
	for r in inside.handmade:
		if not r.row.has("models"):
			continue
		var d := r.off(eye)
		var here := _shown.has(r) or _jobs.has(r)
		if d < SEEN and not here:
			_came(r)
		elif d > SEEN * 1.2 and here:
			_went(r)


## The closest rooms with somebody awake in them get lamps that shine on things.
func _light() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position + Vector3(world.offset_x, 0.0, world.offset_z)
	var close: Array = []
	for r: Rooms.Room in _shown:
		for m: Dictionary in _shown[r].more:             # there is nothing of it to be seen from outside
			(m.mesh as Node3D).visible = _in(r, eye) or m.of.name == "down" and _next_door(r, eye)
		var on := r.kind != "plan" or inside.lit(r)
		(_shown[r].bulbs as Node3D).visible = on
		if _shown[r].lit != on:
			_shown[r].lit = on
			for m: MultiMeshInstance3D in _shown[r].hung:
				for k in m.multimesh.instance_count:
					m.multimesh.set_instance_color(k, Color(1, 1, 1, 1.0 if on else 0.1))      # kit.gdshaderinc: switched off
		var d := _off(r, eye) if (_shown[r].more as Array).is_empty() or not _in(r, eye) else 0.0
		if on and d < LIT:
			close.append([d, r])
	close.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var keep: Dictionary = {}
	for k in mini(close.size(), MOST):
		keep[close[k][1]] = true
	for r: Rooms.Room in _shown:
		var here: Dictionary = _shown[r]
		_lamps(r, here.lamps, r.row.lights, keep.has(r), r.row.get("tone", [1.0, 0.94, 0.84]))
		var l := Basis(Vector3.UP, -r.yaw) * (eye - r.at)
		for m: Dictionary in here.more:                  # they only matter to whoever is on the way there or past that
			var on := keep.has(r) and _in(r, eye)
			match String(m.of.name):
				"up", "up2": on = on and l.y > float(m.of.at[2]) - 1.0 and l.y < float(m.of.at[3]) + 1.5
				"down": on = (on or _next_door(r, eye)) and l.y < 1.0
				"rear": on = on and l.z < -float(r.row.size[2]) + 2.0 and l.y > 0.0
			_lamps(r, m.lamps, m.of.lights, on, m.of.tone)


## Is that upstairs, downstairs or in the back somewhere where we aren't inside?
func hides(at: Vector3) -> bool:
	for r: Rooms.Room in _shown:
		var here: Dictionary = _shown[r]
		if (here.more as Array).is_empty() or (here.more[0].mesh as Node3D).visible or at.distance_squared_to(r.at) > 1200.0:
			continue
		var l := Basis(Vector3.UP, -r.yaw) * (at - r.at)
		if (l.y > float(r.row.size[1]) or l.y < -1.0 or l.z < -float(r.row.size[2])) and _in(r, at) and r.holds(at):
			return true
	return false


## Below, in a house whose basement leads to this one?
static func _next_door(r: Rooms.Room, eye: Vector3) -> bool:
	if r.row.has("drain"):             # through its door from the drain
		var d := r.spot_of(eye)
		if d.z > float(r.of.drain.far) - 0.2 and d.z < float(r.of.drain.far) + 4.0 and d.y < -0.4 and absf(d.x - float(r.row.drain.x)) < 30.0:
			return true
	if not r.of.has("links") or eye.y > r.at.y - 0.4 or eye.y < r.at.y - 1.0 - float(r.of.below):
		return false
	var l := r.spot_of(eye)
	return absf(l.z - float(r.of.links[0].z)) < 13.0 and (r.of.links as Array).any(func(k: Dictionary) -> bool: return l.x * float(k.x) > 0.0 and absf(l.x) < float(r.row.size[0]) * 0.5 + 25.0)


static func _in(r: Rooms.Room, eye: Vector3) -> bool:
	if not r.mouth(eye).is_empty() or r.culvert(eye):
		return true
	var l := Basis(Vector3.UP, -r.yaw) * (eye - r.at)
	var deep := float(r.row.size[2]) + (float(r.of.rear[2]) if r.of.has("rear") else 0.0)
	return absf(l.x) < float(r.row.size[0]) * 0.5 + 0.5 and l.z < 0.3 and l.z > -deep - 0.5 and l.y > -1.0 - float(r.of.get("below", 0.0)) and l.y < float(r.row.get("top", r.row.size[1])) + 0.5


func _lamps(r: Rooms.Room, there: Array, places: Array, on: bool, tone: Array) -> void:
	if on and there.is_empty():
		var dim := bool(r.row.get("dim", false))
		for p: Array in places:
			var l := OmniLight3D.new()
			l.position = Vector3(p[0], p[1], p[2])
			var low := p.size() > 3      # over one table
			l.omni_range = float(p[3]) if low else 9.0
			l.omni_attenuation = 0.9
			l.light_energy = 2.6 if low else 1.9 if dim else 2.4
			l.light_color = Color(tone[0], tone[1], tone[2]) * (Color(1.0, 0.9, 0.78) if dim else Color.WHITE)
			l.light_specular = 0.1
			l.shadow_enabled = false
			(_shown[r].node as Node).add_child(l)
			there.append(l)
	elif not on:
		for l: Node in there:
			l.queue_free()
		there.clear()


## Its alarm and its dog.
func _guarded(r: Rooms.Room, delta: float) -> void:
	var s := burglary.state(r)
	if s == null:
		return
	if s.alarm != Burglary.A.NONE and r.row.has("panel"):
		if not _panels.has(r):
			var p: Array = r.row.panel
			var out := Basis(Vector3.UP, float(p[3])) * Vector3(0, 0, 0.03)
			_panels[r] = Locks._box(_shown[r].node, Vector3(0.03, 0.03, 0.02), Vector3(p[0], p[1] + 0.09, p[2]) + out, Color(1.0, 0.06, 0.03), 4.0)
		var led: Node3D = _panels[r]
		var quick := s.alarm == Burglary.A.COUNTS
		var on := s.alarm == Burglary.A.RINGS or fmod(_time, 0.5 if s.t > 8.0 else 0.25) < 0.12 if s.alarm != Burglary.A.READY else fmod(_time, 2.5) < 0.1
		if quick and on and not led.visible:
			var at := r.spot([r.row.panel[0], r.row.panel[1], r.row.panel[2]])
			_beep.position = world.from_world(at.x, at.y, at.z)
			_beep.play()
		led.visible = on and s.alarm != Burglary.A.OFF
	if s.alarm == Burglary.A.RINGS and not _sirens.has(r):
		var p := _speaker(_wail, 9.0, 160.0)
		p.position = world.from_world(r.at.x, r.at.y + 2.6, r.at.z)
		p.play()
		_sirens[r] = p
	elif s.alarm != Burglary.A.RINGS and _sirens.has(r):
		(_sirens[r] as Node).queue_free()
		_sirens.erase(r)
	if s.dog == Vector3.INF:
		return
	if not _dogs.has(r):
		var legs: Array = []
		var coat: Color = [Color(0.10, 0.07, 0.05), Color(0.22, 0.13, 0.06), Color(0.05, 0.05, 0.055), Color(0.42, 0.36, 0.27)][int(r.of.seed) % 4]
		var n := Pursuit.dog(coat, false, legs, int(r.of.seed))
		n.scale = Vector3.ONE * (0.7 + 0.3 * float(int(r.of.seed) % 11) / 10.0)
		add_child(n)
		_dogs[r] = {"node": n, "legs": legs, "at": s.dog, "t": 0.0}
	var d: Dictionary = _dogs[r]
	var was: Vector3 = d.at
	d.at = was.lerp(s.dog, clampf(delta * 8.0, 0.0, 1.0))
	var v := ((d.at as Vector3) - was) / maxf(delta, 0.001)
	d.t = float(d.t) + v.length() * delta * 7.0
	var node: Node3D = d.node
	node.position = world.from_world(d.at.x, d.at.y, d.at.z)
	if v.length() > 0.4:
		node.rotation.y = lerp_angle(node.rotation.y, atan2(-v.x, -v.z), clampf(delta * 9.0, 0.0, 1.0))
	for k in 4:
		(d.legs[k] as Node3D).rotation.x = sin(float(d.t) + (PI if k in [1, 2] else 0.0)) * clampf(v.length() * 0.25, 0.0, 0.7)
