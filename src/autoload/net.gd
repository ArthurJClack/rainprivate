extends Node
## The multiplayer session. The host owns the world; solo is a one-player session where you are the host, so systems ask
## is_host() and my_peer() and never branch on "single player". Players are numbered 1 to 8, the host is 1.
##
##   sections   what gets replicated, system by system (src/net/sections.gd, movers.gd)
##   calls      messages that have to arrive (src/net/rpc.gd)
##   quick      messages that are worthless when late
##   clock      keeps clients on the host's tick (src/net/clock_sync.gd)
##   meter      bandwidth, by section and by player
##
## Joining: HELLO (version, sections) -> WELCOME (your number, world, map, clock) -> `welcomed`, whoever listens loads the
## map -> ready_up() -> the host sends every section -> `player_ready`. No loading screen: the world streams in around you.

const Sections := preload("res://src/net/sections.gd")
const Movers := preload("res://src/net/movers.gd")
const Calls := preload("res://src/net/rpc.gd")
const ClockSync := preload("res://src/net/clock_sync.gd")
const Meter := preload("res://src/net/meter.gd")
const Interest := preload("res://src/net/interest.gd")
const SteamLink := preload("res://src/net/steam.gd")
const Replay := preload("res://src/core/replay.gd")
const Identity := preload("res://src/server/identity.gd")
const Cost := preload("res://src/core/cost.gd")
const PORT := 27490
const MAX_PLAYERS := 8
const PROTOCOL := 41               # raise it when messages change shape
const AWAKE := 15                  # words from the world after which somebody has it loaded
const SEND_EVERY := 2              # ticks between state packets
const BYTES_PER_S := 8000.0        # 64 kbit/s a client on average
const HELLO_FOR := 12.0            # s after joining in which it is twice that: the whole city at once
const BURST := 24000.0             # what a quiet connection may save up
const PACKET := 1100               # bytes, under any internet path's limit
const NOWHERE := -1                 # the link of someone whose line broke off
const RESEND := 0.6                # s: a line that would wait longer than this to send a lost packet again is unsettled
const PINGS := 6                   # a frame, to an unsettled line
const SETTLE := 3.0                # s at most that somebody who has loaded waits for that
const REST := 15.0                 # s until a line that stays slow gets pings again: it may just be long
const HELLO_WAIT := 10.0           # s a connection may take to say who it is

enum Op { HELLO, WELCOME, REFUSE, READY, SNAPSHOT, LIVE, ROSTER, CALL, DELTA, AUDIT, PING, PONG, STATE, REPORT, QUICK, BUNDLE }

signal welcomed(info: Dictionary)  # client: load this world, then ready_up()
signal live()                      # client: the first full state is in
signal player_ready(peer: int)     # host: a client is in the world
signal player_left(peer: int)
signal roster_changed()
signal lost(peer: int)             # server: their line is gone, their body stays for `linger` s
signal ended(reason: String)       # the session is over, not by our choice

