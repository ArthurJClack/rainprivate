extends Node3D
## The pictures of thieves by the till (src/crime/board.gd): what the camera over the counter made of them, printed on cheap paper, in a
## little stand. Drawn by code from the colors they wore. No face, only the coarse squares a face gets everywhere in this game.

const Origin := preload("res://src/world/origin.gd")
const Board := preload("res://src/crime/board.gd")
const Cost := preload("res://src/core/cost.gd")
const EVERY := 12                  # frames
const SEES := 22.0                 # m
const MOST := 2                    # of them stand there, the newest
const W := 60
const H := 80
const WIDE := 0.15                 # m
const TALL := 0.2
const LEANS := 0.22                # rad

var world: Origin
var board: Board
var _on: Dictionary = {}           # number of the shop -> [what is shown, [[node, foot, yaw], ...]]
var _paper: Dictionary = {}        # look -> material
var _sheet := QuadMesh.new()
var _back := BoxMesh.new()
var _plastic := StandardMaterial3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_sheet.size = Vector2(WIDE, TALL)
	_back.size = Vector3(WIDE + 0.012, TALL + 0.012, 0.004)
	_plastic.albedo_color = Color("23252a")
	_plastic.roughness = 0.45
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for i: int in _on:
			for o: Array in _on[i][1]:
				_stand(o))


func _process(_delta: float) -> void:
	if Engine.get_process_frames() % EVERY != 3:
		return
	var t0 := Cost.begin()
	var near := {}
	var eye := get_viewport().get_camera_3d()
	if eye != null and not board.shown.is_empty():
		var w := world.to_world(eye.global_position)
		for i: int in board.shown:
			var p := board.vault.all[i]
			if not p.room.ready or not p.room.row.has("register") or p.room.off(Vector3(w[0], w[1], w[2])) > SEES:
				continue
			near[i] = true
			if not _on.has(i) or _on[i][0] != board.shown[i]:
				_drop(i)
				_put(i)
	for i: int in _on.keys():
		if not near.has(i):
			_drop(i)
	Cost.end(&"board_view", t0)


func _put(i: int) -> void:
	var list: Array = board.shown[i]
	var out: Array = []
	for n in mini(list.size(), MOST):
		var node := Node3D.new()
		var sheet := MeshInstance3D.new()
		sheet.mesh = _sheet
		sheet.material_override = _print(list[-1 - n])
		sheet.position = Vector3(0, TALL * 0.5 + 0.008, 0.003)
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var back := MeshInstance3D.new()
		back.mesh = _back
		back.material_override = _plastic
		back.position = Vector3(0, TALL * 0.5 + 0.008, 0)
		var foot := MeshInstance3D.new()
		foot.mesh = _back
		foot.material_override = _plastic
		foot.transform = Transform3D(Basis(Vector3.RIGHT, 0.75).scaled_local(Vector3(0.5, 0.62, 1.0)), Vector3(0, 0.066, -0.054))
		for m: MeshInstance3D in [sheet, back, foot]:
			node.add_child(m)
		add_child(node)
		var at := Board.where(board.vault.all[i], n)
		out.append([node, at[0], at[1]])
		_stand(out[-1])
	_on[i] = [list, out]


func _stand(o: Array) -> void:
	var at: Vector3 = o[1]
	(o[0] as Node3D).transform = Transform3D(Basis(Vector3.UP, float(o[2])) * Basis(Vector3.RIGHT, -LEANS), world.from_world(at.x, at.y, at.z))


func _drop(i: int) -> void:
	if _on.has(i):
		for o: Array in _on[i][1]:
			(o[0] as Node).queue_free()
		_on.erase(i)


## look: [top, pants, head, covered, from a camera]
func _print(look: Array) -> StandardMaterial3D:
	if _paper.has(look):
		return _paper[look]
	var image := Image.create_empty(W, H, false, Image.FORMAT_RGB8)
	var top := Color.hex(int(look[0]))
	var pants := Color.hex(int(look[1]))
	var head := Color.hex(int(look[2]))
	var taped := bool(look[4])
	var grain := RandomNumberGenerator.new()      # looks only
	grain.seed = hash(look)
	for y in H:
		for x in W:
			var c := Color("eeebe2")
			if x >= 4 and x < W - 4 and y >= 4 and y < 64:
				var u := (float(x) - W * 0.5 - 2.0) * 0.8
				var v := (float(y) - 4.0) * 0.8 + 2.0
				c = Color(0.42, 0.44, 0.42) if taped else Color(0.8, 0.79, 0.74)
				if taped and (x > 45 and int(v) % 11 < 8 or v > 42.0 and x < 17):      # shelves behind them, the end of the counter
					c = Color(0.31, 0.32, 0.31) if v <= 42.0 else Color(0.25, 0.24, 0.23)
				if absf(u) < 8.5 and v >= 45.0:
					c = pants if absf(u) > 0.9 or v < 48.0 else pants.darkened(0.4)
				if v >= 23.0 and v < 48.0 and absf(u) < minf(13.0, 6.0 + (v - 21.0) * 2.2):
					c = top.darkened(0.45) if absf(absf(u) - 8.8) < 0.5 and v > 29.0 else top.darkened(0.18) if absf(u) > 8.8 else top      # arms along the sides
				if Vector2(u * 1.15, v - 15.0).length() < 8.0:
					var q := (int(x) / 4 * 7 + int(y) / 4 * 13) % 5      # squares, no face
					c = Color(0.55, 0.45, 0.38).lightened(q * 0.05)
					if bool(look[3]) and v > 14.0:
						c = Color(0.1, 0.1, 0.11)
					if v < 11.0:
						c = head
				if taped:
					c = c.lerp(Color(c.get_luminance(), c.get_luminance(), c.get_luminance()), 0.3)
					c = c.darkened(0.14 if y % 3 == 0 else 0.0)
				var g := grain.randf_range(-0.05, 0.05) * (1.0 if taped else 0.5)
				c = Color(c.r + g, c.g + g, c.b + g)
				if taped and y >= 59 and y < 62 and x > 6 and x < 26 and x % 3 != 0:      # the time, too small to read
					c = Color(0.92, 0.92, 0.86)
			elif y >= 67 and y < 73 and x >= 9 and x < W - 9:      # a thick red line of marker under it
				c = Color(0.72, 0.1, 0.09) if y + int(sin(x * 0.35) * 1.4) in [69, 70, 71] else c
			image.set_pixel(x, y, c)
	image.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(image)
	m.roughness = 0.85
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if _paper.size() > 24:
		_paper.clear()
	_paper[look] = m
	return m
