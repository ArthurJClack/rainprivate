extends Node
## What was left lying about: guns, the dead, car parts, holes somebody dug. Kept by 128 m cell in the save, told to whoever
## comes near a cell, and cleared away in time, never in front of anybody. Rows: data/persist.json. docs/systems/persist.md
##
## This only keeps the list. Who puts something here decides what it means: src/combat/combat.gd (guns), src/pop/strays.gd
## (the dead), src/vehicles/scrap.gd (parts), src/items/stashes.gd (holes, loose bricks and floorboards).
##
## A thing: {k: kind, at: Vector3 (world), yaw, till: game s, 0 = for good, ...}. Keys that begin with "_" stay with the host.
## The host's word counts; on a client `things` is what it has been told.

const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cells := preload("res://src/world/cells.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/persist.json"
const REACH := 170.0               # m to a cell that somebody hears of
const HOUR := 3600.0

signal came(n: int)                # every machine
signal went(n: int, thing: Dictionary, why: String)
signal found(n: int)               # host: somebody who lives here came across it

static var rows: Dictionary = {}

var players: Players
var off_street := Callable()       # (at) -> m to where people walk. None: nobody walks here
var things: Dictionary = {}        # number -> thing
var cells: Dictionary = {}         # cell -> {number: true}
var cleared := 0                   # for tests
var _next := 1
var _knows: Dictionary = {}        # host: peer -> {cell: true}
var _turn := 0


static func prepare() -> void:
	if rows.is_empty():
		rows = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		rows.erase("_schema")


func setup(p_players: Players) -> void:
	prepare()
	players = p_players
	if Net.is_host() and Game.state != null:
		var left: Dictionary = Game.state.left
		things = left.get_or_add("things", {})
		_next = int(left.get("next", 1))
		for n: int in things.keys():
			if rows.has(things[n].get("k", "")):
				_sort(n, things[n].at)
			else:
				things.erase(n)


func _ready() -> void:
	Net.calls.on(&"left", _told)
	if Net.is_host():
		Clock.tick.connect(_tick)
		players.left.connect(func(peer: int) -> void: _knows.erase(peer))


func _exit_tree() -> void:
	Net.calls.off(&"left")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


# ------------------------------------------------------------------------------------------------------------- the list
## Host. 0: that cell is full, and this kind doesn't make room.
func put(kind: String, at: Vector3, yaw: float, more: Dictionary = {}) -> int:
	var row: Dictionary = rows[kind]
	var cell := Cells.at(at.x, at.z)
	var had := of_kind(kind, cell)
	if had.size() >= int(row.most):
		if String(row.get("full", "")) == "refuse":
			return 0
		drop(_oldest(had), "crowded")
	var n := _next
	_next += 1
	Game.state.left["next"] = _next
	var t := {"k": kind, "at": at, "yaw": yaw, "till": till(kind, at), "_put": Clock.game_s}
	t.merge(more, true)
	things[n] = t
	_sort(n, at)
	_say(n)
	came.emit(n)
	return n


## Host: gone. why: "taken" by somebody, or how the city got rid of it.
func drop(n: int, why: String = "taken") -> void:
	if not things.has(n):
		return
	var t: Dictionary = things[n]
	var cell := Cells.at((t.at as Vector3).x, (t.at as Vector3).z)
	things.erase(n)
	_unsort(n, cell)
	if bool(rows[t.k].tell):
		_send(cell, [cell, {n: null}])
	went.emit(n, t, why)


## Host: something about it is different now.
func change(n: int, more: Dictionary) -> void:
	(things[n] as Dictionary).merge(more, true)
	_say(n)


## Host: it lies somewhere else. The clock starts again when that is more than a nudge.
func move(n: int, at: Vector3, yaw: float) -> void:
	var t: Dictionary = things[n]
	var from: Vector3 = t.at
	var was := Cells.at(from.x, from.z)
	if was != Cells.at(at.x, at.z):
		_unsort(n, was)
		if bool(rows[t.k].tell):
			_send(was, [was, {n: null}])
		_sort(n, at)
	t.at = at
	t.yaw = yaw
	if from.distance_to(at) > 3.0:
		t.till = till(t.k, at)
	_say(n)


## When something of this kind is gone from here, game s, 0 = never.
func till(kind: String, at: Vector3) -> float:
	var row: Dictionary = rows[kind]
	var h := float(row.street if on_street(kind, at) else row.hidden)
	return Clock.game_s + h * HOUR if h > 0.0 else 0.0


func on_street(kind: String, at: Vector3) -> bool:
	return off_street.is_valid() and float(off_street.call(at)) < float(rows[kind].walks)


func of_kind(kind: String, cell: int) -> Array:
	return (cells.get(cell, {}) as Dictionary).keys().filter(func(n: int) -> bool: return things[n].k == kind)


## Numbers of one kind within `r` m.
func near(at: Vector3, r: float, kind: String) -> Array[int]:
	var out: Array[int] = []
	for x in range(floori((at.x - r) / Cells.SIZE), floori((at.x + r) / Cells.SIZE) + 1):
		for z in range(floori((at.z - r) / Cells.SIZE), floori((at.z + r) / Cells.SIZE) + 1):
			for n: int in cells.get(Cells.pack(x, z), {}):
				if things[n].k == kind and (things[n].at as Vector3).distance_squared_to(at) < r * r:
					out.append(n)
	return out


func _sort(n: int, at: Vector3) -> void:
	(cells.get_or_add(Cells.at(at.x, at.z), {}) as Dictionary)[n] = true


func _unsort(n: int, cell: int) -> void:
	if cells.has(cell):
		(cells[cell] as Dictionary).erase(n)
		if (cells[cell] as Dictionary).is_empty():
			cells.erase(cell)


func _oldest(list: Array) -> int:
	var best: int = list[0]
	for n: int in list:
		if float(things[n]._put) < float(things[best]._put):
			best = n
	return best


# -------------------------------------------------------------------------------------------------------- the host's round
func _tick(_dt: float) -> void:
	var t0 := Cost.begin()
	if Clock.tick_count % 15 == 0:
		for peer: int in players.bodies:
			if peer != Net.my_peer() and Net.is_ready(peer):
				_catch_up(peer)
	if not cells.is_empty():               # every cell gets its turn, a few a tick
		var all := cells.keys()
		for k in mini(4, all.size()):
			_turn = (_turn + 1) % all.size()
			_tidy(all[_turn])
	Cost.end(&"persist", t0)


func _tidy(cell: int) -> void:
	for n: int in (cells.get(cell, {}) as Dictionary).keys():
		var t: Dictionary = things.get(n, {})
		if t.is_empty() or t.has("trunk"):     # in a trunk: neither found nor in anybody's way
			continue
		var row: Dictionary = rows[t.k]
		if row.has("found") and not t.has("_found") and Clock.game_s - float(t._put) > float(row.found) * HOUR and on_street(t.k, t.at):
			t["_found"] = true
			found.emit(n)
		if float(t.till) > 0.0 and Clock.game_s > float(t.till) and not seen(t.at, float(row.sight)):
			cleared += 1
			drop(n, "cleared")


## Is anybody who plays that close?
func seen(at: Vector3, far: float) -> bool:
	for b: Body in players.bodies.values():
		if b.at().distance_squared_to(at) < far * far:
			return true
	return false


# ------------------------------------------------------------------------------------------------------------ the network
## What a peer needs to hear: the cells round them. Late or not, everybody gets a cell's things when they get there.
func _catch_up(peer: int) -> void:
	var at := (players.bodies[peer] as Body).at()
	var known: Dictionary = _knows.get_or_add(peer, {})
	for cell: int in known.keys():
		if Cells.distance(Cells.unpack(cell), Cells.SIZE, at.x, at.z) > REACH + 60.0:
			known.erase(cell)
			Net.calls.send(&"left", [cell, null], peer)
	for x in range(floori((at.x - REACH) / Cells.SIZE), floori((at.x + REACH) / Cells.SIZE) + 1):
		for z in range(floori((at.z - REACH) / Cells.SIZE), floori((at.z + REACH) / Cells.SIZE) + 1):
			var cell := Cells.pack(x, z)
			if known.has(cell):
				continue
			known[cell] = true
			var list := {}
			for n: int in cells.get(cell, {}):
				if bool(rows[things[n].k].tell):
					list[n] = open_part(things[n])
			if not list.is_empty():
				Net.calls.send(&"left", [cell, list], peer)


static func open_part(t: Dictionary) -> Dictionary:
	var out := {}
	for key: String in t:
		if not key.begins_with("_") and key != "till":
			out[key] = t[key]
	return out


func _say(n: int) -> void:
	var t: Dictionary = things[n]
	if bool(rows[t.k].tell):
		var cell := Cells.at((t.at as Vector3).x, (t.at as Vector3).z)
		_send(cell, [cell, {n: open_part(t)}])


func _send(cell: int, what: Array) -> void:
	for peer: int in _knows:
		if (_knows[peer] as Dictionary).has(cell) and Net.is_ready(peer):
			Net.calls.send(&"left", what, peer)


## [cell, {number: thing or null}], or [cell, null]: too far off to matter.
func _told(_from: int, x: Array) -> void:
	if Net.is_host():
		return
	var cell := int(x[0])
	var list: Dictionary = x[1] if x[1] != null else {}
	if x[1] == null:
		for n: int in cells.get(cell, {}):
			list[n] = null
	for n: int in list:
		var was: Dictionary = things.get(n, {})
		if not was.is_empty():
			_unsort(n, Cells.at((was.at as Vector3).x, (was.at as Vector3).z))
		if list[n] == null:
			if things.erase(n):
				went.emit(n, was, "gone")
			continue
		things[n] = list[n]
		_sort(n, things[n].at)
		if was.is_empty():
			came.emit(n)