var active := false                # hosting or joined
var sections := Sections.new()
var calls := Calls.new(self)
var quick := Calls.new(self, false, 70.0)
var clock := ClockSync.new()
var meter := Meter.new()
var players: Dictionary = {}       # number -> {name, link, ready, x, y, z, interest}; link = the transport's id
var info: Dictionary = {}          # the world being shared: {world, seed, map, map_key}
var player_name := ""
var secret := ""                   # who we are to a server: made once, kept with the settings (src/server/identity.gd)
var character := 0                 # which of our characters there
var password := ""
var dedicated := false             # a server: hosting, and nobody at its keyboard. We are number 0 then
var gate := Callable()             # server: (hello: Dictionary) -> {n, name, x, y, z} or {refuse}
var linger := 0.0                  # s a body stays when its line breaks off
var steam: SteamLink = null
var last_error := ""
var sim_lag := 0.0                 # s added each way, for tests
var sim_loss := 0.0                # share of state packets thrown away, for tests
var _hosting := true
var _me := 1
var _joined := false               # client: welcomed
var _by_link: Dictionary = {}      # link -> number
var _waiting: Dictionary = {}      # link -> time it connected
var _held: Dictionary = {}         # host: link -> [since, [packets]], from READY until the line has settled
var _rough: Dictionary = {}        # link -> since when it is unsettled
var _credit: Dictionary = {}       # number -> bytes it may still be sent
var _tick := 0
var _view := Vector3.ZERO
var _awake := 0                    # client: how often it has told where it looks from, in this world
var _has_view := false
var _late_in: Array = []           # [due, link, bytes]
var _late_out: Array = []          # [due, link, bytes, reliable]
var _box: Dictionary = {}          # link -> the small packets of this frame, which go out as one: [bytes, ...]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 900         # after the sim ticks, before Game closes the frame
	var api := multiplayer as SceneMultiplayer
	api.server_relay = false
	api.peer_packet.connect(_arrived)
	api.peer_connected.connect(_connected)
	api.peer_disconnected.connect(_disconnected)
	api.connected_to_server.connect(_hello)
	api.connection_failed.connect(func() -> void: _fail("couldn't reach the host"))
	api.server_disconnected.connect(func() -> void: _fail("the host is gone"))


# ---------------------------------------------------------------------------------------------- what systems ask
func is_host() -> bool:
	return _hosting


func my_peer() -> int:
	return _me


func player_count() -> int:
	return maxi(players.size(), 1)


func is_ready(peer: int) -> bool:
	return players.has(peer) and bool((players[peer] as Dictionary).ready)


## Host: what a player is close enough to hear about. Null for one who isn't here.
func interest_of(peer: int) -> Interest:
	return (players[peer] as Dictionary).interest if players.has(peer) else null


## Where this machine's player is, in world coordinates, every frame.
func set_view(x: float, y: float, z: float) -> void:
	_view = Vector3(x, y, z)
	_has_view = true
	if active and _hosting and not dedicated:
		var p: Dictionary = players[1]
		p.x = x
		p.y = y
		p.z = z
		(p.interest as Interest).put(x, z)


func status() -> String:
	if not active:
		return "offline, 1 player"
	if _hosting:
		var line := "hosting, %d player%s" % [player_count(), "" if player_count() == 1 else "s"]
		for n: int in players:
			if n != 1:
				line += "  P%d %.0f KBIT/S" % [n, meter.kbit(n)]
		return line
	return "player %d of %d  RTT %.0f MS  JITTER %.0f  OFF %.1f TICKS" % [_me, player_count(), clock.rtt * 1000.0, clock.jitter * 1000.0, clock.error]


## For the F3 overlay: every section's share, biggest first.
func meter_lines() -> PackedStringArray:
	var out := PackedStringArray()
	var names := meter.out.keys().filter(func(n: Variant) -> bool: return n is String)
	names.sort_custom(func(a: String, b: String) -> bool: return meter.kbit(a) > meter.kbit(b))
	for n: String in names.slice(0, 6):
		out.append("  %s %.1f KBIT/S  PEAK %.1f" % [n, meter.kbit(n), meter.peak_kbit(n)])
	return out


# ------------------------------------------------------------------------------------------------------- sessions
## Shares the current world. `world`: {world, seed, map, map_key}. Port 0 is the usual one.
func host(world: Dictionary, port: int = 0) -> int:
	leave()
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(port if port > 0 else default_port(), MAX_PLAYERS - 1)
	if err != OK:
		last_error = "couldn't host on port %d (%s)" % [port if port > 0 else default_port(), error_string(err)]
		return err
	info = world
	_attach(p, true)
	return OK


## The one world everybody is in, without a player of our own. `asks` decides who gets in, and as which number: a character
## keeps its number for good, so whatever was written down about them is still about them (src/server/server.gd).
func serve(world: Dictionary, port: int, most: int, asks: Callable) -> int:
	leave()
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(port if port > 0 else default_port(), most)
	if err != OK:
		last_error = "couldn't open port %d (%s)" % [port, error_string(err)]
		return err
	info = world
	info["dedicated"] = true
	gate = asks
	dedicated = true
	_attach(p, true)
	return OK


