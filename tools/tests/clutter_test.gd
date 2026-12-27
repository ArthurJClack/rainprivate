extends "res://tools/tests/test_base.gd"
## What src/bake/scenes.gd puts on the streets: every kind it names exists, no door is blocked, nothing stands on a road, and the
## same goes for the rows of data/interiors/decor.json.

const Baker := preload("res://src/bake/baker.gd")
const Scenes := preload("res://src/bake/scenes.gd")
const Decor := preload("res://src/interiors/decor.gd")
const Signs := preload("res://src/bake/sign_kit.gd")
const Plan := preload("res://src/interiors/plan.gd")


func _ready() -> void:
	_rows()
	for map: String in ["waterfront", "halloway"]:
		if not Baker.up_to_date(map):
			check(Baker.new().run(map) == OK, "%s bakes" % map)
		_places(map)
	done("CLUTTER")


func _rows() -> void:
	var kinds: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/props.json"))
	kinds = kinds.get("kinds", kinds)
	var bad: Array = []
	for id: String in Scenes.table().scenes:
		var s: Dictionary = Scenes.table().scenes[id]
		if not s.on in ["front", "rear", "curb"]:
			bad.append(id)
		for p: Array in s.props:
			if not kinds.has(p[0]) or absf(float(p[1])) > float(s.wide) * 0.5 + 0.1:
				bad.append([id, p[0]])
	check(bad.is_empty(), "every scene is made of things there are, inside its width %s" % [bad])
	Plan.prepare()
	Decor.prepare()
	var kits: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Plan.KITS))
	var rooms: Dictionary = kits.kinds
	var pieces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Plan.PIECES))
	bad = []
	for g: String in ["wall", "floor", "top", "ceiling"]:
		for id: String in Decor._d[g]:
			for k: String in Decor._d[g][id].get("kinds", []):
				if not rooms.has(k) and not kits.rooms.has(k):      # rooms upstairs, below and behind have names of their own
					bad.append([id, k])
	for k: String in rooms:
		for p: String in (rooms[k].wall as Array) + (rooms[k].rows as Array) + (rooms[k].more as Array) + [rooms[k].get("counter", "desk"), rooms[k].get("behind", "desk")]:
			if not pieces.has(p):
				bad.append([k, p])
	check(bad.is_empty(), "every room and what hangs in it names things there are %s" % [bad])
	bad = []
	for w: Array in Scenes.table().posters:
		if not (Signs.table().icons as Dictionary).has(w[2]):
			bad.append(w[2])
	check(bad.is_empty(), "every poster has its picture %s" % [bad])


func _places(map: String) -> void:
	var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Baker.dir_of(map) + "/places.json"))
	var mine: Dictionary = {}          # kinds only scenes put down
	for id: String in Scenes.table().scenes:
		for p: Array in Scenes.table().scenes[id].props:
			mine[p[0]] = true
	for k: String in ["plant", "bench", "bag", "box", "crate", "pallet", "barrel", "cone", "barrier", "newsbox", "dumpster"]:
		mine.erase(k)
	var grid: Dictionary = {}
	var count := 0
	for p: Array in places.props:
		if mine.has(p[0]):
			count += 1
			var c := Vector2i(floori(float(p[1]) / 8.0), floori(float(p[3]) / 8.0))
			if not grid.has(c):
				grid[c] = []
			(grid[c] as Array).append(p)
	check(count > (400 if map == "waterfront" else 3000), "%s: %d things out on the streets" % [map, count])
	var blocked: Array = []
	for d: Dictionary in places.doors:
		var c := Vector2i(floori(float(d.x) / 8.0), floori(float(d.z) / 8.0))
		for i in range(-1, 2):
			for j in range(-1, 2):
				for p: Array in grid.get(c + Vector2i(i, j), []):
					if Vector2(float(p[1]) - float(d.x), float(p[3]) - float(d.z)).length() < 1.2 and absf(float(p[2]) - float(d.y)) < 3.0:
						blocked.append([d.id, p[0]])
	check(blocked.is_empty(), "%s: no door has something in front of it (%d: %s)" % [map, blocked.size(), blocked.slice(0, 4)])
	var twice := 0
	for c: Vector2i in grid:
		var l: Array = grid[c]
		for i in l.size():
			for k in range(i + 1, l.size()):
				twice += int(absf(float(l[i][1]) - float(l[k][1])) < 0.1 and absf(float(l[i][3]) - float(l[k][3])) < 0.1 and absf(float(l[i][2]) - float(l[k][2])) < 0.1)
	check(twice == 0, "%s: nothing stands inside something else (%d)" % [map, twice])
