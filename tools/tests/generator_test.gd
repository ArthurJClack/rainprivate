extends "res://tools/tests/test_base.gd"
## The generator: nobody has a double next door, everybody has a voice and a life, and it doesn't take long.

const Gen := preload("res://src/pop/generator.gd")
const Folk := preload("res://src/pop/folk.gd")
const Days := preload("res://src/pop/days.gd")
const Talk := preload("res://src/pop/talk.gd")
const Walks := preload("res://src/pop/walks.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Graph := preload("res://src/roads/graph.gd")
const Baker := preload("res://src/bake/baker.gd")
const MANY := 8000
const BLOCK := 500                 # of them to a neighborhood


func _ready() -> void:
	Outfit.prepare()
	Gen.prepare()
	_data()
	_numbers()
	await _many()
	await _city()
	done("GENERATOR")


## Every row can be read, and every word points at something.
func _data() -> void:
	var bad: Array = []
	var t := Gen.row("tastes")
	for k: String in t:
		if k == "_schema":
			continue
		for p: String in t[k].likes:
			if not Outfit.pieces.has(p):
				bad.append([k, p])
		for c: String in t[k].colors:
			if not Outfit.colors.has(c):
				bad.append([k, c])
	for c: Dictionary in Gen.row("look").cars:
		if not preload("res://src/vehicles/models.gd").ids().has(c.model):
			bad.append(c.model)
	var m := Gen.row("mind")
	var r := Gen.row("regulars")
	for k: String in r:
		if k != "_schema" and not (m.hobbies.has(r[k].hobby) and m.quirks.has(r[k].quirk) and m.pets.has(r[k].pet) and (r[k].story as Array).size() >= 4 and (r[k].secret as Array).size() >= 1):
			bad.append(k)
	for h: String in m.hobbies:
		for f: String in m.hobbies[h].likes:
			if not Folk.table().fun.has(f):
				bad.append([h, f])
	check(bad.is_empty(), "the rows fit together (%s)" % [bad])
	check((Gen.row("voices").bases as Dictionary).size() == 40 and (Gen.row("look").builds as Array).size() == 8, "40 voices, 8 builds")


func _numbers() -> void:
	Gen.told.clear()
	check(str(Gen.body(77)) == str(Gen.body(77)) and str(Gen.voice(77)) == str(Gen.voice(77)) and Gen.story(77, "from") == Gen.story(77, "from"), "the same number, the same person")
	Gen.told[77] = Gen.bits_of(45, 0)
	var mind := str(Gen.mind(77))
	var voice := str(Gen.voice(77))
	var a := Gen.combo(_look(77, "street"))
	Gen.told[77] = Gen.bits_of(45, 1)
	check(Gen.combo(_look(77, "street")) != a and str(Gen.mind(77)) == mind and str(Gen.voice(77)) == voice, "changed on the outside, the same inside")
	var gray := [0, 0, 0]
	for s in 900:
		Gen.told[s] = Gen.bits_of([22, 45, 74][s % 3], 0)
		var w := String(Gen.body(s).hair_word)
		gray[s % 3] += int(w.contains("gray") or w.contains("white") or w == "no")
	check(gray[0] < 20 and gray[2] > 200, "hair goes gray, and goes (%s of 300 each)" % [gray])
	var grows := range(300).filter(func(s: int) -> bool: return float(Gen.body(s).shave) > 3.0 and float(Gen.body(s).shave) < 30.0)
	var b := Gen.body(grows[0])
	var days := range(40).map(func(d: int) -> float: return Gen.beard(b, d))
	check(days.min() == 0.0 and days.max() > 0.4, "a beard grows until it is shaved off (%s)" % [days.slice(0, 12)])
	check(Gen._swap("I have to go. You have too.", "have to", "gotta") == "I gotta go. You have too." and Gen._swap("your you", "you", "ya") == "your ya", "their own way of putting things, whole words only")
	Gen.told.clear()


func _look(s: int, kit: String) -> Dictionary:
	return Outfit.look(s, Outfit.dressed(s, kit))


## 8,000, on a thread, while the game goes on.
func _many() -> void:
	var out: Array = []
	var t0 := Time.get_ticks_msec()
	for i in MANY:
		Gen.told[500000 + i] = Gen.bits_of(18 + i * 7 % 66, 0)
	var kits := ["street", "street", "dock", "smart", "counter", "old", "student", "broke"]
	var combos: Array[String] = []
	combos.resize(MANY)
	var inside: Array[String] = []
	inside.resize(MANY)
	var job := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var s := 500000 + i
		combos[i] = Gen.combo(_look(s, kits[i % 8]))
		var m := Gen.mind(s)
		var v := Gen.voice(s)
		inside[i] = "%s %s %s %s|%s %s %s" % [m.hobby, m.quirk, m.fear, m.value, v.base, v.ways, v.tic], MANY)
	var frames := 0
	while not WorkerThreadPool.is_group_task_completed(job):
		frames += 1
		await get_tree().process_frame
	WorkerThreadPool.wait_for_group_task_completion(job)
	var twins := 0
	for d in MANY / BLOCK:
		var seen := {}
		for i in range(d * BLOCK, (d + 1) * BLOCK):
			while seen.has(combos[i]):
				twins += 1
				Gen.told[500000 + i] += 4
				combos[i] = Gen.combo(_look(500000 + i, kits[i % 8]))
			seen[combos[i]] = true
	var ms := Time.get_ticks_msec() - t0
	check(ms < 3000 and frames > 3, "8,000 people in %d ms, %d frames meanwhile" % [ms, frames])
	check(twins < 40, "hardly anybody had to be changed (%d)" % twins)
	var minds := {}
	for x in inside:
		minds[x] = true
	check(minds.size() > MANY * 0.95, "%d kinds of inside" % minds.size())
	out.clear()
	Gen.told.clear()


