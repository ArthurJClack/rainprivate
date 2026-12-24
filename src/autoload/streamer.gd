extends Node
## Loads and unloads the world in rings around every player: full cells near, low cells out to 1.5 km, 512 m impostor
## tiles past that. Building happens on worker threads; the main thread only swaps finished squares in, inside a budget.
##
##   Streamer.start(world_root, source)          world_root: src/world/origin.gd, source: src/world/cell_source.gd
##   Streamer.set_viewer(peer, x, z, vx, vz)     world coordinates, every frame
##
## A peer draws only its own rings. The host also runs the sim for the union of everyone's: sim_cells().

const Cells := preload("res://src/world/cells.gd")
const Source := preload("res://src/world/cell_source.gd")
const Origin := preload("res://src/world/origin.gd")
const Replay := preload("res://src/core/replay.gd")
const Cost := preload("res://src/core/cost.gd")

enum State { UNLOADED, LOADING, LOW, FULL }

const FULL_R := 300.0
const LOW_R := 1500.0
const FAR_R := 6000.0
const HYSTERESIS := 24.0           # how much further out a square has to be before it leaves its ring
const SCAN_EVERY := 0.07           # seconds between ring scans of one viewer; each ring gets every third
const RINGS := [&"full", &"low", &"far"]
const RADIUS := {&"full": FULL_R, &"low": LOW_R, &"far": FAR_R}
const NO_VIEWER := {"full": {}, "low": {}, "far": {}}

var budget_ms := 1.0               # main-thread time a frame for swapping in and freeing
var unload_after := 30.0           # seconds a square stays after leaving every ring
var max_jobs := 0                  # builds in flight; 0 = by CPU count
var stats := {"queued": 0, "building": 0, "load_ms": 0.0, "swaps": 0}

var _root: Origin = null
var _source: Source = null
var _cells: Dictionary = {}        # cell -> record
var _tiles: Dictionary = {}        # tile -> record
var _viewers: Dictionary = {}      # peer -> {x, z, vx, vz, scan_at, ring, full, low, far}
var _local := 1
var _jobs: Array = []              # {task, rec, detail, out}
var _swap: Array = []              # finished jobs waiting for main-thread time
var _trash: Array[Node] = []
var _queue: Array = []             # [score, record], best last
var _pending: Dictionary = {}      # squares that need a build: key -> record
var _leaving: Dictionary = {}      # squares in nobody's ring, waiting out unload_after
var _dirty := false
var _time := 0.0
var _expire_at := 0.0
var _peak_swap := 0.0              # us, decaying: the slowest recent swap


func _ready() -> void:
	process_priority = -50
	set_process(false)


func running() -> bool:
	return _root != null


func start(root: Origin, source: Source) -> void:
	stop()
	_root = root
	_root.tree_exited.connect(stop)
	_source = source
	_local = Net.my_peer()
	_time = 0.0
	_expire_at = 0.0
	if max_jobs <= 0:
		max_jobs = clampi(OS.get_processor_count() - 1, 2, 6)
	set_process(true)


## Frees everything now. Waits for builds in flight. Runs by itself when the world root leaves the tree.
func stop() -> void:
	if _root == null:
		return
	_root.tree_exited.disconnect(stop)
	var with_root := not _root.is_inside_tree()      # then the squares go down with it
	for j: Dictionary in _jobs:
		WorkerThreadPool.wait_for_task_completion(int(j.task))
	_jobs.clear()
	_swap.clear()
	_queue.clear()
	_pending.clear()
	_leaving.clear()
	for table: Dictionary in [_cells, _tiles]:
		for rec: Dictionary in table.values():
			if not with_root:
				_free_node(rec.node)
		table.clear()
	for n: Node in _trash:
		if not with_root:
			_free_node(n)
	_trash.clear()
	_viewers.clear()
	_root = null
	_source = null
	set_process(false)


