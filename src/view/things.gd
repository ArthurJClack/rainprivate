extends Node3D
## Draws what stands about in the street (src/props/props.gd), one draw per kind and material however many there are, the
## light under the lamps, the pieces of what broke and the water of torn off hydrants. Child of the floating origin.

const SoftBox := preload("res://src/view/soft_box.gd")
const Props := preload("res://src/props/props.gd")
const Lamps := preload("res://src/world/lamps.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const Materials := preload("res://src/view/materials.gd")
const GunView := preload("res://src/view/gun_view.gd")
const Origin := preload("res://src/world/origin.gd")
const Cost := preload("res://src/core/cost.gd")
const Kit := preload("res://src/render/kit_models.gd")
const NEAR := Vector2(16.0, 42.0)  # m, where a model gives way to its second and third level of detail, more for big things
const EVERYWHERE := AABB(Vector3(-9000, -100, -9000), Vector3(18000, 600, 18000))
const Poles := preload("res://src/props/poles.gd")
const Bend := preload("res://src/props/bend.gd")
const BentMesh := preload("res://src/view/bent_mesh.gd")
const PIECES := 420
const PIECE_LIFE := 9.0            # s
const HIDE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.DOWN * 500.0)
const NOISE := {"wood": "wood", "sheet_metal": "metal", "glass": "glass", "concrete": "stone", "drywall": "draw"}

const BENT := 70.0                 # m within which a bent post has a mesh of its own; past it, it only leans
const TALL := 300.0                # m of reach from which a kind drawn as boxes gets a simpler mesh for the far ones
const CLOSE := 90.0                # m: where that one begins
const ROUGH := Vector3(45.0, 30.0, 75.0)     # and for small ones with round parts: so many times as long as they are, at least, at most m
const SPARE := 40                  # triangles it has to save, or it isn't worth another draw
const LOOK := 16                   # kinds a frame that are asked whether they need it
const HURRY := 4                   # kinds a frame drawn anew because one of them changed
const SPECK := 90.0               # a model is drawn from so many times its size away at most: 5 dots on a screen 720 high
const STEP := 8.0                  # m the eye moves until a kind is gone through again; less for small models, or one stands before a plain one
const STALE := 5.0                 # s after which it is anyway
const CELL := 64.0

class Kind:
	var id := ""
	var row: Dictionary
	var all: PackedInt32Array      # numbers
	var many: Array = []           # looks x levels of detail lists of MultiMesh; boxes: one list, and a simpler one for untouched ones far off if they are tall
	var looks := 0                 # models to pick from, 0 = drawn as boxes
	var turn := Transform3D()      # the model against the boxes
	var near := NEAR
	var slot: Dictionary = {}      # number -> [which list, place in its MultiMeshes]
	var reach := 100.0
	var pools: MultiMesh = null
	var glow: Array[MultiMesh] = []       # street lamps: by list, what shines, in the color it has now
	var lit: Dictionary = {}       # number -> place among the pools
	var size := 2.0                # m, the furthest any part of it is from where it stands
	var bounds: Array[AABB] = []   # by list: where the ones in it stand, so that the engine can leave out what is not in view
	var cuts: Dictionary = {}      # list -> BentMesh.Part of each of its meshes, for posts
	var cells: Dictionary = {}     # Vector2i -> numbers of those that never moved
	var strays: Dictionary = {}    # numbers of those that did, or may at any time
	var close := CLOSE             # m: where the simpler boxes begin
	var step := STEP
	var last := 2                      # list of the far ones, whichever look they have: every list is a draw
	var tints: Array[Color] = []       # look -> what makes the far one look like it
	var seen := Vector3.INF        # world: where the eye was when it was last gone through
	var when := -99.0
	var lamps: Array = []          # numbers of those drawn, if they shine
	var burnt: Dictionary = {}     # number -> how bright it is drawn, and how orange
	var head := Vector3.ZERO       # where a lamp's light comes from, its own space

## A post that isn't straight.
class Crooked:
	var parts: Array[MultiMesh] = []
	var line: Bend.Line

class Piece:
	var at := Vector3.ZERO         # local
	var v := Vector3.ZERO
	var turn := Basis()
	var axis := Vector3.UP
	var spin := 0.0
	var size := Vector3.ONE
	var floor_ := 0.0
	var age := 99.0

