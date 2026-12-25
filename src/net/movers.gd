extends RefCounted
## Everything that moves and is shared: people, cars, loose props. One of these per kind of thing, added with
## Net.sections.add_movers(). An entity's motion is a segment: where it was at tick t0 and how fast it goes. It costs
## bandwidth only when it changes course, and every machine works out the same position from it.
##
## Host:   set_motion(id, ...) and drop(id). Who hears about what follows from interest, budget and acknowledgements.
## Client: `appeared` and `vanished`, position(id, tick) and extra(id).
##
## Packets are unreliable and ordered. The host remembers what was in each one; when a client reports a packet missing,
## whatever in it is still current goes out again. Nothing old is ever sent twice.

const Interest := preload("res://src/net/interest.gd")
const Ids := preload("res://src/core/ids.gd")
const Q := 256.0                   # steps to a meter, and to a m/s
const MID_EVERY := 15              # ticks between updates of one thing in the mid ring
const SCAN_EVERY := 6              # ticks between looks at who is in whose ring
const AUDIT_LATE := 60             # a hash of tick T goes out this many ticks after T
const NEAREST := 5.0
const LIMIT := 8_388_607           # 24 bits: 32 km each way

enum F { MOVING = 1, GONE = 2, EXTRA = 4, ENTER = 8 }

signal appeared(id: int)
signal vanished(id: int)


class Seg:
	var version := 0
	var t0 := 0
	var x := 0
	var y := 0
	var z := 0
	var vx := 0
	var vy := 0
	var vz := 0
	var extra := PackedByteArray()
	var weight := 1.0
	var cx := 0.0                  # host: where it was at the last scan
	var cz := 0.0


## What the host knows about one client.
class Viewer:
	var interest := Interest.new()
	var known: Dictionary = {}     # id -> ring
	var dirty: Dictionary = {}     # id -> boost, grows while it waits
	var gone: Dictionary = {}      # id -> tick it left, until acknowledged; -tick - 1 while the message is on its way
	var enter: Dictionary = {}     # id -> tick it entered, until acknowledged
	var sent: Dictionary = {}      # id -> [version, tick]
	var flight: Dictionary = {}    # packet -> [[id, version, tick], ...]; version -1 = told it is gone; then the tick it left or entered
	var seq := 0
	var last_out := 0
	var audits: Array = []         # [tick, hash, count]


## What a client knows about one entity.
class Track:
	var enter := 0
	var leave := -1
	var segs: Array[Seg] = []


var name := ""
## Sends a hash of what each client should be seeing, once a second, and the client compares. For tests and debug
## builds, and only for things that change course less than about once a second.
var audit := false
var audits_ok := 0
var audits_bad := 0
var audits_skipped := 0            # something came into range at that tick and changed course before we first heard of it
var _segs: Dictionary = {}         # host: id -> Seg
var _viewers: Dictionary = {}      # host: peer -> Viewer
var _tracks: Dictionary = {}       # client: id -> Track
var _left: Dictionary = {}         # client: tracks kept a moment for the audit
var _seq := 0                      # client: newest packet
var _mask := 0                     # client: which of the 32 before it arrived
var _version := 0


func _init(p_name: String) -> void:
	name = p_name


# ------------------------------------------------------------------------------------------------------------- host
## World position in m, velocity in m/s. `extra` is up to 255 bytes of the owner's own (heading, pose, model).
func set_motion(id: int, x: float, y: float, z: float, vel: Vector3 = Vector3.ZERO, extra: PackedByteArray = PackedByteArray(), weight: float = 1.0) -> void:
	assert(extra.size() < 256)
	var fresh := not _segs.has(id)
	var s: Seg = Seg.new() if fresh else _segs[id]
	_version += 1
	s.version = _version
	s.t0 = Clock.tick_count
	s.x = clampi(roundi(x * Q), -LIMIT, LIMIT)
	s.y = clampi(roundi(y * Q), -LIMIT, LIMIT)
	s.z = clampi(roundi(z * Q), -LIMIT, LIMIT)
	s.vx = clampi(roundi(vel.x * Q), -32767, 32767)
	s.vy = clampi(roundi(vel.y * Q), -32767, 32767)
	s.vz = clampi(roundi(vel.z * Q), -32767, 32767)
	s.extra = extra
	s.weight = weight
	s.cx = x
	s.cz = z
	_segs[id] = s
	for v: Viewer in _viewers.values():
		if v.known.has(id) and not v.dirty.has(id):
			v.dirty[id] = 1.0
	if fresh:
		appeared.emit(id)


