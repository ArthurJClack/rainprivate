extends RefCounted
## How somebody drives: which kind of driver they are (data/traffic/drivers.json), a bit of their own on top, and which
## crossings they know. Plain numbers for src/traffic/traffic.gd.

const TABLE := "res://data/traffic/drivers.json"
const CONTROLS := "res://data/traffic/controls.json"

static var _table: Dictionary = {}
static var _rules: Dictionary = {}

var kind := "normal"
var speed := 1.0                   # times the limit
var headway := 1.25                # s
var gap := 2.0                     # m
var pull := 1.9                    # m/s2
var ease := 2.4                    # m/s2
var yellow := 3.4                  # m/s2
var react := 0.6                   # s
var look := 0.75
var halt := 0.5                    # s
var turn := 0.9
var polite := 0.3
var wait := 3.5                    # s
var rage := 0.5
var sway := 0.0                    # m
var lost := false
var slot := -1                     # the resident at the wheel, -1 = nobody from here
var knows := PackedVector3Array()  # home and work
var knows_all := false             # the police, the bus, the city's own


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		_table.erase("_schema")
	return _table


static func rules() -> Dictionary:
	if _rules.is_empty():
		_rules = JSON.parse_string(FileAccess.get_file_as_string(CONTROLS))
	return _rules


## who: {slot, age, traits, knows: [Vector3]}, {} = a visitor.
static func roll(dice: RandomNumberGenerator, hour: float, who: Dictionary) -> RefCounted:
	var odds: Dictionary = {}
	var sum := 0.0
	for k: String in table():
		var row: Dictionary = _table[k]
		var x := float(row.often) + (float(row.get("visitor", 0)) if who.is_empty() else 0.0)
		if row.has("at"):
			var h := hour if hour >= float(row.at[0]) else hour + 24.0
			x *= float(h >= float(row.at[0]) and h < float(row.at[1]))
		if row.has("age"):
			var age := int(who.get("age", 40))
			x *= float(age >= int(row.age[0]) and age <= int(row.age[1]))
		for t: String in row.get("likes", {}):
			x *= clampf(1.0 + 2.0 * float(row.likes[t]) * (float((who.get("traits", {}) as Dictionary).get(t, 0.5)) - 0.5), 0.05, 4.0)
		odds[k] = x
		sum += x
	var at := dice.randf() * sum
	var got := "normal"
	for k: String in odds:
		at -= float(odds[k])
		if at <= 0.0:
			got = k
			break
	var h_ := of(got, dice)
	h_.slot = int(who.get("slot", -1))
	h_.knows = PackedVector3Array(who.get("knows", []))
	return h_


static func of(p_kind: String, dice: RandomNumberGenerator) -> RefCounted:
	var h: RefCounted = new()
	var row: Dictionary = table()[p_kind]
	var own := dice.randf_range(0.9, 1.1)
	h.kind = p_kind
	h.speed = dice.randf_range(float(row.speed[0]), float(row.speed[1]))
	for k: String in ["headway", "gap", "pull", "ease", "yellow", "react", "halt", "wait"]:
		h.set(k, float(row[k]) * own)
	for k: String in ["look", "turn", "polite", "rage", "sway"]:
		h.set(k, float(row[k]))
	h.lost = int(row.lost) != 0
	return h


## Would they stop here without a sign to tell them?
func at_home(at: Vector3) -> bool:
	if knows_all:
		return true
	var far := float(rules().knows)
	for k in knows:
		if Vector2(k.x - at.x, k.z - at.z).length_squared() < far * far:
			return true
	return false