var world: Origin
var props: Props
var lamps: Lamps = null
var guns: GunView
var kinds: Array[Kind] = []
var by_id: Dictionary = {}
var pieces: Array[Piece] = []
var crooked: Dictionary = {}       # number -> Crooked
var _piece_mm: MultiMesh
var _node: Dictionary = {}         # MultiMesh -> what draws it
var _next := 0
var _turn := 0
var _fresh: Dictionary = {}        # kinds with one that came, went or broke: next in line
var _all := true                   # everything has to be put down again
var _drip := 0.0
var _time := 0.0
var _swept := 0.0
var _flying := false
var _eye := Vector3.ZERO           # local
var _dice := RandomNumberGenerator.new()      # looks only


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Materials.prepare()
	for id: String in Props.kinds:
		var k := Kind.new()
		k.id = id
		k.row = Props.rows[id]
		k.reach = float(k.row.reach)
		for i in props.list.size():
			if props.list[i][0] == id:
				k.all.append(i)
		if not k.all.is_empty():
			for i: int in k.all:
				if i >= props.spares:
					k.strays[i] = true
				else:
					var at := props.home[i].origin
					(k.cells.get_or_add(Vector2i(floori(at.x / CELL), floori(at.z / CELL)), []) as Array).append(i)
			_build(k)
			kinds.append(k)
			by_id[id] = k
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_piece_mm = _many(box, PIECES, Materials.named("paint"), false)
	_piece_mm.visible_instance_count = PIECES
	for n in PIECES:
		pieces.append(Piece.new())
		_piece_mm.set_instance_transform(n, HIDE)
	_build_jets()
	world.shifted.connect(func(by: Vector3) -> void:
		position = Vector3.ZERO
		_all = true
		for p: Piece in pieces:
			p.at += by
			p.floor_ += 0.0)
	props.changed.connect(_news)
	Game.props.appeared.connect(func(id: int) -> void: _news(id - 1))
	Game.props.vanished.connect(func(id: int) -> void: _news(id - 1))
	props.broke.connect(_broke)
	props.darkened.connect(func(_i: int, at: Vector3) -> void:
		var here := world.from_world(at.x, at.y, at.z)
		crumbs(here, Vector3(0.15, 0.03, 0.2), Vector3.DOWN * 0.8, 26, _ground(here))
		guns.sound.say("glass", at, 0.0, 9.0, 1.1))
	if lamps != null:
		lamps.power.connect(func(some: Array) -> void:
			for i: int in some:
				_news(i))
		for i: int in lamps.all:
			if Lamps.restless(lamps.all[i]):
				_fits.append(i)
	props.knocked.connect(_knocked)
	props.spilt.connect(_spilt)


## A row of props.json as meshes: [[mesh, name of its material], ...]. plain: no round edges, nothing small.
## rough: all of it, but nobody is close enough to count the sides of what is round.
static func pieces_of(row: Dictionary, plain: bool = false, rough: bool = false) -> Array:
	var out: Array = []
	var m := Merge.new()
	for p: Array in row.parts:         # [material, size, middle, color, shine, turn about x, round]
		var turn := Basis(Vector3.RIGHT, float(p[5])) if p.size() > 5 else Basis()
		var c: Array = p[3]
		var size := Props._vec(p[1])
		if plain and String(p[0]) != "glow" and maxf(size.x, maxf(size.y, size.z)) < 0.3:
			continue
		if p.size() > 6 and not (plain and String(p[0]) != "glow"):
			var a := SoftBox.arrays(Props._vec(p[1]), Color(float(c[0]), float(c[1]), float(c[2])), absf(float(p[4])), p[6], rough)
			if float(p[4]) < 0.0:      # says itself how bright it is: src/render/painted.gdshader
				(a[Mesh.ARRAY_TEX_UV2] as PackedVector2Array).fill(Vector2(-float(p[4]), -2.0))
			m.add(StringName(p[0]), Merge.Class.PROPS, a, Transform3D(turn, Props._vec(p[2])))
			continue
		m.box(StringName(p[0]), Merge.Class.PROPS, Props._vec(p[1]), Transform3D(turn, Props._vec(p[2])), Color(float(c[0]), float(c[1]), float(c[2])), Vector2(float(p[4]) if p.size() > 4 else 0.0, 0.0))
	for part: Dictionary in m.commit():
		for s: Array in part.surfaces:
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[1])
			out.append([mesh, s[0]])
	return out


