extends RefCounted
## What crashes did to one car's body: how far each point of a coarse grid inside it was pushed, and what hangs, cracked
## or came off. Drawing, the collision hull and the save all read this.
##
## It changes only through apply(), one blow at a time, a blow being BLOW bytes. The same blows in the same order give
## the same bytes on every machine, so only the blows travel. For that, nothing here may use more than + - * / and
## sqrt: sines and powers differ in the last digit from one system to the next.
##
## Points are in the car's own space (src/vehicles/models.gd).

const Models := preload("res://src/vehicles/models.gd")
const NX := 5
const NY := 4
const NZ := 11
const COUNT := NX * NY * NZ
const REACH := 0.7                 # m a point can be pushed; 127 steps
const BLOW := 11
const HARDEST := 51.0              # m/s, the most a blow can say
const FREE := 1.8                  # m/s the bodywork shrugs off
const CRUSH := 0.040               # m for every m/s over that: 0.5 m in a 50 km/h wall
const SOFT := 0.45                 # m over which a dent fades to the sides

enum Kind { CRASH, SHOT, PART, FIX }
enum Part { DOOR0, DOOR1, DOOR2, DOOR3, HOOD, TRUNK, FRONT, REAR, WHEEL0, WHEEL1, WHEEL2, WHEEL3 }
enum Hang { ON, LOOSE, OFF }       # a wheel that is LOOSE is bent
enum Pane { WHOLE, CRACKED, GONE }
const WIND := 0                    # panes: the windshield, the rear window, one a door, then the ones behind the doors
const BACK := 1

var model := ""
var number := 0                    # blows so far, 1 .. 255 and round again; 0 = as new
var grid := PackedByteArray()      # a point after the other, x first, then y, then z: [dx, dy, dz, crumpled], 128 = 0
var parts := 0                     # 2 bits each, Part
var panes := 0                     # 2 bits each
var lamps := 0                     # a bit each that is out: head left, head right, tail left, tail right
var bullets := PackedByteArray()   # holes: [x, y, z, pane or 255] in 255ths of the box, the last HOLES of them
var _lo := Vector3.ZERO
var _cell := Vector3.ONE
var _s: Dictionary
var _ride := 0.4
var _half := 0.9
var _anchors: Dictionary = {}
var _packed := PackedByteArray()   # bytes() of blow _packed_at
var _packed_at := -1
var _were: Dictionary = {}         # where the marks were after the last blow

const HOLES := 16


func _init(p_model: String) -> void:
	model = p_model
	var row := Models.row(model)
	_s = row.shape
	_ride = float(_s.ride)
	_half = float(_s.width) * 0.5
	var box := box_of(model)
	_lo = box.position
	_cell = Vector3(box.size.x / (NX - 1), box.size.y / (NY - 1), box.size.z / (NZ - 1))
	clear()


## The grid's outside.
static func box_of(id: String) -> AABB:
	var s: Dictionary = Models.row(id).shape
	var low := Models.clear(id) - float(s.ride) - 0.02
	var lo := Vector3(-float(s.width) * 0.5 - 0.05, low, float(s.nose) - 0.03)
	return AABB(lo, Vector3(float(s.width) * 0.5 + 0.05, float(s.height) - float(s.ride) + 0.03, float(s.back) + 0.06) - lo)


func clear() -> void:
	grid.resize(COUNT * 4)
	for i in COUNT:
		grid[i * 4] = 128
		grid[i * 4 + 1] = 128
		grid[i * 4 + 2] = 128
		grid[i * 4 + 3] = 0
	parts = 0
	panes = 0
	lamps = 0
	bullets = PackedByteArray()
	_were.clear()


func copy() -> RefCounted:
	var d: RefCounted = get_script().new(model)
	d.call(&"restore", bytes())
	return d


