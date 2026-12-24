extends Node
## What a crew shares: the mark each of them put on the map. For now everyone in the world is one crew.
## The host keeps the marks and passes them on; they are not saved. docs/systems/hud.md

const Players := preload("res://src/actors/players.gd")
const LEAST := 0.15                # s between two marks of one player
const FAR := 20000.0

signal changed()

const EVERY := 20                  # ticks between two words about where everyone is

var players: Players = null
var far: Dictionary = {}           # peer -> [x, z, yaw], every one of the crew, however far; the ones near are in Game.people

var marks: Dictionary = {}         # peer -> Vector3, on every machine
var _last: Dictionary = {}         # host: peer -> ms


func _ready() -> void:
	Net.calls.on(&"mark", _asked, true)
	Net.calls.on(&"marks", func(_from: int, x: Variant) -> void:
		if x is Dictionary:
			marks = x
			changed.emit())
	Net.quick.on(&"mates", _mates)
	if Net.is_host():
		Clock.tick.connect(_tick)
		Net.player_ready.connect(_welcome)
		Net.player_left.connect(_forget)


func _exit_tree() -> void:
	Net.calls.off(&"mark")
	Net.calls.off(&"marks")
	Net.quick.off(&"mates")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


## Our own: a place, or INF to take it away.
func put(at: Vector3) -> void:
	Net.calls.send(&"mark", at if at != Vector3.INF else null)


func own() -> Vector3:
	return marks.get(Net.my_peer(), Vector3.INF)


func _asked(peer: int, x: Variant) -> void:
	if not Net.is_host():
		return
	var now := Time.get_ticks_msec()
	if x == null:
		if not marks.erase(peer):
			return
	elif x is Vector3 and (x as Vector3).is_finite() and (x as Vector3).length() < FAR:
		if now - int(_last.get(peer, -100000)) < LEAST * 1000.0:
			return
		_last[peer] = now
		marks[peer] = x
	else:
		return
	_share()


func _tick(_dt: float) -> void:
	if Clock.tick_count % EVERY == 0 and players != null and players.bodies.size() > 1:
		var b := PackedByteArray()
		b.resize(players.bodies.size() * 13)
		var o := 0
		for peer: int in players.bodies:
			var at: Vector3 = players.bodies[peer].at()
			b.encode_u32(o, peer)
			b.encode_float(o + 4, at.x)
			b.encode_float(o + 8, at.z)
			b[o + 12] = roundi(fposmod(float(players.bodies[peer].yaw), TAU) / TAU * 256.0) & 255
			o += 13
		Net.quick.send(&"mates", b)


func _mates(_from: int, b: PackedByteArray) -> void:
	far.clear()
	for o in range(0, b.size() - 12, 13):
		far[b.decode_u32(o)] = [b.decode_float(o + 4), b.decode_float(o + 8), b[o + 12] / 256.0 * TAU]


func _share() -> void:
	Net.calls.send(&"marks", marks.duplicate())


func _welcome(peer: int) -> void:
	Net.calls.send(&"marks", marks.duplicate(), peer)


func _forget(peer: int) -> void:
	_last.erase(peer)
	if marks.erase(peer):
		_share()
