extends "res://tools/tests/test_base.gd"
## The rules of shooting, without a world: what goes through what, how far bullets fall, who gets hit and where, winding
## people back for a shooter on a slow line, and the hands: rate of fire, reloads, recoil, what fits on a person.

const Guns := preload("res://src/combat/guns.gd")
const Arms := preload("res://src/combat/arms.gd")
const Ballistics := preload("res://src/combat/ballistics.gd")
const Targets := preload("res://src/combat/targets.gd")
const Wounds := preload("res://src/combat/wounds.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Merge := preload("res://src/bake/cell_merge.gd")
const DT := 1.0 / 60.0

var _hits: Array = []


func _ready() -> void:
	Guns.prepare()
	Ballistics.prepare()
	_table()
	_flight()
	_skip()
	_people()
	_late()
	_hands()
	_carry()
	_state()
	_cones()
	done("GUNS")


## A wall of one material at x = 10; returns what the bullet has left behind it, J, or -1 if it stayed in.
func _through(gun: String, material: String) -> float:
	var g := Guns.row(gun)
	var b := Ballistics.bullet(Guns.calibers[g.caliber], Vector3(0, 2, 0), Vector3.RIGHT, float(g.v0))
	var wall := func(a: Vector3, to: Vector3) -> Dictionary:
		if a.x < 10.0 and to.x >= 10.0:
			return {"at": a.lerp(to, (10.0 - a.x) / (to.x - a.x)), "normal": Vector3.LEFT, "material": material}
		return {}
	for i in 30:
		if not Ballistics.step(b, DT, wall, func(_b: Variant, _a: Vector3, _n: Vector3, _m: String, _w: String) -> void: pass, func(_b: Variant, _f: Vector3, _t: Vector3) -> bool: return false):
			return -1.0
		if b.at.x > 11.0:
			return b.energy()
	return b.energy()


func _table() -> void:
	#                         9 mm   .357   12 ga  5.56   .308
	const WANT := {
		"drywall":     [true, true, true, true, true],
		"glass":       [true, true, true, true, true],
		"siding":      [true, true, true, true, true],
		"wood":        [true, true, true, true, true],
		"car_door":    [true, true, false, true, true],
		"steel_plate": [false, false, false, false, false],
		"brick":       [false, false, false, false, false],
		"engine_block": [false, false, false, false, false]}
	const WITH := ["harbor_9", "tillicum_six", "breakwater", "foundry_15", "timberline"]
	for m: String in WANT:
		var row := PackedStringArray()
		for i in WITH.size():
			var e := _through(WITH[i], m)
			row.append("%5.0f" % e if e >= 0.0 else "    -")
			check((e >= 0.0) == bool(WANT[m][i]), "%s through %s: expected %s" % [WITH[i], m, WANT[m][i]])
		note("%-13s %s J left" % [m, " ".join(row)])
	check(_through("timberline", "car_door") > _through("harbor_9", "car_door"), "a rifle keeps more behind a car door than a pistol")
	check(Merge.Kind.size() == Ballistics.faces.size() and Ballistics.face_name(Merge.Kind.BRICK) == "brick" and Ballistics.face_name(Merge.Kind.GLASS) == "glass", "the baker and materials.json number the walls alike")
	for f: String in Ballistics.faces:
		check(Ballistics.materials.has(f), "%s has a row" % f)


func _flight() -> void:
	# Drop at 100 and 300 m of a .308 and a 9 mm, against the same flight in tiny steps.
	for g: String in ["timberline", "foundry_15", "harbor_9"]:
		var row := Guns.row(g)
		for d: float in [100.0, 300.0]:
			var got: Array = []
			for dt: float in [DT, DT / 40.0]:
				var b := Ballistics.bullet(Guns.calibers[row.caliber], Vector3.ZERO, Vector3.RIGHT, float(row.v0))
				var t := 0.0
				while b.at.x < d:
					var was := b.at
					b.at = Ballistics.fly(b, dt)
					t += dt
					if b.at.x >= d:
						got.append([lerpf(was.y, b.at.y, (d - was.x) / (b.at.x - was.x)), b.vel.length(), t])
			check(absf(float(got[0][0]) - float(got[1][0])) < 0.02 + absf(float(got[1][0])) * 0.06, "%s at %d m: 60 steps a second fall as far as 2400 (%.3f and %.3f)" % [g, d, got[0][0], got[1][0]])
			note("%-11s %3.0f m: %6.1f cm down, %4.0f m/s, %.2f s" % [g, d, float(got[0][0]) * 100.0, got[0][1], got[0][2]])
			if g == "timberline" and d == 100.0:
				check(float(got[0][0]) < -0.06 and float(got[0][0]) > -0.10, "a .308 falls about 8 cm over 100 m")
			if g == "timberline" and d == 300.0:
				check(float(got[0][0]) < -0.6 and float(got[0][0]) > -1.0, "and about 80 cm over 300 m")
		# With the sights set for it, the bullet comes back to the line at `zero`.
		var z := float(row.zero)
		var r := Guns.rays(row, Vector3.RIGHT, 0.0, 1)
		var b := Ballistics.bullet(Guns.calibers[row.caliber], Vector3.ZERO, r[0], float(row.v0))
		while b.at.x < z:
			b.at = Ballistics.fly(b, DT / 40.0)
		check(absf(b.at.y) < 0.035, "%s is on its line at %d m (%.3f m off)" % [g, z, b.at.y])


func _skip() -> void:
	var kinds: Array = []
	var ground := func(a: Vector3, to: Vector3) -> Dictionary:
		return {"at": a.lerp(to, a.y / (a.y - to.y)), "normal": Vector3.UP, "material": "concrete"} if a.y > 0.0 and to.y <= 0.0 else {}
	for deg: float in [6.0, 40.0]:
		var g := Guns.row("harbor_9")
		var b := Ballistics.bullet(Guns.calibers["9mm"], Vector3(0, 0.3, 0), Vector3.RIGHT.rotated(Vector3.BACK, -deg_to_rad(deg)), float(g.v0))
		var alive := true
		for i in 4:
			alive = alive and Ballistics.step(b, DT, ground, func(_b: Variant, _a: Vector3, _n: Vector3, _m: String, w: String) -> void: kinds.append(w), func(_b: Variant, _f: Vector3, _t: Vector3) -> bool: return false)
		if deg < 10.0:
			check(alive and kinds == ["skip"] and b.vel.y > 0.0 and b.energy() < 300.0, "a flat shot skips off concrete with less left (%.0f J)" % b.energy())
		else:
			check(not alive and kinds == ["skip", "in"], "a steep one doesn't")


func _people() -> void:
	var t := Targets.new()
	t.put(1, 0, Vector3(10, 0, 0), PI * 0.5, 0)
	t.put(2, 0, Vector3(20, 0, 0), 0.0, 1)
	var at := func(y: float, z: float, id: int = 0) -> String:
		var h := t.trace(Vector3(0, y, z), Vector3(50, y, z), 0.0, {id: true})
		return "%d %s" % [h.id, Targets.ZONES[h.zone]] if not h.is_empty() else ""
	check(at.call(1.67, 0.0) == "1 head" and at.call(1.32, 0.0) == "1 chest" and at.call(1.02, 0.0) == "1 belly", "head, chest and belly are where they look")
	check(String(at.call(0.4, 0.1)).begins_with("1 leg") and String(at.call(1.2, 0.24)).begins_with("1 arm"), "so are legs and arms")
	check(at.call(1.95, 0.0) == "" and at.call(1.3, 0.6) == "", "a near miss is a miss")
	check(at.call(1.67, 0.0, 1) == "" and at.call(0.9, 0.0, 1) == "2 chest", "behind them someone crouches: over the head is over")
	var full := func(gun: String, zone: int) -> float:
		var g := Guns.row(gun)
		return Wounds.harm(zone, 0.5 * float(Guns.calibers[g.caliber].mass) / 1000.0 * pow(float(g.v0), 2.0))
	check(full.call("harbor_9", Targets.Zone.HEAD) >= 100.0, "one pistol round to the head is enough")
	var nine: float = full.call("harbor_9", Targets.Zone.CHEST)
	check(nine > 34.0 and nine < 50.0, "three to the chest (%.0f each)" % nine)
	check(full.call("timberline", Targets.Zone.CHEST) >= 100.0, "one of a hunting rifle")
	var w := Wounds.new()
	w.hurt(Targets.Zone.LEG_L, 25.0)
	check(w.legs() < 1.0 and w.bleeding > 0.0, "a leg wound slows and bleeds")
	for i in 60 * 40:
		w.step(DT)
	check(w.health > 75.0 and w.health < 100.0 and w.legs() == 1.0, "it closes by itself, but not to full health (%.0f)" % w.health)


## Someone runs past at 6.9 m/s. The shooter has them on screen 175 ms late (75 ms of line, 100 ms of delay) and holds
## right on them; by the time the host hears of it another 75 ms are gone.
func _late() -> void:
	var t := Targets.new()
	var place := func(tick: float) -> Vector3: return Vector3(20.0, 0.0, 6.9 * tick / 30.0)
	for tick in range(0, 61):
		t.put(1, tick, place.call(float(tick)), PI * 0.5, 0)
	var now := 60.0
	var seen := now - (0.075 + 0.075 + 0.1) * 30.0
	var aim: Vector3 = place.call(seen) + Vector3.UP * 1.32
	var from := Vector3(0, 1.5, place.call(seen).z)
	var to := from + (aim - from) * 1.5
	var h := t.trace(from, to, seen)
	check(not h.is_empty() and int(h.zone) == Targets.Zone.CHEST, "at 150 ms round trip the host sees the hit the shooter saw")
	check(t.trace(from, to, now).is_empty(), "without going back it would have missed (they are %.1f m on)" % (place.call(now) as Vector3).distance_to(place.call(seen)))
	check((t.when(1, 30.5)[0] as Vector3).distance_to(place.call(30.5)) < 0.01, "between two ticks they are between the two places")


## Runs a pair of hands for some steps; returns the shots.
func _run(a: Arms, steps: int, hands: Callable, aim: bool = false) -> Array:
	var out: Array = []
	var held := 0
	for i in steps:
		var c := Cmd.new()
		c.slot = a.cur
		c.hands = int(hands.call(i))
		c.buttons = Cmd.B.AIM if aim else 0
		var s := a.step(c, c.hands & ~held, true, 0.0, 0, false)
		held = c.hands
		if s != null:
			out.append([i, s])
	return out


func _with(gun: String) -> Arms:
	var a := Arms.new()
	a.cur = int(a.take(gun)[0])
	a.busy = 0.0
	return a


func _hands() -> void:
	const FIRE := Cmd.H.FIRE
	var hold := func(_i: int) -> int: return FIRE
	var tap := func(i: int) -> int: return FIRE if i % 4 < 2 else 0
	for g: String in ["wasp", "foundry_15"]:
		var a := _with(g)
		var n := _run(a, 90, hold).size()
		var want := float(Guns.row(g).rpm) / 60.0 * 1.5
		check(absf(n - want) <= 1.5, "%s: %d rounds in 1.5 s, %.0f expected" % [g, n, want])
	var p := _with("harbor_9")
	check(_run(p, 60, hold).size() == 1, "a pistol fires once a pull")
	var fast := _run(p, 60, tap)
	check(fast.size() >= 6 and fast.size() <= 7, "clicking fast gives what the slide can do (%d in a second)" % fast.size())
	check((_run(_with("timberline"), 120, tap).size()) <= 3, "a bolt takes its time")

	# Reloading: a magazine, with a round left in the chamber, and one shell at a time.
	var a := _with("harbor_9")
	_run(a, 1, hold)
	_run(a, 20, func(_i: int) -> int: return 0)
	_run(a, 150, func(i: int) -> int: return Cmd.H.RELOAD if i == 0 else 0)
	check(int(a.carried[a.cur].mag) == 16 and int(a.carried[a.cur].spare) == 43, "reload with one in the chamber: %d and %d left" % [a.carried[a.cur].mag, a.carried[a.cur].spare])
	a.carried[a.cur].mag = 0
	_run(a, 1, hold)
	check(a.dry and a.loading > 0.0, "an empty gun clicks and reloads")
	_run(a, 150, func(_i: int) -> int: return 0)
	check(int(a.carried[a.cur].mag) == 15, "to a plain full magazine")
	var s := _with("breakwater")
	s.carried[s.cur].mag = 1
	_run(s, 80, func(i: int) -> int: return Cmd.H.RELOAD if i == 0 else 0)
	var some := int(s.carried[s.cur].mag)
	check(some == 3, "shells go in one by one (%d after 1.3 s)" % some)
	var early := _run(s, 30, func(i: int) -> int: return FIRE if i == 3 else 0)
	check(early.size() == 1 and int(s.carried[s.cur].mag) == some - 1, "and a pull of the trigger stops that and fires")
	# Taking another gun in the middle of a reload.
	var two := _with("harbor_9")
	two.take("wasp")
	two.carried[1].mag = 3
	_run(two, 20, func(i: int) -> int: return Cmd.H.RELOAD if i == 0 else 0)
	var c := Cmd.new()
	c.slot = Arms.Slot.LONG_A
	two.step(c, 0, true, 0.0, 0, false)
	check(two.gun() == "wasp" and two.busy > 0.0 and int(two.carried[1].mag) == 3, "changing guns drops the reload")
	c.slot = Arms.Slot.MELEE
	two.step(c, 0, true, 0.0, 0, false)
	check(two.gun() == "wasp", "a place with nothing in it can't be drawn")

	# Recoil: the same for the same shot, worse in a burst, less down the sights.
	var burst := _run(_with("foundry_15"), 60, hold)
	check((burst[8][1] as Arms.Shot).kick.y > (burst[0][1] as Arms.Shot).kick.y * 1.2, "a burst climbs")
	check((burst[8][1] as Arms.Shot).cone > (burst[0][1] as Arms.Shot).cone, "and opens up")
	var sights := _with("foundry_15")
	_run(sights, 30, func(_i: int) -> int: return 0, true)
	var aimed := _run(sights, 60, hold, true)
	check((aimed[0][1] as Arms.Shot).cone < (burst[0][1] as Arms.Shot).cone * 0.2, "aiming closes the cone (%.2f and %.2f degrees)" % [rad_to_deg((aimed[0][1] as Arms.Shot).cone), rad_to_deg((burst[0][1] as Arms.Shot).cone)])


func _carry() -> void:
	var a := Arms.new()
	check(a.gun() == "fists" and _run(a, 60, func(i: int) -> int: return 1 if i % 6 < 3 else 0).size() >= 2, "bare hands hit")
	for g: String in ["harbor_9", "tillicum_six", "wasp", "foundry_15", "pry_bar"]:
		check((a.take(g)[1] as Dictionary).is_empty(), "room for %s" % g)
	var r := a.take("timberline")
	check(int(r[0]) == Arms.Slot.LONG_A and String(r[1].gun) == "wasp", "a third long gun takes a place, and the one that was there goes")
	a.cur = Arms.Slot.LONG_B
	r = a.take("breakwater")
	check(String(r[1].gun) == "foundry_15" and a.gun() == "breakwater", "the one in hand, if it is that kind")
	a.carried[1].spare = 10
	r = a.take("harbor_9", 7, 20)
	check(int(a.carried[1].spare) == 37 and int(r[0]) == 1, "one you have only gives its ammo")
	a.cur = 1
	var d := a.let_go()
	check(d.gun == "harbor_9" and a.gun() == "fists" and a.has("harbor_9") == 0, "and it can be put down")


func _state() -> void:
	var a := _with("foundry_15")
	a.take("pry_bar")
	a.take("tillicum_six")
	_run(a, 40, func(_i: int) -> int: return Cmd.H.FIRE)
	var b := StreamPeerBuffer.new()
	a.write(b)
	var c := Arms.new()
	b.seek(0)
	c.read(b)
	check(a.key() == c.key(), "carried guns survive the trip (%d bytes)" % b.get_size())
	var x := _run(a, 60, func(_i: int) -> int: return Cmd.H.FIRE)
	var y := _run(c, 60, func(_i: int) -> int: return Cmd.H.FIRE)
	var same := x.size() == y.size() and x.size() > 5
	for i in mini(x.size(), y.size()):
		same = same and x[i][0] == y[i][0] and absf((x[i][1] as Arms.Shot).cone - (y[i][1] as Arms.Shot).cone) < 1e-5 and (x[i][1] as Arms.Shot).count == (y[i][1] as Arms.Shot).count
	check(same, "and go on firing the very same shots")


func _cones() -> void:
	var g := Guns.row("breakwater")
	var a := Guns.rays(g, Vector3.FORWARD, 0.01, 99)
	check(a.size() == 9 and a == Guns.rays(g, Vector3.FORWARD, 0.01, 99) and a != Guns.rays(g, Vector3.FORWARD, 0.01, 100), "nine pellets, the same ones for the same shot")
	var worst := 0.0
	for i in 400:
		for r: Vector3 in Guns.rays(Guns.row("wasp"), Vector3(1, 0, 0), 0.03, i):
			worst = maxf(worst, r.angle_to(Vector3(1, 0, 0)))
	check(worst < 0.032 and worst > 0.027, "shots stay in their cone and fill it (%.3f of 0.03)" % worst)
