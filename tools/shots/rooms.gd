extends Node3D
## One room of every kind in data/interiors/kits.json, straight from the plan, without a city around it: build/shots/room_*.png.
##   godot --path . res://tools/shots/rooms.tscn -- [kind ...]      (bar@3 = with other dice, home#bath@3 = its bath up close)
## A name from `rooms` there (attic, boiler@2 ...) is the first, third ... of them in the city, seen from its door.

const Plan := preload("res://src/interiors/plan.gd")
const View := preload("res://src/view/interior_view.gd")
const Kit := preload("res://src/render/kit_models.gd")
const Materials := preload("res://src/view/materials.gd")
const Textures := preload("res://src/render/texture_sets.gd")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Materials.prepare()
	Plan.prepare()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.52, 0.55)
	env.environment.ambient_light_energy = 0.35
	add_child(env)
	var cam := Camera3D.new()
	cam.fov = 78.0
	add_child(cam)
	var want := OS.get_cmdline_user_args()
	var kinds: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(Plan.KITS)) as Dictionary).kinds
	var first := true
	for name_: String in kinds if want.is_empty() else want:
		var kind := name_.get_slice("@", 0).get_slice("#", 0)
		var near := name_.get_slice("@", 0).get_slice("#", 1) if name_.contains("#") else ""
		var there := [] if kinds.has(kind) else _in_town(kind, int(name_.get_slice("@", 1)) if name_.contains("@") else 0)
		if there.is_empty() and not kinds.has(kind):
			print("none: ", name_)
			continue
		var kit: Dictionary = kinds.get(kind, {})
		var home := kind == "home"
		var row: Dictionary = there[0] if not there.is_empty() else Plan.make({"seed": hash(name_), "use": kit.use[0], "name": kit.words[0] if kit.has("words") else "", "w": 8.4 if home else 10.5, "deep": 11.0, "h": 3.0 if home else 3.4, "door": 2.2, "tier": 1, "id": "kit"})
		var room := Node3D.new()
		room.add_child(View._mesh(View._surfaces((row.boxes as Array).filter(func(b: Array) -> bool: return b.size() < 6))))
		room.add_child(View._mesh(View._surfaces(View._unmodeled(row.lamps))))
		for lamp: Node3D in View.fixtures(row.lamps):
			room.add_child(lamp)
		if not there.is_empty():       # that floor instead of the one with the front door
			var part: Dictionary = there[1]
			row = {"boxes": part.boxes, "lights": part.lights, "tone": part.tone, "models": part.models, "colors": row.colors, "lamps": []}
			room.add_child(View._mesh(View._surfaces((row.boxes as Array).filter(func(b: Array) -> bool: return b.size() < 6))))
		var colors := {}
		for c: String in row.colors:
			colors[c] = Color(row.colors[c][0], row.colors[c][1], row.colors[c][2])
		for m: Array in row.models:
			var piece := Kit.node(m[4], m[0], int(m[1]), colors)
			piece.transform = Transform3D(Basis(Vector3.UP, float(m[3])).scaled(Vector3.ONE * float(m[5])), Vector3(m[2][0], m[2][1], m[2][2]))
			room.add_child(piece)
		for p: Array in row.lights:
			var l := OmniLight3D.new()
			l.position = Vector3(p[0], p[1], p[2])
			l.omni_range = 9.0
			l.light_energy = 1.5 if row.has("dim") else 2.4
			l.light_color = Color(row.tone[0], row.tone[1], row.tone[2]) * (Color(1.0, 0.9, 0.78) if row.has("dim") else Color.WHITE)
			room.add_child(l)
		add_child(room)
		if not there.is_empty():
			cam.look_at_from_position(there[2], there[3])
		else:
			cam.look_at_from_position(Vector3(3.4 if home else 4.3, 2.0, -0.4), Vector3(-1.2, 1.1, -5.5 if not home else -3.2))
		for m: Array in row.models:
			if m[0] == near:
				var to := Basis(Vector3.UP, float(m[3]))
				var at := Vector3(m[2][0], 1.0, m[2][2])
				cam.look_at_from_position(at + to * Vector3(0.35, 0.6, 1.75), at + to * Vector3(0.0, 0.05, 0.0))
				break
		for k in 60 if first else 8:
			Textures.poll()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/room_%s.png" % name_.replace("@", "_").replace("#", "_"))
		first = false
		room.queue_free()
	Game.quit()


## The k-th room of that kind in the city: [the plan, the floor it is on, where its door is, what one looks at].
func _in_town(what: String, k: int) -> Array:
	var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://baked/halloway/places.json"))
	var n := 0
	for q: Dictionary in places.rooms:
		if q.kind != "plan" or not Plan.has_more(q.of.use):
			continue
		var row := Plan.make(q.of)
		for part: Dictionary in row.more:
			if what in ["passage", "passage_low"]:       # from one end of it to the other
				if (what == "passage_low") != (part.at[2] < 0.0) or not part.has("rooms") or part.rooms.is_empty():
					continue
				n += 1
				if n <= k:
					continue
				var x0 := INF
				var x1 := -INF
				var back := 0.0
				for c: Array in part.rooms:
					x0 = minf(x0, float(c[1][0]))
					x1 = maxf(x1, float(c[1][1]))
					back = minf(back, minf(float(c[1][2]), float(c[1][3])))
				var y := float(part.at[2]) + 1.6
				return [row, part, Vector3(x1 - 0.4, y, back - 0.5), Vector3(x0 + 0.5, y - 0.6, back - 1.7)]
			for c: Array in part.get("rooms", []):
				if c[0] != what:
					continue
				n += 1
				if n <= k:
					continue
				var r: Array = c[1]
				var mid := Vector3((float(r[0]) + float(r[1])) * 0.5, float(part.at[2]) + 1.0, (float(r[2]) + float(r[3])) * 0.5)
				var at := Vector3(float(r[0]) + 0.35, mid.y + 0.95, float(r[3]) + 0.35)
				for d: Array in row.doors:
					var p := Vector3(d[1], at.y, d[2])
					if d.size() > 4 and absf(float(d[4]) - float(part.at[2])) < 0.1 and p.x > float(r[0]) - 0.3 and p.x < float(r[1]) + 0.3 and p.z < float(r[2]) + 0.3 and p.z > float(r[3]) - 0.3:
						at = Vector3(clampf(p.x, float(r[0]) + 0.35, float(r[1]) - 0.35), at.y, clampf(p.z, float(r[3]) + 0.35, float(r[2]) - 0.35))
						break
				return [row, part, at, mid]
	return []
