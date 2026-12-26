extends Node3D
## The picture in a manager's office and what hides behind it (src/crime/strongbox.gd): the picture swings aside, the little door
## opens, and what is left in there lies on its shelf. Which picture hangs there follows from the address.

const Origin := preload("res://src/world/origin.gd")
const Strongbox := preload("res://src/crime/strongbox.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Materials := preload("res://src/view/materials.gd")
const GunView := preload("res://src/view/gun_view.gd")
const Cost := preload("res://src/core/cost.gd")
const SEES := 18.0                 # m
const WALL := -0.2                 # from where one works on it to the wall
const W := 0.62                    # the picture
const H := 0.46
const DOOR := 0.3                  # the box behind it
const DEEP := 0.13
const ASIDE := 2.0                 # rad
const STEEL := Color(0.3, 0.31, 0.32)
const DARK := Color(0.02, 0.022, 0.024)
const GILT := [Color(0.42, 0.28, 0.08), Color(0.14, 0.07, 0.035), Color(0.05, 0.045, 0.04)]

var world: Origin
var strongbox: Strongbox
var guns: GunView
var _on: Dictionary = {}           # Vault.Place -> {node, picture, door, looks}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Materials.prepare()
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for p: Vault.Place in _on:
			_stand(p))


func _stand(p: Vault.Place) -> void:
	(_on[p].node as Node3D).transform = Transform3D(Basis(Vector3.UP, p.room.yaw), world.from_world(p.room.at.x, p.room.at.y, p.room.at.z))


func _process(delta: float) -> void:
	var t0 := Cost.begin()
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var w := world.to_world(eye.global_position)
	var from := Vector3(w[0], w[1], w[2])
	for i in strongbox.vault.holdup.active:
		var p := strongbox.vault.all[i]
		if not p.room.ready or p.room.off(from) > SEES + 12.0:
			continue
		var s := Strongbox.spot(p.room)
		if s.is_empty() or p.room.spot(s).distance_squared_to(from) > SEES * SEES:
			continue
		var b := strongbox.box(p)
		var looks := [b.n, b.gone, b.paid, b.drilled] if b != null else [0, 0, 0, false]
		if not _on.has(p):
			_on[p] = _made(p, s, looks)
			_stand(p)
			_swing(p, b, 1.0)
		elif _on[p].looks != looks:
			_drop(p)
			_on[p] = _made(p, s, looks)
			_stand(p)
			_swing(p, b, 1.0)
	for p: Vault.Place in _on.keys():
		if not strongbox.vault.holdup.active.has(p.i) or strongbox.where(p).distance_squared_to(from) > (SEES + 2.0) * (SEES + 2.0):
			_drop(p)
		else:
			_swing(p, strongbox.box(p), minf(delta * 5.0, 1.0))
	Cost.end(&"strongbox_view", t0)


## Closer to how it should hang, by k of the way.
func _swing(p: Vault.Place, b: Strongbox.Box, k: float) -> void:
	var o: Dictionary = _on[p]
	for x: Array in [["picture", ASIDE if b != null and b.aside else 0.0], ["door", 1.9 if b != null and b.open else 0.0]]:
		var n: Node3D = o[x[0]]
		if n == null or is_equal_approx(n.rotation.y, -float(x[1])):
			continue
		if k < 1.0 and not o.get("said_%s_%s" % x, false):
			o["said_%s_%s" % x] = true
			guns.sound.say("wood" if x[0] == "picture" else "metal", strongbox.where(p), -14.0, 4.0, 1.3)
		n.rotation.y = lerpf(n.rotation.y, -float(x[1]), k)
		if absf(n.rotation.y + float(x[1])) < 0.004:
			n.rotation.y = -float(x[1])


func _drop(p: Vault.Place) -> void:
	if _on.has(p):
		(_on[p].node as Node).queue_free()
		_on.erase(p)