## A replay of a session others were in: we host, and what they sent comes from the file.
func pretend(world: Dictionary) -> void:
	leave()
	info = world
	_attach(OfflineMultiplayerPeer.new(), true)


## "1.2.3.4" or "1.2.3.4:27490". `welcomed` or `ended` follows.
func join(address: String) -> int:
	leave()
	var cut := address.rsplit(":", true, 1) if address.count(":") == 1 else PackedStringArray([address])
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(cut[0].strip_edges(), int(cut[1]) if cut.size() > 1 else default_port())
	if err != OK:
		last_error = "that address doesn't work (%s)" % error_string(err)
		return err
	if secret == "":
		secret = Identity.secret()
	if not Settings.is_test_run():
		password = String(Settings.value("net/password"))
		character = int(Settings.value("net/character")) - 1
	_attach(p, false)
	return OK


func host_steam(world: Dictionary, friends_only: bool = true) -> bool:
	leave()
	if not _steam():
		return false
	info = world
	steam.host(friends_only, MAX_PLAYERS)
	return true


func join_steam(lobby: int) -> bool:
	leave()
	if not _steam():
		return false
	steam.join(lobby)
	return true


func _steam() -> bool:
	if steam == null:
		steam = SteamLink.new()
		steam.failed.connect(_fail)
		steam.opened.connect(_attach)
		steam.invited.connect(join_steam)
	if not steam.start(version()):
		last_error = steam.error
		return false
	return true


## RAINSHADOW_PORT in the environment: two copies of the tests on one machine keep out of each other's way.
static func default_port() -> int:
	var own := OS.get_environment("RAINSHADOW_PORT")
	return int(own) if own.is_valid_int() else PORT


static func version() -> String:
	return "%s/%d" % [ProjectSettings.get_setting("application/config/version"), PROTOCOL]


func _attach(p: MultiplayerPeer, hosting: bool) -> void:
	multiplayer.multiplayer_peer = p
	active = true
	_hosting = hosting
	_me = 1 if hosting and not dedicated else 0
	_joined = hosting
	last_error = ""
	meter = Meter.new()
	clock = ClockSync.new()
	_tick = Clock.tick_count
	if hosting:
		if Replay.now != null:
			Replay.now.hosted()
		if not dedicated:
			players[1] = _player(1, _my_name())
		if _has_view:
			set_view(_view.x, _view.y, _view.z)


func _my_name() -> String:
	if steam != null and steam.ok:
		return steam.persona()
	return player_name if player_name != "" else ("HOST" if _hosting else "PLAYER")


static func _player(link: int, called: String) -> Dictionary:
	return {"name": called, "link": link, "ready": link == 1, "x": 0.0, "y": 0.0, "z": 0.0, "interest": Interest.new()}


## Back to a one-player session. Safe to call any time.
func leave() -> void:
	if not active and players.is_empty():
		return
	for m: Movers in sections.movers.values():
		for n: int in players:
			m.drop_viewer(n)
		if not _hosting:
			m.clear()
	for s: Dictionary in sections.plain.values():
		(s.since as Dictionary).clear()
	var p := multiplayer.multiplayer_peer
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if p != null and not p is OfflineMultiplayerPeer:
		p.close()
	if steam != null:
		steam.leave()
	active = false
	dedicated = false
	gate = Callable()
	_hosting = true
	_me = 1
	_joined = false
	_awake = 0
	players.clear()
	info = {}
	_by_link.clear()
	_waiting.clear()
	_held.clear()
	_rough.clear()
	_credit.clear()
	_late_in.clear()
	_late_out.clear()
	_box.clear()
	Clock.rate = 1.0
	Clock.use_own_day()
	roster_changed.emit()


