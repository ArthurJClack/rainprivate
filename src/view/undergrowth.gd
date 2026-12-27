extends Node3D
## Grass, ferns, brambles, flowers, reeds and stones on bare ground around the eye (rows of data/world/undergrowth.json). Nothing of
## it is in the bake: a square of ground is gone over with rays once it comes near, always with the same result, and one draw per
## kind shows all of it. Only the ground itself grows anything, never floors; lawns people mow grow short, and weeds come up in cracks of paving. Plants bend away
## from whoever walks or drives through them. Child of the floating origin.

const Origin := preload("res://src/world/origin.gd")
const Underfoot := preload("res://src/world/underfoot.gd")
const Sea := preload("res://src/world/sea.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Shapes := preload("res://src/view/undergrowth_mesh.gd")
const Cost := preload("res://src/core/cost.gd")
const SHADER := preload("res://src/render/undergrowth.gdshader")
const PATH := "res://data/world/undergrowth.json"
const TILE := 16.0                 # m
const SPOTS := 8                   # along a tile's side: at most one plant in each 2 m square
const MOWN := 12.0                 # m around a lot with a building where somebody cuts the grass
const RAYS := 40                   # a frame, at most
const SOON := 200                  # so many while the ground right here is still bare: after a jump over the map
const STEP := 6.0                  # m the eye moves until the squares are gone through again
const AGAIN := 1500                # ms until a square whose ground was not loaded yet is tried again
const FEET := 8                    # as in the shader
const SHOULDER := 0.12             # rise per m: a road's shoulder falls off more than this, a lawn less
const OVER := 5.0                  # m over the eye: roofs nobody sees need no weeds
const CLOSE := 22.0                # m: who walks farther off than that bends nothing one would see

class Kind:
	var id := ""
	var row: Dictionary
	var many := MultiMesh.new()
	var free := PackedInt32Array()
	var used := 0                  # places handed out so far, from 0 up
	var look: ShaderMaterial

class Tile:
	var at: Vector2i
	var next := 0                  # the spot to look at
	var missed := 0
	var gaps := PackedInt32Array() # spots without ground so far: a square can lie half in a cell that comes later
	var retry := 0                 # ms
	var paved := PackedByteArray() # per spot: 1 where somebody put something over the earth
	var grown: Dictionary = {}     # kind -> [Transform3D ...], world
	var from: Dictionary = {}      # kind -> [the spots those are on]
	var shown: Dictionary = {}     # kind -> its places in the MultiMesh, only while the eye is close enough for that kind

var world: Origin
var people: Dictionary = {}        # id -> Node3D: src/view/crowd.gd
var cars: Cars = null
var kinds: Array[Kind] = []
var tiles: Dictionary = {}         # Vector2i -> Tile
var awake := DisplayServer.get_name() != "headless"       # tests wake it up
var _homes: Dictionary = {}        # squares of the world with lots in them or close by
var _on: Dictionary = {}           # surface -> [[kind, weight] ...]
var _todo: Array[Tile] = []        # nearest last
var _reach := 0.0
var _was := PackedVector4Array()
var _from := Vector2.INF
var _ray := PhysicsRayQueryParameters3D.new()
var _noise := FastNoiseLite.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ray.collision_mask = 1
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	_noise.frequency = 1.0
	position = Vector3(-world.offset_x, 0.0, -world.offset_z)
	if not awake:
		return
	wake()


## parcels: `parcels` of places.json.
func setup(p_world: Origin, parcels: Array) -> void:
	world = p_world
	for p: Dictionary in parcels:
		for z in range(floori((float(p.z0) - MOWN) / TILE), floori((float(p.z1) + MOWN) / TILE) + 1):
			for x in range(floori((float(p.x0) - MOWN) / TILE), floori((float(p.x1) + MOWN) / TILE) + 1):
				_homes[Vector2i(x, z)] = true


func wake() -> void:
	awake = true
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	rows.erase("_schema")
	for id: String in rows:
		var k := Kind.new()
		k.id = id
		k.row = rows[id]
		k.look = ShaderMaterial.new()
		k.look.shader = SHADER
		k.look.set_shader_parameter("reach", float(k.row.reach))
		k.many.transform_format = MultiMesh.TRANSFORM_3D
		k.many.mesh = Shapes.make(id, k.row)
		k.many.instance_count = int(k.row.most)
		k.many.visible_instance_count = 0
		var node := MultiMeshInstance3D.new()
		node.multimesh = k.many
		node.material_override = k.look
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-1e5, -1e3, -1e5), Vector3(2e5, 3e3, 2e5))      # always around the eye
		add_child(node)
		_reach = maxf(_reach, float(k.row.reach))
		for s: String in k.row.on:
			(_on.get_or_add(s, []) as Array).append([kinds.size(), float(k.row.on[s])])
		kinds.append(k)