func _build(k: Kind) -> void:
	var model := Kit.prop(k.id, k.row)
	k.looks = Kit.count(model[0], model[1])
	if k.looks > 0:
		k.turn.basis = Basis(Vector3.UP, deg_to_rad(model[2]))
	var worn := PackedInt32Array()     # how many there are of each look
	worn.resize(maxi(k.looks, 1))
	for i: int in k.all:
		worn[_look(k, i)] += 1
	if k.looks == 0:
		var made: Array = [pieces_of(k.row)]
		if k.reach >= TALL:
			made.append(pieces_of(k.row, true))
		else:
			k.close = clampf(Props._vec(k.row.box[0]).length() * 0.5 * ROUGH.x, ROUGH.y, ROUGH.z)
			var rough := pieces_of(k.row, false, true)
			if k.close <= k.reach - 10.0 and _corners(made[0]) - _corners(rough) >= SPARE * 3:
				made.append(rough)
		for some: Array in made:
			var list: Array[MultiMesh] = []
			for p: Array in some:
				list.append(_many(p[0], k.all.size(), _material(p[1]), k.many.is_empty() and (String(p[1]) == "paint" or String(p[1]) == "planks")))
				if k.row.has("head") and String(p[1]) == "glow":
					k.glow.append(list[-1])
			k.many.append(list)
	else:
		k.near = NEAR * clampf(Kit.box(model[0], model[1], 0).size.length() / 1.6, 0.5, 2.0)
		k.step = minf(STEP, k.near.x * 0.4)
		var of: Array = Kit.table()[model[0]][model[1]]
		k.last = 1 if float(of[0][0][1]) < float(of[0][0][2]) * 1.4 else 2
		k.reach = minf(k.reach, SPECK * Kit.box(model[0], model[1], 0).size.length())
	for look in k.looks:
		var levels := Kit.meshes(model[0], model[1], look)
		var tall := Kit.box(model[0], model[1], look).get_longest_axis_size()
		for lod in levels.size():
			var level: Array = levels[lod]
			var list: Array[MultiMesh] = []
			var shadow := lod < (2 if tall > 2.2 else 1)      # nobody misses the shadow of a crate down the block, and the sun draws everything four times
			for s: Array in level:
				list.append(_many(s[0], k.all.size() if look * 3 + lod == k.last else worn[look], Kit.material(s[1], {}, true), shadow and s[1] != "glass" and s[1] != "ink"))
			k.many.append(list)
	if k.looks > 0:
		for look in k.looks:
			k.tints.append(_mean(k.many[look * 3 + 2]) / _mean(k.many[2]))
	for look in maxi(k.looks, 1):
		var b := Kit.box(model[0], model[1], look) if k.looks > 0 else AABB(Props._vec(k.row.box[1]) - Props._vec(k.row.box[0]) * 0.5, Props._vec(k.row.box[0]))
		k.size = maxf(k.size, maxf(b.position.length(), b.end.length()) + b.size.length() + 0.5)
	k.bounds.resize(k.many.size())
	for list: Array in k.many:
		for mm: MultiMesh in list:
			(_node[mm] as Node3D).visible = false
	if k.row.has("pool"):
		var quad := ArrayMesh.new()
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		var c: Array = k.row.pool[2]
		var col := Color(float(c[0]), float(c[1]), float(c[2]))
		a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, 0, 1), Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1)])
		a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
		a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1)])
		a[Mesh.ARRAY_COLOR] = PackedColorArray([col, col, col, col])
		a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		k.pools = _many(quad, k.all.size(), Materials.named("pool"), false)
		k.head = head_of(k.row)


const JET := Vector2(3.6, 6.4)     # m, how wide and how high the water stands
var _jets: Array[MeshInstance3D] = []


## The color of a model as a whole, bright enough to divide by.
static func _mean(list: Array[MultiMesh]) -> Color:
	var sum := Color(0, 0, 0)
	var n := 0
	for mm: MultiMesh in list:
		for c: Color in (mm.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray):
			sum += c
			n += 1
	sum = sum / maxf(n, 1.0)
	return Color(maxf(sum.r, 0.02), maxf(sum.g, 0.02), maxf(sum.b, 0.02), 1.0)


static func _corners(meshes: Array) -> int:
	var n := 0
	for m: Array in meshes:
		n += (m[0] as ArrayMesh).surface_get_array_index_len(0)
	return n


## Columns of water, for the nearest few open hydrants.
func _build_jets() -> void:
	var quad := QuadMesh.new()
	quad.size = JET
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/render/water_jet.gdshader")
	mat.set_shader_parameter("size", JET)
	for n in 4:
		var m := MeshInstance3D.new()
		m.mesh = quad
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)
		_jets.append(m)


