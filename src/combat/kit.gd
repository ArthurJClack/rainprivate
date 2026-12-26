extends RefCounted
## What is on a gun, and what that makes of it. A kit is 14 bytes: the number of the part in each of the nine SLOTS, how
## far along its rail each of the four MOVES sits, and the distance the sights are set for. 0 anywhere = as it came. An
## empty array is a gun nobody touched. Rows: data/gunsmith.json. Plain functions, no world. docs/systems/gunsmith.md

const PATH := "res://data/gunsmith.json"
const SLOTS := ["sight", "muzzle", "barrel", "under", "side", "stock", "mag", "trigger", "load"]
const MOVES := ["sight", "front", "under", "side"]
const ZERO := 13                   # its place in the bytes
const SIZE := 14
const NOTCH := 0.01                # m, one groove of a rail
const APART := 0.1                 # m between the halves of iron sights, at least
const NEAREST := 0.082             # m, nobody holds an eye closer behind glass or a notch
const RADIUS := 0.35               # m between them that is as good as the gun's own number

static var guns: Dictionary = {}
static var parts: Dictionary = {}
static var zeros: Array = []
static var _by_n: Dictionary = {}
static var _built: Dictionary = {}


static func prepare() -> void:
	if guns.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		zeros = d.zeros
		parts = d.parts
		for id: String in parts:
			_by_n[int(parts[id].n)] = id
		guns = d.guns


static func blank() -> PackedByteArray:
	var k := PackedByteArray()
	k.resize(SIZE)
	return k


static func plain(kit: PackedByteArray) -> bool:
	return kit.count(0) == kit.size()


## Can this gun be worked on at all?
static func has(gun: String) -> bool:
	prepare()
	return guns.has(gun)


static func slot(gun: String, name: String) -> Dictionary:
	return guns[gun].slots.get(name, {})


## The id of the part in a slot; "" where the gun has no such slot.
static func part_in(gun: String, kit: PackedByteArray, name: String) -> String:
	var s := slot(gun, name)
	if s.is_empty():
		return ""
	var n := kit[SLOTS.find(name)] if kit.size() == SIZE else 0
	return String(_by_n.get(n, s.own)) if n != 0 else String(s.own)


static func part(gun: String, kit: PackedByteArray, name: String) -> Dictionary:
	return parts.get(part_in(gun, kit, name), {})


## Everything that goes in a slot, what it came with first.
static func choices(gun: String, name: String) -> Array:
	prepare()
	var s := slot(gun, name)
	if s.is_empty():
		return []
	var out: Array = [String(s.own)]
	for id: String in parts:
		if id != String(s.own) and _goes(s, name, id):
			out.append(id)
	return out


static func _goes(s: Dictionary, name: String, id: String) -> bool:
	if id == String(s.own):
		return true
	var p: Dictionary = parts[id]
	return String(p.slot) == name and ((p.mount as Array).has("any") or (p.mount as Array).any(func(m: String) -> bool: return (s.mount as Array).has(m)))


## The same kit with another part in one slot. What can no longer stand where it stood moves up.
static func with(gun: String, kit: PackedByteArray, name: String, id: String) -> PackedByteArray:
	var k := kit.duplicate() if kit.size() == SIZE else blank()
	var i := SLOTS.find(name)
	k[i] = 0 if id == String(slot(gun, name).own) else int(parts[id].n)
	if name in MOVES:
		k[SLOTS.size() + MOVES.find(name)] = 0
	if name == "sight":
		k[SLOTS.size() + 1] = 0
	return clean(gun, k)


## A row of `kits`, as bytes.
static func named(gun: String, which: String) -> PackedByteArray:
	prepare()
	var k := blank()
	var row: Dictionary = guns[gun].kits.get(which, {})
	for name: String in row:
		k = with(gun, k, name, String(row[name]))
	return k


