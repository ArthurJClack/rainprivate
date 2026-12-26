extends "res://tools/tests/test_base.gd"
## The backbone under load: this process hosts 1,000 moving entities. One client joins at the start, one five seconds
## late with 300 ms of lag and 3% loss, both in processes of their own. Every second each client's world has to hash the
## same as the host's. A third client brings the wrong version. RS_NET_S sets how long the hashing goes on.

const Movers := preload("res://src/net/movers.gd")
const Interest := preload("res://src/net/interest.gd")
const Ids := preload("res://src/core/ids.gd")
const PORT := 27577
const Rpc := preload("res://src/net/rpc.gd")
const ClockSync := preload("res://src/net/clock_sync.gd")
const DIR := "user://tests/net"
const COUNT := 1000
const HALF := 640.0                # they live in a square of 1.28 km

var movers := Movers.new("test_movers")
var wall := 0                      # a plain section: one number that grows
var seen_wall := -1
var got_calls: Array = []
var got_long := 0
var beat: Array = []               # [wall clock, tick], to compare two processes on one machine
var _turn := PackedInt32Array()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	Game.follow_host = false
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute(DIR)
	movers.audit = true
	Net.sections.add_movers(movers)
	Net.sections.add("test_wall", {"snapshot": _wall, "delta": func(p: int, _since: int) -> PackedByteArray: return _wall(p), "hz": 2.0,
		"apply": func(b: PackedByteArray, _snap: bool) -> void: seen_wall = b.decode_u32(0)})
	Net.calls.on(&"test_ask", func(from: int, data: Variant) -> void:
		Net.calls.send(&"test_long", range(900), from)
		Net.calls.send(&"test_answer", int(data) * 2, from), true)
	Net.calls.on(&"test_long", func(_from: int, data: Variant) -> void: got_long = (data as Array).size() if (data as Array)[-1] == 899 else -1)
	Net.calls.on(&"test_answer", func(_from: int, data: Variant) -> void: got_calls.append(data))
	Net.calls.on(&"test_host_only", func(from: int, _data: Variant) -> void: got_calls.append("bad %d" % from))
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_unit()
		_guesses()
		await _host()
		done("NET")
	else:
		await _client(int(args[0]))


func _wall(_peer: int) -> PackedByteArray:
	var b := PackedByteArray([0, 0, 0, 0])
	b.encode_u32(0, wall)
	return b


