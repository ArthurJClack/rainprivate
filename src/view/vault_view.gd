extends Node3D
## What one sees and hears of src/crime/store_security.gd: the door of a safe that stands open or hangs in pieces, a drill on
## it, a fuse, wires that were cut, the clicks of a dial, the gate at a shop's door. Only for shops whose rooms are there.

const Origin := preload("res://src/world/origin.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Pockets := preload("res://src/crime/pockets.gd")
const Locks := preload("res://src/view/locks_view.gd")
const GunView := preload("res://src/view/gun_view.gd")
const Things := preload("res://src/view/things.gd")
const Kit := preload("res://src/render/kit_models.gd")
const Cost := preload("res://src/core/cost.gd")
const DARK := Color(0.05, 0.055, 0.06)
const STEEL := Color(0.22, 0.24, 0.25)
const DOOR := 0.64                 # m wide
const SWING := 1.95                # rad, open
const SEES := 16.0                 # m to a safe whose door is worth drawing

var world: Origin
var vault: Vault
var guns: GunView
var _on: Dictionary = {}           # Place -> {node, looks, bit, spark, hinge}
static var _parts: Dictionary = {} # what safes are made of (data/interiors/safe.json) -> [[mesh, material], ...]
var _time := 0.0
var rounds: Node = null            # src/economy/rounds.gd: the same tools on the back of a truck
var _trucks: Dictionary = {}       # car -> {node, kind, bit, body, spark}
var _backs: Dictionary = {}        # car -> [node, how it stands]
var _drills: AudioStreamPlayer3D
var _clicks: AudioStreamPlayer3D
var _gate: AudioStreamPlayer3D
var _beeps := 0.0
var _slot := -1


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for p: Vault.Place in _on:
			_stand(p))
	_drills = _speaker(Locks._wav(0.5, _whine), 3.0, 55.0)
	(_drills.stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	(_drills.stream as AudioStreamWAV).loop_end = int(0.5 * Locks.RATE)
	_clicks = _speaker(Locks._wav(0.05, Locks._pin), 1.0, 9.0)
	_gate = _speaker(Locks._wav(0.16, func(t: float, _d: RandomNumberGenerator) -> float: return sin(t * TAU * 1900.0) * 0.5 * clampf((0.13 - t) * 90.0, 0.0, 1.0)), 4.0, 45.0)
	vault.beeped.connect(func(i: int) -> void:
		var at := vault.all[i].room.at + Vector3.UP * 1.4
		_gate.position = world.from_world(at.x, at.y, at.z)
		_beeps = 1.4)
	vault.blown.connect(func(i: int) -> void:
		var at := vault.safe_at(vault.all[i])
		for k in 3:
			guns.sound.say("metal", at, 2.0 - k * 5.0, 14.0, 0.6 + 0.2 * k))


func _speaker(of: AudioStream, unit: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = of
	p.bus = &"SFX"
	p.unit_size = unit
	p.max_distance = far
	add_child(p)
	return p


## A motor under load, and teeth on steel.
static func _whine(t: float, d: RandomNumberGenerator) -> float:
	return sin(t * TAU * 172.0) * 0.22 + signf(sin(t * TAU * 344.0 + sin(t * TAU * 6.0) * 0.8)) * 0.12 + d.randf_range(-0.2, 0.2) * (0.6 + 0.4 * sin(t * TAU * 86.0))


func _process(delta: float) -> void:
	var t0 := Cost.begin()
	_time += delta
	var drills: Vault.Place = null
	var here := {}
	var eye := vault.holdup.players.mine().at() if vault.holdup.players.mine() != null else Vector3.INF
	for i in vault.holdup.active:
		var p := vault.all[i]
		var looks := [p.safe, p.drill >= 0.0, p.cut, p.fuse >= 0.0, p.full, _taken(p)]
		if not p.cut and vault.safe_at(p).distance_squared_to(eye) > SEES * SEES:
			continue
		here[p] = true
		if not _on.has(p) or _on[p].looks != looks:
			var was: int = _on[p].looks[0] if _on.has(p) else -1
			_drop(p)
			_build(p, looks)
			if was == Vault.S.SHUT and p.safe == Vault.S.OPEN and _on[p].has("hinge"):      # we saw it happen
				var hinge: Node3D = _on[p].hinge
				hinge.rotation.y = 0.0
				hinge.create_tween().tween_property(hinge, "rotation:y", -SWING, 0.9).set_trans(Tween.TRANS_SINE)
		var o: Dictionary = _on[p]
		if o.has("bit"):
			(o.bit as Node3D).rotation.z += delta * (0.0 if p.jam else 60.0)
			(o.body as Node3D).position.z = 0.31 - 0.1 * p.drill + (0.0 if p.jam else sin(_time * 90.0) * 0.002)
		if o.has("spark"):
			(o.spark as Node3D).visible = p.fuse >= 0.0 and randf() < 0.75 or p.drill >= 0.0 and not p.jam and randf() < 0.3
		if p.drill >= 0.0 and not p.jam:
			drills = p
	for p: Vault.Place in _on.keys():
		if not here.has(p):
			_drop(p)
	var truck := _tools_on_trucks(delta) if rounds != null else Vector3.INF
	if drills != null or truck != Vector3.INF:
		var at := vault.safe_at(drills) if drills != null else truck
		_drills.position = world.from_world(at.x, at.y, at.z)
		if not _drills.playing:
			_drills.play()
	elif _drills.playing:
		_drills.stop()
	if _beeps > 0.0:
		_beeps -= delta
		if not _gate.playing:
			_gate.play()
	_dial()
	Cost.end(&"vault_view", t0)


func _taken(p: Vault.Place) -> int:
	var s: RefCounted = vault.burglary.state(p.room) if vault.burglary != null else null
	return int(s.taken) if s != null else 0


## A click for every tenth of the way the needle goes.
func _dial() -> void:
	if vault.mine.is_empty():
		_slot = -1
		return
	var s := int(Pockets.needle(float(vault.mine.t), float(vault.mine.s)) * 12.0)
	if s != _slot:
		var good := absf((s + 0.5) / 12.0 - float(vault.mine.mid)) < float(vault.mine.wide) * 0.5 + 0.04
		_slot = s
		var at := vault.holdup.players.mine().at() + Vector3.UP
		_clicks.position = world.from_world(at.x, at.y, at.z)
		_clicks.pitch_scale = 0.72 if good else 1.05       # it can be heard, too
		_clicks.play()


func _drop(p: Vault.Place) -> void:
	if _on.has(p):
		(_on[p].node as Node).queue_free()
		_on.erase(p)


func _stand(p: Vault.Place) -> void:
	(_on[p].node as Node3D).transform = Transform3D(Basis(Vector3.UP, p.room.yaw), world.from_world(p.room.at.x, p.room.at.y, p.room.at.z))


func _build(p: Vault.Place, looks: Array) -> void:
	var n := Node3D.new()
	add_child(n)
	var o := {"node": n, "looks": looks}
	_on[p] = o
	if p.room.row.has("safe"):
		var g: Array = p.room.row.safe
		var front := _front(n, g, float(p.room.row.get("safe_face", 0.0)))
		var look := _look(p.room.row, g)
		o.hinge = _put_door(front, p.safe, look)
		if p.safe != Vault.S.SHUT:
			_put(front, "full" if p.full else "none", look)
		if p.safe == Vault.S.BLOWN:    # black, and the floor looks like it
			for k in 9:
				var a := k * 2.4
				Locks._box(front, Vector3(0.05 + 0.03 * (k % 3), 0.03, 0.05 + 0.02 * (k % 2)), Vector3(cos(a) * (0.2 + 0.07 * k), 0.09 - float(g[1]), 0.45 + sin(a) * 0.05 * k), DARK if k % 3 else Color(0.32, 0.36, 0.3))
			var floor_ := Node3D.new()
			floor_.position.y = 0.082 - float(g[1])
			front.add_child(floor_)
			_put(floor_, "soot")
		if p.drill >= 0.0:
			_put_drill(front, o)
		if p.fuse >= 0.0:
			_put_charge(front, o)
	var loot: Array = p.room.row.get("loot", [])
	for i in loot.size():              # a second one, in the shop itself: burglary.gd's
		if loot[i][3] == "safe" and (loot[i] as Array).size() > 4:
			var front := _front(n, loot[i], float(loot[i][4]))
			var open := int(looks[5]) & (1 << i) != 0
			var look := _look(p.room.row, loot[i])
			_put_door(front, Vault.S.OPEN if open else Vault.S.SHUT, look)
			if open:
				_put(front, "none", look)
	if p.cut and vault.wired(p):
		var w := Vault.Plan.wires(p.room.back)
		var box := Node3D.new()
		box.position = Vector3(w[0], w[1], w[2])
		box.rotation.y = float(w[3])
		n.add_child(box)
		Locks._box(box, Vector3(0.3, 0.46, 0.012), Vector3(-0.26, 0.0, 0.14), Color(0.17, 0.19, 0.17)).rotation.y = 1.0
		Locks._box(box, Vector3(0.28, 0.42, 0.012), Vector3(0, 0, 0.01), DARK)
		for k in 5:
			var l := Locks._box(box, Vector3(0.012, 0.16 + 0.03 * (k % 3), 0.012), Vector3(-0.1 + 0.05 * k, -0.08 - 0.02 * (k % 2), 0.05 + 0.01 * k), [Color(0.5, 0.05, 0.03), Color(0.05, 0.2, 0.45), Color(0.55, 0.5, 0.05), Color(0.08, 0.35, 0.1), DARK][k])
			l.rotation = Vector3(0.5, 0, 0.25 * (k - 2))
	_stand(p)


## The middle of a safe's front; g = where one works on it.
func _front(n: Node3D, g: Array, face: float) -> Node3D:
	var front := Node3D.new()
	front.rotation.y = face
	front.position = Vector3(g[0], g[1], g[2]) + front.basis * Vector3(0.0, -0.07, 0.155)
	n.add_child(front)
	return front


## Which of the safes of data/models.json stands there: the door has to match.
static func _look(row: Dictionary, g: Array) -> int:
	var best := 0
	var near := 1.0
	for m: Array in row.get("models", []):
		var d := Vector2(float(m[2][0]) - float(g[0]), float(m[2][2]) - float(g[2])).length()
		if String(m[0]) == "safe" and d < near:
			near = d
			best = int(m[1])
	return best


static func _put_door(front: Node3D, how: int, look: int = 0) -> Node3D:
	var hinge := Node3D.new()
	hinge.position = Vector3(-DOOR * 0.5, 0.01, 0.0)
	front.add_child(hinge)
	_put(hinge, "door", look)
	if how == Vault.S.OPEN:
		hinge.rotation.y = -SWING
	elif how == Vault.S.BLOWN:         # off one hinge
		hinge.rotation = Vector3(0.12, -2.3, 0.22)
	return hinge


const MODELS := {"door": "safe_door", "full": "safe_full", "none": "safe_bare"}      # data/models.json; parts of safe.json where there is none

static func _put(to: Node3D, what: String, look: int = 0) -> void:
	var n := Kit.count("furniture", String(MODELS.get(what, "")))
	if n > 0:
		to.add_child(Kit.node("furniture", MODELS[what], look % n, {}, false, Vector2(5, 12)))
		return
	if _parts.is_empty():
		var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/interiors/safe.json"))
		for k: String in ["door", "full", "none", "soot"]:
			_parts[k] = Things.pieces_of({"parts": rows[k]})
	for x: Array in _parts[what]:
		var m := MeshInstance3D.new()
		m.mesh = x[0]
		m.material_override = Things._material(x[1])
		to.add_child(m)


static func _put_drill(front: Node3D, o: Dictionary) -> void:
	var body := Node3D.new()
	body.position = Vector3(0.05, 0.02, 0.3)
	front.add_child(body)
	o.body = body
	Locks._box(body, Vector3(0.09, 0.1, 0.24), Vector3.ZERO, Color(0.62, 0.3, 0.03))
	Locks._box(body, Vector3(0.05, 0.16, 0.07), Vector3(0, -0.11, 0.06), DARK)
	Locks._box(body, Vector3(0.28, 0.03, 0.03), Vector3(0, 0.03, -0.1), STEEL)
	for k: float in [-1.0, 1.0]:   # the clamps that hold it there
		Locks._box(body, Vector3(0.03, 0.03, 0.22), Vector3(0.13 * k, 0.03, -0.2), STEEL)
	o.bit = Locks._box(body, Vector3(0.025, 0.025, 0.18), Vector3(0, 0.01, -0.2), Color(0.7, 0.7, 0.72))
	o.spark = Locks._box(front, Vector3(0.05, 0.05, 0.05), Vector3(0.05, 0.03, 0.05), Color(1.0, 0.72, 0.3), 5.0)


static func _put_charge(front: Node3D, o: Dictionary) -> void:
	Locks._box(front, Vector3(0.12, 0.2, 0.05), Vector3(0.1, 0.02, 0.08), Color(0.55, 0.5, 0.4))
	Locks._box(front, Vector3(0.012, 0.2, 0.012), Vector3(0.1, -0.16, 0.1), DARK)
	o.spark = Locks._box(front, Vector3(0.05, 0.05, 0.05), Vector3(0.1, -0.26, 0.1), Color(1.0, 0.65, 0.25), 6.0)


## The same on an armored truck. Returns where a drill is running, or INF.
func _tools_on_trucks(delta: float) -> Vector3:
	var runs := Vector3.INF
	for id: int in _trucks.keys():
		if not rounds.state.has(id) or int(rounds.state[id][0]) != int(_trucks[id].kind):
			(_trucks[id].node as Node).queue_free()
			_trucks.erase(id)
	_doors()
	for id: int in rounds.state:
		var kind := int(rounds.state[id][0])
		var r: RefCounted = rounds.cars.rows.get(id)
		if r == null or kind == rounds.Do.LOCK:
			continue
		if not _trucks.has(id):
			var n := Node3D.new()
			add_child(n)
			_trucks[id] = {"node": n, "kind": kind}
			if kind == rounds.Do.DRILL:
				_put_drill(n, _trucks[id])
			else:
				_put_charge(n, _trucks[id])
		var o: Dictionary = _trucks[id]
		var at: Vector3 = rounds.door(r)
		var stuck := bool(rounds.state[id][2])
		(o.node as Node3D).transform = Transform3D(Basis(r.q), world.from_world(at.x, at.y, at.z))
		(o.spark as Node3D).visible = not stuck and randf() < (0.3 if o.has("bit") else 0.75)
		if o.has("bit"):
			(o.bit as Node3D).rotation.z += delta * (0.0 if stuck else 60.0)
			(o.body as Node3D).position.z = 0.31 - 0.001 * int(rounds.state[id][1])
			if not stuck:
				runs = at
	return runs


## The rear doors of a truck that stands open: the dark in there, a door to each side, or black edges where they were.
func _doors() -> void:
	var here := {}
	for r: RefCounted in rounds.cars.near_:
		if String(r.model) != rounds.MODEL:
			continue
		var how := int(r.life.get("seal", 0))
		if how < rounds.Seal.OPEN and int(r.windows) & rounds.Cars.BOOT != 0:
			how = rounds.Seal.OPEN
		if how < rounds.Seal.OPEN:
			continue
		here[r.id] = true
		if not _backs.has(r.id) or int(_backs[r.id][1]) != how:
			if _backs.has(r.id):
				(_backs[r.id][0] as Node).queue_free()
			_backs[r.id] = [_open_back(r.model, how == rounds.Seal.BLOWN), how]
		(_backs[r.id][0] as Node3D).transform = Transform3D(Basis(r.q), world.from_world(r.at.x, r.at.y, r.at.z))
	for id: int in _backs.keys():
		if not here.has(id):
			(_backs[id][0] as Node).queue_free()
			_backs.erase(id)


func _open_back(model: String, blown: bool) -> Node3D:
	var s: Dictionary = rounds.Models.row(model).shape
	var n := Node3D.new()
	add_child(n)
	var low := 0.72
	var top := float(s.height) - 0.32
	var w := float(s.width) * 0.78
	var mid := Vector3(0, (low + top) * 0.5 - float(s.ride), float(s.back) + 0.01)
	Locks._box(n, Vector3(w, top - low, 0.15), mid, Color(0.012, 0.013, 0.014))
	for k in 2:                        # shelves with nothing much on them
		Locks._box(n, Vector3(w - 0.1, 0.03, 0.02), mid + Vector3(0, -0.2 + 0.5 * k, 0.08), STEEL)
	for k: float in [-1.0, 1.0]:
		if blown:
			Locks._box(n, Vector3(0.07, top - low + 0.1, 0.05), mid + Vector3(k * w * 0.5, 0, 0.07), DARK)
			continue
		var hinge := Node3D.new()
		hinge.position = mid + Vector3(k * w * 0.5, 0, 0.09)
		hinge.rotation.y = k * 1.95
		n.add_child(hinge)
		Locks._box(hinge, Vector3(w * 0.5, top - low, 0.07), Vector3(-k * w * 0.25, 0, 0), Color(0.34, 0.37, 0.35))
		Locks._box(hinge, Vector3(0.05, 0.3, 0.05), Vector3(-k * w * 0.42, -0.1, 0.05), DARK)
		for h: float in [-0.35, 0.35]:
			Locks._box(hinge, Vector3(0.09, 0.05, 0.05), Vector3(-k * w * 0.5, h * (top - low), -0.03), STEEL)
	return n