# ------------------------------------------------------------------------------------------------------------- along the rail
## Where the clamp of something can be, [back, front] in m, z of the gun; both the same where nothing slides.
static func reach(gun: String, kit: PackedByteArray, what: String) -> Vector2:
	var s := slot(gun, "sight" if what == "front" else what)
	if s.is_empty():
		return Vector2.ZERO
	var p := part(gun, kit, "sight" if what == "front" else what)
	var own := float(s.at[1])
	if not s.has("rail") or not p.has("half") or not (p.mount as Array).any(func(m: String) -> bool: return m in ["rail", "top"]):
		return Vector2(own, own)
	var half := float(p.half)
	var back := float(s.rail[0]) - half
	var front := float(s.rail[1]) + half
	if what == "front":
		return Vector2(minf(back, place(gun, kit, "sight") - APART), front) if p.has("front") else Vector2.ZERO
	if what == "sight" and p.has("front"):
		front += APART
	return Vector2(back, minf(front, back))


static func notches(gun: String, kit: PackedByteArray, what: String) -> int:
	var r := reach(gun, kit, what)
	return maxi(floori((r.x - r.y) / NOTCH + 0.001), 0)


## The groove something sits in, 0 = all the way back.
static func notch(gun: String, kit: PackedByteArray, what: String) -> int:
	var most := notches(gun, kit, what)
	var v := kit[SLOTS.size() + MOVES.find(what)] if kit.size() == SIZE else 0
	if v != 0:
		return mini(v - 1, most)
	if what == "front":
		return most
	if slot(gun, what).is_empty():
		return 0
	var at := float(slot(gun, what).at[1])
	var p := part(gun, kit, what)
	if p.has("relief"):                # glass goes on where the eye belongs behind it
		at = float(guns[gun].eye[1]) - float(p.relief) - float(p.back)
	return clampi(roundi((reach(gun, kit, what).x - at) / NOTCH), 0, most)


static func place(gun: String, kit: PackedByteArray, what: String) -> float:
	return reach(gun, kit, what).x - notch(gun, kit, what) * NOTCH


static func slid(gun: String, kit: PackedByteArray, what: String, to: int) -> PackedByteArray:
	var k := kit.duplicate() if kit.size() == SIZE else blank()
	k[SLOTS.size() + MOVES.find(what)] = clampi(to, 0, notches(gun, k, what)) + 1
	return clean(gun, k)


static func zero(gun: String, kit: PackedByteArray, own: float) -> float:
	return float(zeros[kit[ZERO] - 1]) if kit.size() == SIZE and kit[ZERO] != 0 else own


## Any bytes give a legal kit: what doesn't fit is as it came.
static func clean(gun: String, kit: PackedByteArray) -> PackedByteArray:
	prepare()
	if not guns.has(gun) or kit.size() != SIZE:
		return PackedByteArray()
	var k := kit.duplicate()
	for i in SLOTS.size():
		if k[i] != 0 and (not _by_n.has(k[i]) or slot(gun, SLOTS[i]).is_empty() or not _goes(slot(gun, SLOTS[i]), SLOTS[i], _by_n[k[i]])):
			k[i] = 0
	for i in MOVES.size():
		var at := SLOTS.size() + i
		if k[at] != 0:
			var most := notches(gun, k, MOVES[i])
			k[at] = mini(k[at], most + 1) if most > 0 else 0
	if k[ZERO] > zeros.size():
		k[ZERO] = 0
	return k


## Do these two only differ in where things sit? That takes no bench.
static func only_moved(a: PackedByteArray, b: PackedByteArray) -> bool:
	for i in SLOTS.size():
		if (a[i] if a.size() == SIZE else 0) != (b[i] if b.size() == SIZE else 0):
			return false
	return true


