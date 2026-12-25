extends Node3D
## Where somebody died: candles in glasses, flowers against the wall, a framed picture, as pixelated as every face, and
## their name on a card. Child of the floating origin. Which there are: persist.gd, kind "memorial" (src/pop/lifecycle.gd).
##
## A memorial: {names, id: person whose picture it is, lit: how many candles}. +z is away from the wall.

const Origin := preload("res://src/world/origin.gd")
const Persist := preload("res://src/core/persist.gd")
const People := preload("res://src/view/people.gd")
const FAR := 60.0
const PETALS := ["b8323a", "d9c23a", "e8e2d6", "a05aa8", "d97a3a"]

var world: Origin
var left: Persist
var people: People
var _nodes: Dictionary = {}        # number -> [Node3D, lit]
var _flames: Array[Node3D] = []
var _time := 0.0
static var _mats: Dictionary = {}


func _ready() -> void:
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for n: int in _nodes:
			var at: Vector3 = left.things[n].at
			(_nodes[n][0] as Node3D).position = world.from_world(at.x, at.y, at.z))


func update() -> void:
	for n: int in _nodes.keys():
		if not left.things.has(n) or int(left.things[n].lit) != int(_nodes[n][1]):
			(_nodes[n][0] as Node).queue_free()
			_nodes.erase(n)
			_flames = _flames.filter(func(f: Node3D) -> bool: return is_instance_valid(f) and not f.is_queued_for_deletion() and not f.get_parent().is_queued_for_deletion())
	for n: int in left.things:
		if left.things[n].k == "memorial" and not _nodes.has(n):
			_nodes[n] = [_build(n, left.things[n]), int(left.things[n].lit)]
	_time += get_process_delta_time()
	for i in _flames.size():
		_flames[i].scale = Vector3(1.0, 1.0 + 0.25 * sin(_time * 9.0 + i * 2.1) * sin(_time * 5.3 + i), 1.0)


func _build(n: int, t: Dictionary) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var at: Vector3 = t.at
	root.position = world.from_world(at.x, at.y, at.z)
	root.rotation.y = float(t.yaw)
	var dice := RandomNumberGenerator.new()
	dice.seed = n
	# The picture, leaning on the wall.
	var frame := _box(root, Vector3(0.24, 0.30, 0.02), Vector3(0, 0.16, 0.05), Color(0.07, 0.05, 0.04))
	frame.rotation.x = -0.2
	var photo := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.19, 0.24)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _portrait(int(t.id))
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 0.35
	quad.material = m
	photo.mesh = quad
	photo.position.z = 0.0115
	photo.visibility_range_end = FAR
	frame.add_child(photo)
	# The card.
	var names: Array = t.names
	var card := _box(root, Vector3(0.34, 0.13, 0.006), Vector3(0.36, 0.075, 0.09), Color(0.78, 0.75, 0.66))
	card.rotation = Vector3(-0.25, -0.12, 0.02)
	var l := Label3D.new()
	l.text = "%s%s" % [String(names[0]).to_upper(), "" if names.size() == 1 else "\nAND %d MORE" % (names.size() - 1)]
	l.font_size = 34
	l.outline_size = 0
	l.pixel_size = minf(0.31 / maxf(String(names[0]).length() * 21.0, 1.0), 0.0011)
	l.modulate = Color(0.05, 0.05, 0.09)
	l.position.z = 0.005
	card.add_child(l)
	# Flowers lying across each other.
	for k in 3 + mini(int(t.lit) / 2, 4):
		var x := dice.randf_range(-0.62, 0.55)
		var stem := _box(root, Vector3(0.05, 0.03, 0.34), Vector3(x, 0.022 + 0.012 * (k % 3), dice.randf_range(0.2, 0.36)), Color(0.05, 0.11, 0.04))
		stem.rotation.y = dice.randf_range(-0.9, 0.9)
		var color := Color(String(PETALS[dice.randi() % PETALS.size()]))
		for j in 4:
			_box(stem, Vector3(0.05, 0.045, 0.05), Vector3(dice.randf_range(-0.05, 0.05), dice.randf_range(0.0, 0.03), 0.16 + dice.randf_range(-0.03, 0.04)), color).rotation = Vector3(dice.randf(), dice.randf(), 0)
		_box(stem, Vector3(0.075, 0.04, 0.11), Vector3(0, 0, -0.05), Color(0.50, 0.46, 0.38))
	# Candles.
	for k in int(t.lit):
		var a := (k + 0.5) / float(t.lit) * PI
		var spot := Vector3(cos(a) * (0.62 + 0.1 * (k % 2)), 0, 0.10 + sin(a) * (0.42 + 0.12 * (k % 2)))
		var tall := dice.randf_range(0.09, 0.17)
		var glass := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.032
		c.bottom_radius = 0.028
		c.height = tall
		c.radial_segments = 7
		c.rings = 1
		c.material = _flat([Color(0.5, 0.05, 0.04), Color(0.72, 0.68, 0.56), Color(0.08, 0.12, 0.35)][dice.randi() % 3], 0.6)
		glass.mesh = c
		glass.position = spot + Vector3.UP * tall * 0.5
		glass.visibility_range_end = FAR
		root.add_child(glass)
		var fire := _box(root, Vector3(0.012, 0.034, 0.012), spot + Vector3.UP * (tall + 0.014), Color(1.0, 0.72, 0.28), 5.0)
		_flames.append(fire)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.62, 0.28)
	glow.light_energy = 0.22 + 0.05 * int(t.lit)
	glow.omni_range = 3.2
	glow.position = Vector3(0, 0.42, 0.45)
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 26.0
	glow.distance_fade_length = 8.0
	root.add_child(glow)
	return root


func _box(to: Node3D, size: Vector3, at: Vector3, color: Color, shine: float = 0.0) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = _flat(color, shine)
	n.mesh = b
	n.position = at
	n.visibility_range_end = FAR
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(n)
	return n


static func _flat(c: Color, shine: float) -> StandardMaterial3D:
	var key := [c, shine]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.85
		if shine > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = shine
		_mats[key] = m
	return _mats[key]


## Head and shoulders in a few blocks of what they looked like. Nobody has a face, here neither.
func _portrait(id: int) -> ImageTexture:
	var o := people._outfit(id)
	var skin: Color = (o.skin as Color).linear_to_srgb()
	var hair: Color = (o.hair as Color).linear_to_srgb()
	var top: Color = (o.top as Color).linear_to_srgb()
	var img := Image.create_empty(12, 15, false, Image.FORMAT_RGB8)
	var dice := RandomNumberGenerator.new()
	dice.seed = id
	for y in 15:
		for x in 12:
			var c := Color(0.42, 0.50, 0.56).darkened(y * 0.02)
			var dx := absf(x - 5.5)
			if y >= 11 and dx < 2.0 + (y - 10) * 1.6:
				c = top
			elif y >= 9 and dx < 1.6:
				c = skin.darkened(0.15)
			elif y >= 3 and y < 11 and dx < (3.0 if y > 4 and y < 9 else 2.2):
				c = skin
				if y < 5 or dx > 2.2 and y < 8:
					c = hair
			img.set_pixel(x, y, c.lightened(dice.randf_range(0.0, 0.09)).darkened(dice.randf_range(0.0, 0.12)))
	return ImageTexture.create_from_image(img)