func drop(id: int) -> void:
	if not _segs.has(id):
		return
	for v: Viewer in _viewers.values():
		if v.known.has(id):
			_leave(v, id, Clock.tick_count)
	_segs.erase(id)
	vanished.emit(id)


func add_viewer(peer: int) -> void:
	_viewers[peer] = Viewer.new()


func drop_viewer(peer: int) -> void:
	_viewers.erase(peer)


func look_from(peer: int, x: float, z: float) -> void:
	if _viewers.has(peer):
		(_viewers[peer] as Viewer).interest.put(x, z)


## Once a frame on the host, after the sim ticks: positions, rings, audits.
func update(from_tick: int, tick: int) -> void:
	if _viewers.is_empty():
		return
	# A sixth of the entities get their position worked out each tick, and a player's rings are looked at every sixth.
	for t in range(from_tick + 1, tick + 1):
		for id: int in _segs:
			if (id + t) % SCAN_EVERY == 0:
				var s: Seg = _segs[id]
				var k := (tick - s.t0) * Clock.DT / Q
				s.cx = s.x / Q + s.vx * k
				s.cz = s.z / Q + s.vz * k
	for peer: int in _viewers:
		var v: Viewer = _viewers[peer]
		for t in range(from_tick + 1, tick + 1):
			if (t + peer) % SCAN_EVERY == 0 and v.interest.ready:
				_scan(v, tick)
				break
		if audit and (v.audits.is_empty() or tick - int((v.audits[v.audits.size() - 1] as Array)[0]) >= Clock.TICK_HZ) and v.interest.ready:
			var sum := 0
			for id: int in v.known:
				sum += _hash(id, _segs[id], tick)
			v.audits.append([tick, sum & 0xffffffff, v.known.size()])


func _scan(v: Viewer, tick: int) -> void:
	var it := v.interest
	var far := Interest.MID_R + Interest.HYSTERESIS
	for id: int in _segs:
		var s: Seg = _segs[id]
		if absf(s.cx - it.x) > far or absf(s.cz - it.z) > far:
			if v.known.has(id):
				_leave(v, id, tick)
			continue
		var before: Interest.Ring = v.known.get(id, Interest.Ring.NONE)
		var now := it.ring(s.cx, s.cz, before)
		if now == before:
			continue
		if now == Interest.Ring.NONE:
			_leave(v, id, tick)
			continue
		v.known[id] = now
		if before == Interest.Ring.NONE:
			v.gone.erase(id)
			v.enter[id] = tick
			v.dirty[id] = 1.0


func _leave(v: Viewer, id: int, tick: int) -> void:
	if audit and v.dirty.has(id):
		# It went out of range before its last course was sent, and now never will be: what the client saw since can't match.
		v.audits = v.audits.filter(func(a: Array) -> bool: return int(a[0]) < (_segs[id] as Seg).t0)
	v.known.erase(id)
	v.dirty.erase(id)
	v.enter.erase(id)
	if v.sent.has(id):              # never told about it: nothing to take back
		v.gone[id] = tick
		v.sent.erase(id)


## The next packet for one client, at most `room` bytes, or empty when there is nothing to say.
func write(peer: int, tick: int, room: int) -> PackedByteArray:
	var v: Viewer = _viewers[peer]
	var b := StreamPeerBuffer.new()
	b.put_u32(v.seq + 1)
	b.put_u32(tick)
	var said: Array = []
	for id: int in v.gone:
		if b.get_size() + 7 > room:
			break
		if int(v.gone[id]) < 0:
			continue                    # on its way, not acknowledged yet
		_put_id(b, id, F.GONE)
		b.put_u8(mini(tick - int(v.gone[id]), 255))
		said.append([id, -1, int(v.gone[id])])
	for r: Array in said:
		v.gone[r[0]] = -int(r[2]) - 1
	var order: Array = []
	for id: int in v.dirty:
		if int(v.known[id]) == Interest.Ring.MID and v.sent.has(id) and tick - int((v.sent[id] as Array)[1]) < MID_EVERY:
			continue
		var s: Seg = _segs[id]
		order.append([s.weight / maxf(v.interest.distance(s.cx, s.cz), NEAREST) * float(v.dirty[id]), id])
	if order.size() * 26 > room:       # with room for all of them the order doesn't matter
		order.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
	for o: Array in order:
		var id: int = o[1]
		var s: Seg = _segs[id]
		if b.get_size() + 26 + s.extra.size() > room:
			# Whoever just joined has hundreds of parked cars to hear about. What moves doesn't wait in line behind those.
			var stands := s.vx == 0 and s.vz == 0 and not v.sent.has(id)
			v.dirty[id] = minf(float(v.dirty[id]) * (1.06 if stands else (1.5 if int(v.known[id]) == Interest.Ring.FULL else 1.25)), 1e6)
			continue
		_put(b, id, s, tick, int(v.enter.get(id, -1)))
		v.dirty.erase(id)
		v.sent[id] = [s.version, tick]
		said.append([id, s.version, int(v.enter.get(id, -1))])
	if said.is_empty() and (v.flight.is_empty() or tick - v.last_out < 10):
		return PackedByteArray()
	# An empty packet still goes out while others are in flight: its answer tells whether the last one got there.
	v.seq += 1
	v.last_out = tick
	v.flight[v.seq] = said
	return b.data_array