# ------------------------------------------------------------------------------------------------------------- what it makes
## A row of data/guns.json with everything that is on it. The caliber comes along as `cal`, because the round is a part.
static func build(gun: String, base: Dictionary, calibers: Dictionary, kit: PackedByteArray) -> Dictionary:
	prepare()
	var g := base.duplicate()
	if base.has("caliber"):
		g.cal = calibers[base.caliber]
	if not guns.has(gun):
		return g
	var frame: Dictionary = guns[gun]
	var by := {"kick": 1.0, "side": 1.0, "climb": 1.0, "bloom": 1.0, "aim": 1.0, "hip": 1.0, "v": 1.0, "loud": 1.0, "flash": 1.0, "reload": 1.0, "rpm": 1.0, "sway": 1.0, "quick": 1.0, "choke": 1.0, "harm": 1.0}
	var cal: Dictionary = (g.cal as Dictionary).duplicate()
	var can := false
	var quiet := 1.0
	g.weight = float(base.weight)
	g.cm = float(base.get("cm", 0.0))
	for name: String in SLOTS:
		var p := part(gun, kit, name)
		for k: String in by:
			by[k] = float(by[k]) * float(p.get(k, 1.0))
		g.weight = float(g.weight) + float(p.get("weight", 0.0))
		g.cm = float(g.cm) + float(p.get("cm", 0.0))
		can = can or bool(p.get("can", false))
		if p.has("mag"):
			g.mag = int(p.mag)
		if name == "load":
			var m: Variant = p.get("mass", 1.0)
			cal.mass = float(cal.mass) * (float((m as Dictionary).get(base.caliber, 1.0)) if m is Dictionary else float(m))
			cal.area = float(cal.area) * float(p.get("area", 1.0))
			cal.drag = float(cal.drag) * float(p.get("drag", 1.0))
			cal.pellets = int(p.get("pellets", cal.pellets))
			quiet = float(p.get("quiet", 1.0))
			g.tint = p.get("tint", [])
	cal.spread_deg = float(cal.spread_deg) * float(by.choke)
	g.cal = cal
	g.v0 = float(base.v0) * float(by.v)
	var load_ := part(gun, kit, "load")
	if load_.has("speed"):
		g.v0 = minf(float(load_.speed) * sqrt(float(by.v)), 335.0)
	var s := sight(gun, kit)
	if String(s.kind) == "iron" and s.has("front_z") and part(gun, kit, "sight").has("front"):
		by.aim = float(by.aim) * clampf(sqrt(RADIUS / maxf(float(s.z) - float(s.front_z), 0.05)), 0.85, 1.9)
		by.quick = float(by.quick) * lerpf(0.9, 1.0, clampf((float(s.z) - float(s.front_z)) / RADIUS, 0.0, 1.0))
	g.sight = s
	g.kick = [float(base.kick[0]) * float(by.kick), float(base.kick[1]) * float(by.kick) * float(by.side)]
	for k: String in ["climb", "bloom", "aim", "hip", "reload", "rpm"]:
		g[k] = float(base[k]) * float(by[k])
	g.loud = float(base.loud) * float(by.loud) * (quiet if can else 1.0)
	for k: String in ["flash", "sway", "quick", "harm"]:
		g[k] = by[k]
	g.can = can
	g.zero = zero(gun, kit, float(base.zero))
	g.zoom = float(part(gun, kit, "sight").get("zoom", 0.88))
	var barrel := part(gun, kit, "barrel")
	g.muzzle = [0.0, float(frame.bore), float(frame.tip) - float(barrel.get("long", 0.0)) - float(part(gun, kit, "muzzle").get("long", 0.0))]
	var under := part(gun, kit, "under")
	if under.has("hold"):
		g.off = [float(under.hold[0]), float(slot(gun, "under").at[0]) + float(under.hold[1]) + 0.045, place(gun, kit, "under") + float(under.hold[2]) - 0.05]
	g.rest = bool(under.get("rest", false))
	var side := part(gun, kit, "side")
	g.light = bool(side.get("light", false))
	g.laser = bool(side.get("laser", false))
	return g


