extends RefCounted
## Where one can walk in a room of src/interiors/plan.gd: squares of 0.2 m on every floor, up and down the stairs, round the furniture.
## Made from what is solid in there, so whatever the plan learns to build is in it. In the room's own meters; no nodes, takes a tenth of a second or
## two, so it belongs on a worker thread. Doors count as open. Used by src/police/indoors.gd.

const SIDE := 0.2                  # m, a square
const SHOULDER := 0.31             # m kept from anything solid
const HEAD := 1.72                 # m that have to be free over a floor
const RISE := 0.42                 # m, what a body walks up without noticing: Body.STEP
const SEAM := 0.06                 # m two floors may lie apart
const LOOKS := 5.5                 # m from one place worth a look to the next, more or less
const MOST := 16

var spots := PackedVector3Array()  # from where one has seen all of it, the ones by the front door first
var size := 0                      # squares in it
var _net := AStar3D.new()


## solids: [[size], [middle]] as in a plan. start: on the floor inside the front door.
static func make(solids: Array, start: Vector3) -> RefCounted:
	var f: RefCounted = new()
	f._make(solids, start)
	return f


func _make(solids: Array, start: Vector3) -> void:
	var x0 := INF
	var z0 := INF
	var x1 := -INF
	var z1 := -INF
	for s: Array in solids:
		x0 = minf(x0, float(s[1][0]) - float(s[0][0]) * 0.5)
		x1 = maxf(x1, float(s[1][0]) + float(s[0][0]) * 0.5)
		z0 = minf(z0, float(s[1][2]) - float(s[0][2]) * 0.5)
		z1 = maxf(z1, float(s[1][2]) + float(s[0][2]) * 0.5)
	if x1 <= x0:
		return
	var wide := ceili((x1 - x0) / SIDE)
	var deep := ceili((z1 - z0) / SIDE)
	var tops: Array[PackedFloat32Array] = []       # of each square: what one could stand on
	var full: Array[PackedFloat32Array] = []       # and what is in the way: from, to, from, to ...
	tops.resize(wide * deep)
	full.resize(wide * deep)
	for s: Array in solids:
		var hx := float(s[0][0]) * 0.5
		var hz := float(s[0][2]) * 0.5
		var mx := float(s[1][0]) - x0
		var mz := float(s[1][2]) - z0
		var low := float(s[1][1]) - float(s[0][1]) * 0.5
		var top := float(s[1][1]) + float(s[0][1]) * 0.5
		for i in range(maxi(ceili((mx - hx - SHOULDER) / SIDE - 0.5), 0), mini(floori((mx + hx + SHOULDER) / SIDE - 0.5) + 1, wide)):
			var x := (i + 0.5) * SIDE
			for k in range(maxi(ceili((mz - hz - SHOULDER) / SIDE - 0.5), 0), mini(floori((mz + hz + SHOULDER) / SIDE - 0.5) + 1, deep)):
				var z := (k + 0.5) * SIDE
				var n := i * deep + k
				full[n].append(low)
				full[n].append(top)
				if absf(x - mx) <= hx + SEAM and absf(z - mz) <= hz + SEAM and not tops[n].has(top):
					tops[n].append(top)
	# What is left are the places somebody fits.
	var at := PackedVector3Array()
	var here: Array[PackedInt32Array] = []         # square -> numbers of its places
	here.resize(wide * deep)
	for n in tops.size():
		for y in tops[n]:
			var free := true
			for j in range(0, full[n].size(), 2):
				if full[n][j] < y + HEAD and full[n][j + 1] > y + RISE:
					free = false
					break
			if free:
				here[n].append(at.size())
				at.append(Vector3(x0 + (n / deep + 0.5) * SIDE, y, z0 + (n % deep + 0.5) * SIDE))
	# From the door on: what one can get to.
	var first := -1
	var least := 1.2
	for i in at.size():
		var d := at[i].distance_to(start)
		if d < least:
			least = d
			first = i
	if first < 0:
		return
	var seen := PackedByteArray()
	seen.resize(at.size())
	seen[first] = 1
	var list := PackedInt32Array([first])
	var ways := PackedInt32Array()                 # from, to, from, to ...
	var next := func(i: int, dx: int, dz: int) -> int:
		var gx := roundi((at[i].x - x0) / SIDE - 0.5) + dx
		var gz := roundi((at[i].z - z0) / SIDE - 0.5) + dz
		if gx < 0 or gz < 0 or gx >= wide or gz >= deep:
			return -1
		for j in here[gx * deep + gz]:
			if absf(at[j].y - at[i].y) < RISE:
				return j
		return -1
	var k_ := 0
	while k_ < list.size():
		var i := list[k_]
		k_ += 1
		var a: Array[int] = [next.call(i, 1, 0), next.call(i, 0, 1), next.call(i, -1, 0), next.call(i, 0, -1)]
		var round_ := 0
		for q in 4:
			var j := a[q]
			if j < 0:
				continue
			round_ += 1
			ways.append(i)
			ways.append(j)
			if seen[j] == 0:
				seen[j] = 1
				list.append(j)
			var o := a[(q + 1) % 4]                # across a corner only if both sides of it are free
			if o >= 0:
				var step: Array = [[1, 1], [-1, 1], [-1, -1], [1, -1]][q]
				var c: int = next.call(i, step[0], step[1])
				if c >= 0:
					ways.append(i)
					ways.append(c)
		_net.add_point(i, at[i], 1.0 if round_ == 4 else 1.5)      # down the middle rather than along the wall
	for j in range(0, ways.size(), 2):
		if ways[j] < ways[j + 1]:
			_net.connect_points(ways[j], ways[j + 1])
	size = list.size()
	_look_round(at, list)


## Places to look from: each time the one furthest from those there are, with other floors a long way off.
func _look_round(at: PackedVector3Array, list: PackedInt32Array) -> void:
	var few := PackedVector3Array()
	for i in range(0, list.size(), 7):
		if _net.get_point_weight_scale(list[i]) == 1.0:
			few.append(at[list[i]])
	if few.is_empty():
		return
	var off := PackedFloat32Array()
	off.resize(few.size())
	off.fill(INF)
	var on := few[0]
	while spots.size() < MOST:
		spots.append(on)
		var most := 0.0
		var far := 0
		for i in few.size():
			off[i] = minf(off[i], few[i].distance_to(on) + absf(few[i].y - on.y) * 3.0)
			if off[i] > most:
				most = off[i]
				far = i
		if most < LOOKS:
			return
		on = few[far]


## On foot from one place to another, both in the room's own meters. Empty: there is no way.
func way(from: Vector3, to: Vector3) -> PackedVector3Array:
	if size == 0:
		return PackedVector3Array()
	return _net.get_point_path(_net.get_closest_point(from), _net.get_closest_point(to))


## How far that is from the closest place one can stand.
func off(p: Vector3) -> float:
	return INF if size == 0 else _net.get_closest_position_in_segment(p).distance_to(p)