# ------------------------------------------------------------------------------------------------------------ alone
func _unit() -> void:
	var i := Interest.new()
	check(i.ring(0, 0) == Interest.Ring.NONE, "nobody hears anything before they say where they are")
	i.put(0, 0)
	check(i.ring(149, 0) == Interest.Ring.FULL and i.ring(151, 0) == Interest.Ring.MID and i.ring(401, 0) == Interest.Ring.NONE, "rings at 150 and 400 m")
	check(i.ring(165, 0, Interest.Ring.FULL) == Interest.Ring.FULL and i.ring(415, 0, Interest.Ring.MID) == Interest.Ring.MID, "leaving takes 20 m more")
	check(i.ring(421, 0, Interest.Ring.MID) == Interest.Ring.NONE, "but not more than that")

	# Long messages are packed, and the host never unpacks one.
	var long_ := Net.calls.encode(&"test_long", range(900))
	var small: PackedByteArray = Net.calls._pack(long_)
	check(small.size() < long_.size() / 2 and small.decode_u16(0) == Rpc.PACKED, "%d bytes go out as %d" % [long_.size(), small.size()])
	check(small.slice(6).decompress(small.decode_u32(2), FileAccess.COMPRESSION_ZSTD) == long_, "and are the same when they arrive")
	var no: int = Net.calls.refused
	Net.calls.receive(2, small)
	check(Net.calls.refused == no + 1 and got_long == 0, "nobody can have the host unpack anything")

	# Host and client in one process, with half the packets lost: the client still ends up right.
	var h := Movers.new("a")
	var c := Movers.new("a")
	h.add_viewer(2)
	h.look_from(2, 0.0, 0.0)
	var one := (Ids.Kind.CAR << Ids.SHIFT) | 1
	h.set_motion(one, -11999.5, -3.25, 12000.0, Vector3.ZERO)
	h.set_motion(one + 1, 10.0, 2.0, -20.0, Vector3(1.5, 0, -2), PackedByteArray([7, 8]))
	for k in 200:
		h.set_motion(one + 2 + k, k - 100.0, 0, 30.0)
	var biggest := 0
	var luck := RandomNumberGenerator.new()
	luck.seed = 2
	var t := Clock.tick_count
	for k in 300:
		h.update(t, t + 1)
		t += 1
		if k == 250:
			h.drop(one + 5)
		var b := h.write(2, t, 500)
		biggest = maxi(biggest, b.size())
		if not b.is_empty() and luck.randf() < 0.5:
			c.read(b)
		h.acknowledge(2, c.report().decode_u32(0), c.report().decode_u32(4))
	check(biggest <= 500, "packets stay inside the room they get (%d)" % biggest)
	check(c.ids().size() == 200, "everything arrives through heavy loss, and what is gone goes (%d of 200)" % c.ids().size())
	check(not c.has(one), "but nothing from 12 km away")
	check(c.has(one + 1) and c.position(one + 1, t) == h.position(one + 1, t) and c.extra(one + 1) == PackedByteArray([7, 8]), "positions are the same to the last bit")
	h.look_from(2, -11999.0, 11990.0)
	for k in 60:
		h.update(t, t + 1)
		t += 1
		c.read(h.write(2, t, 1000))
		h.acknowledge(2, c.report().decode_u32(0), c.report().decode_u32(4))
	check(c.ids() == [one] and c.position(one, t) == PackedFloat64Array([-11999.5, -3.25, 12000.0]), "moving across the map swaps what is heard about")


## A client's guess at the host's tick, with made-up trips: `there` s to the host, `back` s home again.
func _guesses() -> void:
	var c := ClockSync.new()
	var lost := 1000.0                 # the host's tick when our own watch says 0
	var trip := func(there: float, back: float) -> void:
		var t := ClockSync.now()
		c.pong(t - there - back, lost + (t - back) * Clock.TICK_HZ)
	var off := func() -> float: return c.best() - (lost + ClockSync.now() * Clock.TICK_HZ)
	trip.call(0.9, 0.04)
	trip.call(0.04, 0.9)
	check(absf(off.call()) < 0.1, "two trips that both waited, one each way, say enough together (%.2f ticks off)" % off.call())
	for k in 8:
		trip.call(0.04, 0.04)
	check(absf(off.call()) < 0.1, "quick ones too (%.2f)" % off.call())
	c.synced = true
	trip.call(0.9, 0.9)
	check(c.rtt < 0.1 and c.view_delay(0.066) < 0.1, "a few slow ones say nothing about the line (%.0f ms, shown %.0f ms late)" % [c.rtt * 1000.0, c.view_delay(0.066) * 1000.0])
	for k in 12:
		trip.call(0.04, 0.04 + 0.08 * (k % 2))
	check(c.jitter > 0.05, "but a shaky one counts (%.0f ms)" % (c.jitter * 1000.0))
	c.synced = false
	lost -= 33.0                       # it stood still for a second
	trip.call(0.09, 0.05)
	check(absf(off.call()) < 1.0, "a host that lost a second is believed at its first word (%.2f)" % off.call())
	# Working that off: never back, never a leap.
	var was := [Clock.tick_count, Clock.rate]
	Clock.jump(roundi(c.best() - Clock.tick_count))
	c.synced = true
	Clock.jump(20)
	var at := Clock.tick_count
	c.steer()
	check(Clock.tick_count == at and Clock.rate < 0.7 and Clock.rate > 0.5, "20 ticks ahead: slower, not back (rate %.2f)" % Clock.rate)
	Clock.jump(-20)
	c.steer()
	check(absf(Clock.rate - 1.0) <= 0.05, "and close by nobody notices (rate %.2f)" % Clock.rate)
	Clock.jump(int(was[0]) - Clock.tick_count)
	Clock.rate = was[1]