## The line the eye looks along, in the gun's space: {kind, y, z (notch or lens), front_z, eye (where the eye belongs, z), ...the part}.
static func sight(gun: String, kit: PackedByteArray) -> Dictionary:
	var p := part(gun, kit, "sight")
	var s := slot(gun, "sight")
	var z := place(gun, kit, "sight")
	var out := {"kind": String(p.kind), "y": float(s.at[0]) + float(p.line), "z": z + float(p.back), "eye": maxf(float(guns[gun].eye[1]), z + float(p.back) + NEAREST), "mags": p.get("mags", [1])}
	if p.has("front"):
		out.front_z = place(gun, kit, "front")
	elif String(p.kind) == "iron":
		var b := part(gun, kit, "barrel")
		out.front_z = z - float(p.radius) if not b.has("front") else _barrel_z(gun) + float(b.front[2])
	return out


static func _barrel_z(gun: String) -> float:
	return float(slot(gun, "barrel").at[1])


## Where the zero of what sits in a slot is, in the gun's space.
static func spot(gun: String, kit: PackedByteArray, name: String) -> Vector3:
	var s := slot(gun, "sight" if name == "front" else name)
	match name:
		"muzzle": return Vector3(0.0, float(guns[gun].bore), float(guns[gun].tip) - float(part(gun, kit, "barrel").get("long", 0.0)))
		"front": return Vector3(0.0, float(s.at[0]), place(gun, kit, "front"))
		"sight", "under", "side": return Vector3(float(s.get("x", 0.0)), float(s.at[0]) - (0.014 if name == "side" and bool(s.get("under", false)) else 0.0), place(gun, kit, name))
	return Vector3(0.0, float(s.at[0]), float(s.at[1])) if s.has("at") else Vector3.ZERO


## Everything there is to draw: [[slot or "", offset, box], ...]; box as in the data.
static func boxes(gun: String, kit: PackedByteArray) -> Array:
	prepare()
	var out: Array = []
	var frame: Dictionary = guns[gun]
	for b: Array in frame.parts:
		out.append(["", Vector3.ZERO, b])
	var bore := float(frame.bore)
	for name: String in SLOTS:
		var p := part(gun, kit, name)
		if slot(gun, name).is_empty() or (not p.has("parts") and name != "sight"):
			continue
		var at := spot(gun, kit, name)
		for b: Array in p.get("parts", []):
			out.append([name, at, b])
		if name != "sight":
			continue
		for b: Array in p.get("front", []):
			out.append(["front", Vector3(0.0, at.y, place(gun, kit, "front")), b])
		var barrel := part(gun, kit, "barrel")
		if String(p.kind) == "iron" and barrel.has("front") and not p.has("front"):
			# A blade or a bead on the barrel, as high as the line of sight.
			var foot := bore + float(barrel.front[1]) - 0.004
			var top := at.y + float(p.line)
			var z := _barrel_z(gun) + float(barrel.front[2])
			var bead := bool(p.get("bead", false))
			out.append(["front", Vector3(0.0, (foot + top) * 0.5, z), ["dark", [0.0034, top - foot, 0.012 if not bead else 0.0034], [0, 0, 0], 0]])
			out.append(["front", Vector3(0.0, top - 0.0022, z), ["brass" if bead else "glow_dot", [0.0055, 0.0055, 0.0055] if bead else [0.0026, 0.0026, 0.0008], [0, 0, 0 if bead else 0.0062], 0]])
	return out


# ------------------------------------------------------------------------------------------------------------- the wire
## Only what isn't as it came.
static func write(b: StreamPeerBuffer, kit: PackedByteArray) -> void:
	var mask := 0
	for i in kit.size():
		mask |= int(kit[i] != 0) << i
	b.put_u16(mask)
	for v in kit:
		if v != 0:
			b.put_u8(v)


static func read(b: StreamPeerBuffer) -> PackedByteArray:
	var mask := b.get_u16()
	var k := blank()
	for i in SIZE:
		if mask >> i & 1:
			k[i] = b.get_u8()
	return k
