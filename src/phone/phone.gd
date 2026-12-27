extends Node
## Everybody's phone: which apps there are, what each player's own has in it, and the way between them and the host. The host
## keeps it all with the world (`Game.state.people.phones`, by character); a phone only has what it was sent. An app is a folder
## in src/phone/apps with an app.gd (src/phone/app.gd says what is in one) and a row in data/phone/apps.json: nothing here or in
## the screen has to know about it. docs/systems/phone.md
##
##   phone_do  client to host   [app, what, argument]
##   phone     host to one      [app, what, x]
##   buzz      host to one      [app, title, text, go]: a notification, and where pressing it leads

const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Residents := preload("res://src/pop/residents.gd")
const Minds := preload("res://src/pop/minds.gd")
const Police := preload("res://src/police/police.gd")
const Town := preload("res://src/traffic/town.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const Garage := preload("res://src/economy/garage.gd")
const Theft := preload("res://src/vehicles/security/theft.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Cameras := preload("res://src/police/cameras.gd")
const Safehouse := preload("res://src/home/safehouse.gd")
const Weather := preload("res://src/world/weather.gd")
const Cost := preload("res://src/core/cost.gd")
const DIR := "res://data/phone/"
const LONGEST := 140               # letters somebody can write at once
const REST := 5                    # ticks between two things one player asks

signal changed(app: String)        # our own: something in it is new
signal buzzed(app: String, title: String, text: String, go: Array)

static var rows: Dictionary = {}   # apps.json without its schema, in order

var players: Players
var residents: Residents = null
var minds: Minds = null
var police: Police = null
var town: Town = null
var runs: Runs = null
var garage: Garage = null
var theft: Theft = null
var clothes: Clothes = null
var cameras: Cameras = null
var home: Safehouse = null
var weather: Weather = null
var stands: Node = null            # src/world/stands.gd: food carts
var fares: Node = null             # src/traffic/fares.gd: cabs
var races: Node = null             # src/races/races.gd: street races
var cash: Node = null              # src/economy/cash.gd
var vault: Node = null             # src/crime/store_security.gd
var firms: Node = null             # src/economy/firms.gd: shops of one's own
var identity: Node = null          # src/identity/identity.gd
var apps: Dictionary = {}          # id -> its app
var money := 0                     # our own cash, for what a page says
var crew: Node = null              # src/crew/crew.gd, where somebody plays: marks on the map
var lookout: RefCounted = null     # src/view/lookout.gd, the same
var _last: Dictionary = {}         # host: peer -> tick


static func table() -> Dictionary:
	if rows.is_empty():
		rows = JSON.parse_string(FileAccess.get_file_as_string(DIR + "apps.json"))
		rows.erase("_schema")
	return rows


func _init() -> void:
	for id: String in table():
		var a: RefCounted = (load("res://src/phone/apps/%s/app.gd" % id) as GDScript).new()
		a.set(&"phone", self)
		a.set(&"id", id)
		a.set(&"row", JSON.parse_string(FileAccess.get_file_as_string(DIR + id + ".json")))
		apps[id] = a


func _ready() -> void:
	Net.calls.on(&"phone", _got)
	Net.calls.on(&"buzz", func(_from: int, x: Array) -> void: buzzed.emit(String(x[0]), String(x[1]), String(x[2]), x[3]))
	Net.calls.on(&"phone_do", _asked, true)
	for a: RefCounted in apps.values():
		a.call(&"start")
	if Net.is_host() and Game.state != null:
		Clock.tick.connect(_tick)
		Net.player_ready.connect(_welcome)
		Net.player_left.connect(func(peer: int) -> void: _last.erase(peer))
		if not bool(Net.info.get("dedicated", false)):
			_welcome(Net.my_peer())


func _exit_tree() -> void:
	for n: StringName in [&"phone", &"buzz", &"phone_do"]:
		Net.calls.off(n)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
	if Net.player_ready.is_connected(_welcome):
		Net.player_ready.disconnect(_welcome)
	for a: RefCounted in apps.values():
		a.call(&"stop")
		a.set(&"phone", null)
	apps.clear()


# ----------------------------------------------------------------------------------------------------------- the host's end
## What a character's phone has in it for one app. Saved.
static func rec(peer: int, app: String) -> Dictionary:
	var all: Dictionary = Game.state.people.get_or_add("phones", {})
	var one: Dictionary = all.get_or_add(Wallet.key_of(peer), {})
	return one.get_or_add(app, {})


## And what there is once for the whole town.
static func shared(app: String) -> Dictionary:
	var all: Dictionary = Game.state.people.get_or_add("phones", {})
	return (all.get_or_add("*", {}) as Dictionary).get_or_add(app, {})


## Whoever has a phone right now.
func there() -> Array:
	return players.bodies.keys().filter(func(p: int) -> bool: return p == Net.my_peer() or Net.is_ready(p))


func say(peer: int, app: String, what: String, x: Variant) -> void:
	if peer == Net.my_peer() or Net.is_ready(peer):
		Net.calls.send(&"phone", [app, what, x], peer)


func say_all(app: String, what: String, x: Variant) -> void:
	for peer: int in there():
		say(peer, app, what, x)


func buzz(peer: int, app: String, title: String, text: String, go: Array = []) -> void:
	if peer == Net.my_peer() or Net.is_ready(peer):
		Net.calls.send(&"buzz", [app, title, text, go], peer)


## Names of players, as others know them.
static func name_of(peer: int) -> String:
	return String((Net.players.get(peer, {}) as Dictionary).get("name", "Somebody"))


func _asked(peer: int, x: Variant) -> void:
	if not Net.is_host() or not players.bodies.has(peer) or not x is Array or (x as Array).size() != 3 or not x[0] is String or not x[1] is String or not apps.has(x[0]):
		return
	if Clock.tick_count - int(_last.get(peer, -99)) < REST or (players.bodies[peer] as Body).health <= 0.0:
		return
	_last[peer] = Clock.tick_count
	apps[x[0]].call(&"asked", peer, x[1], x[2])


func _welcome(peer: int) -> void:
	for a: RefCounted in apps.values():
		a.call(&"welcome", peer)


func _tick(_dt: float) -> void:
	var n := Clock.tick_count % 30
	if Game.state == null or n >= apps.size() * 2 or n % 2 != 0:      # each in a tick of its own
		return
	var t0 := Cost.begin()
	apps.values()[n / 2].call(&"second")
	Cost.end(&"phone", t0)


# -------------------------------------------------------------------------------------------------------------- our own end
func ask(app: String, what: String, arg: Variant = null) -> void:
	Net.calls.send(&"phone_do", [app, what, arg], 1)


func _got(_from: int, x: Array) -> void:
	if apps.has(x[0]):
		apps[x[0]].call(&"got", String(x[1]), x[2])
		changed.emit(String(x[0]))


## Only what can be written with a keyboard, and not too much of it.
static func clean(x: Variant) -> String:
	return String(x).strip_escapes().strip_edges().left(LONGEST) if x is String else ""


func at() -> Vector3:
	var b := players.mine()
	return b.at() if b != null else Vector3.ZERO
