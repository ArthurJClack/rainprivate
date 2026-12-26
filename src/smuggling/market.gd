extends RefCounted
## What smuggled goods go for, neighborhood by neighborhood, and why that moves: how far they came, what people there like, how
## much was sold there lately, what the police took, and what is going on in town (`news`). Data: data/economy/market.json.
## The host has the numbers (`Game.state.smuggling.market`); everybody else gets the finished table, `pack` and `unpack`, so all
## see the same price. src/smuggling/runs.gd owns this and says when something was sold.

const Loads := preload("res://src/smuggling/loads.gd")
const TABLE := "res://data/economy/market.json"
const HOUR := 3600.0
const STEP := 0.02                 # one part of a byte in the message

static var table: Dictionary = {}

var from: Dictionary = {}          # good -> where it comes from, Vector2 (x, z)
var where: Dictionary = {}         # region -> the middle of its buyers, Vector2
var now: Dictionary = {}           # region -> {good: what it goes for, 1 = the pay in goods.json}, on every machine
var costs: Dictionary = {}         # good -> what a supplier's price is at, 1 = usual, the same
var news: Array = []               # [{row, goods, at (region or ""), till}, ...], the same
var dice: RandomNumberGenerator
var _state: Dictionary = {}        # host: {glut: {region: {good: 0 ..}}, rare: {good: 0 ..}, news, was, next}


static func prepare() -> Dictionary:
	if table.is_empty():
		table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return table


## Host, or nobody's (a test): the numbers live in `state`.
func open(state: Dictionary, p_dice: RandomNumberGenerator) -> void:
	_state = state
	dice = p_dice
	_state.get_or_add("glut", {})
	_state.get_or_add("rare", {})
	_state.get_or_add("was", Clock.game_s)
	_state.get_or_add("next", Clock.game_s)
	news = _state.get_or_add("news", [])
	for n: Dictionary in news.duplicate():      # a row or a neighborhood that isn't there any more
		if int(n.row) >= (table.news.rows as Array).size() or not from.has(n.goods) or String(n.at) != "" and not where.has(n.at):
			news.erase(n)
	reckon()


# ------------------------------------------------------------------------------------------------------------- what it is made of
## What it goes for there on a day when nothing is going on.
func usual(region: String, good: String) -> float:
	var km := (where[region] as Vector2).distance_to(from[good]) / 1000.0
	var taste := float((table.regions[region].taste as Dictionary).get(good, 1.0))
	return taste * (1.0 + minf(km, 1.0) * float(table.near) + maxf(km - 1.0, 0.0) * float(table.far))


## -1 .. 1, slowly, and the same for whoever asks: it follows from the time.
static func drift(region: String, good: String, game_s: float) -> float:
	var t := game_s / (float(table.wave) * HOUR) + float(hash(good + region) % 97) / 97.0
	var i := floorf(t)
	var key := region + " " + good + " %d"
	var a := float(hash(key % int(i)) % 2001) / 1000.0 - 1.0
	var b := float(hash(key % int(i + 1.0)) % 2001) / 1000.0 - 1.0
	return lerpf(a, b, smoothstep(0.0, 1.0, t - i))


## Host: every price again, for this moment.
func reckon() -> void:
	for r: String in where:
		var row: Dictionary = now.get_or_add(r, {})
		var glut: Dictionary = _state.glut.get(r, {})
		for g: String in from:
			var f := usual(r, g) * (1.0 + drift(r, g, Clock.game_s) * float(table.drift)) * (1.0 - minf(float(glut.get(g, 0.0)), 0.7)) * (1.0 + float(_state.rare.get(g, 0.0)))
			for n: Dictionary in news:
				if n.goods == g and (String(n.at) == "" or n.at == r):
					f *= float(table.news.rows[int(n.row)].by)
			row[g] = snappedf(clampf(f, float(table.least), float(table.most)), STEP)
	for g: String in from:
		var c := 1.0 + float(_state.rare.get(g, 0.0)) * 0.5
		for n: Dictionary in news:
			if n.goods == g:
				c *= float((table.news.rows[int(n.row)] as Dictionary).get("cost", 1.0))
		costs[g] = snappedf(c, STEP)


# --------------------------------------------------------------------------------------------------------------- any machine
## $ for one good case there, right now.
func price(region: String, good: String) -> int:
	return roundi(float(Loads.rows[good].pay) * float((now.get(region, {}) as Dictionary).get(good, 1.0)))


## Next to a usual day: 0.3 = 30 % more.
func swing(region: String, good: String) -> float:
	return float((now.get(region, {}) as Dictionary).get(good, 1.0)) / usual(region, good) - 1.0