func _made(p: Vault.Place, s: Array, looks: Array) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var front := Node3D.new()
	front.position = Vector3(s[0], s[1], s[2])
	front.rotation.y = float(s[4])
	n.add_child(front)
	var o := {"node": n, "looks": looks, "picture": null, "door": null}
	var there := Strongbox.real(p.id)
	var m := Merge.new()
	if there:
		_shell(m)
		_inside(m, strongbox.left(p), hash(p.id))
		if bool(looks[3]):
			for k in 7:                    # what the drill threw out
				_box(m, Vector3(0.012, 0.008, 0.012), Vector3(-0.12 + 0.04 * k, 0.09 - float(s[1]), WALL + 0.12 + 0.03 * (k % 3)), STEEL * 1.4)
	else:
		_box(m, Vector3(W - 0.04, H - 0.04, 0.004), Vector3(0, 0, WALL + 0.004), Color(0.5, 0.47, 0.42))      # where the sun didn't get to
	_add(front, m)
	# The picture, from its left edge.
	var hinge := Node3D.new()
	hinge.position = Vector3(-W * 0.5, 0.0, WALL + (DEEP + 0.03 if there else 0.02))
	front.add_child(hinge)
	m = Merge.new()
	_paint(m, hash([p.id, "picture"]), there)
	_add(hinge, m)
	o.picture = hinge
	if there:
		var d := Node3D.new()
		d.position = Vector3(-DOOR * 0.5, 0.0, WALL + DEEP)
		front.add_child(d)
		m = Merge.new()
		_door(m, bool(looks[3]))
		_add(d, m)
		o.door = d
	return o


static func _box(m: Merge, size: Vector3, at: Vector3, c: Color, turn: float = 0.0, glow: float = 0.0) -> void:
	m.box(&"glow" if glow > 0.0 else &"paint", Merge.Class.PROPS, size, Transform3D(Basis(Vector3.BACK, turn), at), c, Vector2(glow, 0.0))


static func _add(to: Node3D, m: Merge) -> void:
	var mesh := ArrayMesh.new()
	for part: Dictionary in m.commit():
		for x: Array in part.surfaces:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, x[1])
			mesh.surface_set_material(mesh.get_surface_count() - 1, Materials.named(x[0]))
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = SEES + 6.0
	to.add_child(n)


## Four sides and a back; the front is the door's.
static func _shell(m: Merge) -> void:
	var z := WALL + DEEP * 0.5
	for k: float in [-1.0, 1.0]:
		_box(m, Vector3(0.02, DOOR + 0.04, DEEP), Vector3(k * (DOOR * 0.5 + 0.01), 0, z), STEEL * 0.6)
		_box(m, Vector3(DOOR + 0.04, 0.02, DEEP), Vector3(0, k * (DOOR * 0.5 + 0.01), z), STEEL * 0.6)
	_box(m, Vector3(DOOR, DOOR, 0.006), Vector3(0, 0, WALL + 0.004), DARK)
	_box(m, Vector3(DOOR, 0.008, DEEP - 0.02), Vector3(0, 0.0, z - 0.008), STEEL * 0.5)


