extends Node
## Work on guns. The player's machine asks for a kit (src/combat/kit.gd) for a gun they carry; the host looks whether it
## fits and whether they stand at a bench, and changes the gun. Moving something along its rail, or setting the sights
## for another distance, can be done anywhere. Everybody hears what is on the guns players carry, to draw and hear them.

const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Alley := preload("res://src/combat/range.gd")
const Guns := preload("res://src/combat/guns.gd")
const Kit := preload("res://src/combat/kit.gd")
const NEAR := 2.2                  # m beside the table
const EVERY := 6                   # steps between two looks at what everyone carries

signal changed(peer: int, gun: String)      # host: somebody's gun is another one now

static var worn: Dictionary = {}   # person id -> {gun: kit}, only what isn't as it came

var players: Players
var range_: Alley = null
var den: Rooms.Room = null
var rooms := Callable()            # (at) -> is this inside a shop with a bench? src/crime/gun_store.gd


static func kit_of(id: int, gun: String) -> PackedByteArray:
	return (worn.get(id, {}) as Dictionary).get(gun, PackedByteArray())


func setup(p_players: Players, p_range: Alley, p_den: Rooms.Room) -> void:
	players = p_players
	range_ = p_range
	den = p_den


func _ready() -> void:
	worn = {}
	Net.calls.on(&"smith", _asked, true)
	Net.calls.on(&"smithed", func(_from: int, x: Array) -> void: _hear(int(x[0]), x[1]))
	if Net.is_host():
		Net.player_ready.connect(_welcome)
		players.left.connect(func(peer: int) -> void: worn.erase(Players.id_of(peer)))


func _exit_tree() -> void:
	Net.calls.off(&"smith")
	Net.calls.off(&"smithed")


## Is there a bench where they stand?
func bench(b: Body) -> bool:
	if b.mode != Body.Mode.GROUND and b.mode != Body.Mode.REST:
		return false
	var at := b.at()
	if range_ != null and absf(at.y - range_.y) < 1.5:
		var off := (at - range_.at).abs()
		if off.x < Alley.TABLE.x * 0.5 + NEAR and off.z < Alley.TABLE.z * 0.5 + NEAR:
			return true
	return den != null and den.holds(at) or rooms.is_valid() and bool(rooms.call(at))


## Ours: this kit on the gun in that place.
func ask(slot: int, gun: String, kit: PackedByteArray) -> void:
	Net.calls.send(&"smith", [slot, gun, kit], 1)


func _asked(from: int, x: Variant) -> void:
	if not Net.is_host() or not x is Array or (x as Array).size() != 3 or not x[0] is int or not x[1] is String or not x[2] is PackedByteArray:
		return
	var b: Body = players.bodies.get(from)
	var slot := int(x[0])
	if b == null or slot < 1 or slot >= Body.Arms.SLOTS or b.health <= 0.0:
		return
	var c: Dictionary = b.arms.carried[slot]
	var gun := String(c.get("gun", ""))
	if gun == "" or gun != String(x[1]) or not Kit.has(gun):
		return
	var kit := Kit.clean(gun, x[2])
	if kit.is_empty() or not Kit.only_moved(c.get("kit", PackedByteArray()), kit) and not bench(b):
		return
	b.arms.refit(slot, kit)
	changed.emit(from, gun)


func _physics_process(_delta: float) -> void:
	if not Net.is_host() or Engine.get_physics_frames() % EVERY != 0:
		return
	for peer: int in players.bodies:
		var has := {}
		for c: Dictionary in (players.bodies[peer] as Body).arms.carried:
			if c.has("kit"):
				has[c.gun] = c.kit
		var id := Players.id_of(peer)
		if has != worn.get(id, {}):
			_hear(id, has)
			Net.calls.send(&"smithed", [id, has])


func _welcome(peer: int) -> void:
	for id: int in worn:
		Net.calls.send(&"smithed", [id, worn[id]], peer)


func _hear(id: int, has: Dictionary) -> void:
	var out := {}
	for g: String in has:
		var k := Kit.clean(g, has[g])
		if not k.is_empty():
			out[g] = k
	worn[id] = out
