extends RefCounted
## Joins what src/bake/cell_merge.gd kept apart, when a square is loaded: every material of every part is a draw of its own, and
## hundreds of draws cost more than all their triangles do. Any thread; never changes the arrays it is given.

const FLAT := [&"road", &"walk", &"verge", &"pool"]      # lies on the ground: nothing to throw a shadow with
const SAME := {&"glow": &"paint", &"stripe": &"road"}      # drawn by the same shader (road.gdshader hides far stripes itself)
const FEW := 600                   # corners: what is this little may as well be drawn from any distance
const WALL := 2.0                  # src/bake/buildings.gd: WALL.concrete and WALL.roof
const TILES := 6.0
# What flat roofs look like from afar, in the order of KINDS in src/bake/roofs.gd
const ROOFS := [Color(0.20, 0.19, 0.17), Color(0.14, 0.135, 0.13), Color(0.44, 0.44, 0.43), Color(0.11, 0.11, 0.105)]


## Parts of a square one can walk in. The ones that end at 480 m join those that never do: a full square is never that far away.
static func full(parts: Array) -> Array:
	var out: Array = []
	var base: Dictionary = {}          # material -> arrays
	var near: Array = []
	var close: Dictionary = {}
	for p: Dictionary in parts:
		if not _joins(p):
			out.append(p)
		elif float(p.reach) > 0.0 and float(p.reach) < 300.0:
			near.append(p)
		else:
			for s: Array in p.surfaces:
				_into(base, s[0], s[1])
	for p: Dictionary in near:
		for s: Array in p.surfaces:
			var mat := StringName(s[0])
			var few := (s[1][Mesh.ARRAY_INDEX] as PackedInt32Array).size() < FEW and base.has(SAME.get(mat, mat))
			_into(base if few or mat == &"stripe" else close, mat, s[1])
	var stands: Array = []
	var lies: Array = []
	for mat: StringName in base:
		(lies if FLAT.has(mat) else stands).append([mat, base[mat]])
	if not stands.is_empty():
		out.append(_part(stands, 0.0, 0.0))
	if not lies.is_empty():
		var p := _part(lies, 0.0, 0.0)
		p.flat = true
		out.append(p)
	if not close.is_empty():
		out.append(_part(close.keys().map(func(mat: StringName) -> Array: return [mat, close[mat]]), float(near[0].reach), float(near[0].margin)))
	return out


## Of one that is only seen from afar: sidewalks become plain concrete, roofs plain walls that lie down.
static func low(parts: Array) -> Array:
	var out: Array = []
	var base: Dictionary = {}
	for p: Dictionary in parts:
		if not _joins(p):
			out.append(p)
		elif float(p.reach) == 0.0:
			for s: Array in p.surfaces:
				var mat := StringName(s[0])
				if mat == &"walk":
					_into(base, &"concrete", _plain(s[1]))
				elif mat == &"roof":
					_into(base, &"facade", _roof(s[1]))
				else:
					_into(base, mat, s[1])
	if not base.is_empty():
		out.append(_part(base.keys().map(func(mat: StringName) -> Array: return [mat, base[mat]]), 0.0, 0.0))
	return out


## The bare ground stays by itself, and so does what is drawn many times.
static func _joins(p: Dictionary) -> bool:
	return (p.multi as PackedFloat32Array).is_empty() and not p.has("begin") and not (p.surfaces.size() == 1 and StringName(p.surfaces[0][0]) == &"ground")


static func _part(surfaces: Array, reach: float, margin: float) -> Dictionary:
	return {"surfaces": surfaces, "reach": reach, "margin": margin, "multi": PackedFloat32Array()}


static func _into(by: Dictionary, mat_: StringName, a: Array) -> void:
	var mat: StringName = SAME.get(mat_, mat_)
	by[mat] = _joined(by[mat], a) if by.has(mat) else a


static func _joined(one: Array, two: Array) -> Array:
	var big := one
	var small := two
	if (one[Mesh.ARRAY_INDEX] as PackedInt32Array).size() < (two[Mesh.ARRAY_INDEX] as PackedInt32Array).size():
		big = two
		small = one
	var out: Array = big.duplicate()
	var v: PackedVector3Array = big[Mesh.ARRAY_VERTEX].duplicate()
	var at := v.size()
	v.append_array(small[Mesh.ARRAY_VERTEX])
	out[Mesh.ARRAY_VERTEX] = v
	var n: PackedVector3Array = big[Mesh.ARRAY_NORMAL].duplicate()
	n.append_array(small[Mesh.ARRAY_NORMAL])
	out[Mesh.ARRAY_NORMAL] = n
	var c: PackedColorArray = big[Mesh.ARRAY_COLOR].duplicate()
	c.append_array(small[Mesh.ARRAY_COLOR])
	out[Mesh.ARRAY_COLOR] = c
	for k: int in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		var u: PackedVector2Array = big[k].duplicate()
		u.append_array(small[k])
		out[k] = u
	var idx: PackedInt32Array = big[Mesh.ARRAY_INDEX].duplicate()
	var more: PackedInt32Array = small[Mesh.ARRAY_INDEX].duplicate()
	for i in more.size():
		more[i] += at
	idx.append_array(more)
	out[Mesh.ARRAY_INDEX] = idx
	return out


static func _plain(a: Array) -> Array:
	var out := a.duplicate()
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR].duplicate()
	c.fill(Color.WHITE)
	out[Mesh.ARRAY_COLOR] = c
	return out


## From what src/render/roof.gdshader reads to what src/render/facade.gdshader does.
static func _roof(a: Array) -> Array:
	var out := a.duplicate()
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR].duplicate()
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV].duplicate()
	var w: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2].duplicate()
	for i in c.size():
		var kind := floori(w[i].x + 0.001)
		if kind < ROOFS.size():
			c[i] = ROOFS[kind]
			uv[i].y += 50.0            # above any window or dirty foot of a wall
			w[i].x = WALL
		else:
			c[i] = Color(c[i] / (0.85 if kind == 4 else 1.3), 1.0)
			w[i].x = TILES
	out[Mesh.ARRAY_COLOR] = c
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_TEX_UV2] = w
	return out
