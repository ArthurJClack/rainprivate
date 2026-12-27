extends "res://tools/tests/test_base.gd"
## The rooms behind the windows (docs/systems/windows.md): every one that is asked for has its pictures, and what the bake writes into a wall is what the shaders read.

const Windows := preload("res://src/render/window_rooms.gd")
const Plan := preload("res://src/interiors/plan.gd")
const MODES := ["homes", "floors", "rooms"]
const IN_SHADER := ["living", "living_small", "bedroom", "kitchen", "dining", "bathroom", "kids", "study"]      # by number in window_rooms.gdshaderinc


func _ready() -> void:
	var t: Dictionary = Windows.table()
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Windows.INDEX))
	var kits: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Windows.KITS))
	_pictures(t, index, kits)
	_programs(t, kits)
	_codes()
	done("WINDOWS")


func _pictures(t: Dictionary, index: Dictionary, kits: Dictionary) -> void:
	var wanted: Array = (t.rooms as Dictionary).keys()
	for k: String in kits.kinds:
		if kits.kinds[k].has("seen"):
			check(Windows.id_of("shop_" + k) == Windows.id_of("shop_" + String(kits.kinds[k].seen)), "%s shows the pictures of %s" % [k, kits.kinds[k].seen])
			continue
		wanted.append("shop_" + k)
	check(wanted.size() <= 127, "%d rooms fit into the 7 bits they have in a shop window" % wanted.size())
	for i in IN_SHADER.size():
		check(Windows.id_of(IN_SHADER[i]) == i, "%s is number %d, as the shader has it" % [IN_SHADER[i], i])
	var pictures := 0
	var taken := {}
	for id: String in wanted:
		check((index.sets as Dictionary).has(id), "%s has pictures" % id)
		if not index.sets.has(id):
			continue
		var at: Array = index.sets[id]
		var per: int = {"wide": 4, "narrow": 8, "shop": 16}.get(at[0], 0)       # to a layer
		check(per > 0 and int(at[2]) > 0 and (int(at[1]) + int(at[2]) - 1) / maxi(per, 1) < int(index.layers), "%s lies on the sheets" % id)
		pictures += int(at[2])
		for k in int(at[2]):
			for q in 16 / maxi(per, 1):
				var place := (int(at[1]) + k) * 16 / maxi(per, 1) + q
				check(not taken.has(place), "picture %d of %s has its place to itself" % [k, id])
				taken[place] = true
		if id.begins_with("shop_"):
			check(int(at[2]) == (kits.palettes as Array).size(), "%s in all %d colors" % [id, (kits.palettes as Array).size()])
	var glass := 0
	for s in int(index.sheets):
		var sheet := Image.new()
		if sheet.load_webp_from_buffer(FileAccess.get_file_as_bytes("%ssheet_%02d.webp" % [Windows.SOURCE, s])) != OK:
			check(false, "sheet %d can be read" % s)
			continue
		check(sheet.get_size() == Vector2i(Windows.W, Windows.H * 4) and sheet.detect_alpha() == Image.ALPHA_BLEND, "sheet %d has its size and its depth" % s)
		glass += 1
	note("%d rooms, %d pictures on %d sheets" % [wanted.size(), pictures, glass])


func _programs(t: Dictionary, kits: Dictionary) -> void:
	var rows: Dictionary = t.programs.rows
	check(rows.size() < Windows.ONE and rows.keys().find("hotel") == 11, "the programs are where the shader looks for them")
	for id: String in rows:
		var row: Dictionary = rows[id]
		check(row.mode in MODES, "%s: %s is a way to fill a house" % [id, row.mode])
		for k: String in ["odd", "floors", "small", "one", "two", "suite"]:
			for room: String in (row.get(k, []) if row.get(k, []) is Array else [row[k]]):
				check((t.rooms as Dictionary).has(room), "%s: there is a %s" % [id, room])
	for use: String in kits.over:          # what is over shops is really there: its windows have to know it
		for room: String in kits.over[use]:
			check((t.rooms as Dictionary).has(String((kits.rooms[room] as Dictionary).get("seen", room))), "the %s over a %s can be seen from outside" % [room, use])
	var names: Array = rows.keys()
	for q: Array in [["apartments", "", false, "homes"], ["apartments", "", true, "lofts"], ["hotel", "HARLAN INN", false, "hotel"], ["shop", "MERCY POINT HOSPITAL", false, "hospital"],
			["shop", "NAKATA CLINIC", false, "clinic"], ["offices", "TERN & VALE LEGAL", false, "law"], ["offices", "PILOT TRUST", false, "bank"], ["offices", "OKAFOR BUILDING", false, "offices"],
			["warehouse", "HALBERD FREIGHT", false, "warehouse"], ["bar", "LOW TIDE", false, "over_shops"]]:
		check(names[Windows.program(q[0], q[1], q[2])] == q[3], "%s %s has %s behind its windows (%s)" % [q[0], q[1], q[3], names[Windows.program(q[0], q[1], q[2])]])


## The numbers go through a 32 bit float with a style and a half on top, and come back out like in behind_window() and through().
func _codes() -> void:
	var bad := 0
	for style in 8:
		for program in Windows.ONE:
			for count: int in [1, 12, 127]:
				var x := _through_float(style + 0.5 + Windows.code(program, count))
				var inhabited := floorf(x / 8.0)
				bad += int(int(x - inhabited * 8.0) != style or int(inhabited) % 32 != program or int(inhabited) / 32 != count)
	check(bad == 0, "programs survive the way into the shader")
	bad = 0
	for set_ in 127:
		for from in range(-Windows.HALF, Windows.HALF):
			for n: int in [1, 5, 16]:
				var x := _through_float(7.5 + Windows.code_one(set_, from, n))
				var rest := int(floorf(x / 8.0)) / 32
				bad += int(x - floorf(x / 8.0) * 8.0 != 7.5 or int(floorf(x / 8.0)) % 32 != Windows.ONE or rest % 128 != set_ or (rest / 128) % 16 != from + Windows.HALF or rest / 2048 != n - 1)
	check(bad == 0, "so does a room that is really there")
	bad = 0
	for set_ in 127:
		for look in 8:
			for turned: bool in [false, true]:
				var what := int(_through_float(Windows.pane(set_, look, turned))) - 1
				bad += int(what % 128 != set_ or (what / 128) % 8 != look or (what / 1024 == 1) != turned)
	check(bad == 0, "and a shop window")


func _through_float(x: float) -> float:
	return PackedFloat32Array([x])[0]
