extends RefCounted
## The words: picks a line for a situation and fills in what this person knows. No rules in here, src/pop/minds.gd decides
## what is said.

const Folk := preload("res://src/pop/folk.gd")
const Days := preload("res://src/pop/days.gd")
const Walks := preload("res://src/pop/walks.gd")
const Memory := preload("res://src/pop/memory.gd")
const TABLE := "res://data/pop/lines.json"
const DEEDS := {"shots": "was shooting", "arson": "set something on fire", "explosion": "blew something up", "carjacking": "dragged a driver out of a car", "assault": "beat somebody up", "hit_and_run": "ran somebody over", "break_in": "kicked a door in", "burglary": "robbed a house", "pickpocket": "had a hand in somebody's pocket", "car_break_in": "was breaking into a car", "tampering": "was messing with a camera", "car_theft": "drove off in somebody else's car",
	"killing": "killed somebody", "threat": "was waving a gun in people's faces", "gun_out": "was walking around with a gun"}
const BLOCK := 85.0                # m

var walks: Walks
var folk: Folk
var _table: Dictionary
var _last: Dictionary = {}         # slot -> what they said last
var _dice := RandomNumberGenerator.new()      # only which words; nothing hangs on it


func _init(p_folk: Folk) -> void:
	folk = p_folk
	walks = folk.walks
	_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))


func line(slot: int, what: String, fill: Dictionary = {}) -> String:
	var list: Array = _table[what]
	var i := _dice.randi() % list.size()
	if list[i] == _last.get(slot, ""):
		i = (i + 1) % list.size()
	_last[slot] = list[i]
	var out := String(list[i]).format(fill)
	var parts := out.split(". ")
	for k in parts.size():
		parts[k] = parts[k].substr(0, 1).to_upper() + parts[k].substr(1)
	return ". ".join(parts)


func has(what: String) -> bool:
	return _table.has(what)


func place(door: int) -> String:
	return String(walks.doors[door].name).capitalize() if door >= 0 and String(walks.doors[door].name) != "" else "the corner place"


func hello(slot: int, hour: float) -> String:
	return line(slot, "morning" if hour > 4.0 and hour < 10.5 else ("evening" if hour > 17.5 or hour < 3.0 else "hello"))


## Something about themselves, the neighbors or the town, or what they saw.
func small_talk(o: Folk.One, near: int, rec: Dictionary, now: float) -> String:
	if not rec.is_empty():
		return saw(o.slot, rec, now)
	var pool := ["chat_town", "chat_town"]
	if o.work >= 0:
		pool.append_array(["chat_job", "chat_job"])
	elif has("chat_" + o.title):
		pool.append_array(["chat_" + o.title, "chat_" + o.title])
	else:
		pool.append("chat_idle")
	if not o.knows.is_empty():
		pool.append("chat_friend")
	if near >= 0:
		pool.append("chat_place")
	var friend := folk.all[o.knows[_dice.randi() % o.knows.size()]].name.get_slice(" ", 0) if not o.knows.is_empty() else ""
	return line(o.slot, pool[_dice.randi() % pool.size()], {"title": o.title, "work": place(o.work), "friend": friend, "place": place(near)})


func saw(slot: int, rec: Dictionary, now: float) -> String:
	var when := ago(now - float(rec.at))
	if bool(rec.by_ear):
		return line(slot, "heard", {"when": when})
	if int(rec.get("hops", 0)) > 0 and int(rec.get("from", -1)) >= 0:
		return line(slot, "told", {"friend": folk.all[int(rec.from)].name.get_slice(" ", 0), "desc": Memory.words(Memory.desc_left(rec, now)), "deed": String(DEEDS.get(String(rec.what), "did something")), "when": when})
	var deed := String(DEEDS.get(String(rec.what), "did something"))
	return line(slot, "saw", {"desc": Memory.words(Memory.desc_left(rec, now)), "deed": deed, "deed_up": deed.substr(0, 1).to_upper() + deed.substr(1), "when": when})


static func ago(s: float) -> String:
	if s < 1800.0:
		return "just now"
	if s < 6.0 * 3600.0:
		return "a little while ago"
	if s < 20.0 * 3600.0:
		return "earlier today"
	return "yesterday" if s < 44.0 * 3600.0 else "a few days back"


## How to get to a door from here, the way people here say it: the water is west, the hill is east.
func way(slot: int, from: Vector3, door: int) -> String:
	var to := walks.door(door) - from
	var a := "%s toward the hill" if to.x > 0.0 else "%s toward the water"
	var b := "%s south" if to.z > 0.0 else "%s north"
	var parts: Array = []
	for p: Array in [[absf(to.z), b], [absf(to.x), a]]:
		var n := roundi(float(p[0]) / BLOCK)
		if n > 0:
			parts.append(String(p[1]) % ("a block" if n == 1 else "%d blocks" % n))
	var said := "right around the corner" if parts.is_empty() else ", then ".join(parts)
	var m := absf(to.x) + absf(to.z)
	return line(slot, "way", {"place": place(door), "way": said, "far": "%d minute walk" % maxi(roundi(m / 85.0), 1)})