## For the save and for whoever arrives later. The grid is mostly untouched, so it packs well.
func bytes() -> PackedByteArray:
	if _packed_at == number:
		return _packed
	var b := PackedByteArray()
	b.resize(9)
	b[0] = number
	b.encode_u32(1, parts)
	b.encode_u16(5, panes)
	b[7] = lamps
	b[8] = bullets.size()
	b.append_array(bullets)
	b.append_array(grid.compress(FileAccess.COMPRESSION_DEFLATE))
	_packed = b
	_packed_at = number
	return b


func restore(b: PackedByteArray) -> bool:
	if b.size() < 10 or b[8] > HOLES * 4 or b.size() < 10 + b[8]:
		return false
	var g := b.slice(9 + b[8]).decompress(COUNT * 4, FileAccess.COMPRESSION_DEFLATE)
	if g.size() != COUNT * 4:
		return false
	number = b[0]
	parts = b.decode_u32(1)
	panes = b.decode_u16(5)
	lamps = b[7]
	bullets = b.slice(9, 9 + b[8])
	grid = g
	_packed_at = -1
	_were.clear()
	return true


func part(p: int) -> int:
	return parts >> (p * 2) & 3


func pane(p: int) -> int:
	return panes >> (p * 2) & 3


func _set_part(p: int, to: int) -> void:
	parts = parts & ~(3 << (p * 2)) | to << (p * 2)


func _set_pane(p: int, to: int) -> void:
	panes = panes & ~(3 << (p * 2)) | to << (p * 2)


## How far the point that was at `p` has moved, and how crumpled it is there (w, 0 .. 1).
func at(p: Vector3) -> Vector4:
	var q := (p - _lo) / _cell
	var x := clampi(int(q.x), 0, NX - 2)
	var y := clampi(int(q.y), 0, NY - 2)
	var z := clampi(int(q.z), 0, NZ - 2)
	var f := Vector3(clampf(q.x - x, 0.0, 1.0), clampf(q.y - y, 0.0, 1.0), clampf(q.z - z, 0.0, 1.0))
	var out := Vector4.ZERO
	for k in 8:
		var i := ((x + (k & 1)) + NX * ((y + (k >> 1 & 1)) + NY * (z + (k >> 2)))) * 4
		var w := (f.x if k & 1 else 1.0 - f.x) * (f.y if k & 2 else 1.0 - f.y) * (f.z if k & 4 else 1.0 - f.z)
		out += Vector4((grid[i] - 128) / 127.0 * REACH, (grid[i + 1] - 128) / 127.0 * REACH, (grid[i + 2] - 128) / 127.0 * REACH, grid[i + 3] / 255.0) * w
	return out


func moved(p: Vector3) -> Vector3:
	var d := at(p)
	return Vector3(d.x, d.y, d.z)


# --------------------------------------------------------------------------------------------------------------- blows
## at: where on the car; way: which way it was pushed; dv: m/s; wide: m, half of what touched it.
static func crash(id: String, at_: Vector3, way: Vector3, dv: float, wide: float) -> PackedByteArray:
	return _blow(id, Kind.CRASH, at_, way, dv, wide, 0)


static func shot(id: String, at_: Vector3, way: Vector3, pane_: int) -> PackedByteArray:
	return _blow(id, Kind.SHOT, at_, way, 0.0, 0.0, pane_)


## Part `p` comes loose or off by itself: a hood in the wind, a door someone tore at.
static func lose(id: String, p: int, to: Hang) -> PackedByteArray:
	return _blow(id, Kind.PART, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, p | to << 4)


static func fix(id: String) -> PackedByteArray:
	return _blow(id, Kind.FIX, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, 0)


static func _blow(id: String, kind: Kind, at_: Vector3, way: Vector3, dv: float, wide: float, more: int) -> PackedByteArray:
	var box := box_of(id)
	var b := PackedByteArray()
	b.resize(BLOW)
	b[0] = kind
	for i in 3:
		b[1 + i] = roundi(clampf((at_[i] - box.position[i]) / box.size[i], 0.0, 1.0) * 255.0)
		b[4 + i] = roundi(clampf(way[i], -1.0, 1.0) * 127.0) + 128
	b.encode_u16(7, roundi(clampf(dv / HARDEST, 0.0, 1.0) * 65535.0))
	b[9] = roundi(clampf(wide / 2.0, 0.0, 1.0) * 255.0)
	b[10] = more
	return b