## eye: local.
func update(eye: Vector3) -> void:
	if not awake:
		return
	var t0 := Cost.begin()
	var at := Vector2(eye.x + world.offset_x, eye.z + world.offset_z)
	if at.distance_to(_from) > STEP:
		_from = at
		_around(at)
	var left := RAYS
	if not _todo.is_empty() and _middle(_todo[-1].at).distance_to(at) < TILE * 2.0:
		left = SOON
	var now := Time.get_ticks_msec()       # only for looks: nothing here is part of a replay
	var space := get_world_3d().direct_space_state
	var late: Array[Tile] = []
	while left > 0 and not _todo.is_empty():
		var t: Tile = _todo[-1]
		if t.retry > now:
			late.append(_todo.pop_back())
			continue
		while left > 0 and t.next < SPOTS * SPOTS:
			_spot(space, t, eye.y)
			t.next += 1
			left -= 1
		if t.next >= SPOTS * SPOTS:
			_todo.pop_back()
			if t.missed > SPOTS * SPOTS / 2:
				t.grown.clear()
				t.from.clear()
				t.next = 0
				t.missed = 0
				t.gaps.clear()
				t.retry = now + AGAIN
				late.append(t)
			else:
				_trim(t)
				_show(t, at)
	late.append_array(_todo)
	_todo = late
	if _todo.is_empty():
		_fill_gaps(space, eye.y, at, now)
	var list := _feet(eye)
	if list != _was:
		_was = list
		for k in kinds:
			k.look.set_shader_parameter("feet", list)
	Cost.end(&"undergrowth", t0)


## One finished square after the other that had no ground in places: looks there again.
func _fill_gaps(space: PhysicsDirectSpaceState3D, high: float, at: Vector2, now: int) -> void:
	for t: Tile in tiles.values():
		if t.gaps.is_empty() or t.next < SPOTS * SPOTS or t.retry > now:
			continue
		t.retry = now + AGAIN
		var gaps := t.gaps
		t.gaps = PackedInt32Array()
		var done := t.next
		for spot in gaps:
			t.next = spot
			_spot(space, t, high)
		t.next = done
		var more: Array = t.from.keys()
		_trim(t)
		for which: int in more:
			if t.shown.has(which):
				_clear(t, which)
		if not more.is_empty():
			_show(t, at)
		return


## The nearest who stand or drive in it: local, w = m to each side.
func _feet(eye: Vector3) -> PackedVector4Array:
	var near: Array = []
	for id: int in people:
		var n: Node3D = people[id]
		if is_instance_valid(n) and n.position.distance_squared_to(eye) < CLOSE * CLOSE:
			near.append([n.position.distance_squared_to(eye), Vector4(n.position.x, n.position.y, n.position.z, 0.75)])
	if cars != null:
		for r: Cars.Row in cars.near_:
			var at := world.from_world(r.at.x, r.at.y, r.at.z)
			if at.distance_squared_to(eye) < CLOSE * CLOSE:
				near.append([at.distance_squared_to(eye), Vector4(at.x, at.y, at.z, 1.9)])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var list := PackedVector4Array()
	list.resize(FEET)
	for i in mini(near.size(), FEET):
		list[i] = near[i][1]
	return list


static func _middle(t: Vector2i) -> Vector2:
	return (Vector2(t) + Vector2(0.5, 0.5)) * TILE


func _around(at: Vector2) -> void:
	var c := Vector2i(floori(at.x / TILE), floori(at.y / TILE))
	var r := ceili(_reach / TILE)
	for t: Vector2i in tiles.keys():
		if _middle(t).distance_to(at) > _reach + TILE * 1.5:
			_drop(tiles[t])
			tiles.erase(t)
	for z in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			var key := Vector2i(x, z)
			if not tiles.has(key) and _middle(key).distance_to(at) < _reach + TILE * 0.5:
				var t := Tile.new()
				t.at = key
				t.paved.resize(SPOTS * SPOTS)
				tiles[key] = t
	_todo.clear()
	for t: Tile in tiles.values():
		if t.next < SPOTS * SPOTS:
			_todo.append(t)
		else:
			_hide(t, at)
	for t: Tile in tiles.values():
		if t.next >= SPOTS * SPOTS:
			_show(t, at)
	_todo.sort_custom(func(a: Tile, b: Tile) -> bool: return _middle(a.at).distance_squared_to(at) > _middle(b.at).distance_squared_to(at))


func _wants(t: Tile, which: int, at: Vector2) -> bool:
	return _middle(t.at).distance_to(at) < float(kinds[which].row.reach) + TILE * 0.7 + STEP


## What of a finished square the eye is close enough to by now.
func _show(t: Tile, at: Vector2) -> void:
	for which: int in t.grown:
		if t.shown.has(which) or not _wants(t, which, at):
			continue
		var k := kinds[which]
		var places := PackedInt32Array()
		for xf: Transform3D in t.grown[which]:
			var i := k.used
			if not k.free.is_empty():
				i = k.free[-1]
				k.free.resize(k.free.size() - 1)
			elif k.used < k.many.instance_count:
				k.used += 1
				k.many.visible_instance_count = k.used
			else:
				break
			k.many.set_instance_transform(i, xf)
			places.append(i)
		t.shown[which] = places