func _fail(why: String) -> void:
	var was := active
	leave()
	last_error = why
	if was or why != "":
		ended.emit(why)


func kick(peer: int, why: String) -> void:
	if _hosting and players.has(peer) and peer != my_peer():
		_refuse(int((players[peer] as Dictionary).link), why)


# ------------------------------------------------------------------------------------------------------- the wire
func _send(link: int, op: Op, body: PackedByteArray, reliable: bool, what: Variant) -> void:
	var bytes := PackedByteArray([op])
	bytes.append_array(body)
	if not reliable and op != Op.PING and op != Op.PONG:       # those two are about time: they don't wait for the frame to end
		_pack(link, bytes, what)
		return
	if what != null:
		meter.add(what, bytes.size() + Meter.HEADER)
	if _hosting and _by_link.has(link):
		var n: int = _by_link[link]
		meter.add(n, bytes.size() + Meter.HEADER)
		_credit[n] = float(_credit.get(n, 0.0)) - bytes.size() - Meter.HEADER
	_out(link, bytes, reliable)


## What UDP and ENet put around a packet is often more than what is in it, so everything that goes to one place in a frame shares it.
func _pack(link: int, bytes: PackedByteArray, what: Variant) -> void:
	var list: Array = _box.get_or_add(link, [])
	var size := bytes.size() + 2
	for b: PackedByteArray in list:
		size += b.size() + 2
	if size > PACKET + 60 and not list.is_empty():
		_ship(link)
		list = _box.get_or_add(link, [])
	list.append(bytes)
	if what != null:
		meter.add(what, bytes.size() + 2)
	if _hosting and _by_link.has(link):
		var n: int = _by_link[link]
		meter.add(n, bytes.size() + 2)
		_credit[n] = float(_credit.get(n, 0.0)) - bytes.size() - 2


func _ship(link: int) -> void:
	var list: Array = _box.get(link, [])
	_box.erase(link)
	if list.is_empty():
		return
	meter.add("headers", Meter.HEADER)
	if _hosting and _by_link.has(link):
		var n: int = _by_link[link]
		meter.add(n, Meter.HEADER)
		_credit[n] = float(_credit.get(n, 0.0)) - Meter.HEADER
	var out: PackedByteArray = list[0]
	if list.size() > 1:
		out = PackedByteArray([Op.BUNDLE])
		for b: PackedByteArray in list:
			out.append(b.size() & 255)
			out.append(b.size() >> 8)
			out.append_array(b)
	_out(link, out, false)


func _ship_all() -> void:
	for link: int in _box.keys():
		_ship(link)


func _out(link: int, bytes: PackedByteArray, reliable: bool) -> void:
	if sim_lag > 0.0:
		_late_out.append([ClockSync.now() + sim_lag, link, bytes, reliable])
	else:
		_put(link, bytes, reliable)


func _put(link: int, bytes: PackedByteArray, reliable: bool) -> void:
	if not reliable and sim_loss > 0.0 and randf() < sim_loss:
		return
	var p := multiplayer.multiplayer_peer
	if p is ENetMultiplayerPeer and link in multiplayer.get_peers():      # a line that has just gone is on the list a moment longer
		var line := (p as ENetMultiplayerPeer).get_peer(link)
		if line == null or line.get_state() != ENetPacketPeer.STATE_CONNECTED:
			return
	if not p is OfflineMultiplayerPeer and link in multiplayer.get_peers():
		(multiplayer as SceneMultiplayer).send_bytes(bytes, link,
			MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED, 1 if reliable else 2)


func _arrived(link: int, bytes: PackedByteArray) -> void:
	if sim_lag > 0.0:
		_late_in.append([ClockSync.now() + sim_lag, link, bytes])
	else:
		_receive(link, bytes)


func send_call(peer: int, bytes: PackedByteArray, reliable: bool = true) -> void:
	if not active:
		return
	_send(int((players[peer] as Dictionary).link) if players.has(peer) else 1, Op.CALL if reliable else Op.QUICK, bytes, reliable, "calls" if reliable else "quick")