## Which of its models prop i is: the same one for everybody, always.
static func _look(k: Kind, i: int) -> int:
	return absi(hash(i * 7 + 3)) % k.looks if k.looks > 1 else 0


static var _glass: ShaderMaterial

static func _material(n: String) -> Material:
	if n != "glass":
		return Materials.named(n)
	if _glass == null:
		_glass = ShaderMaterial.new()
		_glass.shader = load("res://src/render/car_glass.gdshader")
		_glass.set_shader_parameter("tint", 0.16)
	return _glass


func _many(mesh: Mesh, n: int, mat: Material, shadow: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.custom_aabb = EVERYWHERE        # or the engine works out its box anew whenever one of them changes
	mm.instance_count = n
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = EVERYWHERE
	add_child(node)
	_node[mm] = node
	return mm


# -------------------------------------------------------------------------------------------------------------- a frame
## eye: local.
func update(delta: float, eye: Vector3) -> void:
	var t0 := Cost.begin()
	# When the eye has moved on, one kind a frame is gone through: who is close enough, and where they are by now. What just
	# changed doesn't wait.
	for k: Kind in _fresh.keys().slice(0, HURRY):
		_put_down(k, eye)
		_fresh.erase(k)
	_time += delta
	_swept -= delta
	if _swept <= 0.0 or _all:
		_swept = 2.0
		_sweep()
	if _all:
		for k: Kind in kinds:
			_put_down(k, eye)
	else:
		var here := Vector3(eye.x + world.offset_x, eye.y, eye.z + world.offset_z)
		for n in mini(LOOK, kinds.size()):
			_turn = (_turn + 1) % kinds.size()
			var k := kinds[_turn]
			if _time - k.when > STALE or here.distance_squared_to(k.seen) > k.step * k.step:
				_put_down(k, eye)
				break
	_all = false
	for i: int in props.stirring:
		var k: Kind = by_id.get(props.list[i][0])
		if k == null:
			continue
		k.strays[i] = true
		if not k.slot.has(i):
			continue
		if k.looks == 0 and int(k.slot[i][0]) > 0 and _known(i):      # drawn as one of the far ones, which never move
			_fresh[k] = true
			continue
		var l: Props.Live = props.live.get(i)
		var xf := l.body.get_global_transform_interpolated() if l != null else _still(i)
		_lay(k, k.slot[i], xf, i)
		var list: int = k.slot[i][0]
		if not k.bounds[list].grow(-k.size).has_point(xf.origin):
			_bound(k, list, k.bounds[list].expand(xf.origin + Vector3.ONE * (k.size + 2.0)).expand(xf.origin - Vector3.ONE * (k.size + 2.0)))
	_burn(delta)
	_fly(delta)
	_spray(delta, eye)
	Cost.end(&"things", t0)


func _news(i: int) -> void:
	if i >= 0 and i < props.list.size() and by_id.has(props.list[i][0]):
		_fresh[by_id[props.list[i][0]]] = true
		(by_id[props.list[i][0]] as Kind).strays[i] = true


## Whatever isn't where it always stood.
func _sweep() -> void:
	for some: Array in [props.moved.keys(), props.live.keys(), props.ties.on.keys(), Game.props.ids().map(func(id: int) -> int: return id - 1)]:
		for i: int in some:
			if i < props.list.size() and by_id.has(props.list[i][0]):
				(by_id[props.list[i][0]] as Kind).strays[i] = true


func _known(i: int) -> bool:
	return props.moved.has(i) or Game.props.has(i + 1) or props.live.has(i) or props.ties.on.has(i)


## A lamp that is up and lit, and where anything is, local.
func stands(i: int) -> bool:
	return props.flags(i) & (Props.F.LOOSE | Props.F.BROKEN | Props.F.AWAY | Props.F.DARK) == 0 and props.lean(i) < Poles.DARK and not _unlit(i)


func _unlit(i: int) -> bool:
	return lamps != null and lamps.out.has(i)


## Where the point p of a thing is, bent or not. Local.
func spot_of(i: int, p: Vector3) -> Vector3:
	var at := props.spot(i, p).origin
	return world.from_world(at.x, at.y, at.z)


## Where a lamp's light comes from, its own space.
static func head_of(row: Dictionary) -> Vector3:
	return Props._vec(row.head) if row.has("head") else Vector3(0, 6.9, float(row.pool[0]) if row.has("pool") else 0.0)


func place_of(i: int) -> Transform3D:
	return _local(props.place(i))


func _local(t: Transform3D) -> Transform3D:
	return Transform3D(t.basis, world.from_world(t.origin.x, t.origin.y, t.origin.z))


## Something without a body: where it was put, or on the car it is tied down on.
func _still(i: int) -> Transform3D:
	var on: Variant = props.ties.drawn(i) if props.ties.on.has(i) else null
	return on if on != null else _local(props.place(i))


func _lay(k: Kind, at: Array, xf: Transform3D, i: int = -1) -> void:
	if i >= 0 and k.row.has("bend"):
		var l := props.poles.line(i)
		if l != null and xf.origin.distance_to(_eye) < BENT:
			_crook(k, i, xf, l)
			for mm: MultiMesh in k.many[at[0]]:
				mm.set_instance_transform(at[1], HIDE)
			return
		_uncrook(i)
		if l != null:
			xf = xf * Transform3D(l.turn[Bend.STEPS], Vector3.ZERO)
	for mm: MultiMesh in k.many[at[0]]:
		mm.set_instance_transform(at[1], xf * k.turn)


## Where the ones in a list are. The engine draws nothing of a list that is out of view, in the picture and in each of the
## sun's four shadow maps.
func _bound(k: Kind, list: int, where: AABB) -> void:
	k.bounds[list] = where
	for mm: MultiMesh in k.many[list]:
		(_node[mm] as GeometryInstance3D).custom_aabb = where


## Its own mesh: the second level of its model, there are too many points in the first to move them while a car leans on it.
func _crook(k: Kind, i: int, xf: Transform3D, l: Bend.Line) -> void:
	var list := _look(k, i) * 3 + 1 if k.looks > 0 else 0
	if not k.cuts.has(list):
		var cut: Array = []
		for mm: MultiMesh in k.many[list]:
			cut.append(BentMesh.cut(mm.mesh, k.turn.basis))
		k.cuts[list] = cut
	var c: Crooked = crooked.get(i)
	if c == null:
		c = Crooked.new()
		crooked[i] = c
		for from: MultiMesh in k.many[list]:
			var node: MultiMeshInstance3D = _node[from]
			var mm := _many(ArrayMesh.new(), 1, node.material_override, node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
			mm.visible_instance_count = 1
			c.parts.append(mm)
	if c.line != l:
		c.line = l
		for n in c.parts.size():
			BentMesh.bend(k.cuts[list][n], l, c.parts[n].mesh)
		for mm: MultiMesh in c.parts:
			mm.set_instance_color(0, Color.WHITE)
		k.burnt.erase(i)
		if not k.glow.is_empty() and k.slot.has(i):
			_shine(k, i)
	for mm: MultiMesh in c.parts:
		mm.set_instance_transform(0, xf)
		(_node[mm] as GeometryInstance3D).custom_aabb = AABB(xf.origin, Vector3.ZERO).grow(k.size + 1.0)


func _uncrook(i: int) -> void:
	if crooked.has(i):
		for mm: MultiMesh in (crooked[i] as Crooked).parts:
			(_node[mm] as Node).queue_free()
			_node.erase(mm)
		crooked.erase(i)


func _put_down(k: Kind, eye: Vector3) -> void:
	_eye = eye
	var had := crooked.keys().filter(func(i: int) -> bool: return props.list[i][0] == k.id) if k.row.has("bend") else []
	var filled := PackedInt32Array()
	filled.resize(k.many.size())
	var lit := 0
	var bounds: Array[AABB] = []
	bounds.resize(k.many.size())
	var ex := eye.x + world.offset_x
	var ez := eye.z + world.offset_z
	var far := k.reach * k.reach
	k.slot.clear()
	k.lit.clear()
	k.lamps.clear()
	k.burnt.clear()
	k.seen = Vector3(ex, eye.y, ez)
	k.when = _time
	var some: Array = k.strays.keys()
	var settled := some.size()         # from here on: those that never moved
	for x in range(floori((ex - k.reach) / CELL), floori((ex + k.reach) / CELL) + 1):
		for z in range(floori((ez - k.reach) / CELL), floori((ez + k.reach) / CELL) + 1):
			some.append_array(k.cells.get(Vector2i(x, z), []))
	for m in some.size():
		var i: int = some[m]
		if m >= settled and k.strays.has(i):
			continue
		var h: Vector3 = props.home[i].origin
		if i >= props.spares and props.broken(i):
			continue
		var known := m < settled and _known(i)
		if known:
			h = props.place(i).origin
		var dx := h.x - ex
		var dz := h.z - ez
		if dx * dx + dz * dz > far:
			continue
		var f := props.flags(i) if known or props._guess.has(i) else 0
		if f & (Props.F.BROKEN | Props.F.AWAY) != 0:
			continue
		var xf := _local(props.home[i]) if not known else _still(i)
		if props.live.has(i):
			xf = (props.live[i] as Props.Live).body.get_global_transform_interpolated()
		var list := 0
		var tint := Color.WHITE
		if k.looks > 0:
			var off := sqrt(dx * dx + dz * dz)
			list = _look(k, i) * 3 + (0 if off < k.near.x else 1) if off < k.near.y else k.last
			if off >= k.near.y:
				tint = k.tints[_look(k, i)]
		elif k.many.size() > 1 and not known and dx * dx + dz * dz > k.close * k.close:
			list = 1
		var at := [list, filled[list]]
		bounds[list] = AABB(xf.origin, Vector3.ZERO) if filled[list] == 0 else bounds[list].expand(xf.origin)
		filled[list] += 1
		_lay(k, at, xf, i if known else -1)
		for mm: MultiMesh in k.many[list]:
			mm.set_instance_color(at[1], tint)
		k.slot[i] = at
		if k.pools != null and ((not known and not _unlit(i)) or stands(i)):
			var p: Array = props.list[i]
			var half := float(k.row.pool[1])
			var mid := xf * Vector3(0, 0, float(k.row.pool[0]))
			if known and not props.bent(i).is_empty():
				mid = spot_of(i, k.head)
			var a := float(p[5]) if p.size() > 6 else float(p[2])      # how the ground falls away there; only street lamps know
			var b := float(p[6]) if p.size() > 6 else a
			k.pools.set_instance_transform(lit, Transform3D(Basis(Vector3(half, (b - a) * 0.5, 0), Vector3.UP, Vector3(0, 0, half)), Vector3(mid.x, xf.origin.y + (a + b) * 0.5 + 0.02, mid.z)))
			k.pools.set_instance_color(lit, Color.WHITE)
			k.lit[i] = lit
			lit += 1
		if not k.glow.is_empty():
			k.lamps.append(i)
			_shine(k, i)
	for i: int in had:
		if not k.slot.has(i):
			_uncrook(i)
	for list in k.many.size():
		for mm: MultiMesh in k.many[list]:
			mm.visible_instance_count = filled[list]
			(_node[mm] as Node3D).visible = filled[list] > 0
		if filled[list] > 0:
			_bound(k, list, bounds[list].grow(k.size))
	if k.pools != null:
		k.pools.visible_instance_count = lit
		(_node[k.pools] as Node3D).visible = lit > 0
		var under := AABB()
		for list in k.many.size():
			if filled[list] > 0:
				under = k.bounds[list] if under.size == Vector3.ZERO else under.merge(k.bounds[list])
		(_node[k.pools] as GeometryInstance3D).custom_aabb = under.grow(16.0)


# --------------------------------------------------------------------------------------------------------------- lamps
const LOOKS := 24                  # lamps a frame that are asked how bright they are
var _asked := 0
var _shines: Dictionary = {}       # number -> 0 .. 1, as drawn
var _fits := PackedInt32Array()    # the ones that flicker, close enough to be drawn
var _fit_due := 0.0


## How bright a street lamp is drawn, 0 .. 1.
func shines(i: int) -> float:
	return float(_shines.get(i, 0.0))


func _shine(k: Kind, i: int) -> void:
	var how := lamps.now(i) if lamps != null and lamps.all.has(i) else (Materials.night_now if stands(i) else 0.0)
	var c := Lamps.color(lamps.all[i], how) if lamps != null and lamps.all.has(i) else Lamps.WARM
	_shines[i] = how
	var was: Vector2 = k.burnt.get(i, Vector2(-1.0, 0.0))
	var tone := c.r - c.b
	if absf(was.x - how) < 0.004 and absf(was.y - tone) < 0.004:
		return                         # writing down what is there already makes the driver wait for nothing
	k.burnt[i] = Vector2(how, tone)
	var burns := Color(c.r * how, c.g * how, c.b * how)
	var at: Array = k.slot[i]
	if int(at[0]) < k.glow.size():
		k.glow[at[0]].set_instance_color(at[1], burns)
	if crooked.has(i):
		(crooked[i] as Crooked).parts[(k.many[0] as Array).find(k.glow[0])].set_instance_color(0, burns)
	how *= 0.62 / maxf(c.get_luminance(), 0.3)      # white looks brighter than orange, but lights a street no better
	if k.lit.has(i):
		k.pools.set_instance_color(k.lit[i], Color(c.r * how, c.g * how, c.b * how))


## A few of them a frame, the ones that flicker as often as it takes.
func _burn(delta: float) -> void:
	_fit_due -= delta
	for k in kinds:
		if k.glow.is_empty() or k.lamps.is_empty():
			continue
		var all := k.lamps
		for n in mini(LOOKS, all.size()):
			_asked = (_asked + 1) % all.size()
			_shine(k, all[_asked])
		if _fit_due <= 0.0 and lamps != null:
			for i: int in _fits:
				if k.slot.has(i):
					_shine(k, i)
	if _fit_due <= 0.0:
		_fit_due = 0.05


# -------------------------------------------------------------------------------------------------------------- pieces
func _piece(at: Vector3, v: Vector3, size: Vector3, c: Color, floor_: float) -> void:
	var p := pieces[_next]
	p.at = at
	p.v = v
	p.size = size
	p.floor_ = floor_ + minf(size.x, minf(size.y, size.z)) * 0.5
	p.turn = Basis(Vector3(_dice.randf() - 0.5, _dice.randf() - 0.5, _dice.randf() - 0.5).normalized(), _dice.randf() * TAU)
	p.axis = Vector3(_dice.randf() - 0.5, _dice.randf() - 0.5, _dice.randf() - 0.5).normalized()
	p.spin = _dice.randf_range(4.0, 16.0)
	p.age = 0.0
	_piece_mm.set_instance_color(_next, c)
	_next = (_next + 1) % PIECES
	_flying = true


## Glass out of a car: n crumbs from around `at`, going with it. Local.
func crumbs(at: Vector3, spread: Vector3, v: Vector3, n: int, floor_: float) -> void:
	for i in n:
		var off := Vector3(_dice.randf_range(-1, 1), _dice.randf_range(-1, 1), _dice.randf_range(-1, 1))
		var s := _dice.randf_range(0.008, 0.028)
		_piece(at + off * spread, v * _dice.randf_range(0.5, 1.0) + off * 1.6 + Vector3.UP * 0.6, Vector3(s, s * 0.6, s), Color(0.34, 0.42, 0.40) * _dice.randf_range(0.7, 1.3), floor_)


## Notes out of a bag somebody shot. at: local.
func notes(at: Vector3, sum: int, floor_: float) -> void:
	for i in clampi(sum / 6, 5, 26):
		var off := Vector3(_dice.randf_range(-1, 1), _dice.randf_range(-0.2, 1), _dice.randf_range(-1, 1))
		_piece(at + off * 0.12, off * 1.9 + Vector3.UP * 1.6, Vector3(0.13, 0.004, 0.06), Color(0.30, 0.40, 0.27) * _dice.randf_range(0.8, 1.25), floor_)


func _fly(delta: float) -> void:
	if not _flying:
		return
	_flying = false
	for n in PIECES:
		var p := pieces[n]
		if p.age > PIECE_LIFE:
			continue
		p.age += delta
		_flying = true
		if p.age > PIECE_LIFE:
			_piece_mm.set_instance_transform(n, HIDE)
			continue
		if p.spin > 0.0 or p.v != Vector3.ZERO:
			p.v.y -= 11.0 * delta
			p.at += p.v * delta
			p.turn = Basis(p.axis, p.spin * delta) * p.turn
			if p.at.y < p.floor_ and p.v.y < 0.0:
				p.at.y = p.floor_
				p.v = Vector3(p.v.x * 0.55, -p.v.y * 0.28, p.v.z * 0.55)
				p.spin *= 0.5
				if p.v.length() < 0.6:
					p.v = Vector3.ZERO
					p.spin = 0.0
					p.turn = Basis(Vector3.UP, _dice.randf() * TAU)
		elif p.age < PIECE_LIFE - 1.0:
			continue
		var k := clampf(PIECE_LIFE - p.age, 0.0, 1.0)
		_piece_mm.set_instance_transform(n, Transform3D(p.turn.scaled_local(p.size * k), p.at))


func _ground(at: Vector3) -> float:
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 9.0, 1))
	return (h.position as Vector3).y if not h.is_empty() else at.y - 1.0