func _beat() -> void:
	beat.append([Time.get_unix_time_from_system(), Clock.tick_count + Clock.alpha()])


## How far a client's clock really was from the host's, by the wall clock both can see.
func _clock_off(theirs: Array) -> float:
	var off := PackedFloat32Array()
	var i := 0
	for b: Array in theirs:
		while i < beat.size() - 2 and float((beat[i + 1] as Array)[0]) < float(b[0]):
			i += 1
		var p: Array = beat[i]
		if absf(float(b[0]) - float(p[0])) < 0.1:
			off.append(absf(float(p[1]) + (float(b[0]) - float(p[0])) * Clock.TICK_HZ - float(b[1])))
	return p95(off) if off.size() > 100 else INF


# ------------------------------------------------------------------------------------------------------------- host
func _host() -> void:
	_rng.seed = 5
	_turn.resize(COUNT)
	for k in COUNT:
		_steer(k, Vector3(_rng.randf_range(-HALF, HALF), 0, _rng.randf_range(-HALF, HALF)))
	Clock.tick.connect(_host_tick)
	check(Net.host({"world": "net_test", "seed": 77, "map": "", "map_key": ""}, PORT) == OK, "hosting works")
	check(Net.host({}, PORT + 1) == OK and Net.is_host() and Net.my_peer() == 1, "and hosting again starts over")
	Net.host({"world": "net_test", "seed": 77, "map": "", "map_key": ""}, PORT)
	Net.set_view(0.0, 10.0, 0.0)
	var late_ready: Array = []
	Net.player_ready.connect(func(n: int) -> void: late_ready.append([n, Time.get_ticks_msec()]))
	var run_s := maxf(float(OS.get_environment("RS_NET_S")), 25.0)
	var pids: Array = [_spawn(1, run_s)]
	await _wait(5.0)
	pids.append(_spawn(2, run_s - 5.0))
	pids.append(_spawn(3, 1.0))
	var frames := PackedFloat32Array()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < (run_s + 15.0) * 1000.0 and (OS.is_process_running(pids[0]) or OS.is_process_running(pids[1])):
		_beat()
		frames.append(preload("res://src/core/cost.gd").last(&"net"))
		if Net.players.size() == 3:
			_kbit.append([Net.meter.kbit(2), Net.meter.kbit(3)])
		await get_tree().process_frame
	note("host: net p95 %.2f ms a frame for 1,000 entities and 2 clients" % p95(frames))
	check(p95(frames) < 4.0, "the host spends little on it (p95 %.2f ms)" % p95(frames))
	check(late_ready.size() == 2, "both clients got in (%d)" % late_ready.size())
	for k: int in [1, 2]:
		_judge(k, run_s if k == 1 else run_s - 5.0)
	var wrong := _read(3)
	check(String(wrong.get("ended", "")).contains("version"), "a client with another version is told so (%s)" % wrong.get("ended", "nothing"))
	check(Net.players.size() == 1, "clients that leave are gone (%d)" % Net.players.size())
	for pid: int in pids:
		if OS.is_process_running(pid):
			OS.kill(pid)
	Net.leave()
	check(not Net.active and Net.is_host() and Net.my_peer() == 1, "leaving goes back to a one-player session")


var _kbit: Array = []