## Who pays most: [region, $].
func best(good: String) -> Array:
	var out := ["", 0]
	for r: String in where:
		if price(r, good) > int(out[1]):
			out = [r, price(r, good)]
	return out


## $ a supplier wants for one case from somebody they trust that much.
func cost(good: String, level: int) -> int:
	return roundi(float(Loads.rows[good].pay) * float(table.share) * float(costs.get(good, 1.0)) * (1.0 - float(table.off) * level))


static func name_of(region: String) -> String:
	return String((table.regions.get(region, {}) as Dictionary).get("name", "town"))


static func words(n: Dictionary) -> String:
	return String(table.news.rows[int(n.row)].text).format({"at": name_of(String(n.at))})


# -------------------------------------------------------------------------------------------------------------- what moves it
## Host: a case changed hands there. The next one is worth a little less.
func sold(region: String, good: String) -> void:
	if not where.has(region) or not from.has(good):
		return
	var glut: Dictionary = (_state.glut as Dictionary).get_or_add(region, {})
	glut[good] = float(glut.get(good, 0.0)) + float(table.glut) / float(Loads.rows[good].job[1])
	reckon()


## Host: the police have one more.
func seized(good: String) -> void:
	if from.has(good):
		_state.rare[good] = minf(float(_state.rare.get(good, 0.0)) + float(table.bust), 0.7)


## Host: time went by. True: something new is going on.
func step() -> bool:
	var h := maxf(Clock.game_s - float(_state.was), 0.0) / HOUR
	_state.was = Clock.game_s
	for r: String in _state.glut:
		_fade(_state.glut[r], pow(0.5, h / float(table.half)))
	_fade(_state.rare, pow(0.5, h / float(table.rest)))
	for i in range(news.size() - 1, -1, -1):
		if Clock.game_s > float(news[i].till):
			news.remove_at(i)
	var new := false
	if news.size() < int(table.news.at_once) and Clock.game_s > float(_state.next):
		new = happen()
		_state.next = Clock.game_s + dice.randf_range(float(table.news.gap[0]), float(table.news.gap[1])) * HOUR
	reckon()
	return new


static func _fade(d: Dictionary, by: float) -> void:
	for g: String in d.keys():
		d[g] = float(d[g]) * by
		if float(d[g]) < 0.005:
			d.erase(g)


## Something that can happen here and isn't going on already.
func happen() -> bool:
	var able: Array = []
	for i in (table.news.rows as Array).size():
		var row: Dictionary = table.news.rows[i]
		var goods := (row.goods as Array).filter(func(g: String) -> bool: return from.has(g) and not news.any(func(n: Dictionary) -> bool: return n.goods == g))
		var at := (row.where as Array).filter(func(r: String) -> bool: return where.has(r))
		if goods.is_empty() or at.is_empty() and not (row.where as Array).is_empty() or int(_state.get("last", -1)) == i:
			continue
		able.append([i, goods, at])
	if able.is_empty():
		return false
	var x: Array = able[dice.randi() % able.size()]
	var hours: Array = table.news.hours
	_state.last = x[0]
	news.append({"row": x[0], "goods": x[1][dice.randi() % (x[1] as Array).size()], "at": x[2][dice.randi() % (x[2] as Array).size()] if not (x[2] as Array).is_empty() else "",
		"from": Clock.game_s, "till": Clock.game_s + dice.randf_range(float(hours[0]), float(hours[1])) * HOUR})
	return true


# --------------------------------------------------------------------------------------------------------------- the message
## A byte a price, in the order of the tables, and what is going on.
func pack() -> Array:
	var b := PackedByteArray()
	for r: String in where:
		for g: String in from:
			b.append(clampi(roundi(float(now[r][g]) / STEP), 0, 255))
	for g: String in from:
		b.append(clampi(roundi(float(costs[g]) / STEP), 0, 255))
	return [b, news.map(func(n: Dictionary) -> Array: return [int(n.row), n.goods, n.at, float(n.till)])]


func unpack(x: Array) -> void:
	var b: PackedByteArray = x[0]
	if b.size() != (where.size() + 1) * from.size():
		return
	var i := 0
	for r: String in where:
		var row: Dictionary = now.get_or_add(r, {})
		for g: String in from:
			row[g] = b[i] * STEP
			i += 1
	for g: String in from:
		costs[g] = b[i] * STEP
		i += 1
	news = (x[1] as Array).map(func(n: Array) -> Dictionary: return {"row": n[0], "goods": n[1], "at": n[2], "till": n[3]})