## The city as it is.
func _city() -> void:
	if not Baker.up_to_date("halloway"):
		check(Baker.new().run("halloway") == OK, "the city bakes")
	var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Baker.dir_of("halloway") + "/places.json"))
	var walks := Walks.new(Graph.from_data(places.roads), places.doors, places.seats, Walks.blocks_of(places))
	var t0 := Time.get_ticks_msec()
	var f := Folk.new(walks, 7)
	var ms := Time.get_ticks_msec() - t0
	note("%d people and %d visitors in %d ms" % [f.locals, f.all.size() - f.locals, ms])
	check(ms < 3000, "the city's people take %d ms" % ms)
	var seen := {}
	var twins := 0
	var near := 0
	for o in f.all.slice(0, f.locals):
		var d := walks.door(o.home)
		var key := "%d %d %s" % [floori(d.x / Folk.NEAR), floori(d.z / Folk.NEAR), f.combo(o)]
		twins += int(seen.has(key))
		seen[key] = true
		near += int(o.salt > 0)
	check(twins == 0, "nobody has a double in the neighborhood (%d, %d were changed for it)" % [twins, near])
	var days := Days.new(f)
	var lost := f.all.slice(0, f.locals).filter(func(o: Folk.One) -> bool: return o.home < 0 or days.plan(o, 3).size() < 2 or String(Gen.voice(o.n).base) == "" or o.mind.is_empty())
	check(lost.is_empty(), "everybody has a home, a day, a voice and a mind (%d don't)" % lost.size())
	var known := f.all.filter(func(o: Folk.One) -> bool: return o.regular != "")
	check(known.size() >= 12, "%d of those everybody knows live here: %s" % [known.size(), known.slice(0, 4).map(func(o: Folk.One) -> String: return "%s, %s" % [o.name, o.title])])
	var g := Folk.new(walks, 7)
	check(range(f.all.size()).all(func(i: int) -> bool: return f.all[i].salt == g.all[i].salt and f.all[i].regular == g.all[i].regular and f.all[i].name == g.all[i].name), "again the same")
	var h := Folk.new(walks, 7, {known[0].slot: 1})
	check(h.all.all(func(o: Folk.One) -> bool: return o.regular != known[0].regular) and range(1, known.size()).all(func(i: int) -> bool: return h.all[known[i].slot].regular == known[i].regular), "once they are dead nobody else becomes them")
	# What they tell.
	var talk := Talk.new(f)
	var one: Folk.One = known[0]
	var told := range(12).map(func(_i: int) -> String: return talk.life_of(one, 0.0))
	var story: Array = Gen.row("regulars")[one.regular].story
	check(story.all(func(s: String) -> bool: return told.has(s)), "their story, a line at a time")
	check(not told.has(Gen.row("regulars")[one.regular].secret[0]) and range(12).any(func(_i: int) -> bool: return talk.life_of(one, 0.8) == Gen.row("regulars")[one.regular].secret[0]), "the secret is for friends")
	var lines := {}
	var most := 0                      # the same thing twice in an afternoon
	for i in 400:
		if i % 40 == 0:
			most = maxi(most, 40 - lines.size() if i > 0 else 0)
			lines.clear()
		var o := f.all[i * 5 % f.locals]
		var s := talk.small_talk(o, -1, {}, 0.0)
		check(not s.contains("{") and s != "", "a line with a hole in it: %s" % s) if s.contains("{") or s == "" else null
		lines[s] = true
	check(most <= 8, "40 chats in a row: at most %d heard before" % most)
	for o: Folk.One in [f.all[3], f.all[40], f.all[401]]:
		note("%s, %d, %s, %s: %s / %s / %s" % [o.name, o.age, o.title, o.mind, talk.small_talk(o, -1, {}, 0.0), talk.life_of(o, 0.0), talk.life_of(o, 0.0)])
	var rich := f.all.filter(func(o: Folk.One) -> bool: return o.car != "" and o.pay > 1400)
	check(rich.all(func(o: Folk.One) -> bool: return not o.car in ["plover", "wren"]), "a car they can pay for")
	await get_tree().process_frame