static func speed_of(b: PackedByteArray) -> float:
	return b.decode_u16(7) / 65535.0 * HARDEST


func where(b: PackedByteArray) -> Vector3:
	return _lo + Vector3(b[1] / 255.0 * _cell.x * (NX - 1), b[2] / 255.0 * _cell.y * (NY - 1), b[3] / 255.0 * _cell.z * (NZ - 1))


static func way_of(b: PackedByteArray) -> Vector3:
	return Vector3(b[4] - 128, b[5] - 128, b[6] - 128) / 127.0


## Everything a blow does. False if it isn't one.
func apply(b: PackedByteArray) -> bool:
	if b.size() != BLOW or b[0] > Kind.FIX:
		return false
	number = number % 255 + 1
	match b[0]:
		Kind.CRASH: _crash(b)
		Kind.SHOT: _shot(b)
		Kind.PART:
			if b[10] & 15 < 12 and has_part(b[10] & 15):
				_set_part(b[10] & 15, maxi(part(b[10] & 15), mini(b[10] >> 4, Hang.OFF)))
		Kind.FIX: clear()
	return true


func _crash(b: PackedByteArray) -> void:
	var from := where(b)
	var way := way_of(b)
	var long := way.length()
	if long < 0.5:
		return
	way /= long
	var dv := speed_of(b)
	var wide := b[9] / 255.0 * 2.0
	# The same energy into a pole goes twice as deep as into a wall.
	var deep := clampf((dv - FREE) * CRUSH * (1.45 - 0.45 * clampf(wide / 0.8, 0.0, 1.0)), 0.0, REACH)
	if deep <= 0.0:
		return
	if _were.is_empty():
		for p: Array in _marks():
			_were[p[0]] = moved(p[1])
	var span := (wide + SOFT) * (wide + SOFT)
	var fold := deep * 2.2 + 0.35      # m behind the surface that give way too
	var cowl := float(_s.cowl[0])
	var deck := float(_s.deck[0])
	for z in NZ:
		for y in NY:
			for x in NX:
				var home := _lo + Vector3(x * _cell.x, y * _cell.y, z * _cell.z)
				var i := (x + NX * (y + NY * z)) * 4
				var off := home - from
				var along := off.dot(way)
				if along >= fold:
					continue
				var beside := off - way * along
				beside.y *= 0.4            # what cars run into is mostly tall
				var side := beside.length_squared()
				if side >= span:
					continue
				side = sqrt(side)
				var k := clampf(1.0 - (side - wide) / SOFT, 0.0, 1.0)
				k = k * k * (3.0 - 2.0 * k) * clampf(1.0 - along / fold, 0.0, 1.0)
				if k <= 0.0:
					continue
				# The cabin is a cage, the ends are there to fold.
				var cage := home.z > cowl - 0.05 and home.z < deck
				var stiff := 0.5 if cage else 1.0
				var most := Vector3(0.24, 0.20, 0.10) if cage else Vector3(0.34, 0.22, 0.62)
				if not cage:               # no deeper than what is in front of the cage
					most.z = minf(most.z, maxf((cowl - home.z if home.z < cowl else home.z - deck) * 0.62, 0.05))
				var push := way * (deep * k * stiff)
				# What is folded gets shorter and bulges: up at the hood, out at the sides.
				if not cage and absf(way.z) > 0.6 and y >= NY - 2:
					push.y += deep * k * 0.22 * (1.0 - absf(x - 2.0) * 0.3)
				for a in 3:
					var now := (grid[i + a] - 128) / 127.0 * REACH
					grid[i + a] = clampi(roundi(clampf(now + push[a], -most[a], most[a]) / REACH * 127.0) + 128, 1, 255)
				grid[i + 3] = mini(grid[i + 3] + roundi(k * minf(deep * 3.4, 1.0) * 170.0), 255)
	_consequences(way, dv, from)


