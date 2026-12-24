extends Node
## What is over somebody's face right now: a mask up or down, a helmet on the head or in the hand, its visor, the glasses, the
## hood. What they have of those is part of what they wear (src/clothing/outfit.gd, slots face, helmet, eyes); this is only what
## of it is in place, a few bits per person that the host keeps and everyone is told. K turns the mask, held it lets one pick.
##
## A face has three parts: head, eyes and lower face. Every piece covers some, and it adds up: `cover` is how much is hidden, and
## the more there is the closer somebody has to look to know who it is (src/pop/senses.gd). From a mask over mouth and nose on
## the beard is gone too, from a whole head on the hair. docs/systems/identity.md

const Outfit := preload("res://src/clothing/outfit.gd")
const Players := preload("res://src/actors/players.gd")
const REST := 5                    # ticks between two changes
const SHARE := {"lower": 0.5, "eyes": 0.25, "head": 0.25}
const HIDDEN := 0.5                # from that much on nobody can tell at a glance
const MASK := 1                    # the face piece is up
const HELMET := 2                  # on the head
const VISOR := 4                   # up
const HOOD := 8                    # up
const BARE := 16                   # glasses off
const NAMES := {MASK: "MASK", HELMET: "HELMET", VISOR: "VISOR", HOOD: "HOOD", BARE: "GLASSES"}
const ORDER := [MASK, HELMET, VISOR, BARE, HOOD]

static var on: Dictionary = {}     # person id -> bits, on every machine; 0 isn't in it
static var wear := Callable()      # person id -> what they wear: src/clothing/clothes.gd

signal changed(id: int)

var players: Players
var _last: Dictionary = {}


func _init() -> void:
	on = {}


func _ready() -> void:
	Net.calls.on(&"mask", _asked, true)
	Net.calls.on(&"masked", func(_from: int, x: Array) -> void: _put(int(x[0]), int(x[1])))
	if Net.is_host():
		players.left.connect(func(peer: int) -> void: _put(Players.id_of(peer), 0))
		Net.player_ready.connect(_welcome)


func _exit_tree() -> void:
	Net.calls.off(&"mask")
	Net.calls.off(&"masked")
	if Net.player_ready.is_connected(_welcome):
		Net.player_ready.disconnect(_welcome)
	on = {}


func _welcome(peer: int) -> void:
	for id: int in on:
		if peer != Net.my_peer():
			Net.calls.send(&"masked", [id, on[id]], peer)


# ------------------------------------------------------------------------------------------------------------- the rules
static func _worn(id: int) -> PackedByteArray:
	var w: PackedByteArray = wear.call(id) if wear.is_valid() else PackedByteArray()
	return w if w.size() == Outfit.BYTES else Outfit.empty()


static func has_hood(w: PackedByteArray) -> bool:
	return bool(Outfit.at(w, Outfit.OUTER).get("hood", false)) or bool(Outfit.at(w, Outfit.MID).get("hood", false))


## Without anything of their own everybody finds a cloth to tie.
static func mask_of(w: PackedByteArray) -> Dictionary:
	var p := Outfit.at(w, Outfit.FACE)
	return p if not p.is_empty() else Outfit.pieces.get("bandana", {})


## What somebody could change now, as [bit, is it in place], in the order of the wheel.
static func choices(w: PackedByteArray, bits: int) -> Array:
	var out: Array = []
	for b: int in ORDER:
		if can(w, bits, b) == "":
			out.append([b, bits & b == 0 if b == BARE or b == VISOR else bits & b != 0])
	return out


## "" = that can be turned now, or why not.
static func can(w: PackedByteArray, bits: int, bit: int) -> String:
	var helmet := Outfit.at(w, Outfit.HELMET)
	match bit:
		MASK:
			if bits & HELMET and not bits & MASK and not bool(mask_of(w).get("thin", false)) and _meet(mask_of(w), helmet):
				return "TAKE THE HELMET OFF FIRST"
		HELMET:
			if helmet.is_empty():
				return "NO HELMET"
			if not bits & HELMET and bits & MASK and not bool(mask_of(w).get("thin", false)) and _meet(mask_of(w), helmet):
				return "NOT OVER THE %s" % String(mask_of(w).name)
		VISOR:
			if not bits & HELMET or not helmet.has("visor"):
				return "NO VISOR"
		HOOD:
			if not has_hood(w):
				return "NO HOOD"
			if bits & HELMET and not bits & HOOD:
				return "NOT OVER A HELMET"
		BARE:
			if w[Outfit.EYES * 3] == 0:
				return "NO GLASSES"
	return ""