func _any() -> Vector3:
	return Vector3(_dice.randf_range(-1, 1), _dice.randf_range(-1, 1), _dice.randf_range(-1, 1))


func _broke(i: int, at: Vector3, vel: Vector3) -> void:
	var row := props.row_of(i)
	var here := world.from_world(at.x, at.y, at.z)
	var floor_ := _ground(here)
	var glass := String(row.of) == "glass"
	var c: Array = row.get("bits", [0.3, 0.3, 0.3])
	var size := Props._vec(row.box[0])
	var turn := props.home[i].basis
	for n in int(row.get("pieces", 8)):
		var off := turn * (Vector3(_dice.randf() - 0.5, _dice.randf() - 0.5, _dice.randf() - 0.5) * size)
		var s := Vector3(_dice.randf_range(0.05, 0.22), 0.012, _dice.randf_range(0.04, 0.16)) if glass else Vector3(_dice.randf_range(0.12, 0.5) * minf(size.x, 1.2), _dice.randf_range(0.02, 0.06), _dice.randf_range(0.05, 0.12))
		var shade := _dice.randf_range(0.7, 1.25)
		_piece(here + off, vel.limit_length(14.0) * _dice.randf_range(0.3, 0.9) + off * 2.0 + _any() * (1.0 if glass else 1.8) + Vector3.UP * _dice.randf_range(0.0, 2.2), s, Color(float(c[0]) * shade, float(c[1]) * shade, float(c[2]) * shade), floor_)
	_say(row, at, 3.0, 9.0)
	if glass:
		guns.sound.say("glass", at, 0.0, 8.0, 0.7)
	_news(i)


