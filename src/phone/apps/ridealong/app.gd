extends "res://src/phone/app.gd"
## Ridealong: the cams players wear. Nobody can look through one until whoever wears it says so, to everybody or to one player at
## a time, and they can take it back at any moment. The host keeps who lets whom, and passes the pictures on; it never asks for
## one that isn't allowed. The pictures themselves are made and shown in src/view/feeds.gd.
##
## Whoever is near is drawn by the machine that watches. From further off a machine doesn't have the world around them, so the
## one who is watched sends small stills (`ride_up` to the host, `ride` to those who watch), and only while somebody does.

var can: Dictionary = {}           # ours: peer -> true, who lets us
var all := false                   # ours: everybody may see ours
var to: Dictionary = {}            # ours: peer -> true, these may
var watching := 0                  # ours: peer, 0 = nobody
var watchers: Array = []           # ours: peers who look through ours right now
var wanted := false                #   and one of them needs stills from us
var still := PackedByteArray()     # the newest one of whoever we watch
var stills := 0                    #   how many there were
var _far := false                  #   and the host has it that we need stills
var _wait := 0.0
var _lets: Dictionary = {}         # host: peer -> {all, to: {peer: true}}
var _eyes: Dictionary = {}         # host: peer who watches -> [peer, from far off]
var _told: Dictionary = {}         # host: peer -> what they were last told


func start() -> void:
	Net.quick.on(&"ride_up", _up, true)
	Net.quick.on(&"ride", _still)
	if Net.is_host():
		Net.player_left.connect(_gone)


func stop() -> void:
	Net.quick.off(&"ride_up")
	Net.quick.off(&"ride")
	if Net.player_left.is_connected(_gone):
		Net.player_left.disconnect(_gone)


# --------------------------------------------------------------------------------------------------------------- our end
func _others() -> Array:
	return Net.players.keys().filter(func(p: int) -> bool: return p != Net.my_peer())


func page(_name: String, _arg: Variant) -> Dictionary:
	var out: Array = [line("My cam", "Everybody can see it" if all else ("Some can see it" if not to.is_empty() else "Nobody can see it"), "ON" if bool(Settings.value("cams/share")) else "OFF", ["do", "all", not bool(Settings.value("cams/share"))], not watchers.is_empty())]
	var list := _others()
	if list.is_empty():
		out.append(words(String(row.alone)))
	for p: int in list:
		out.append(head(phone.name_of(p)))
		if can.has(p):
			out.append(line("Stop watching" if watching == p else "Watch", "", "LIVE", ["do", "watch", 0 if watching == p else p], watching == p))
		else:
			out.append(line("Watch", String(row.shut)))
		if not all:
			out.append(line("May see mine", "", "YES" if to.has(p) else "NO", ["do", "let", p], watchers.has(p)))
	out.append(words(String(row.about)))
	return {"title": "Ridealong", "rows": out}


func badge() -> int:
	return watchers.size()


func did(what: String, arg: Variant) -> Array:
	match what:
		"all":
			Settings.put("cams/share", bool(arg))       # and mind() tells the host
			_wait = 0.0
		"let": phone.ask(id, "let", [int(arg), not to.has(int(arg))])
		"watch": watch(int(arg))
	return []


## 0: nobody any more.
func watch(peer: int) -> void:
	still = PackedByteArray()
	_far = false
	phone.ask(id, "watch", [peer, false])


## Every frame: what we want and what the host thinks we want can drift apart (it drops what comes too fast). far: whoever we
## watch is too far off to be drawn here.
func mind(delta: float, far: bool) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.5
	if bool(Settings.value("cams/share")) != all:
		phone.ask(id, "all", bool(Settings.value("cams/share")))
	elif watching != 0 and far != _far:
		phone.ask(id, "watch", [watching, far])


## The next one who lets us, and after the last of them nobody.
func next() -> void:
	var list := can.keys()
	list.sort()
	var i := list.find(watching) + 1
	if watching != 0 or not list.is_empty():
		watch(int(list[i]) if i < list.size() else 0)


func got(what: String, x: Variant) -> void:
	match what:
		"on":
			if int(x[0]) != watching:
				still = PackedByteArray()
			watching = int(x[0])
			_far = bool(x[1])
		"state":
			can = x[0]
			all = bool(x[1])
			to = x[2]
			watchers = x[3]
			wanted = bool(x[4])


## A picture of ours, for whoever is far off.
func send(b: PackedByteArray) -> void:
	if b.size() <= int(row.most):
		if Net.is_host():
			_up(Net.my_peer(), b)
		else:
			Net.quick.send(&"ride_up", b)


func _still(_from: int, b: PackedByteArray) -> void:
	if watching != 0 and b.size() > 4 and b.decode_u32(0) == watching:
		still = b.slice(4)
		stills += 1


# ------------------------------------------------------------------------------------------------------------- the host's
func lets(whose: int, who: int) -> bool:
	var l: Dictionary = _lets.get(whose, {})
	return whose != who and not l.is_empty() and (bool(l.all) or (l.to as Dictionary).has(who))


func welcome(peer: int) -> void:
	_told.erase(peer)
	_tell()


func _gone(peer: int) -> void:
	_lets.erase(peer)
	_told.erase(peer)
	_eyes.erase(peer)
	for l: Dictionary in _lets.values():
		(l.to as Dictionary).erase(peer)
	_mind()


func asked(peer: int, what: String, arg: Variant) -> void:
	var l: Dictionary = _lets.get_or_add(peer, {"all": false, "to": {}})
	match what:
		"all":
			if arg is bool:
				l.all = arg
		"let":
			if arg is Array and (arg as Array).size() == 2 and arg[0] is int and arg[1] is bool and Net.players.has(arg[0]) and arg[0] != peer:
				if bool(arg[1]):
					l.to[arg[0]] = true
				else:
					(l.to as Dictionary).erase(arg[0])
		"watch":
			if arg is Array and (arg as Array).size() == 2 and arg[0] is int and arg[1] is bool:
				if lets(int(arg[0]), peer):
					_eyes[peer] = [int(arg[0]), bool(arg[1])]
					phone.say(peer, id, "on", [int(arg[0]), bool(arg[1])])
				else:
					_eyes.erase(peer)
					phone.say(peer, id, "on", [0, false])
	_mind()


## Nobody goes on watching somebody who doesn't let them any more, or who left.
func _mind() -> void:
	for who: int in _eyes.keys():
		if not lets(int(_eyes[who][0]), who):
			_eyes.erase(who)
			phone.say(who, id, "on", [0, false])
	_tell()


func _tell() -> void:
	for p: int in phone.there():
		var l: Dictionary = _lets.get(p, {"all": false, "to": {}})
		var who := {}
		for o: int in Net.players:
			if lets(o, p):
				who[o] = true
		var on: Array = _eyes.keys().filter(func(w: int) -> bool: return int(_eyes[w][0]) == p)
		var x := [who, bool(l.all), (l.to as Dictionary).duplicate(), on, on.any(func(w: int) -> bool: return bool(_eyes[w][1]))]
		if _told.get(p) != x:
			_told[p] = x
			phone.say(p, id, "state", x)


func _up(from: int, b: PackedByteArray) -> void:
	if not Net.is_host() or b.is_empty() or b.size() > int(row.most):
		return
	var x := PackedByteArray([0, 0, 0, 0])
	x.encode_u32(0, from)
	x.append_array(b)
	for who: int in _eyes:
		if int(_eyes[who][0]) == from and bool(_eyes[who][1]):
			Net.quick.send(&"ride", x, who)
