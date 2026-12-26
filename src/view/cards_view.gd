extends Node3D
## What lies on the card tables of src/economy/cards.gd: cards, chips by the hundred, the bills left behind when everybody ran,
## and the sounds of it. One mesh a table, made anew when somebody did something.

const Origin := preload("res://src/world/origin.gd")
const Cards := preload("res://src/economy/cards.gd")
const Art := preload("res://src/view/card_art.gd")
const Locks := preload("res://src/view/locks_view.gd")
const Cost := preload("res://src/core/cost.gd")
const FAR := 24.0
const CARD := Vector2(0.07, 0.0994)
const TILE := Vector2i(100, 142)   # px of one card on the picture, 13 to a row, the backs in the fifth
const CHIP := 0.02                 # m, its radius
const CHIPS := [Color(0.62, 0.6, 0.54), Color(0.42, 0.03, 0.03), Color(0.03, 0.12, 0.34), Color(0.03, 0.03, 0.035)]      # half a bet, and each worth FIVE of the one before
const FIVE := 5
const MOST := 12                   # in one pile

class Atlas extends Control:
	func _draw() -> void:
		for c in 53:
			var at := Vector2(c % 13 * TILE.x, c / 13 * TILE.y)
			Art.face(self, Rect2(at, TILE).grow(-1.0), c if c < 52 else -1)

var world: Origin
var cards: Cards
var _on: Dictionary = {}           # Table -> [node, what it shows]
var _paper := StandardMaterial3D.new()
var _clay := StandardMaterial3D.new()
var _sounds: Dictionary = {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var port := SubViewport.new()
	port.size = Vector2i(TILE.x * 13, TILE.y * 5)
	port.transparent_bg = true
	port.disable_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ONCE
	port.add_child(Atlas.new())
	add_child(port)
	_paper.albedo_texture = port.get_texture()
	_paper.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_paper.roughness = 0.55
	_clay.vertex_color_use_as_albedo = true
	_clay.roughness = 0.5
	var flick := func(t: float, d: RandomNumberGenerator) -> float: return d.randf_range(-1.0, 1.0) * 0.5 * exp(-t * 70.0) * minf(t * 900.0, 1.0)
	var clay := func(t: float, d: RandomNumberGenerator) -> float:
		var out := 0.0
		for k in 4:                    # one chip after the other
			var s := t - k * 0.045 - 0.008 * sin(k * 5.0)
			if s > 0.0:
				out += (sin(s * TAU * (2900.0 + 310.0 * k)) * 0.3 + sin(s * TAU * 4700.0) * 0.16 + d.randf_range(-0.12, 0.12)) * exp(-s * 95.0)
		return out
	_sounds = {
		"card": _speaker(Locks._wav(0.09, flick)),
		"chips": _speaker(Locks._wav(0.32, clay)),
		"knock": _speaker(Locks._wav(0.4, func(t: float, _d: RandomNumberGenerator) -> float: return (sin(t * TAU * 170.0) + 0.5 * sin(t * TAU * 331.0)) * 0.5 * exp(-fmod(t, 0.15) * 55.0) * float(t < 0.3))),
	}
	cards.moved.connect(_moved)
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO
		for t: Cards.Table in _on:
			_stand(t))


func _speaker(of: AudioStream) -> AudioStreamPlayer3D:
	var s := AudioStreamPlayer3D.new()
	s.stream = of
	s.bus = &"SFX"
	s.unit_size = 1.3
	s.max_distance = 16.0
	add_child(s)
	return s


func _moved(t: Cards.Table) -> void:
	var what: String = {"deal": "card", "card": "card", "fold": "card", "check": "knock", "call": "chips", "raise": "chips", "win": "chips", "sits": "chips", "took": "chips"}.get(String(t.last[1]), "")
	if what == "" or not t.p.room.ready:
		return
	var s: AudioStreamPlayer3D = _sounds[what]
	var at := t.at()
	s.position = world.from_world(at.x, at.y + Cards.LIE, at.z)
	s.play()


func _stand(t: Cards.Table) -> void:
	var at := t.at()
	(_on[t][0] as Node3D).transform = Transform3D(Basis(Vector3.UP, t.p.room.yaw), world.from_world(at.x, at.y + Cards.LIE, at.z))


func _process(_delta: float) -> void:
	if cards.tables.is_empty() and _on.is_empty():
		return
	var t0 := Cost.begin()
	for t: Cards.Table in _on.keys():
		if cards.tables.get(t.n) != t:
			(_on[t][0] as Node).queue_free()
			_on.erase(t)
	for t: Cards.Table in cards.tables.values():
		var looks := [t.phase, t.board, t.pot, t.loose, t.seats.map(func(s: Cards.Seat) -> Array: return [s.stack, s.bet, s.folded, s.show])]
		if _on.has(t) and _on[t][1] == looks:
			continue
		if _on.has(t):
			(_on[t][0] as Node).queue_free()
		var n := MeshInstance3D.new()
		n.mesh = _made(t)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visibility_range_end = FAR
		add_child(n)
		_on[t] = [n, looks]
		_stand(t)
		break                          # one a frame
	Cost.end(&"cards_view", t0)