## The client's report: the newest packet it has, and a bit for each of the 32 before that.
func acknowledge(peer: int, newest: int, mask: int) -> void:
	var v: Viewer = _viewers.get(peer)
	if v == null:
		return
	for seq: int in v.flight.keys():
		if seq > newest:
			continue
		var got := seq == newest or (newest - seq <= 32 and (mask >> (newest - seq - 1)) & 1 == 1)
		for r: Array in v.flight[seq]:
			var id: int = r[0]
			if int(r[1]) < 0:
				if int(v.gone.get(id, 0)) != -int(r[2]) - 1:
					continue
				if got:
					v.gone.erase(id)
				else:
					v.gone[id] = r[2]
			elif got:
				if int(v.enter.get(id, -1)) == int(r[2]):
					v.enter.erase(id)
			elif v.known.has(id) and v.sent.has(id) and int((v.sent[id] as Array)[0]) == int(r[1]):
				v.dirty[id] = 2.0
		v.flight.erase(seq)


## An audit whose tick is long enough ago, or empty. [tick, hash, count] as bytes.
func take_audit(peer: int, tick: int) -> PackedByteArray:
	var v: Viewer = _viewers[peer]
	if v.audits.size() < 2 or tick - int((v.audits[0] as Array)[0]) < AUDIT_LATE:
		return PackedByteArray()
	var a: Array = v.audits.pop_front()
	var b := StreamPeerBuffer.new()
	b.put_u32(int(a[0]))
	b.put_u32(int(a[1]))
	b.put_u16(int(a[2]))
	return b.data_array


func _put_id(b: StreamPeerBuffer, id: int, flags: int) -> void:
	b.put_u8(flags)
	b.put_u8(Ids.kind_of(id))
	b.put_u32(Ids.number_of(id))


func _put(b: StreamPeerBuffer, id: int, s: Seg, tick: int, entered: int) -> void:
	var moving := s.vx != 0 or s.vy != 0 or s.vz != 0
	_put_id(b, id, (F.MOVING if moving else 0) | (F.EXTRA if not s.extra.is_empty() else 0) | (F.ENTER if entered >= 0 else 0))
	if entered >= 0:
		b.put_u8(mini(tick - entered, 255))
	b.put_u32(s.t0)
	for n: int in [s.x, s.y, s.z]:
		b.put_u16(n & 0xffff)
		b.put_8(n >> 16)
	if moving:
		b.put_16(s.vx)
		b.put_16(s.vy)
		b.put_16(s.vz)
	if not s.extra.is_empty():
		b.put_u8(s.extra.size())
		b.put_data(s.extra)


