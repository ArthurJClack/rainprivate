extends Node3D
## What one sees and hears of src/crime/store_security.gd: the door of a safe that stands open or hangs in pieces, a drill on
## it, a fuse, wires that were cut, the clicks of a dial, the gate at a shop's door. Only for shops whose rooms are there.

const Origin := preload("res://src/world/origin.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Pockets := preload("res://src/crime/pockets.gd")
const Locks := preload("res://src/view/locks_view.gd")
const GunView := preload("res://src/view/gun_view.gd")
const Cost := preload("res://src/core/cost.gd")
const DARK := Color(0.05, 0.055, 0.06)
const STEEL := Color(0.22, 0.24, 0.25)
const DOOR := Vector3(0.66, 0.9, 0.05)

var world: Origin
var vault: Vault
var guns: GunView
var _on: Dictionary = {}           # Place -> {node, looks, bit, spark}
var _time := 0.0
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
	for i in vault.holdup.active:
		var p := vault.all[i]
		var looks := [p.safe, p.drill >= 0.0, p.cut, p.fuse >= 0.0]
		if looks == [Vault.S.SHUT, false, false, false]:
			continue
		here[p] = true
		if not _on.has(p) or _on[p].looks != looks:
			_drop(p)
			_build(p, looks)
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
	if drills != null:
		var at := vault.safe_at(drills)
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
		var front := Node3D.new()
		front.rotation.y = float(p.room.row.get("safe_face", 0.0))
		front.position = Vector3(g[0], g[1], g[2]) + front.basis * Vector3(0.0, -0.07, 0.155)
		n.add_child(front)
		if p.safe != Vault.S.SHUT:
			Locks._box(front, Vector3(0.62, 0.86, 0.02), Vector3(0, 0, 0.0), Color(0.012, 0.012, 0.014))      # the hole
			Locks._box(front, Vector3(0.62, 0.02, 0.03), Vector3(0, 0.0, 0.01), STEEL)
			var hinge := Node3D.new()
			hinge.position = Vector3(-DOOR.x * 0.5, 0, 0.05)
			front.add_child(hinge)
			if p.safe == Vault.S.OPEN:
				hinge.rotation.y = -1.9
				Locks._box(hinge, DOOR, Vector3(DOOR.x * 0.5, 0, 0), STEEL)
				Locks._box(hinge, Vector3(0.1, 0.1, 0.05), Vector3(DOOR.x * 0.55, 0.05, 0.05), Color(0.55, 0.55, 0.52))
				for k in 3:
					Locks._box(hinge, Vector3(0.05, 0.03, 0.03), Vector3(DOOR.x + 0.01, -0.3 + 0.3 * k, 0), Color(0.6, 0.6, 0.58))
			else:                      # off one hinge, black, and the floor looks like it
				hinge.rotation = Vector3(0.12, -2.3, 0.3)
				Locks._box(hinge, DOOR, Vector3(DOOR.x * 0.5, -0.03, 0), DARK)
				for k in 9:
					var a := k * 2.4
					Locks._box(front, Vector3(0.05 + 0.03 * (k % 3), 0.03, 0.05 + 0.02 * (k % 2)), Vector3(cos(a) * (0.2 + 0.07 * k), 0.09 - float(g[1]), 0.45 + sin(a) * 0.05 * k), DARK if k % 3 else Color(0.32, 0.36, 0.3))
				Locks._box(front, Vector3(0.95, 0.004, 0.8), Vector3(0, 0.082 - float(g[1]), 0.5), Color(0.03, 0.028, 0.026))
		if p.drill >= 0.0:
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
		if p.fuse >= 0.0:
			Locks._box(front, Vector3(0.12, 0.2, 0.05), Vector3(0.1, 0.02, 0.08), Color(0.55, 0.5, 0.4))
			Locks._box(front, Vector3(0.012, 0.2, 0.012), Vector3(0.1, -0.16, 0.1), DARK)
			o.spark = Locks._box(front, Vector3(0.05, 0.05, 0.05), Vector3(0.1, -0.26, 0.1), Color(1.0, 0.65, 0.25), 6.0)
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
