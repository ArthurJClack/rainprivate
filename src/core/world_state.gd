extends RefCounted
## One world's shared state: ids, entities, random streams, and the save file every system adds its section to.
## Game holds the current one. Tests make their own.

const Ids := preload("res://src/core/ids.gd")
const Entities := preload("res://src/core/entities.gd")
const Rng := preload("res://src/core/rng.gd")
const Save := preload("res://src/core/save.gd")

var name := ""
var ids := Ids.new()
var entities := Entities.new()
var rng: Rng
var save := Save.new()
var props: Dictionary = {}         # what was moved or broken in the street (src/props/props.gd). Always the same dictionary
var doors: Dictionary = {}         # which stand open or are broken (src/doors/doors.gd). The same goes for it
var people: Dictionary = {}        # who died and who took their place (src/pop/residents.gd). The same goes for it
var cash: Dictionary = {}          # what each player character carries (src/economy/wallet.gd). The same goes for it
var police: Dictionary = {}        # old cases (src/police/book.gd). The same goes for it
var smuggling: Dictionary = {}     # who took which job (src/smuggling/runs.gd). The same goes for it
var stores: Dictionary = {}        # what is in the registers (src/crime/holdup.gd). The same goes for it
var burgled: Dictionary = {}       # places somebody broke into, until they are over it (src/interiors/burglary.gd). The same goes for it
var lockers: Dictionary = {}       # what each character keeps at home (src/home/safehouse.gd). The same goes for it
var bags: Dictionary = {}          # src/items/bags.gd: were the ones that lie about laid out? The same goes for it
var left: Dictionary = {}          # what lies about (src/core/persist.gd). The same goes for it
var weather: Dictionary = {}        # src/world/weather.gd. The same goes for it
var story: Dictionary = {}         # who is where in the first hour (src/story/intro.gd). The same goes for it
var characters: Dictionary = {}    # a server's: number -> where they are and what they carry (src/server/roll.gd). The same goes for it
var accounts: Dictionary = {}      # a server's: whose they are. The same goes for it
var scratch := false               # a replay's, or a server's, which has its own way: nothing gets saved
var remote := false                # someone else's world: nothing here gets saved, and no ids get minted


func _init(p_name: String, p_seed: int, p_remote: bool = false) -> void:
	name = p_name
	remote = p_remote
	ids.can_mint = not remote
	rng = Rng.new(p_seed)
	save.register_section("ids", 1, ids.snapshot, ids.restore)
	save.register_section("entities", 1, entities.snapshot, entities.restore)
	save.register_section("rng", 1, rng.snapshot, rng.restore)
	var p := props                 # not `props` itself: a lambda that holds this object would keep it alive for good
	save.register_section("props", 1, func() -> Dictionary: return p.duplicate(true), func(d: Dictionary) -> void: p.assign(d))
	var o := doors
	save.register_section("doors", 1, func() -> Dictionary: return o.duplicate(true), func(d: Dictionary) -> void: o.assign(d))
	var f := people
	save.register_section("people", 1, func() -> Dictionary: return f.duplicate(true), func(d: Dictionary) -> void: f.assign(d))
	var c := cash
	save.register_section("cash", 1, func() -> Dictionary: return c.duplicate(true), func(d: Dictionary) -> void: c.assign(d))
	var b := police
	save.register_section("police", 1, func() -> Dictionary: return b.duplicate(true), func(d: Dictionary) -> void: b.assign(d))
	var g := smuggling
	save.register_section("smuggling", 1, func() -> Dictionary: return g.duplicate(true), func(d: Dictionary) -> void: g.assign(d))
	var t := stores
	save.register_section("stores", 1, func() -> Dictionary: return t.duplicate(true), func(d: Dictionary) -> void: t.assign(d))
	var bu := burgled
	save.register_section("burgled", 1, func() -> Dictionary: return bu.duplicate(true), func(d: Dictionary) -> void: bu.assign(d))
	var h := lockers
	save.register_section("lockers", 1, func() -> Dictionary: return h.duplicate(true), func(d: Dictionary) -> void: h.assign(d))
	var bg := bags
	save.register_section("bags", 1, func() -> Dictionary: return bg.duplicate(true), func(d: Dictionary) -> void: bg.assign(d))
	var lf := left
	save.register_section("left", 1, func() -> Dictionary: return lf.duplicate(true), func(d: Dictionary) -> void: lf.assign(d))
	var sy := story
	save.register_section("story", 1, func() -> Dictionary: return sy.duplicate(true), func(d: Dictionary) -> void: sy.assign(d))
	var w := weather
	save.register_section("weather", 1, func() -> Dictionary: return w.duplicate(true), func(d: Dictionary) -> void: w.assign(d))
	var ch := characters
	save.register_section("characters", 1, func() -> Dictionary: return ch.duplicate(true), func(d: Dictionary) -> void: ch.assign(d))
	var ac := accounts
	save.register_section("accounts", 1, func() -> Dictionary: return ac.duplicate(true), func(d: Dictionary) -> void: ac.assign(d))
	save.register_section("clock", 1, Clock.snapshot, Clock.restore)


## What save lists show without opening the sections.
func meta() -> Dictionary:
	return {"world": name, "seed": rng.world_seed, "game_s": Clock.game_s, "play_s": Clock.play_s,
		"build": String(ProjectSettings.get_setting("application/config/version")),
		"saved_at": int(Time.get_unix_time_from_system())}
