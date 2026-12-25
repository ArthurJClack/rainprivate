extends RefCounted
## What someone carries and what their hands are doing with it, one physics step at a time. Part of the body
## (src/actors/body.gd): it goes through the same commands and the same snapshots, so the player's own screen shoots at
## once and the host, who counts the ammo, comes to the same result.
##
## Room for two handguns, two long guns and something to swing. `step()` returns a Shot when one leaves.

const Guns := preload("res://src/combat/guns.gd")
const Kit := preload("res://src/combat/kit.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const DT := 1.0 / 60.0
enum Slot { FISTS, HAND_A, HAND_B, LONG_A, LONG_B, MELEE }
const SLOTS := 6
const FIT := {"hand": [Slot.HAND_A, Slot.HAND_B], "long": [Slot.LONG_A, Slot.LONG_B], "melee": [Slot.MELEE]}
const RAISED := 1.1                # s the gun stays up after a shot
const EARLY := 0.12                # s before the gun is ready that a pull still counts
const RACK := 1.22                 # times as long from empty, for the slide or the bolt
const SPARE_MAX := 3               # times what comes with it


class Shot:
	var gun := ""
	var row: Dictionary = {}       # with what is on it: Guns.of()
	var count := 0                 # its number, which decides where in the cone it goes
	var cone := 0.0                # radians
	var kick := Vector2.ZERO       # degrees, right and up; for the view
	var melee := false


var carried: Array = []            # by slot: {} or {gun, mag, spare, kit (src/combat/kit.gd, left out when nothing was changed)}
var cur := 0
var ads := 0.0                     # 0 from the hip .. 1 down the sights
var bloom := 0.0                   # degrees the last shots added
var cool := 0.0                    # s until the next can go
var busy := 0.0                    # s of drawing left
var loading := 0.0                 # s of reloading left
var raised := 0.0
var run := 0                       # shots since the trigger was let go or the gun calmed down
var count := 0
var dry := false                   # this step's pull only clicked
var single := false                # an automatic that is set to one shot a pull
var lit := false                   # the lamp or the laser on it is on
var eyes := false                  # looking through their own eyes: the hands' wandering is on screen, so less of it is luck
var empty := false                 # this reload began with nothing in the gun: the action has to be worked as well
var _pull := 9.0                   # s since the trigger was pulled
var _keys := 0                     # Cmd.H of the two switches, held


func _init() -> void:
	for i in SLOTS:
		carried.append({})


## The id of what is in the hands.
func gun() -> String:
	return String((carried[cur] as Dictionary).get("gun", "fists"))


func row() -> Dictionary:
	return Guns.of(carried[cur]) if cur != Slot.FISTS and not (carried[cur] as Dictionary).is_empty() else Guns.row("fists")


func kit() -> PackedByteArray:
	return (carried[cur] as Dictionary).get("kit", PackedByteArray())


## Host: other parts on the gun in this place. Rounds that no longer fit go back to the rest.
func refit(slot: int, kit_: PackedByteArray) -> void:
	var c: Dictionary = carried[slot]
	c.erase("kit")
	if not Kit.plain(kit_):
		c.kit = kit_
	var most := int(Guns.of(c).mag)
	if int(c.mag) > most:
		c.spare = int(c.spare) + int(c.mag) - most
		c.mag = most
	if slot == cur:
		loading = 0.0


func armed() -> bool:
	return cur != Slot.FISTS and cur != Slot.MELEE


func has(id: String) -> int:
	for i in range(1, SLOTS):
		if (carried[i] as Dictionary).get("gun", "") == id:
			return i
	return 0


## Is what is in this place, if anything, a pistol?
func one_handed(slot: int) -> bool:
	return slot != 0 and String(Guns.row(String((carried[slot] as Dictionary).get("gun", ""))).get("slot", "")) == "hand"


## Puts a gun away on them. One they already have only gives its ammo. If its places are full it takes the place of the
## one in hand, if that is its kind, or of the first. Returns [slot, what had to go or {}].
func take(id: String, mag: int = -1, spare: int = -1, kit_: PackedByteArray = PackedByteArray()) -> Array:
	var g := Guns.row(id, kit_)
	if g.is_empty() or not FIT.has(g.slot):
		return [0, {}]
	var mags := int(g.get("mag", 0))
	mag = mags if mag < 0 else mini(mag, mags + 1)
	spare = int(g.get("spare", 0)) if spare < 0 else spare
	var at := has(id)
	if at > 0:
		var c: Dictionary = carried[at]
		c.spare = mini(int(c.spare) + mag + spare, int(g.get("spare", 0)) * SPARE_MAX)
		return [at, {}]
	var places: Array = FIT[g.slot]
	at = cur if places.has(cur) else int(places[0])
	for i: int in places:
		if (carried[i] as Dictionary).is_empty():
			at = i
			break
	var old: Dictionary = carried[at]
	carried[at] = {"gun": id, "mag": mag, "spare": spare}
	if not Kit.plain(kit_):
		(carried[at] as Dictionary).kit = kit_
	if at == cur:
		_draw()
	return [at, old]


## Takes what is in the hands out of them, for whoever puts it on the ground.
func let_go() -> Dictionary:
	var c: Dictionary = carried[cur]
	carried[cur] = {}
	cur = Slot.FISTS
	_draw()
	return c


func _draw() -> void:
	busy = float(row().draw)
	loading = 0.0
	raised = 0.0
	run = 0
	ads = 0.0


## The cone right now, degrees.
func cone(speed: float, stance: int, air: bool) -> float:
	var g := row()
	if not g.has("hip"):
		return 0.0
	var steady: float = [1.0, 0.8, 0.6][stance]
	var still := lerpf(float(g.hip), float(g.aim) * (0.5 if eyes else 1.0), ads)
	return (still + bloom * (1.0 - 0.45 * ads)) * steady * (2.4 if air else 1.0) + float(g.move) * clampf(speed / 4.3, 0.0, 1.5) * (1.0 - 0.6 * ads)


## able: hands free (not on a ladder, in the water, on the ground).
func step(c: Cmd, pressed: int, able: bool, speed: float, stance: int, air: bool) -> Shot:
	dry = false
	var want := c.slot if c.slot == 0 or not (carried[c.slot] as Dictionary).is_empty() else (cur if not (carried[cur] as Dictionary).is_empty() else 0)
	if want != cur:
		cur = want
		_draw()
	var g := row()
	var aim_s := (0.13 + 0.03 * float(g.weight)) * float(g.get("quick", 1.0))
	var keys := c.hands & (Cmd.H.SELECT | Cmd.H.LIGHT)
	if able and keys & ~_keys & Cmd.H.SELECT and String(g.mode) == "auto":
		single = not single
	if keys & ~_keys & Cmd.H.LIGHT and (bool(g.get("light", false)) or bool(g.get("laser", false))):
		lit = not lit
	_keys = keys
	ads = move_toward(ads, 1.0 if able and armed() and busy <= 0.0 and loading <= 0.0 and c.buttons & Cmd.B.AIM else 0.0, DT / aim_s)
	bloom = maxf(bloom - float(g.get("calm", 5.0)) * DT, 0.0)
	cool = maxf(cool - DT, -DT)
	raised = maxf(raised - DT, 0.0)
	_pull = 0.0 if pressed & Cmd.H.FIRE else minf(_pull + DT, 9.0)
	if not c.hands & Cmd.H.FIRE and cool <= 0.0:
		run = 0
	if not able:
		loading = 0.0
		return null
	if busy > 0.0:
		busy = maxf(busy - DT, 0.0)
		return null
	if not armed():
		if _pull < EARLY and cool <= 0.0:
			return _loose(g, true, 0.0)
		return null
	var mine: Dictionary = carried[cur]
	if loading > 0.0:
		_load(g, mine)
		if loading > 0.0 and not (bool(g.get("by_one", false)) and int(mine.mag) > 0 and _pull < EARLY):
			return null
		loading = 0.0
	if pressed & Cmd.H.RELOAD and _may_load(g, mine):
		_start(g, mine)
		return null
	var fire := _pull < EARLY or (String(g.mode) == "auto" and not single and c.hands & Cmd.H.FIRE != 0)
	if not fire or cool > 0.0:
		return null
	if int(mine.mag) <= 0:
		dry = _pull < DT
		if _pull < EARLY:
			_pull = 9.0
			if _may_load(g, mine):
				_start(g, mine)
		return null
	mine.mag = int(mine.mag) - 1
	return _loose(g, false, cone(speed, stance, air), stance)


func _loose(g: Dictionary, melee: bool, wide: float, stance: int = 0) -> Shot:
	var s := Shot.new()
	s.gun = gun()
	s.row = g
	s.melee = melee
	s.cone = deg_to_rad(wide)
	count = (count + 1) & 0xffff
	s.count = count
	_pull = 9.0
	cool += 60.0 / float(g.rpm)
	raised = RAISED
	if not melee:
		var held := 0.62 if bool(g.get("rest", false)) and stance == 2 else 1.0
		var side := float(hash(count * 7919) & 1023) / 511.5 - 1.0
		s.kick = Vector2(side * float(g.kick[1]), float(g.kick[0])) * (1.0 + float(g.climb) * mini(run, 12)) * (1.0 - 0.3 * ads) * held
		bloom = minf(bloom + float(g.bloom), float(g.bloom) * 9.0)
		run = mini(run + 1, 99)
	return s


func _start(g: Dictionary, mine: Dictionary) -> void:
	empty = int(mine.mag) == 0 and not bool(g.get("by_one", false))
	loading = float(g.reload) * (RACK if empty and String(g.mode) in ["semi", "auto"] else 1.0)


## How far the reload is, 0 .. 1, or -1.
func loaded() -> float:
	var g := row()
	return -1.0 if loading <= 0.0 else clampf(1.0 - loading / (float(g.get("reload", 1.0)) * (RACK if empty and String(g.mode) in ["semi", "auto"] else 1.0)), 0.0, 1.0)


## A magazine with a round still in the chamber makes one more than it holds.
func _may_load(g: Dictionary, mine: Dictionary) -> bool:
	return int(mine.spare) > 0 and int(mine.mag) < _full(g, mine)


static func _full(g: Dictionary, mine: Dictionary) -> int:
	return int(g.mag) + int(String(g.mode) in ["semi", "auto"] and int(mine.mag) > 0)


func _load(g: Dictionary, mine: Dictionary) -> void:
	loading = maxf(loading - DT, 0.0)
	if loading > 0.0:
		return
	var n := mini(1 if bool(g.get("by_one", false)) else _full(g, mine) - int(mine.mag), int(mine.spare))
	mine.mag = int(mine.mag) + n
	mine.spare = int(mine.spare) - n
	if bool(g.get("by_one", false)) and _may_load(g, mine):
		loading = float(g.reload)


# ------------------------------------------------------------------------------------------------------------- state
## Changes when something happened that both machines have to agree on.
func key() -> int:
	return hash([cur, count, carried, loading > 0.0, single, lit])


func write(b: StreamPeerBuffer) -> void:
	b.put_u8(cur)
	for i in range(1, SLOTS):
		var c: Dictionary = carried[i]
		b.put_u8(Guns.number(String(c.gun)) | (128 if c.has("kit") else 0) if not c.is_empty() else 255)
		if c.has("kit"):
			Kit.write(b, c.kit)
		if not c.is_empty():
			b.put_u8(clampi(int(c.mag), 0, 255))
			b.put_u16(clampi(int(c.spare), 0, 65535))
	b.put_u8(int(single) | int(lit) << 1 | int(empty) << 2 | _keys)
	b.put_u8(run)
	b.put_u16(count)
	for f: float in [ads, bloom, cool, busy, loading, raised, _pull]:
		b.put_float(f)


func read(b: StreamPeerBuffer) -> void:
	cur = mini(b.get_u8(), SLOTS - 1)
	for i in range(1, SLOTS):
		var n := b.get_u8()
		var id := Guns.id_of(n & 127) if n != 255 else ""
		var kit_ := Kit.clean(id, Kit.read(b)) if n != 255 and n & 128 else PackedByteArray()
		carried[i] = {} if id == "" else {"gun": id, "mag": b.get_u8(), "spare": b.get_u16()}
		if not Kit.plain(kit_):
			(carried[i] as Dictionary).kit = kit_
	var f_ := b.get_u8()
	single = f_ & 1 != 0
	lit = f_ & 2 != 0
	empty = f_ & 4 != 0
	_keys = f_ & (Cmd.H.SELECT | Cmd.H.LIGHT)
	run = b.get_u8()
	count = b.get_u16()
	ads = b.get_float()
	bloom = b.get_float()
	cool = b.get_float()
	busy = b.get_float()
	loading = b.get_float()
	raised = b.get_float()
	_pull = b.get_float()