## In the table's own meters: x across, z along it.
func _made(t: Cards.Table) -> ArrayMesh:
	var paper := SurfaceTool.new()
	var clay := SurfaceTool.new()
	paper.begin(Mesh.PRIMITIVE_TRIANGLES)
	clay.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([t.n, "table"])
	for i in t.board.size():
		_card(paper, Transform3D(Basis(Vector3.UP, PI * 0.5 + dice.randf_range(-0.05, 0.05)), Vector3(0.0, 0.001, (i - 2) * 0.08)), t.board[i])
	var mid: Array = t.row().at
	for i in Cards.SEATS:
		var s := t.seats[i]
		var sit: Dictionary = t.row().sits[i]
		var place: Array = sit.at
		var turn := Basis(Vector3.UP, float(sit.face))
		var at := Vector3(float(place[0]) - float(mid[0]), 0.0, float(place[-1]) - float(mid[-1])) - turn.z * 0.40
		if not s.folded or not s.show.is_empty():
			for k in 2:
				_card(paper, Transform3D(turn * Basis(Vector3.UP, dice.randf_range(-0.14, 0.14)), at + turn.x * (k - 0.5) * (0.076 if not s.show.is_empty() else 0.03) + Vector3.UP * (0.001 + k * 0.0012)), s.show[k] if k < s.show.size() else -1)
		_pile(clay, at + turn.x * 0.15 + turn.z * 0.0, turn, s.stack, t.unit, dice)
		_pile(clay, at - turn.z * 0.13 + turn.x * 0.06, turn, s.bet, t.unit, dice)
	var in_ := t.pot
	for s in t.seats:
		in_ -= s.bet
	_pile(clay, Vector3(0.0, 0.0, 0.33), Basis(), in_ + t.loose, t.unit, dice)
	for k in mini(t.loose / 60, 14):   # bills among it
		_bill(clay, Transform3D(Basis(Vector3.UP, dice.randf() * TAU), Vector3(dice.randf_range(-0.3, 0.3), 0.001 + k * 0.0004, dice.randf_range(-0.55, 0.55))))
	var out := ArrayMesh.new()
	paper.set_material(_paper)
	paper.commit(out)
	clay.generate_normals()
	clay.set_material(_clay)
	clay.commit(out)
	return out


## Face up, or its back for -1. Its top is away from whoever it belongs to.
static func _card(st: SurfaceTool, at: Transform3D, c: int) -> void:
	c = 52 if c < 0 else c
	var u := Vector2(c % 13, c / 13) / Vector2(13, 5)
	var size := Vector2(1.0 / 13.0, 1.0 / 5.0)
	var half := CARD * 0.5
	for k: int in [0, 1, 2, 0, 2, 3]:
		var x := float(k in [1, 2])
		var y := float(k in [2, 3])
		st.set_normal(at.basis.y)
		st.set_uv(u + Vector2(x, y) * size)
		st.add_vertex(at * Vector3((x - 0.5) * 2.0 * half.x, 0.0, (y - 0.5) * 2.0 * half.y))


## $ as chips, each kind on its own pile. Nobody changes all of their small ones for a big one.
static func _pile(st: SurfaceTool, at: Vector3, turn: Basis, sum: int, unit: int, dice: RandomNumberGenerator) -> void:
	var left := ceili(float(sum) * 2.0 / unit)      # in half bets
	for k in CHIPS.size():
		var n := left
		if k < CHIPS.size() - 1 and left > FIVE * 2:
			n = left % FIVE + FIVE
		left = (left - n) / FIVE
		var foot := at + turn * Vector3((k % 2) * 0.046, 0.0, (k / 2) * 0.046 - 0.02)
		var c: Color = CHIPS[k]
		n = mini(n, MOST)
		for i in n:
			_chip(st, foot + Vector3(dice.randf_range(-0.0015, 0.0015), i * 0.0042, dice.randf_range(-0.0015, 0.0015)), c if i % 2 == 0 else c.lightened(0.12), i == n - 1)


static func _chip(st: SurfaceTool, at: Vector3, c: Color, top: bool) -> void:
	const N := 10
	const H := 0.0038
	st.set_smooth_group(-1)
	for i in N:
		var a := Vector3(cos(TAU * i / N), 0, sin(TAU * i / N)) * CHIP
		var b := Vector3(cos(TAU * (i + 1) / N), 0, sin(TAU * (i + 1) / N)) * CHIP
		st.set_color(c if i % 3 != 0 else Color(0.7, 0.68, 0.62))      # the marks on its edge
		for p: Vector3 in [a, b, b + Vector3.UP * H, a, b + Vector3.UP * H, a + Vector3.UP * H]:
			st.add_vertex(at + p)
		if top:
			st.set_color(c)
			for p: Vector3 in [a + Vector3.UP * H, b + Vector3.UP * H, Vector3.UP * H]:
				st.add_vertex(at + p)


static func _bill(st: SurfaceTool, at: Transform3D) -> void:
	st.set_smooth_group(-1)
	st.set_color(Color(0.2, 0.27, 0.17))
	for p: Vector3 in [Vector3(-0.078, 0, -0.033), Vector3(0.078, 0, -0.033), Vector3(0.078, 0, 0.033), Vector3(-0.078, 0, -0.033), Vector3(0.078, 0, 0.033), Vector3(-0.078, 0, 0.033)]:
		st.add_vertex(at * p)