func _hide(t: Tile, at: Vector2) -> void:
	for which: int in t.shown.keys():
		if not _wants(t, which, at):
			_clear(t, which)


func _drop(t: Tile) -> void:
	for which: int in t.shown.keys():
		_clear(t, which)


func _clear(t: Tile, which: int) -> void:
	var k := kinds[which]
	var places: PackedInt32Array = t.shown[which]
	for i in places:
		k.many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -900.0, 0.0)))
	k.free.append_array(places)
	t.shown.erase(which)


## 0 .. 1, always the same for one spot.
static func _dice(x: int, z: int, salt: int) -> float:
	return float(hash(Vector3i(x, z, salt)) & 0xffffff) / 16777216.0


func _spot(space: PhysicsDirectSpaceState3D, t: Tile, high: float) -> void:
	var gx := t.at.x * SPOTS + t.next % SPOTS
	var gz := t.at.y * SPOTS + t.next / SPOTS
	var side := TILE / SPOTS
	var x := (gx + 0.1 + 0.8 * _dice(gx, gz, 1)) * side
	var z := (gz + 0.1 + 0.8 * _dice(gx, gz, 2)) * side
	_ray.from = Vector3(x - world.offset_x, high + 70.0, z - world.offset_z)
	_ray.to = _ray.from - Vector3(0.0, 170.0, 0.0)
	var hit := space.intersect_ray(_ray)
	if hit.is_empty():
		t.missed += 1
		t.gaps.append(t.next)
		return
	var col: Object = hit.collider
	if not col.has_meta(&"grid"):
		return
	var n: Vector3 = hit.normal
	var y: float = (hit.position as Vector3).y
	var steep := sqrt(maxf(1.0 - n.y * n.y, 0.0)) / maxf(n.y, 0.05)
	var on := Underfoot.surface(col, hit.shape, hit.face_index, hit.position)
	# The first shape of a cell is the land, the second everything people built on it. Earth in there is a lawn, or a road's shoulder.
	if int(hit.shape) == int(col.get_meta(&"solid", -1)):
		t.paved[t.next] = int(on != "dirt")
		if on != "dirt" and (on != "concrete" or y > high + OVER):
			return
		if on == "dirt" and steep < SHOULDER:
			on = "lawn" if _homes.has(Vector2i(floori(x / TILE), floori(z / TILE))) else "clear"
	var from: Array = _on.get(on, [])
	if from.is_empty():
		return
	var pick := _dice(gx, gz, 3) * maxf(1.0, _sum(from, x, z, y, steep))
	for f: Array in from:
		pick -= _weight(f, x, z, y, steep)
		if pick < 0.0:
			_grow(t, f[0], Vector3(x, y, z), n, gx, gz)
			return


func _sum(from: Array, x: float, z: float, y: float, steep: float) -> float:
	var sum := 0.0
	for f: Array in from:
		sum += _weight(f, x, z, y, steep)
	return sum


func _weight(f: Array, x: float, z: float, y: float, steep: float) -> float:
	var row := kinds[f[0]].row
	var over := y - Sea.level
	if over < float(row.get("dry", 0.0)) or over > float(row.get("wet", 1e6)) or steep < float(row.slope[0]) or steep > float(row.slope[1]):
		return 0.0
	if not row.has("patch"):
		return f[1]
	var far := float(row.patch[0])
	var bare := float(row.patch[1])
	var thick := _noise.get_noise_3d(x / far, z / far, float(f[0]) * 17.3) * 0.5 + 0.5
	return float(f[1]) * smoothstep(bare - 0.1, bare + 0.12, thick)


func _grow(t: Tile, which: int, at: Vector3, n: Vector3, gx: int, gz: int) -> void:
	var k := kinds[which]
	var up := Vector3.UP.lerp(n, float(k.row.tilt)).normalized()
	var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, _dice(gx, gz, 4) * TAU)
	var size := lerpf(float(k.row.size[0]), float(k.row.size[1]), _dice(gx, gz, 5))
	(t.grown.get_or_add(which, []) as Array).append(Transform3D(b.scaled(Vector3.ONE * size), at))
	(t.from.get_or_add(which, []) as Array).append(t.next)


## Next to paving a plant stands back a little and stays small, so it doesn't lie over the walk.
func _trim(t: Tile) -> void:
	for which: int in t.grown:
		var list: Array = t.grown[which]
		var spots: Array = t.from.get(which, [])
		var first := list.size() - spots.size()      # the ones before came up earlier
		for i in range(first, list.size()):
			var on: int = spots[i - first]
			if t.paved[on] == 1:
				continue               # it came up in a crack
			var away := Vector3.ZERO
			var near := false
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var x := on % SPOTS + dx
					var z := on / SPOTS + dz
					if x >= 0 and z >= 0 and x < SPOTS and z < SPOTS and t.paved[z * SPOTS + x] == 1:
						near = true
						away -= Vector3(dx, 0.0, dz)
			if near:
				var xf: Transform3D = list[i]
				list[i] = Transform3D(xf.basis * 0.6, xf.origin + away.normalized() * 0.3)
	t.from.clear()