func set_viewer(peer: int, x: float, z: float, vx: float = 0.0, vz: float = 0.0) -> void:
	var v: Dictionary = _viewers.get(peer, {})
	if v.is_empty():
		v = {"scan_at": 0.0, "ring": 0, "full": {}, "low": {}, "far": {}}
		_viewers[peer] = v
	v.x = x
	v.z = z
	v.vx = vx
	v.vz = vz


func drop_viewer(peer: int) -> void:
	var v: Dictionary = _viewers.get(peer, NO_VIEWER)
	_viewers.erase(peer)
	if peer != _local:
		return
	for kind: StringName in RINGS:
		for id: int in v[kind]:
			_touch(id, kind == &"far")


func state_of(cell: int) -> State:
	return (_cells[cell] as Dictionary).state if _cells.has(cell) else State.UNLOADED


## {UNLOADED: 0, LOADING: n, LOW: n, FULL: n}, plus tiles on screen.
func counts() -> Dictionary:
	var out := {"loading": 0, "low": 0, "full": 0, "tiles": 0}
	for rec: Dictionary in _cells.values():
		match int(rec.state):
			State.LOADING: out.loading += 1
			State.LOW: out.low += 1
			State.FULL: out.full += 1
	for rec: Dictionary in _tiles.values():
		if rec.node != null and (rec.node as Node3D).visible:
			out.tiles += 1
	return out


## The full ring of one player, as cell ids.
func full_cells(peer: int) -> Array:
	return ((_viewers.get(peer, {}) as Dictionary).get("full", {}) as Dictionary).keys()


## Every cell in anyone's full ring: what the host simulates.
func sim_cells() -> Array:
	var u: Dictionary = {}
	for v: Dictionary in _viewers.values():
		u.merge(v.full as Dictionary)
	return u.keys()


## Nothing left to build, swap or free.
func idle() -> bool:
	return _queue.is_empty() and _jobs.is_empty() and _swap.is_empty() and _trash.is_empty() and not _dirty


func _process(delta: float) -> void:
	var t0 := Cost.begin()
	_time += delta
	for peer: int in _viewers:
		var v: Dictionary = _viewers[peer]
		if _time >= float(v.scan_at):
			v.scan_at = _time + SCAN_EVERY
			_scan(peer, v)
			break                      # one ring of one viewer a frame
	if _dirty:
		_dirty = false
		_requeue()
	if _time >= _expire_at:
		_expire_at = _time + 0.5
		_expire()
	_collect()
	_swap_in(t0)
	_dispatch()
	if Replay.strict:
		_all_now()
	stats.queued = _queue.size()
	stats.building = _jobs.size()
	Cost.end(&"streamer", t0)


# ------------------------------------------------------------------------------------------------------------ rings
## Looks at one of a viewer's three rings (one a call, to keep the cost of a frame flat) and notes which squares changed.
func _scan(peer: int, v: Dictionary) -> void:
	var kind: StringName = RINGS[int(v.ring)]
	v.ring = (int(v.ring) + 1) % RINGS.size()
	var before: Dictionary = v[kind]
	var tiles := kind == &"far"
	var now := _ring(v, Cells.TILE if tiles else Cells.SIZE, float(RADIUS[kind]), before)
	v[kind] = now
	if peer != _local:
		return                         # only the local player's squares are drawn; others matter to sim_cells()
	for id: int in now:
		if not before.has(id):
			_touch(id, tiles)
	for id: int in before:
		if not now.has(id):
			_touch(id, tiles)


## The squares within `radius`, plus the ones already in the ring that are still within the hysteresis band. Walks each
## column's span directly instead of testing every square around the player.
static func _ring(v: Dictionary, size: float, radius: float, before: Dictionary) -> Dictionary:
	var x: float = v.x
	var z: float = v.z
	var out: Dictionary = {}
	var keep := radius + HYSTERESIS
	for cx in range(floori((x - keep) / size), floori((x + keep) / size) + 1):
		var dx := maxf(maxf(cx * size - x, x - (cx + 1) * size), 0.0)
		var outer := sqrt(maxf(keep * keep - dx * dx, 0.0))
		var inner := sqrt(radius * radius - dx * dx) if dx <= radius else -1.0
		var in_a := floori((z - inner) / size) if inner >= 0.0 else 1
		var in_b := floori((z + inner) / size) if inner >= 0.0 else 0
		for cz in range(floori((z - outer) / size), floori((z + outer) / size) + 1):
			var id := Cells.pack(cx, cz)
			if (cz >= in_a and cz <= in_b) or before.has(id):
				out[id] = true
	return out


