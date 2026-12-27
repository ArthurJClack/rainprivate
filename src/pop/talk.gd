extends RefCounted
## The words: picks a line for a situation and fills in what this person knows. No rules in here, src/pop/minds.gd decides
## what is said.

const Folk := preload("res://src/pop/folk.gd")
const Days := preload("res://src/pop/days.gd")
const Walks := preload("res://src/pop/walks.gd")
const Memory := preload("res://src/pop/memory.gd")
const Gen := preload("res://src/pop/generator.gd")
const TABLE := "res://data/pop/lines.json"
const STREET := "res://data/pop/talk.json"      # what is said across the street: src/pop/social.gd
const DEEDS := {"on_roof": "was creeping about on a roof", "cheating": "had a card up their sleeve", "raid": "had the police kick in somebody's door", "rescue": "went after a thief", "kept": "kept money that wasn't theirs", "shots": "was shooting", "arson": "set something on fire", "explosion": "blew something up", "carjacking": "dragged a driver out of a car", "assault": "beat somebody up", "hit_and_run": "ran somebody over", "body_moved": "was dragging a dead body", "break_in": "kicked a door in", "burglary": "robbed a place", "armored": "robbed an armored truck", "dyed": "had dye all over them", "shoplifting": "walked out without paying", "trespass": "was where only staff goes", "pickpocket": "had a hand in somebody's pocket", "car_break_in": "was breaking into a car", "tampering": "was messing with a camera", "car_theft": "drove off in somebody else's car",
	"killing": "killed somebody", "threat": "was waving a gun in people's faces", "gun_out": "was walking around with a gun",
	"long_gun": "was carrying a rifle down the street", "disorder": "was shouting at people", "tip_theft": "took money out of a street musician's case", "hosed": "was hosing people down from a fire engine", "fight": "got jumped and hit back", "brawl": "was asking for a fight and got one", "wounding": "shot somebody, not to kill", "self_defense": "shot somebody who came at them"}
const BLOCK := 85.0                # m

var walks: Walks
var folk: Folk
var _table: Dictionary
var _last: Dictionary = {}         # slot -> what they said last
var _told: Dictionary = {}         # slot -> [person, how much of their life they have told]
var _dice := RandomNumberGenerator.new()      # only which words; nothing hangs on it


func _init(p_folk: Folk) -> void:
	folk = p_folk
	walks = folk.walks
	_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	_table.merge((JSON.parse_string(FileAccess.get_file_as_string(STREET)) as Dictionary).lines)


func line(slot: int, what: String, fill: Dictionary = {}) -> String:
	var list: Array = _table[what]
	var i := _dice.randi() % list.size()
	if list[i] == _last.get(slot, ""):
		i = (i + 1) % list.size()
	_last[slot] = list[i]
	return _put(slot, String(list[i]).format(fill), what.begins_with("chat_") or what in ["hello", "again", "friend"])


## The way that person says it, every sentence with a capital.
func _put(slot: int, out: String, chat: bool) -> String:
	if slot >= 0 and slot < folk.all.size():
		out = Gen.says(folk.all[slot].n, out, _dice, chat)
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
func small_talk(o: Folk.One, near: int, rec: Dictionary, now: float, own: Dictionary = {}, like: float = 0.0) -> String:
	if not own.is_empty() and _dice.randf() < 0.65:
		return line(o.slot, "own_" + String(own.what), {"name": own.get("name", "")})
	if not rec.is_empty():
		return saw(o.slot, rec, now)
	if _dice.randf() < 0.55:
		return about_me(o, like)
	var pool := ["chat_town", "chat_town"]
	if o.work >= 0:
		pool.append_array(["chat_job", "chat_job"])
	elif has("chat_" + o.title):
		pool.append_array(["chat_" + o.title, "chat_" + o.title])
	else:
		pool.append("chat_idle")
	if o.turn > 0 and o.work >= 0:     # they have only just taken over from somebody
		pool.append_array(["chat_kin", "chat_kin"] if o.kin else ["chat_new", "chat_new"])
	if not o.knows.is_empty():
		pool.append("chat_friend")
	if near >= 0:
		pool.append("chat_place")
	var friend := folk.all[o.knows[_dice.randi() % o.knows.size()]].name.get_slice(" ", 0) if not o.knows.is_empty() else ""
	return line(o.slot, pool[_dice.randi() % pool.size()], {"title": o.title, "work": place(o.work), "friend": friend, "place": place(near)})


## Who they are, a piece at a time: what they do for fun, what bothers them, the animal at home, and their life in order.
func about_me(o: Folk.One, like: float) -> String:
	var t := Gen.row("mind")
	var x := _dice.randf()
	var list: Array = []
	var fill := {"pet": o.mind.called}
	if x < 0.2:
		list = t.hobbies[o.mind.hobby].lines
	elif x < 0.36:
		list = t.quirks[o.mind.quirk].lines
	elif x < 0.42:
		list = t.fears[o.mind.fear].lines
	elif x < 0.56:
		list = t.pets[o.mind.pet].lines
	if list.is_empty():
		return _put(o.slot, life_of(o, like), false)
	var said := String(list[_dice.randi() % list.size()])
	if list.size() > 1 and said == _last.get(o.slot, ""):
		said = list[(list.find(said) + 1) % list.size()]
	_last[o.slot] = said
	return _put(o.slot, said.format(fill), true)


## The next thing about their life. After the last one it starts over.
func life_of(o: Folk.One, like: float) -> String:
	var at: Array = _told.get_or_add(o.slot, [o.id, _dice.randi() % 2])
	if at[0] != o.id:                  # somebody else lives there now
		at[0] = o.id
		at[1] = 0
	var mine: Dictionary = Gen.row("regulars")[o.regular] if o.regular != "" else {}
	var lines: Array = mine.story if not mine.is_empty() else Gen.CHAPTERS.map(func(c: String) -> String: return Gen.story(o.n, c))
	if like > 0.35:
		lines = lines + (mine.secret if not mine.is_empty() else [Gen.story(o.n, "secret")])
	at[1] = int(at[1]) + 1
	return lines[(int(at[1]) - 1) % lines.size()]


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