func _knocked(i: int, strong: float, at: Vector3) -> void:
	_say(props.row_of(i), at, clampf(strong * 2.2 - 14.0, -16.0, 3.0), 5.0)


## Bigger things sound lower.
func _say(row: Dictionary, at: Vector3, db: float, reach: float) -> void:
	guns.sound.say(String(NOISE.get(row.of, "wood")), at, db, reach, clampf(1.5 - log(float(row.mass)) * 0.17, 0.42, 1.4))


## Papers, letters, coins, whatever was in it.
func _spilt(i: int, at: Vector3) -> void:
	var row := props.row_of(i)
	var here := world.from_world(at.x, at.y, at.z)
	var floor_ := _ground(here)
	for n in int(row.spill):
		var coin := row.has("coins")
		var g := _dice.randf_range(0.4, 0.75)
		_piece(here + _any() * 0.2, _any() * 1.6 + Vector3.UP * _dice.randf_range(1.0, 3.0), Vector3(0.024, 0.004, 0.024) if coin else Vector3(0.21, 0.006, 0.28) * _dice.randf_range(0.6, 1.2),
			Color(0.6, 0.58, 0.5) if coin else Color(g, g * 0.97, g * 0.9), floor_)
	if row.has("coins"):
		guns.sound.say("case", at, 2.0, 4.0)