# ----------------------------------------------------------------------------------------------------------- client
func read(bytes: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	if bytes.size() < 8:
		return
	var seq := b.get_u32()
	if seq <= _seq:
		return
	var step := seq - _seq
	_mask = ((_mask << step) | (1 << (step - 1))) & 0xffffffff if step <= 32 and _seq > 0 else 0
	_seq = seq
	var tick := b.get_u32()
	while b.get_available_bytes() >= 7:
		var flags := b.get_u8()
		var kind := b.get_u8()
		var id := (kind << Ids.SHIFT) | b.get_u32()
		if flags & F.GONE:
			_gone(id, tick - b.get_u8())
			continue
		var entered := tick - b.get_u8() if flags & F.ENTER else tick
		var s := Seg.new()
		s.t0 = b.get_u32()
		s.x = b.get_u16() | (b.get_8() << 16)
		s.y = b.get_u16() | (b.get_8() << 16)
		s.z = b.get_u16() | (b.get_8() << 16)
		if flags & F.MOVING:
			s.vx = b.get_16()
			s.vy = b.get_16()
			s.vz = b.get_16()
		if flags & F.EXTRA:
			s.extra = b.get_data(b.get_u8())[1]
		_take(id, s, entered)


func _take(id: int, s: Seg, entered: int) -> void:
	var t: Track = _tracks.get(id)
	if t == null:
		t = Track.new()
		t.enter = entered
		_tracks[id] = t
		t.segs.append(s)
		appeared.emit(id)
		return
	var last := t.segs[t.segs.size() - 1]
	if s.t0 == last.t0:
		t.segs[t.segs.size() - 1] = s   # changed twice in one tick, or sent again
	elif s.t0 > last.t0:
		t.segs.append(s)
		# Old segments are only for looking a moment back.
		while t.segs.size() > 2 and t.segs[1].t0 < s.t0 - Clock.TICK_HZ * 5:
			t.segs.pop_front()


func _gone(id: int, tick: int) -> void:
	var t: Track = _tracks.get(id)
	if t == null:
		return
	_tracks.erase(id)
	if audit:
		t.leave = tick
		if not _left.has(id):
			_left[id] = []
		(_left[id] as Array).append(t)
	vanished.emit(id)


func report() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u32(_seq)
	b.put_u32(_mask)
	return b.data_array


func check_audit(bytes: PackedByteArray) -> void:
	var tick := bytes.decode_u32(0)
	var sum := 0
	var n := 0
	for id: int in _tracks:
		var t: Track = _tracks[id]
		if t.enter <= tick:
			if t.segs[0].t0 > tick:
				audits_skipped += 1    # no way to know where it was then
				return
			sum += _hash(id, _seg_at(t, tick), tick)
			n += 1
	for id: int in _left.keys():
		var list: Array = _left[id]
		for t: Track in list.duplicate():
			if t.enter <= tick and tick < t.leave:
				sum += _hash(id, _seg_at(t, tick), tick)
				n += 1
			if t.leave < tick:
				list.erase(t)
		if list.is_empty():
			_left.erase(id)
	if sum & 0xffffffff == bytes.decode_u32(4) and n == bytes.decode_u16(8):
		audits_ok += 1
	else:
		audits_bad += 1
		push_warning("net: %s differ from the host's at tick %d (%d here, %d there)" % [name, tick, n, bytes.decode_u16(8)])


# ------------------------------------------------------------------------------------------------------------- both
func has(id: int) -> bool:
	return _segs.has(id) or _tracks.has(id)


func ids() -> Array:
	return _segs.keys() if not _segs.is_empty() else _tracks.keys()


## World position at a tick (with a fraction): [x, y, z] in 64-bit floats.
func position(id: int, tick: float) -> PackedFloat64Array:
	var s: Seg = _segs[id] if _segs.has(id) else _seg_at(_tracks[id], floori(tick))
	var k := maxf(tick - s.t0, 0.0) * Clock.DT
	return PackedFloat64Array([(s.x + s.vx * k) / Q, (s.y + s.vy * k) / Q, (s.z + s.vz * k) / Q])


func velocity(id: int) -> Vector3:
	var s := _latest(id)
	return Vector3(s.vx, s.vy, s.vz) / Q


func extra(id: int) -> PackedByteArray:
	return _latest(id).extra


func clear() -> void:
	_segs.clear()
	_viewers.clear()
	_tracks.clear()
	_left.clear()
	_seq = 0
	_mask = 0


## The tick its newest course is from.
func since(id: int) -> int:
	return _latest(id).t0


func _latest(id: int) -> Seg:
	if _segs.has(id):
		return _segs[id]
	var t: Track = _tracks[id]
	return t.segs[t.segs.size() - 1]


static func _seg_at(t: Track, tick: int) -> Seg:
	for i in range(t.segs.size() - 1, 0, -1):
		if t.segs[i].t0 <= tick:
			return t.segs[i]
	return t.segs[0]


static func _hash(id: int, s: Seg, tick: int) -> int:
	var n := tick - s.t0
	return hash(PackedInt64Array([id, s.x * Clock.TICK_HZ + s.vx * n, s.y * Clock.TICK_HZ + s.vy * n, s.z * Clock.TICK_HZ + s.vz * n]))