## Works out again what one square should be, and lists it as pending or leaving.
func _touch(id: int, tile: bool) -> void:
	var v: Dictionary = _viewers.get(_local, NO_VIEWER)
	var want := 0
	if tile:
		want = Source.FAR if (v.far as Dictionary).has(id) else 0
	elif (v.full as Dictionary).has(id):
		want = Source.FULL
	elif (v.low as Dictionary).has(id):
		want = Source.LOW
	var table := _tiles if tile else _cells
	var rec: Dictionary = table.get(id, {})
	if rec.is_empty():
		if want == 0:
			return
		rec = {"id": id, "coord": Cells.unpack(id), "tile": tile, "state": State.UNLOADED, "want": 0, "have": 0,
			"building": 0, "node": null, "left_at": 0.0, "covered": 0}
		table[id] = rec
	if want == 0 and int(rec.want) != 0:
		rec.left_at = _time
	rec.want = want
	# Tiles and cells use the same ids, so tiles are listed under the negative one.
	var key := -id - 1 if tile else id
	if want == 0:
		_leaving[key] = rec
	else:
		_leaving.erase(key)
	if want != 0 and want != int(rec.have) and int(rec.building) == 0:
		_pending[key] = rec
	else:
		_pending.erase(key)
	_dirty = true


## Score = (1 / distance) x (1 + speed toward it / 20 m/s); the 9 cells around the player always come first.
func _requeue() -> void:
	_queue.clear()
	var v: Dictionary = _viewers.get(_local, {})
	if v.is_empty():
		return
	var x: float = v.x
	var z: float = v.z
	var here := Vector2i(floori(x / Cells.SIZE), floori(z / Cells.SIZE))
	for rec: Dictionary in _pending.values():
		var c: Vector2i = rec.coord
		var size := Cells.TILE if rec.tile else Cells.SIZE
		var to := Vector2((c.x + 0.5) * size - x, (c.y + 0.5) * size - z)
		var d := maxf(to.length(), 1.0)
		var closing := maxf((to.x * float(v.vx) + to.y * float(v.vz)) / d, 0.0)
		var score := (1.0 + closing / 20.0) / d
		if not rec.tile and maxi(absi(c.x - here.x), absi(c.y - here.y)) <= 1:
			score += 1000.0
		_queue.append([score, rec])
	_queue.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))


# ---------------------------------------------------------------------------------------------------------- building
func _dispatch() -> void:
	while _jobs.size() + _swap.size() < max_jobs * 2 and _jobs.size() < max_jobs and not _queue.is_empty():
		var q: Array = _queue.pop_back()
		var rec: Dictionary = q[1]
		var detail := int(rec.want)
		rec.building = detail
		_pending.erase(-int(rec.id) - 1 if rec.tile else int(rec.id))
		if rec.node == null:
			rec.state = State.LOADING
		var out := {"built": null, "ms": 0.0}
		var source := _source
		var coord: Vector2i = rec.coord
		var task := WorkerThreadPool.add_task(func() -> void:
			var t := Time.get_ticks_usec()
			out.built = source.build(coord, detail)
			out.ms = (Time.get_ticks_usec() - t) / 1000.0, false, "cell")
		_jobs.append({"task": task, "rec": rec, "detail": detail, "out": out})


## Everything that is wanted, in the order it was asked for, however long it takes.
func _all_now() -> void:
	while not _jobs.is_empty():
		var jobs := _jobs.duplicate()
		_jobs.clear()
		for j: Dictionary in jobs:
			WorkerThreadPool.wait_for_task_completion(int(j.task))
			_finish(j)
		_dispatch()
	while not _trash.is_empty():
		_free_node(_trash.pop_back())