static func _meet(a: Dictionary, b: Dictionary) -> bool:
	return Outfit.zones_of(a).any(func(z: String) -> bool: return Outfit.zones_of(b).has(z))


## The bits after turning one. A helmet pushes the hood back.
static func turned(bits: int, bit: int) -> int:
	bits ^= bit
	if bit == HELMET:
		bits &= ~VISOR
		if bits & HELMET:
			bits &= ~HOOD
	return bits


## Which parts of the face can't be seen: zone -> true.
static func zones(w: PackedByteArray, bits: int) -> Dictionary:
	var out := {}
	if bits & MASK:
		for z: String in Outfit.zones_of(mask_of(w)):
			out[z] = true
	if bits & HELMET:
		var h := Outfit.at(w, Outfit.HELMET)
		for z: String in Outfit.zones_of(h):
			out[z] = true
		if bits & VISOR and h.get("visor", "") == "dark":      # nothing but the chin bar left
			out.erase("eyes")
	elif w[Outfit.HEAD * 3] != 0 or bits & HOOD:
		out["head"] = true
	if w[Outfit.EYES * 3] != 0 and not bits & BARE:
		out["eyes"] = true
	return out


static func cover_of(w: PackedByteArray, bits: int) -> float:
	var sum := 0.0
	for z: String in zones(w, bits):
		sum += float(SHARE[z])
	return sum


static func cover(id: int) -> float:
	return cover_of(_worn(id), int(on.get(id, 0)))


## With everything there is in place.
static func worn_bits(w: PackedByteArray) -> int:
	return (HELMET if w[Outfit.HELMET * 3] != 0 else 0) | (MASK if w[Outfit.FACE * 3] != 0 else 0)


## Takes out of `says` (Outfit.says_of) what is hidden and puts in what hides it.
static func hide(id: int, says: Dictionary, trying: PackedByteArray = PackedByteArray()) -> void:
	var w := _worn(id) if trying.is_empty() else trying
	var bits := int(on.get(id, 0)) if trying.is_empty() else worn_bits(w)
	var z := zones(w, bits)
	var sum := cover_of(w, bits)
	if bits & BARE or z.has("eyes") and says.has("eyes") and (bits & HELMET and Outfit.zones_of(Outfit.at(w, Outfit.HELMET)).has("eyes") and not bits & VISOR):
		says.erase("eyes")
	if sum > 0.0:
		says.cover = sum
	if bits & (MASK | HELMET | HOOD) == 0:
		return
	var m := mask_of(w)
	var whole: bool = bits & HELMET or bits & HOOD or bits & MASK and Outfit.zones_of(m).has("head")
	if whole:
		says.erase("hair")
		if bits & (HELMET | HOOD) or not bool(m.get("thin", false)):
			says.erase("hat")
	if z.has("lower"):
		says.erase("beard")
	if bits & MASK and m.has("false_face") and not bits & HELMET:      # somebody else, as far as anyone can tell
		says.face = 0x7000000 + int(m.n) * 64 + w[Outfit.FACE * 3 + 1]
		says.hair = String(m.false_face)
		says.beard = false
		says.erase("cover")
		return
	if sum >= HIDDEN and says.has("face"):
		says.who = says.face           # only from very close: Senses.made_out
		says.erase("face")
	var list := PackedStringArray()
	if bits & HELMET:
		list.append(word(w, Outfit.HELMET))
	if bits & MASK and not (bits & HELMET and Outfit.zones_of(Outfit.at(w, Outfit.HELMET)).has("lower")):
		list.append(word(w, Outfit.FACE) if w[Outfit.FACE * 3] != 0 else "red bandana")
	if bits & HOOD:
		list.append("hood up")
	says.mask = " and ".join(list)