func _receive(link: int, bytes: PackedByteArray) -> void:
	if bytes.is_empty():
		return
	if bytes[0] == Op.BUNDLE:
		var k := 1
		while k + 2 < bytes.size():
			var n := bytes.decode_u16(k)
			if n > 0 and k + 2 + n <= bytes.size() and bytes[k + 2] != Op.BUNDLE:
				_receive(link, bytes.slice(k + 2, k + 2 + n))
			k += 2 + n
		return
	if _hosting and bytes[0] == Op.READY and _by_link.has(link) and not _held.has(link) and _resend(link) > RESEND:
		_held[link] = [ClockSync.now(), []]
	if _held.has(link) and bytes[0] != Op.PING:
		((_held[link] as Array)[1] as Array).append(bytes)      # before a replay writes it down: there it comes in when it counts
		return
	_take(link, bytes)


func _take(link: int, bytes: PackedByteArray) -> void:
	if Replay.now != null and _hosting:
		Replay.now.wire(Replay.K.PACKET, link, bytes)
	var op := bytes[0]
	var body := bytes.slice(1)
	if _hosting:
		var n: int = _by_link.get(link, 0)
		if op == Op.HELLO and n == 0:
			_on_hello(link, body)
		elif n == 0:
			return                     # says nothing we listen to before HELLO
		elif op == Op.READY:
			_on_ready(n)
		elif op == Op.CALL:
			calls.receive(n, body)
		elif op == Op.QUICK:
			quick.receive(n, body)
		elif op == Op.PING and body.size() == 8:
			var pong := body.duplicate()
			pong.resize(16)
			pong.encode_double(8, Clock.tick_count + Clock.alpha())
			_send(link, Op.PONG, pong, false, "clock")
		elif op == Op.REPORT:
			_on_report(n, body)
	elif link == 1:
		match op:
			Op.WELCOME: _on_welcome(body)
			Op.REFUSE: _fail(body.get_string_from_utf8())
			Op.ROSTER: _on_roster(body)
			Op.SNAPSHOT, Op.DELTA: _on_section(body, op == Op.SNAPSHOT)
			Op.LIVE: live.emit()
			Op.CALL: calls.receive(1, body)
			Op.QUICK: quick.receive(1, body)
			Op.PONG:
				if body.size() == 16:
					clock.pong(body.decode_double(0), body.decode_double(8))
			Op.STATE, Op.AUDIT:
				var m: Movers = sections.movers.get(sections.name_of(body[0])) if body.size() > 1 else null
				if m != null and op == Op.STATE:
					m.read(body.slice(1))
				elif m != null and body.size() == 11:
					m.check_audit(body.slice(1))


## s after which ENet sends a lost packet again. Whoever loads a city answers after ten seconds or more; ENet takes that for
## the length of the line, and a single lost packet then holds back everything behind it for half a minute.
func _resend(link: int) -> float:
	var p := multiplayer.multiplayer_peer
	if not p is ENetMultiplayerPeer or not link in multiplayer.get_peers():
		return 0.0
	var line := (p as ENetMultiplayerPeer).get_peer(link)
	if line == null or line.get_state() != ENetPacketPeer.STATE_CONNECTED:
		return 0.0
	return (line.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) + 4.0 * line.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE)) / 1000.0