## What the bend of the body does to what is fastened to it.
func _consequences(way: Vector3, dv: float, from: Vector3) -> void:
	var by: Dictionary = {}            # mark -> m it moved now
	for p: Array in _marks():
		var to := moved(p[1])
		by[p[0]] = [(to - (_were[p[0]] as Vector3)).length(), to.length(), p[1]]
		_were[p[0]] = to
	for p: int in range(12):
		if not has_part(p) or part(p) == Hang.OFF:
			continue
		var now: float = by["p%d" % p][0]
		var all: float = by["p%d" % p][1]
		var limits := [0.055, 0.20]
		if p == Part.HOOD or p == Part.TRUNK:
			limits = [0.10, 0.42]
		elif p == Part.FRONT or p == Part.REAR:
			limits = [0.09, 0.30]
		elif p >= Part.WHEEL0:
			limits = [0.11, 0.24]
			if dv < 9.0:
				continue
		if now < 0.02:
			continue
		if all > float(limits[1]) and (dv > 12.0 or part(p) == Hang.LOOSE):
			_set_part(p, Hang.OFF if p < Part.WHEEL0 or dv > 15.0 or part(p) == Hang.LOOSE else Hang.LOOSE)
		elif all > float(limits[0]):
			_set_part(p, maxi(part(p), Hang.LOOSE))
		elif part(p) == Hang.LOOSE and dv > 8.0 and now > 0.05:
			_set_part(p, Hang.OFF)
	for p in pane_count():
		if pane(p) == Pane.GONE:
			continue
		var now: float = by["g%d" % p][0]
		var all: float = by["g%d" % p][1]
		if p == WIND:                  # laminated: it cracks and sags, and goes only when the frame around it does
			if all > 0.19 and dv > 14.0:
				_set_pane(p, Pane.GONE)
			elif now > 0.012 or dv > 9.0:
				_set_pane(p, Pane.CRACKED)
		else:                          # tempered: whole or a thousand crumbs
			var here: Vector3 = by["g%d" % p][2]
			if now > 0.035 or (dv > 12.0 and (here - from).dot(way) < 1.2):
				_set_pane(p, Pane.GONE)
	for i in 4:
		if float(by["l%d" % i][1]) > 0.07:
			lamps |= 1 << i


func _shot(b: PackedByteArray) -> void:
	var p := b[10]
	if p < pane_count():
		_set_pane(p, Pane.CRACKED if p == WIND else Pane.GONE)
		if p != WIND:
			return
	elif p != 255:
		return
	bullets.append_array(PackedByteArray([b[1], b[2], b[3], p]))
	if bullets.size() > HOLES * 4:
		bullets = bullets.slice(4)


# ---------------------------------------------------------------------------------------------------------- what is where
## Wheels that came off.
func lost_wheels() -> int:
	var n := 0
	for p in 4:
		n += int(part(Part.WHEEL0 + p) == Hang.OFF)
	return n


## 1 as new .. 0 scrap: what a buyer would say.
func worth() -> float:
	var bent := 0
	for i in range(3, grid.size(), 4):
		bent += grid[i]
	var k := 1.0 - minf(float(bent) / float(grid.size() / 4) / 255.0 * 4.0, 0.7)
	for p in 8:
		k -= 0.04 * int(part(p)) if has_part(p) else 0.0
	k -= 0.12 * lost_wheels()
	for p in pane_count():
		k -= 0.02 * pane(p)
	return clampf(k - 0.012 * (bullets.size() / 4), 0.0, 1.0)


func has_part(p: int) -> bool:
	return part_of(model, p)


static func part_of(id: String, p: int) -> bool:
	if p < 4:
		return p < Models.doors(id).size()
	if p == Part.TRUNK:
		return trunk(id)
	return true


## Does it have a lid at the back? A pickup's bed hasn't, and on a wagon the window goes nearly all the way.
static func trunk(id: String) -> bool:
	var s: Dictionary = Models.row(id).shape
	return not s.has("bed") and float(s.back) - float(s.deck[0]) > 0.45


