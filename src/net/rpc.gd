extends RefCounted
## Named messages that have to arrive: a crime, a purchase, a line of dialogue. State goes through sections instead.
##
##   Net.calls.on(&"buy", _on_buy, true)      handler(from_peer: int, data: Variant); true = clients may send it
##   Net.calls.send(&"buy", {"item": 3})      a client's goes to the host, the host's to everyone or to one peer
##
## Net.quick is a second one of these for things that are worthless when late (a player's buttons, where the host has
## them): unreliable, never repeated, and bytes only.
##
## Data is plain values, never objects. Whatever comes from a client is a request: the handler checks it.


const Replay := preload("res://src/core/replay.gd")
const PACKED := 0xffff             # in place of a name: how big it was, then all of it, smaller
const LONG := 400                  # bytes from which that pays: mostly what somebody is told who just came
const MOST := 1 << 22              # bytes one may unpack to

var _net: Node
var _handlers: Dictionary = {}     # name -> [Callable, from_clients]
var _by_hash: Dictionary = {}
var _allowance: Dictionary = {}    # peer -> [tokens, time]
var refused := 0
var rate := 40.0                   # messages a second one client may send, with a burst of twice that
var reliable := true


func _init(net: Node, p_reliable: bool = true, p_rate: float = 40.0) -> void:
	_net = net
	reliable = p_reliable
	rate = p_rate


func on(name: StringName, handler: Callable, from_clients: bool = false) -> void:
	_handlers[name] = [handler, from_clients]
	var h := _key(name)
	assert(h != PACKED, "message %s needs another name" % name)
	assert(not _by_hash.has(h) or _by_hash[h] == name, "message %s collides with %s" % [name, _by_hash.get(h)])
	_by_hash[h] = name


func has(name: StringName) -> bool:
	return _handlers.has(name)


func off(name: StringName) -> void:
	_handlers.erase(name)
	_by_hash.erase(_key(name))


static func _key(name: StringName) -> int:
	return String(name).hash() & 0xffff


## to = 0: everyone (host) or the host (client). Sending to yourself calls the handler, so solo needs no special case.
func send(name: StringName, data: Variant = null, to: int = 0) -> void:
	assert(_handlers.has(name), "no message called %s" % name)
	var me: int = _net.my_peer()
	var noted := false
	if Replay.now != null and reliable and _net.is_host() and (to == 0 or to == me) and Replay.now.asked(name, (_handlers[name] as Array)[1]):
		if Replay.playing():
			return                     # it is in the recording, and comes when its moment does
		Replay.now.verb(name, data)
		noted = true
	if _net.is_host():
		var bytes := PackedByteArray()
		for peer: int in _net.players:
			if peer != me and (to == 0 or to == peer):
				if bytes.is_empty():
					bytes = _pack(encode(name, data))
				_net.send_call(peer, bytes, reliable)
		if to == 0 or to == me:
			if noted:
				Replay.now.saying = true   # what this sets off comes with it
			((_handlers[name] as Array)[0] as Callable).call(me, data)
			if noted and Replay.now != null:
				Replay.now.saying = false
	else:
		_net.send_call(1, encode(name, data), reliable)


func encode(name: StringName, data: Variant) -> PackedByteArray:
	var b := PackedByteArray([0, 0])
	b.encode_u16(0, _key(name))
	if not reliable:
		b.append_array(data as PackedByteArray)
	elif data != null:
		b.append_array(var_to_bytes(data))
	return b


## Only the host packs, so nobody can have it unpack things without end.
func _pack(b: PackedByteArray) -> PackedByteArray:
	if not reliable or b.size() < LONG:
		return b
	var small := b.compress(FileAccess.COMPRESSION_ZSTD)
	if small.size() + 6 >= b.size():
		return b
	var out := PackedByteArray([0, 0, 0, 0, 0, 0])
	out.encode_u16(0, PACKED)
	out.encode_u32(2, b.size())
	out.append_array(small)
	return out


func receive(from: int, bytes: PackedByteArray) -> void:
	if bytes.size() > 6 and bytes.decode_u16(0) == PACKED and not _net.is_host() and bytes.decode_u32(2) <= MOST:
		bytes = bytes.slice(6).decompress(bytes.decode_u32(2), FileAccess.COMPRESSION_ZSTD)
	if bytes.size() < 2:
		return
	var name: StringName = _by_hash.get(bytes.decode_u16(0), &"")
	if not _handlers.has(name):
		refused += 1
		return
	var h: Array = _handlers[name]
	if _net.is_host() and (not bool(h[1]) or not _may(from)):
		refused += 1
		return
	if not reliable:
		(h[0] as Callable).call(from, bytes.slice(2))
		return
	(h[0] as Callable).call(from, bytes_to_var(bytes.slice(2)) if bytes.size() > 2 else null)


func _may(peer: int) -> bool:
	var now := Clock.tick_count * Clock.DT      # the game's own time, so a replay refuses the same ones
	var a: Array = _allowance.get(peer, [rate * 2.0, now])
	var tokens := minf(float(a[0]) + maxf(now - float(a[1]), 0.0) * rate, rate * 2.0)
	_allowance[peer] = [maxf(tokens - 1.0, 0.0), now]
	return tokens >= 1.0


func forget(peer: int) -> void:
	_allowance.erase(peer)