## How somebody looks with all that: `look` (Outfit.look) with what is over the head added. over: [[mesh, color, visor up]].
## trying: something else than what they wear, with whatever is in it in place.
static func dress(id: int, look: Dictionary, trying: PackedByteArray = PackedByteArray()) -> Dictionary:
	var bits := int(on.get(id, 0))
	var w := trying if not trying.is_empty() else _worn(id)
	if not trying.is_empty():
		bits = worn_bits(w)
	if bits == 0:
		return look
	var o := look.duplicate(true)
	var m := mask_of(w)
	var h := Outfit.at(w, Outfit.HELMET)
	var over: Array = []
	if bits & BARE:
		(o.parts as Dictionary).erase("eyes")
	if bits & MASK:
		if m.has("false_face"):
			var c: Color = Outfit._tint(w, Outfit.FACE)
			o.skin = c.lerp(o.skin, 0.25)
			o.hair = Outfit.colors.gray[1]
			o.beard = 0.0
			o.seed = int(m.n)
		else:
			over.append([m.shape, Outfit._tint(w, Outfit.FACE) if w[Outfit.FACE * 3] != 0 else Outfit.colors.maroon[1], false])
			o.bald = Outfit.zones_of(m).has("head") and String(o.hat) == ""
	if bits & HELMET:
		over.append([h.shape, Outfit._tint(w, Outfit.HELMET), bits & VISOR != 0])
		o.bald = true
	elif bits & HOOD:
		var slot: int = Outfit.OUTER if bool(Outfit.at(w, Outfit.OUTER).get("hood", false)) else Outfit.MID
		over.append(["hood", Outfit._tint(w, slot), false])
		o.bald = String(o.hat) == ""
	var z := zones(w, bits)
	o.over = over
	if bits & HELMET and not bits & MASK and String(h.shape) == "riot":      # glass, nothing else
		z.erase("lower")
	o.hides = int(z.has("eyes") and (bits & MASK or bits & HELMET) and not m.has("false_face")) | int(z.has("lower") and not (bits & MASK and m.has("false_face") and not bits & HELMET)) * 2 | int(bits & HELMET != 0 and String(h.shape) != "bike") * 4
	return o


static func word(w: PackedByteArray, slot: int) -> String:
	return "%s %s" % [Outfit.color_n.get(w[slot * 3 + 1], "gray"), Outfit.at(w, slot).noun]


# ------------------------------------------------------------------------------------------------------------ turning it
## Our own mask, up or down, or whatever bit is asked for.
func turn(bit: int = MASK) -> void:
	Net.calls.send(&"mask", bit, 1)


## What a tap of the button does: the visor of a helmet that is on, else the mask.
func tap() -> void:
	var id := Players.id_of(Net.my_peer())
	var bits := int(on.get(id, 0))
	turn(VISOR if can(_worn(id), bits, VISOR) == "" else MASK)


func _asked(from: int, x: Variant) -> void:
	if not Net.is_host() or not x is int or not NAMES.has(x) or not players.bodies.has(from) or Clock.tick_count - int(_last.get(from, -99)) < REST or players.bodies[from].health <= 0.0:
		return
	var id := Players.id_of(from)
	var bits := int(on.get(id, 0))
	if can(_worn(id), bits, x) != "":
		return
	_last[from] = Clock.tick_count
	put(id, turned(bits, x))


## Host.
func put(id: int, bits: int) -> void:
	_put(id, bits)
	for peer: int in players.bodies:
		if peer != Net.my_peer() and Net.is_ready(peer):
			Net.calls.send(&"masked", [id, bits], peer)


## Host: they wear something else now. What was just put on is in place, what is gone can't be.
func fit(id: int, before: PackedByteArray) -> void:
	var w := _worn(id)
	var bits := int(on.get(id, 0))
	for x: Array in [[Outfit.FACE, MASK], [Outfit.HELMET, HELMET]]:
		var s := int(x[0]) * 3
		if w[s] == 0 and (before.size() != Outfit.BYTES or before[s] != 0):
			bits &= ~int(x[1])
		elif w[s] != 0 and before.size() == Outfit.BYTES and before[s] != w[s]:
			bits &= ~int(x[1])
			if can(w, bits, x[1]) == "":
				bits = turned(bits, x[1])
	if w[Outfit.HELMET * 3] == 0:
		bits &= ~VISOR
	if not has_hood(w):
		bits &= ~HOOD
	if w[Outfit.EYES * 3] == 0:
		bits &= ~BARE
	if bits != int(on.get(id, 0)):
		put(id, bits)


## Host: a blow to the head, a fall. True when something came off.
func knock(id: int) -> bool:
	var bits := int(on.get(id, 0))
	if bits & HELMET or not bits & (MASK | HOOD):
		return false                   # those are strapped on
	put(id, bits & ~(MASK | HOOD))
	return true


func _put(id: int, bits: int) -> void:
	if bits == int(on.get(id, 0)):
		return
	if bits != 0:
		on[id] = bits
	else:
		on.erase(id)
	changed.emit(id)
