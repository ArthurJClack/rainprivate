extends RefCounted
## One spill: squares of half a meter with so many ml on them, running downhill, pooling, drying, burning. Whole numbers only,
## and everything goes in the same order, so two machines that get the same drops at the same steps have the same puddle.
## What the ground is like comes from `ground`; src/world/liquids.gd has the world, the network and what fire does.
##
## A level is in ml, too: a millimeter over one square is 250 ml.

const SIDE := 0.5                  # m
const PER_MM := 250                # ml
const MOST := 420                  # squares
const DRIES := 25                  # steps between two rounds of drying
const LEAST := 24                  # ml that still burns
const NONE := -1000000
const NEXT := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

var id := 0
var kind := ""
var row: Dictionary
var step := 0
var ground := Callable()           # (from: Vector2i, to: Vector2i, mm at from) -> [mm, soft: bool], mm NONE: a wall. from == to: the first one
var index: Dictionary = {}         # square -> number
var squares: Array[Vector2i] = []
var high := PackedInt32Array()     # mm
var ml := PackedInt32Array()
var soft := PackedByteArray()
var fire := PackedInt32Array()     # 0 no, else the step it caught
var burnt := PackedByteArray()
var beside: Array[PackedInt32Array] = []       # numbers of the four next to it: -1 not looked yet, -2 a wall
var busy: Dictionary = {}          # numbers of what still runs
var lit: Dictionary = {}           # numbers of what burns
var changed := 0                   # goes up with every change one can see
var film := 0
var _flow := 0


func _init(p_id: int, p_kind: String, p_row: Dictionary) -> void:
	id = p_id
	kind = p_kind
	row = p_row
	film = roundi(float(row.film) * PER_MM)
	_flow = int(row.flow)


static func square(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / SIDE), floori(z / SIDE))


## Something runs onto this square. y: m, about where the ground is.
func drop(c: Vector2i, y: float, amount: int) -> void:
	var i := int(index.get(c, -1))
	if i < 0:
		var g: Array = ground.call(c, c, roundi(y * 1000.0))
		if int(g[0]) == NONE:
			return
		i = _add(c, int(g[0]), bool(g[1]))
		if i < 0:
			i = squares.size() - 1
	ml[i] += amount
	busy[i] = true
	changed += 1


func _add(c: Vector2i, h: int, is_soft: bool) -> int:
	if squares.size() >= MOST:
		return -1
	var i := squares.size()
	index[c] = i
	squares.append(c)
	high.append(h)
	ml.append(0)
	soft.append(int(is_soft))
	fire.append(0)
	burnt.append(0)
	beside.append(PackedInt32Array([-1, -1, -1, -1]))
	return i


func _next_to(i: int, k: int) -> int:
	var n := beside[i][k]
	if n != -1:
		return n
	var c := squares[i] + (NEXT[k] as Vector2i)
	n = int(index.get(c, -1))
	var g: Array = ground.call(squares[i], c, high[i])
	if int(g[0]) == NONE:
		n = -2
	elif n < 0:
		n = _add(c, int(g[0]), bool(g[1]))
		if n < 0:
			return -2                  # full: ask again
	beside[i][k] = n
	return n


## 0.2 s.
func go() -> void:
	step += 1
	if not busy.is_empty():
		var now := busy.keys()
		busy = {}
		for i: int in now:
			_run(i)
		changed += 1
	if not lit.is_empty():
		_burn()
	if step % DRIES == 0:
		_dry()


func _run(i: int) -> void:
	var free := ml[i] - film
	if free <= 0:
		return
	var level := high[i] * PER_MM + ml[i]
	var to := [0, 0, 0, 0]
	var less := [0, 0, 0, 0]
	var sum := 0
	for k in 4:
		var n := _next_to(i, k)
		to[k] = n
		if n >= 0:
			less[k] = maxi(level - high[n] * PER_MM - ml[n], 0)
			sum += int(less[k])
	if sum <= 8:
		return
	var gone := 0
	for k in 4:
		if int(less[k]) <= 0:
			continue
		var n := int(to[k])
		var share := mini(free * int(less[k]) / sum, int(less[k]) * _flow / 100)
		if share <= 0:
			continue
		ml[n] += share
		gone += share
		busy[n] = true
	if gone > 0:
		ml[i] -= gone
		busy[i] = true


func _dry() -> void:
	var some := false
	var air := int(row.dry)
	var earth := int(row.soak)
	for i in ml.size():
		if ml[i] > 0 and fire[i] == 0:
			var out := air + (earth if soft[i] else 0)
			if out > 0:
				ml[i] = maxi(ml[i] - out, 0)
				some = true
	if some:
		changed += 1


# ------------------------------------------------------------------------------------------------------------------- fire
func burns() -> bool:
	return int(row.burn) > 0


func can_light(i: int) -> bool:
	return burns() and fire[i] == 0 and ml[i] >= LEAST


func light(i: int) -> void:
	if can_light(i):
		fire[i] = maxi(step, 1)
		lit[i] = true
		changed += 1


func put_out(i: int) -> void:
	if fire[i] != 0:
		fire[i] = 0
		lit.erase(i)
		changed += 1


func _burn() -> void:
	var eats := int(row.burn)
	var flash := int(row.flash)
	for i: int in lit.keys():
		ml[i] = maxi(ml[i] - eats, 0)
		burnt[i] = 1
		if step - fire[i] == flash:
			for k in 4:
				var n := beside[i][k]
				if n < 0 and n != -2:
					n = int(index.get(squares[i] + (NEXT[k] as Vector2i), -1))
				if n >= 0:
					light(n)
		elif (step - fire[i]) % 10 == 0:       # some of it may have run there since
			for k in 4:
				var n := beside[i][k]
				if n >= 0:
					light(n)
		if ml[i] == 0:
			put_out(i)
	changed += 1


# ------------------------------------------------------------------------------------------------------------- comparing
func total() -> int:
	var sum := 0
	for m in ml:
		sum += m
	return sum


func dry() -> bool:
	return busy.is_empty() and lit.is_empty() and total() == 0


## Two that agree have the same one.
func mark() -> int:
	return hash([ml, fire])


func pack() -> Dictionary:
	var flat := PackedInt32Array()
	for c in squares:
		flat.append(c.x)
		flat.append(c.y)
	return {"id": id, "kind": kind, "step": step, "squares": flat, "high": high, "ml": ml, "soft": soft, "fire": fire, "burnt": burnt, "busy": PackedInt32Array(busy.keys())}


func unpack(d: Dictionary) -> void:
	step = int(d.step)
	index = {}
	squares = []
	beside = []
	var flat: PackedInt32Array = d.squares
	for i in flat.size() / 2:
		var c := Vector2i(flat[i * 2], flat[i * 2 + 1])
		index[c] = i
		squares.append(c)
		beside.append(PackedInt32Array([-1, -1, -1, -1]))
	high = d.high
	ml = d.ml
	soft = d.soft
	fire = d.fire
	burnt = d.burnt
	busy = {}
	for i: int in (d.busy as PackedInt32Array):
		busy[i] = true
	lit = {}
	for i in fire.size():
		if fire[i] != 0:
			lit[i] = true
	changed += 1