func _collect() -> void:
	for i in range(_jobs.size() - 1, -1, -1):
		var j: Dictionary = _jobs[i]
		if WorkerThreadPool.is_task_completed(int(j.task)):
			WorkerThreadPool.wait_for_task_completion(int(j.task))
			_jobs.remove_at(i)
			_swap.append(j)
			stats.load_ms = lerpf(float(stats.load_ms), float(j.out.ms), 0.1)


## Swaps and frees until the budget is spent. A swap only starts if the slowest recent one would still fit, but at least
## one happens every frame so a slow machine still gets its world.
func _swap_in(t0: int) -> void:
	var budget := budget_ms * 1000.0
	var did := 0
	var t := Time.get_ticks_usec()
	while (not _swap.is_empty() or not _trash.is_empty()) and (did == 0 or (t - t0) + _peak_swap <= budget):
		if not _swap.is_empty():
			_finish(_swap.pop_front())
		else:
			_free_node(_trash.pop_back())
		var t2 := Time.get_ticks_usec()
		_peak_swap = maxf(float(t2 - t), _peak_swap * 0.98)
		t = t2
		did += 1
	stats.swaps = did


func _finish(j: Dictionary) -> void:
	var rec: Dictionary = j.rec
	rec.building = 0
	var detail := int(j.detail)
	if int(rec.want) != detail:
		# It left the ring, or changed ring, while it was being built.
		if rec.node == null:
			rec.state = State.UNLOADED
		_touch(int(rec.id), rec.tile)
		return
	var node := _source.place(j.out.built, detail)
	if node != null:
		var c: Vector2i = rec.coord
		var size := Cells.TILE if rec.tile else Cells.SIZE
		node.position = _root.from_world(c.x * size, 0.0, c.y * size)
		_root.add_child(node)
	var had := int(rec.have)
	if rec.node != null:
		(rec.node as Node3D).visible = false
		_trash.append(rec.node)
	rec.node = node
	rec.have = detail
	if rec.tile:
		rec.covered = _count_cover(rec.coord)
		_show_tile(rec)
		return
	rec.state = State.FULL if detail == Source.FULL else State.LOW
	if had == 0:
		_cover(int(rec.id), 1)
	Events.cell_loaded.emit(int(rec.id), detail)


func _expire() -> void:
	for key: int in _leaving.keys():
		var rec: Dictionary = _leaving[key]
		if int(rec.building) != 0 or _time - float(rec.left_at) < unload_after:
			continue
		_leaving.erase(key)
		(_tiles if rec.tile else _cells).erase(int(rec.id))
		if rec.node == null:
			continue
		(rec.node as Node3D).visible = false
		_trash.append(rec.node)
		if not rec.tile:
			_cover(int(rec.id), -1)
			Events.cell_unloaded.emit(int(rec.id))


# ------------------------------------------------------------------------------------------------------- far tiles
## A far tile hides once all 16 of its cells are standing, so the two never draw on top of each other for long.
func _cover(cell: int, by: int) -> void:
	var rec: Dictionary = _tiles.get(Cells.tile_of(cell), {})
	if not rec.is_empty() and rec.node != null:
		rec.covered = int(rec.covered) + by
		_show_tile(rec)


func _count_cover(tile: Vector2i) -> int:
	var n := 0
	for x in Cells.PER_TILE:
		for z in Cells.PER_TILE:
			var rec: Dictionary = _cells.get(Cells.pack(tile.x * Cells.PER_TILE + x, tile.y * Cells.PER_TILE + z), {})
			if not rec.is_empty() and rec.node != null:
				n += 1
	return n


func _show_tile(rec: Dictionary) -> void:
	if rec.node != null:
		(rec.node as Node3D).visible = int(rec.covered) < Cells.PER_TILE * Cells.PER_TILE


static func _free_node(n: Variant) -> void:
	if n != null and is_instance_valid(n):
		(n as Node).free()