## Every answer to a ping brings that back down. Whoever has just loaded gets the world once it is, or it would be sent into
## the worst moment.
func _settle(now: float) -> void:
	for link: int in multiplayer.get_peers():
		var slow := _resend(link) > RESEND
		if not slow:
			_rough.erase(link)
		elif now - float(_rough.get_or_add(link, now)) > REST:
			_rough.erase(link)
		elif now - float(_rough[link]) < SETTLE:
			for k in PINGS:
				(multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(link).ping()
		if _held.has(link) and (not slow or now - float((_held[link] as Array)[0]) > SETTLE):
			var all: Array = (_held[link] as Array)[1]
			_held.erase(link)
			for b: PackedByteArray in all:
				_take(link, b)


# --------------------------------------------------------------------------------------------------------- joining
func _connected(link: int) -> void:
	_wait_up_to(link, 40.0, 60.0)
	if _hosting:
		if Replay.now != null:
			Replay.now.wire(Replay.K.LINK, link)
		_waiting[link] = ClockSync.now()


func _hello() -> void:
	_send(1, Op.HELLO, var_to_bytes([version(), sections.fingerprint(), _my_name(), secret, character, password]), true, null)


func _on_hello(link: int, body: PackedByteArray) -> void:
	var d: Variant = bytes_to_var(body)
	if not d is Array or (d as Array).size() != 6 or not d[0] is String or not d[1] is int or not d[2] is String or not d[3] is String or not d[4] is int or not d[5] is String:
		_refuse(link, "that didn't sound like this game")
		return
	if String(d[0]) != version():
		_refuse(link, "the host runs version %s, you have %s" % [version(), String(d[0]).left(20)])
		return
	if int(d[1]) != sections.fingerprint():
		_refuse(link, "the host's game has other systems in it than yours")
		return
	var called := String(d[2]).strip_edges().left(24)
	var n := 2
	var at: Dictionary = players.get(1, {})
	if gate.is_valid():
		at = gate.call({"name": called, "secret": String(d[3]).left(128), "character": int(d[4]), "password": String(d[5]).left(64), "link": link})
		if at.has("refuse"):
			_refuse(link, String(at.refuse))
			return
		n = int(at.n)
		called = String(at.name)
		if players.has(n):                 # the same one again: the old line is dead, or in another room
			var old := int((players[n] as Dictionary).link)
			if _by_link.has(old):
				_refuse(old, "you came in from somewhere else")
				_by_link.erase(old)
			_gone(n)
	else:
		while players.has(n):
			n += 1
		if n > MAX_PLAYERS:
			_refuse(link, "the game is full")
			return
	_waiting.erase(link)
	_by_link[link] = n
	players[n] = _player(link, called)
	_credit[n] = BURST
	var hello := info.duplicate()
	hello.merge({"you": n, "clock": Clock.snapshot(), "x": float(at.x), "y": float(at.y), "z": float(at.z), "yaw": float(at.get("yaw", 0.0))})
	_send(link, Op.WELCOME, var_to_bytes(hello), true, "join")
	_share_roster()


## How long the other end may be silent before it counts as gone. Someone who comes in loads a city first and answers nothing
## for as long as that takes: until they look at the world, it is a lot.
func _wait_up_to(link: int, least: float, most: float) -> void:
	var p := multiplayer.multiplayer_peer
	if active and p is ENetMultiplayerPeer and link in multiplayer.get_peers():
		(p as ENetMultiplayerPeer).get_peer(link).set_timeout(32, int(least * 1000.0), int(most * 1000.0))


func _refuse(link: int, why: String) -> void:
	_send(link, Op.REFUSE, why.to_utf8_buffer(), true, null)
	# Long enough for the message to get there; a client that got it has left by then.
	get_tree().create_timer(1.0 + sim_lag).timeout.connect(func() -> void:
		if active and _hosting and link in multiplayer.get_peers():
			multiplayer.multiplayer_peer.disconnect_peer(link))


func _on_welcome(body: PackedByteArray) -> void:
	info = bytes_to_var(body)
	_me = int(info.you)
	_joined = true
	Clock.restore(info.clock as Dictionary)
	welcomed.emit(info)


## Client: the world is up, send me everything.
func ready_up() -> void:
	if active and not _hosting:
		_has_view = false
		_send(1, Op.READY, PackedByteArray(), true, null)


func _on_ready(n: int) -> void:
	var p: Dictionary = players[n]
	if bool(p.ready):
		return
	p.ready = true
	p.came = Clock.tick_count
	for s: String in sections.plain:
		var sec: Dictionary = sections.plain[s]
		_send_section(n, s, (sec.snapshot as Callable).call(n), true)
		(sec.since as Dictionary)[n] = Clock.tick_count
	for m: Movers in sections.movers.values():
		m.add_viewer(n)
	_send(int(p.link), Op.LIVE, PackedByteArray(), true, "join")
	player_ready.emit(n)


func _disconnected(link: int) -> void:
	if Replay.now != null and _hosting:
		Replay.now.wire(Replay.K.UNLINK, link)
	_waiting.erase(link)
	_held.erase(link)
	_rough.erase(link)
	if not _by_link.has(link):
		return
	var n: int = _by_link[link]
	_by_link.erase(link)
	var p: Dictionary = players[n]
	if linger > 0.0 and bool(p.ready):
		p.link = NOWHERE
		p.ready = false
		p.until = ClockSync.now() + linger
		_deaf(n)
		lost.emit(n)
		return
	_gone(n)


## Nobody is told anything on this line any more.
func _deaf(n: int) -> void:
	_credit.erase(n)
	meter.forget(n)
	calls.forget(n)
	quick.forget(n)
	for m: Movers in sections.movers.values():
		m.drop_viewer(n)
	for s: Dictionary in sections.plain.values():
		(s.since as Dictionary).erase(n)


func _gone(n: int) -> void:
	_deaf(n)
	players.erase(n)
	player_left.emit(n)
	_share_roster()


func _share_roster() -> void:
	var list: Dictionary = {}
	for n: int in players:
		list[n] = (players[n] as Dictionary).name
	for n: int in players:
		if n != 1:
			_send(int((players[n] as Dictionary).link), Op.ROSTER, var_to_bytes(list), true, "join")
	roster_changed.emit()


func _on_roster(body: PackedByteArray) -> void:
	players.clear()
	var list: Dictionary = bytes_to_var(body)
	for n: int in list:
		players[n] = _player(1 if n == 1 else 0, String(list[n]))
	roster_changed.emit()


# ------------------------------------------------------------------------------------------------------ every frame
func _process(_delta: float) -> void:
	if steam != null:
		steam.poll()
	if not active:
		return
	var t0 := Cost.begin()
	var now := ClockSync.now()
	_late(now)
	if active and multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		_settle(now)
	if active and _hosting:
		_host_out()
		for link: int in _waiting.keys():
			if now - float(_waiting[link]) > HELLO_WAIT:
				_waiting.erase(link)
				multiplayer.multiplayer_peer.disconnect_peer(link)
		if linger > 0.0:
			for n: int in players.keys():
				if int((players[n] as Dictionary).link) == NOWHERE and now > float((players[n] as Dictionary).until):
					_gone(n)
	elif active and _joined:
		_client_out()
	_ship_all()
	meter.roll(now)
	Cost.end(&"net", t0)


func _late(now: float) -> void:
	while not _late_out.is_empty() and float((_late_out[0] as Array)[0]) <= now:
		var o: Array = _late_out.pop_front()
		_put(o[1], o[2], o[3])
	while not _late_in.is_empty() and float((_late_in[0] as Array)[0]) <= now:
		var i: Array = _late_in.pop_front()
		_receive(i[1], i[2])


func _host_out() -> void:
	var tick := Clock.tick_count
	var before := mini(_tick, tick)     # a loaded save can turn the clock back
	if tick == _tick:
		return
	_tick = tick
	for n: int in _credit.keys():
		var more := 2.0 if tick - int((players.get(n, {}) as Dictionary).get("came", -100000)) < HELLO_FOR / Clock.DT and tick >= int((players.get(n, {}) as Dictionary).get("came", 0)) else 1.0
		_credit[n] = minf(float(_credit[n]) + (tick - before) * BYTES_PER_S * more * Clock.DT, BURST)
	for s: String in sections.plain:
		var sec: Dictionary = sections.plain[s]
		var since: Dictionary = sec.since
		for n: int in since:
			if (sec.delta as Callable).is_valid() and tick - int(since[n]) >= int(sec.every):
				var bytes: PackedByteArray = (sec.delta as Callable).call(n, int(since[n]))
				since[n] = tick
				if not bytes.is_empty():
					_send_section(n, s, bytes, false)
	for name: String in sections.movers:
		(sections.movers[name] as Movers).update(before, tick)
	for n: int in players:
		var p: Dictionary = players[n]
		if n == 1 or not bool(p.ready):
			continue
		if (tick + n) % SEND_EVERY == 0 or tick - before >= SEND_EVERY:
			# They take turns at going first, or the last of them would live off what the others leave.
			var names: Array = sections.movers.keys()
			for k in names.size():
				var name: String = names[(k + (tick + n) / SEND_EVERY) % names.size()]
				var room := mini(PACKET, int(_credit[n]) - Meter.HEADER)
				if room < 64:
					break
				var bytes := (sections.movers[name] as Movers).write(n, tick, room)
				if not bytes.is_empty():
					_send_numbered(int(p.link), Op.STATE, name, bytes, false)
		for name: String in sections.movers:
			var a := (sections.movers[name] as Movers).take_audit(n, tick)
			if not a.is_empty():
				_send_numbered(int(p.link), Op.AUDIT, name, a, true)


func _send_numbered(link: int, op: Op, name: String, bytes: PackedByteArray, reliable: bool) -> void:
	var b := PackedByteArray([sections.number(name)])
	b.append_array(bytes)
	_send(link, op, b, reliable, name)


func _send_section(n: int, name: String, bytes: PackedByteArray, snapshot: bool) -> void:
	_send_numbered(int((players[n] as Dictionary).link), Op.SNAPSHOT if snapshot else Op.DELTA, name, bytes, true)


func _on_section(body: PackedByteArray, snapshot: bool) -> void:
	var s: Dictionary = sections.plain.get(sections.name_of(body[0]), {}) if not body.is_empty() else {}
	if not s.is_empty():
		(s.apply as Callable).call(body.slice(1), snapshot)


## Client, 15 times a second: where I am and which state packets arrived.
func _client_out() -> void:
	clock.steer()
	if clock.due():
		var b := PackedByteArray()
		b.resize(8)
		b.encode_double(0, ClockSync.now())
		_send(1, Op.PING, b, false, "clock")
	if absi(Clock.tick_count - _tick) < SEND_EVERY:
		return
	_tick = Clock.tick_count
	var b := StreamPeerBuffer.new()
	if _has_view:
		_awake += 1
		if _awake == AWAKE:
			_wait_up_to(1, 5.0, 30.0)
	b.put_u8(1 if _has_view else 0)
	b.put_float(_view.x)
	b.put_float(_view.y)
	b.put_float(_view.z)
	for name: String in sections.names():
		if sections.movers.has(name):
			b.put_data((sections.movers[name] as Movers).report())
	_send(1, Op.REPORT, b.data_array, false, "report")


func _on_report(n: int, body: PackedByteArray) -> void:
	var p: Dictionary = players[n]
	if body.size() != 13 + 8 * sections.movers.size() or not bool(p.ready):
		return
	var x := body.decode_float(1)
	var y := body.decode_float(5)
	var z := body.decode_float(9)
	var here := body[0] == 1 and is_finite(x) and is_finite(y) and is_finite(z)
	if here:
		p["seen"] = int(p.get("seen", 0)) + 1
		if int(p.seen) == AWAKE:
			_wait_up_to(int(p.link), 5.0, 30.0)
		p.x = x
		p.y = y
		p.z = z
		(p.interest as Interest).put(x, z)
	var at := 13
	for name: String in sections.names():
		if sections.movers.has(name):
			var m: Movers = sections.movers[name]
			if here:
				m.look_from(n, x, z)
			m.acknowledge(n, body.decode_u32(at), body.decode_u32(at + 4))
			at += 8