func _spray(delta: float, eye: Vector3) -> void:
	_drip += delta
	if _drip < 1.0 / 40.0:
		return
	var beat := _drip
	_drip = 0.0
	var shown := 0
	for i: int in (props.moved.keys() if Net.is_host() else Game.props.ids().map(func(id: int) -> int: return id - 1).filter(func(i: int) -> bool: return i < props.list.size())):
		if props.flags(i) & Props.F.JET == 0:
			continue
		var at := props.home[i].origin
		var here := world.from_world(at.x, at.y, at.z)
		if here.distance_to(eye) > 90.0:
			continue
		if shown < _jets.size():
			var jet := _jets[shown]
			shown += 1
			jet.visible = true
			jet.position = here + Vector3.UP * JET.y * 0.5
		for n in 2:
			guns._bit(here + Vector3(_dice.randf_range(-0.05, 0.05), 0.1, _dice.randf_range(-0.05, 0.05)), Vector3(_dice.randf_range(-0.9, 0.9), _dice.randf_range(8.5, 10.5), _dice.randf_range(-0.9, 0.9)), _dice.randf_range(0.04, 0.09), 0.0, 1.9, Color(0.62, 0.7, 0.75, 0.9), 0.0, 1.0)
		guns._bit(here + Vector3(_dice.randf_range(-0.8, 0.8), 0.15, _dice.randf_range(-0.8, 0.8)), Vector3(_dice.randf_range(-1.0, 1.0), 0.6, _dice.randf_range(-1.0, 1.0)), 0.2, 0.9, 0.8, Color(0.6, 0.66, 0.7, 0.4), 0.0, 0.1)
		if _dice.randf() < beat * 7.0:
			guns.sound.say("water", at + Vector3.UP, -3.0, 9.0, 0.8)
	for n in range(shown, _jets.size()):
		_jets[n].visible = false