func pane_count() -> int:
	return 2 + Models.doors(model).size() + 2


## [name, place] of everything a crash can shake loose. p: parts, g: glass, l: lamps.
func _marks() -> Array:
	if _anchors.has("list"):
		return _anchors.list
	var out: Array = []
	var belt := float(_s.belt) - _ride
	var mid := (Models.clear(model) - _ride + belt) * 0.5
	var nose := float(_s.nose) + 0.1
	var back := float(_s.back) - 0.1
	var doors := Models.doors(model)
	for i in doors.size():
		out.append(["p%d" % i, Vector3(float(doors[i].side) * _half, mid + 0.1, (float(doors[i].z0) + float(doors[i].z1)) * 0.5)])
	out.append(["p%d" % Part.HOOD, Vector3(0, float(_s.hood[0]) - _ride, nose + 0.25)])
	out.append(["p%d" % Part.TRUNK, Vector3(0, float(_s.tail) - _ride, back - 0.2)])
	out.append(["p%d" % Part.FRONT, Vector3(0, mid - 0.1, nose)])
	out.append(["p%d" % Part.REAR, Vector3(0, mid - 0.1, back)])
	var spec := Models.spec(model)
	for i in 4:
		var ax: Dictionary = spec.front if i < 2 else spec.rear
		out.append(["p%d" % (Part.WHEEL0 + i), Vector3(-_half if i % 2 == 0 else _half, float(ax.radius) - _ride, float(ax.position[2]))])
	var glass := (belt + float(_s.height) - _ride) * 0.5
	out.append(["g0", Vector3(0, belt + 0.1, float(_s.cowl[0]) + 0.1)])
	out.append(["g1", Vector3(0, belt + 0.1, float(_s.deck[0]) - 0.1)])
	for i in doors.size():
		out.append(["g%d" % (2 + i), Vector3(float(doors[i].side) * _half, glass - 0.1, (float(doors[i].z0) + float(doors[i].z1)) * 0.5)])
	for i in 2:
		out.append(["g%d" % (2 + doors.size() + i), Vector3(-_half if i == 0 else _half, glass - 0.1, (float(_s.doors[-1]) + float(_s.deck[0])) * 0.5)])
	var lamp := float(_s.hood[0]) - _ride - 0.08
	for i in 4:
		out.append(["l%d" % i, Vector3((-_half if i % 2 == 0 else _half) * 0.75, lamp if i < 2 else float(_s.tail) - _ride - 0.12, nose if i < 2 else back)])
	_anchors.list = out
	return out


## Which window a bullet that came in at `p` going `way` meets first, or -1. The hulls are blunt, the glass is where it is.
func pane_at(p: Vector3, way: Vector3) -> int:
	var belt := float(_s.belt) - _ride
	var top := float(_s.height) - _ride - 0.05
	for step in 24:
		var q := p + way * (step * 0.05)
		if q.y < belt or q.y > top:
			continue
		var v := (q.y - belt) / (top - belt)
		var front := lerpf(float(_s.cowl[0]), float(_s.roof[0]), v)
		var rear := lerpf(float(_s.deck[0]), float(_s.roof[1]), v)
		if q.z < front - 0.12 or q.z > rear + 0.12 or absf(q.x) > _half:
			continue
		if absf(way.z) > absf(way.x) * 1.2:
			if way.z > 0.0 and absf(q.z - front) < 0.12:
				return WIND
			if way.z < 0.0 and absf(q.z - rear) < 0.12:
				return BACK
		if absf(q.x) > _half * 0.72:
			var doors := Models.doors(model)
			for i in doors.size():
				if signf(q.x) == float(doors[i].side) and q.z > float(doors[i].z0) and q.z < float(doors[i].z1):
					return 2 + i
			if q.z > float(_s.doors[-1]):
				return 2 + doors.size() + (0 if q.x < 0.0 else 1)
	return -1