## The money below, the rest on the shelf, the books upright beside it.
static func _inside(m: Merge, has: Dictionary, seed_: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_
	var low := -DOOR * 0.5 + 0.002
	for k in clampi(ceili(float(has.money) / 260.0), 0, 12):
		var at := Vector3(-0.095 + 0.075 * (k % 3), low + 0.011 + 0.022 * (k / 3), WALL + 0.055 + dice.randf() * 0.006)
		_box(m, Vector3(0.066, 0.02, 0.09), at, Color(0.12, 0.19, 0.1) * dice.randf_range(0.85, 1.2), dice.randf_range(-0.05, 0.05))
		_box(m, Vector3(0.02, 0.0215, 0.091), at, Color(0.62, 0.56, 0.42))
	if bool(has.books):
		for k in 2:
			_box(m, Vector3(0.026, 0.125, 0.09), Vector3(0.105 + 0.029 * k, low + 0.064, WALL + 0.056), [Color(0.3, 0.03, 0.03), Color(0.03, 0.06, 0.16)][k])
			_box(m, Vector3(0.014, 0.03, 0.002), Vector3(0.105 + 0.029 * k, low + 0.09, WALL + 0.102), Color(0.6, 0.55, 0.42))
	for k in (has.things as Array).size():
		var name_ := String(has.things[k][0])
		var at := Vector3(-0.08 + 0.13 * k, 0.005, WALL + 0.06)
		if name_ in ["BEARER BONDS", "BLANK PASSPORTS", "ENVELOPE OF FOREIGN BILLS", "DEED TO A FISHING BOAT"]:
			var c: Color = {"BLANK PASSPORTS": Color(0.05, 0.09, 0.2), "ENVELOPE OF FOREIGN BILLS": Color(0.5, 0.38, 0.2)}.get(name_, Color(0.68, 0.65, 0.56))
			for j in 3:
				_box(m, Vector3(0.1, 0.007, 0.085), at + Vector3(dice.randf_range(-0.005, 0.005), 0.004 + 0.008 * j, 0), c * dice.randf_range(0.85, 1.1))
			_box(m, Vector3(0.1, 0.004, 0.012), at + Vector3(0, 0.027, 0), Color(0.4, 0.04, 0.04))
		else:
			_box(m, Vector3(0.07, 0.03, 0.06), at + Vector3(0, 0.015, 0), Color(0.03, 0.035, 0.08))
			_box(m, Vector3(0.03, 0.012, 0.03), at + Vector3(0, 0.036, 0), Color(0.75, 0.55, 0.16), 0.0, 0.25)


static func _door(m: Merge, drilled: bool) -> void:
	var mid := DOOR * 0.5
	_box(m, Vector3(DOOR - 0.004, DOOR - 0.004, 0.014), Vector3(mid, 0, 0), STEEL * 0.75)
	_box(m, Vector3(DOOR - 0.05, DOOR - 0.05, 0.006), Vector3(mid, 0, 0.009), STEEL)
	for k in 6:                        # a dial of six squares is round enough
		_box(m, Vector3(0.072, 0.072, 0.014), Vector3(mid, 0.03, 0.017), DARK, k * PI / 12.0)
		_box(m, Vector3(0.036, 0.036, 0.014), Vector3(mid, 0.03, 0.027), STEEL * 1.4, k * PI / 12.0)
	for k in 12:
		var a := k * TAU / 12.0
		_box(m, Vector3(0.003, 0.008, 0.002), Vector3(mid + sin(a) * 0.029, 0.03 + cos(a) * 0.029, 0.0245), Color(0.8, 0.8, 0.78), -a)
	_box(m, Vector3(0.09, 0.014, 0.014), Vector3(mid + 0.05, -0.075, 0.03), STEEL * 1.5)
	_box(m, Vector3(0.022, 0.022, 0.024), Vector3(mid + 0.09, -0.075, 0.02), STEEL)
	for k: float in [-0.1, 0.1]:
		_box(m, Vector3(0.02, 0.04, 0.02), Vector3(0.0, k, 0.004), STEEL * 1.2)
	if drilled:
		_box(m, Vector3(0.022, 0.022, 0.002), Vector3(mid + 0.055, 0.03, 0.0135), Color(0.004, 0.004, 0.004), 0.78)
		_box(m, Vector3(0.05, 0.04, 0.001), Vector3(mid + 0.055, 0.0, 0.0135), DARK, 0.3)


## A frame and what somebody painted, all boxes: the sea, mountains, a lighthouse, or something modern.
static func _paint(m: Merge, seed_: int, deep: bool) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_
	var frame: Color = GILT[dice.randi() % GILT.size()]
	var mid := Vector3(W * 0.5, 0, 0)
	for k: float in [-1.0, 1.0]:
		_box(m, Vector3(W, 0.045, 0.03), mid + Vector3(0, k * (H * 0.5 - 0.022), 0.004), frame)
		_box(m, Vector3(0.045, H, 0.03), mid + Vector3(k * (W * 0.5 - 0.022), 0, 0.004), frame)
		_box(m, Vector3(W - 0.07, 0.01, 0.034), mid + Vector3(0, k * (H * 0.5 - 0.045), 0.004), frame * 1.5)
		if deep:                           # sides that hide how far it stands off the wall
			_box(m, Vector3(W, 0.012, DEEP), mid + Vector3(0, k * (H * 0.5 - 0.006), -DEEP * 0.5 - 0.008), frame * 0.6)
			_box(m, Vector3(0.012, H, DEEP), mid + Vector3(k * (W * 0.5 - 0.006), 0, -DEEP * 0.5 - 0.008), frame * 0.6)
	var w := W - 0.08
	var h := H - 0.08
	# layer: what lies on what, 4 mm each, as meshes here don't know less. What doesn't overlap can share one.
	var put := func(layer: int, size: Vector2, at: Vector2, c: Color, turn: float = 0.0) -> void:
		_box(m, Vector3(size.x, size.y, 0.004), mid + Vector3(at.x, at.y, -0.016 + 0.004 * layer), c, turn)
	var sky: Color = [Color(0.36, 0.45, 0.5), Color(0.55, 0.36, 0.2), Color(0.16, 0.2, 0.28)][dice.randi() % 3]
	put.call(0, Vector2(w, h), Vector2.ZERO, sky)
	_box(m, Vector3(w + 0.01, h + 0.01, 0.004), mid + Vector3(0, 0, -0.021), Color(0.3, 0.2, 0.11))      # its back, for when it hangs open
	_box(m, Vector3(0.035, h, 0.01), mid + Vector3(0, 0, -0.027), Color(0.42, 0.3, 0.17))
	_box(m, Vector3(0.09, 0.05, 0.002), mid + Vector3(0.12, 0.1, -0.024), Color(0.7, 0.66, 0.55))
	match dice.randi() % 4:
		0:                                 # a boat, and weather
			for k in 4:
				put.call(1, Vector2(w, 0.03), Vector2(0, 0.02 + 0.045 * k), sky.lightened(0.05 * (4 - k)))
			put.call(2, Vector2(w, h * 0.45), Vector2(0, -h * 0.275), Color(0.05, 0.12, 0.15))
			for k in 9:
				put.call(3, Vector2(dice.randf_range(0.04, 0.12), 0.005), Vector2(dice.randf_range(-0.2, 0.2), dice.randf_range(-0.17, -0.03)), Color(0.3, 0.4, 0.42))
			var x := dice.randf_range(-0.1, 0.1)
			put.call(4, Vector2(0.12, 0.022), Vector2(x, -0.03), Color(0.25, 0.05, 0.03))
			put.call(5, Vector2(0.006, 0.13), Vector2(x, 0.04), Color(0.1, 0.07, 0.04))
			put.call(5, Vector2(0.05, 0.09), Vector2(x + 0.03, 0.045), Color(0.7, 0.66, 0.55))
			put.call(6, Vector2(0.03, 0.06), Vector2(x - 0.024, 0.03), Color(0.6, 0.56, 0.46))
		1:                                 # mountains with snow on them
			for k in 3:
				var x := -0.17 + 0.17 * k
				var s := dice.randf_range(0.17, 0.24)
				put.call(1 + k, Vector2(s, s), Vector2(x, -0.06), Color(0.14, 0.17, 0.22), PI * 0.25)
				put.call(4, Vector2(s * 0.3, s * 0.3), Vector2(x, -0.06 + s * 0.49), Color(0.75, 0.78, 0.8), PI * 0.25)
			put.call(5, Vector2(w, 0.13), Vector2(0, -0.125), Color(0.05, 0.1, 0.05))
			for k in 11:
				put.call(6, Vector2(0.016, dice.randf_range(0.03, 0.08)), Vector2(-0.24 + 0.048 * k, -0.06), Color(0.025, 0.06, 0.035))
		2:                                 # a lighthouse
			put.call(1, Vector2(w, 0.12), Vector2(0, -0.13), Color(0.06, 0.13, 0.17))
			put.call(2, Vector2(0.24, 0.07), Vector2(0.12, -0.1), Color(0.1, 0.09, 0.07))
			for k in 5:
				put.call(3, Vector2(0.046 - 0.004 * k, 0.034), Vector2(0.12, -0.05 + 0.033 * k), Color(0.7, 0.68, 0.62) if k % 2 == 0 else Color(0.4, 0.05, 0.04))
			put.call(4, Vector2(0.03, 0.026), Vector2(0.12, 0.112), Color(0.9, 0.75, 0.3))
			put.call(1, Vector2(0.26, 0.014), Vector2(-0.03, 0.105), sky.lightened(0.25), 0.05)
		_:                                 # something modern
			for k in 7:
				var c := Color.from_hsv(dice.randf(), dice.randf_range(0.3, 0.8), dice.randf_range(0.1, 0.6))
				put.call(1 + k, Vector2(dice.randf_range(0.03, 0.14), dice.randf_range(0.03, 0.14)), Vector2(dice.randf_range(-0.15, 0.15), dice.randf_range(-0.08, 0.08)), c, [0.0, 0.3, PI * 0.25][dice.randi() % 3])