func _judge(k: int, seconds: float) -> void:
	var r := _read(k)
	if r.is_empty():
		check(false, "client %d reports back" % k)
		return
	var off := _clock_off(r.beat)
	var sum := 0.0
	var top := 0.0
	for row: Array in _kbit:
		sum += float(row[k - 1])
		top = maxf(top, float(row[k - 1]))
	note("client %d: %d hashes the same, %d not, %d skipped; %.0f entities near; rtt %.0f ms; clock off %.2f ticks; %.1f kbit/s, peak %.1f; joined in %.2f s" % [
		k, int(r.ok), int(r.bad), int(r.skipped), float(r.near), float(r.rtt) * 1000.0, off, sum / maxi(_kbit.size(), 1), top, float(r.join_s)])
	check(int(r.ok) >= int(seconds) - 6, "client %d compared its world nearly every second (%d)" % [k, int(r.ok)])
	check(int(r.bad) == 0, "client %d's world is always the host's (%d times not)" % [k, int(r.bad)])
	check(sum / maxi(_kbit.size(), 1) < 64.0 and top < 256.0, "client %d stays inside 64 kbit/s, 256 at the peak" % k)
	check(off < 2.0, "client %d's clock is the host's (%.2f ticks off)" % [k, off])
	check(int(r.wall) > 0 and (r.calls as Array) == [42.0], "client %d hears sections and gets its question answered, and can't send host messages (%s)" % [k, r.calls])
	check(int(r.long) == 900, "client %d gets a long one whole" % k)
	check(int(r.seed) == 77 and float(r.near) > 50, "client %d knows the world and what is around it" % k)


func _host_tick(_dt: float) -> void:
	wall += 1
	for k in COUNT:
		if Clock.tick_count >= _turn[k]:
			var id := (Ids.Kind.CAR << Ids.SHIFT) | (k + 1)
			var p := movers.position(id, Clock.tick_count)
			_steer(k, Vector3(p[0], p[1], p[2]))


## A new course, held for 3 to 6 seconds, that stays inside the square.
func _steer(k: int, at: Vector3) -> void:
	var to := Vector3(_rng.randf_range(-HALF, HALF), _rng.randf_range(0, 20), _rng.randf_range(-HALF, HALF))
	_turn[k] = Clock.tick_count + _rng.randi_range(90, 180)
	movers.set_motion((Ids.Kind.CAR << Ids.SHIFT) | (k + 1), at.x, at.y, at.z, (to - at).normalized() * _rng.randf_range(1.0, 20.0))


func _spawn(k: int, seconds: float) -> int:
	DirAccess.remove_absolute("%s/client_%d.json" % [DIR, k])
	return OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"res://tools/tests/net_test.tscn", "--", str(k), str(seconds)])


func _read(k: int) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/client_%d.json" % [DIR, k])) if FileAccess.file_exists("%s/client_%d.json" % [DIR, k]) else null
	return d if d is Dictionary else {}


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


# ----------------------------------------------------------------------------------------------------------- client
func _client(k: int) -> void:
	var seconds := float(OS.get_cmdline_user_args()[1])
	var out := {"ended": "", "ok": 0, "bad": 0}
	Net.ended.connect(func(why: String) -> void: out.ended = why)
	Net.welcomed.connect(func(_i: Dictionary) -> void: Net.ready_up())
	Net.live.connect(func() -> void: out.live = Time.get_ticks_msec())
	if k == 2:
		Net.sim_lag = 0.15
		Net.sim_loss = 0.03
	if k == 3:
		ProjectSettings.set_setting("application/config/version", "0.0.0-old")
	var t0 := Time.get_ticks_msec()
	Net.join("127.0.0.1:%d" % PORT)
	var asked := false
	var near := 0.0
	while Time.get_ticks_msec() - t0 < seconds * 1000.0 and out.ended == "":
		var t := (Time.get_ticks_msec() - t0) / 1000.0
		Net.set_view(sin(t * 0.08 + k) * 400.0, 10.0, cos(t * 0.05 + k) * 400.0)     # up to about 38 m/s
		if out.has("live") and not asked:
			asked = true
			Net.calls.send(&"test_ask", 21)
			Net.calls.send(&"test_host_only", 1)
		if t > 5.0:
			_beat()
		near = maxf(near, movers.ids().size())
		await get_tree().process_frame
	out.merge({"ok": movers.audits_ok, "bad": movers.audits_bad, "skipped": movers.audits_skipped, "near": near, "rtt": Net.clock.rtt, "beat": beat, "wall": seen_wall,
		"calls": got_calls, "long": got_long, "seed": Net.info.get("seed", 0), "join_s": (int(out.get("live", 0)) - t0) / 1000.0}, true)
	var f := FileAccess.open("%s/client_%d.json" % [DIR, k], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	Net.leave()
	await _wait(0.3)
	get_tree().quit()
