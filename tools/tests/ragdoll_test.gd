extends "res://tools/tests/test_base.gd"
## 100 scripted hits on people standing, running, crouching and lying, on a floor, on stairs, against a wall and at an
## edge: nobody comes apart, sinks or flies, everyone comes to rest, and two screens agree on where they lie.
## With a window and `-- shots` it also takes pictures of a few of them (build/shots/fall_*.png).

const Person := preload("res://src/view/person.gd")
const Ragdoll := preload("res://src/view/ragdoll.gd")
const Body := preload("res://src/actors/body.gd")
const DT := 1.0 / 60.0

var ground: Node3D
var shots := false


func _ready() -> void:
	shots = OS.get_cmdline_user_args().has("shots")
	ground = Node3D.new()
	add_child(ground)
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	for i in 10:
		_box(Vector3(20, 0.09 + i * 0.18 - 1.0, -i * 0.3), Vector3(4, 2.0, 0.3))      # stairs up toward -z
	_box(Vector3(-20, 1.5, -1.0), Vector3(8, 3, 0.4))                                   # a wall ahead
	_box(Vector3(0, 1.0, 25), Vector3(6, 2.0, 6))                                       # a loading dock
	_run.call_deferred()


func _box(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = size
	b.position = at
	b.add_child(c)
	if shots:
		var m := MeshInstance3D.new()
		m.mesh = BoxMesh.new()
		(m.mesh as BoxMesh).size = size
		var s := StandardMaterial3D.new()
		s.albedo_color = Color(0.45, 0.46, 0.44)
		m.material_override = s
		b.add_child(m)
	ground.add_child(b)


static func _look(at: Vector3, yaw: float, vel: Vector3, mode: int, stance: int = 0, way: float = 0.0) -> Dictionary:
	return {"at": at, "yaw": yaw, "look_yaw": yaw, "pitch": 0.0, "vel": vel, "mode": mode, "stance": stance, "aiming": false, "high": false, "stun": false, "gesture": 0, "way": way}


func _floor(at: Vector3) -> float:
	var hit := ground.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 5.0, 1))
	return (hit.position as Vector3).y if not hit.is_empty() else 0.0


## What body.gd does to someone lying: slides, falls, stops at walls.
func _slide(at: Vector3, v: Vector3) -> Array:
	var flat := Vector3(v.x, 0, v.z)
	if flat.length() > 0.01:
		var hit := ground.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.UP * 0.5 + flat.normalized() * (0.35 + flat.length() * DT), 1))
		if not hit.is_empty():
			flat = Vector3.ZERO
	if _floor(at + flat * DT) > at.y + 0.12:
		flat = Vector3.ZERO
	at += flat * DT
	var y := _floor(at)
	if at.y > y + 0.02:
		v.y -= 16.0 * DT
		at.y = maxf(at.y + v.y * DT, y)
	else:
		at.y = y
		v.y = 0.0
		flat = flat.move_toward(Vector3.ZERO, 7.5 * DT)
	return [at, Vector3(flat.x, v.y, flat.z)]


func _run() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var places := [Vector3(0, 0, 0), Vector3(20, 0.81, -0.9), Vector3(-20, 0, -0.2), Vector3(0, 2, 22.6), Vector3(5, 0, 5)]
	var worst := 0.0
	var deepest := 0.0
	var fastest := 0.0
	var apart := 0.0
	var restless := 0
	var longest := 0.0
	var spent := 0
	var settled := 0.0
	var steps := 0
	var odd: Dictionary = {}
	for n in 100:
		var at: Vector3 = places[n % 5]
		var yaw := r.randf() * TAU
		var speed: float = [0.0, 3.2, 7.0][n % 3]
		var vel := Basis(Vector3.UP, yaw) * Vector3(0, 0, -speed)
		var stance := 1 if n % 7 == 0 else 0
		var zone := n % 7
		var dir := Vector3.FORWARD.rotated(Vector3.UP, r.randf() * TAU)
		var two: Array = [Person.new(), Person.new()]
		for k in 2:
			var p: Person = two[k]
			ground.add_child(p)
			p.dress(Person.outfit(n))
			for i in 10 + k * 5:                   # the other screen is a few frames off in their step
				p.pose(DT, _look(at, yaw, vel, Body.Mode.GROUND, stance))
			p.flinch(dir, r.randf_range(0.4, 1.8), zone, n % 2 == 0)
		var v := vel + dir * 1.5
		var was: PackedVector3Array = []
		var t := 0.0
		while t < 9.0:
			for k in 2:
				var p: Person = two[k]
				# 100 ms behind on the other screen would only shift it; a few cm of noise is what's left.
				var t0 := Time.get_ticks_usec()
				p.pose(DT, _look(at + Vector3(0.05, 0, 0.03) * k, yaw, v, Body.Mode.DOWN, 2))
				spent += Time.get_ticks_usec() - t0
				steps += 1
			var d: Ragdoll = (two[0] as Person).doll
			var s := d.strain()
			worst = maxf(worst, s)
			if s > 0.7 and not odd.has(n):
				odd[n] = "strain %.2f at %.2f, %.2f from the root" % [s, t, (d.p[0] - at).length()]
			for i in Ragdoll.COUNT:
				if was.size() == Ragdoll.COUNT:
					fastest = maxf(fastest, was[i].distance_to(d.p[i]) / DT)
			was = d.p.duplicate()
			var moved := _slide(at, v)
			at = moved[0]
			v = moved[1]
			t += DT
			if d.asleep and (two[1] as Person).doll.asleep and t > 1.0:
				break
		longest = maxf(longest, t)
		var a: Ragdoll = (two[0] as Person).doll
		var b: Ragdoll = (two[1] as Person).doll
		if not a.asleep or not b.asleep:
			restless += 1
			var m := ""
			for i in Ragdoll.COUNT:
				m += " %.3f" % (a.p[i].distance_to(a._was[i]) / DT)
			print(n, " leash ", (a.p[0] - at).length(), m)
		settled = maxf(settled, a.strain())
		apart = maxf(apart, a.p[0].distance_to(b.p[0]))
		for i in Ragdoll.COUNT:
			var under := _floor(a.p[i]) - a.p[i].y
			if under > deepest:
				deepest = under
				if under > 0.05:
					odd[n] = "point %d is %.2f under" % [i, under]
		var up := 0
		for i in Ragdoll.COUNT:
			if a.p[i].y - _floor(a.p[i]) > 1.0:
				up += 1
		if up > 3 and n % 5 != 2 and n % 5 != 3:
			odd[n] = "still stands"
		# And up again: the head ends where a standing head is.
		var p: Person = two[0]
		for i in 90:
			p.pose(DT, _look(at, yaw, Vector3.ZERO, Body.Mode.RISE if i < 69 else Body.Mode.GROUND, 0, minf(i / 69.0, 1.0)))
		var head: Vector3 = p._at[Person.B.HEAD]
		if head.y < 1.45 or absf(p.rotation.y - wrapf(yaw, -PI, PI)) > 0.02 and absf(absf(p.rotation.y - wrapf(yaw, -PI, PI)) - TAU) > 0.02:
			odd[n] = "stands up to %.2f, turned %.2f" % [head.y, p.rotation.y - yaw]
		if n % 20 == 0:                        # it lies there, and the street under it comes later
			var late: Person = Person.new()
			ground.add_child(late)
			late.dress(Person.outfit(n))
			for i in 420:
				late.pose(DT, _look(Vector3(0, -40.0, 60), 0.0, Vector3.ZERO, Body.Mode.DOWN, 2))
				if i == 60:
					for j in Ragdoll.COUNT:
						late.doll.p[j].y -= 5.0
						late.doll._was[j].y -= 5.0
					late.doll.asleep = n % 40 == 0
			if absf(late.doll.p[0].y + 40.0) > 1.3:
				odd[n] = "lies %.1f m under the street" % (-40.0 - late.doll.p[0].y)
			late.queue_free()
		for k in 2:
			(two[k] as Person).queue_free()
	note("%d us per body per frame, longest until still %.1f s, fastest point %.1f m/s" % [spent / maxi(steps, 1), longest, fastest])
	note("odd: %s" % odd)
	check(worst < 0.7, "nothing comes apart (%.0f%% off for a moment; what is drawn keeps its length)" % (worst * 100.0))
	check(settled < 0.15, "bones have their length once it lies (%.1f%% off)" % (settled * 100.0))
	check(deepest < 0.08, "nobody sinks into the ground (%.3f m)" % deepest)
	check(fastest < 25.0, "nothing is flung (%.1f m/s)" % fastest)
	check(apart < 0.5, "two screens agree on where they lie (%.2f m)" % apart)
	check(restless == 0, "everyone comes to rest (%d didn't)" % restless)
	check(odd.is_empty(), "nothing odd (%d)" % odd.size())
	if shots:
		await _pictures()
	done("RAGDOLL")


func _pictures() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var cam := Camera3D.new()
	add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.5, 0.55, 0.6)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.55)
	add_child(env)
	# name: [place, yaw, speed, zone, push way, the moments, s after the hit; more than 100 = that much of the way up]
	var set_ := {"front": [Vector3(0, 0, 0), 0.0, 0.0, 1, Vector3.BACK], "run": [Vector3(0, 0, 0), 0.0, 7.0, 5, Vector3.FORWARD], "stairs": [Vector3(20, 1.35, -1.8), PI, 3.0, 1, Vector3.BACK], "wall": [Vector3(-20, 0, -0.3), PI, 0.0, 1, Vector3.FORWARD], "back": [Vector3(0, 0, 0), 0.0, 0.0, 1, Vector3.FORWARD]}
	for name_: String in set_:
		var d: Array = set_[name_]
		var row: Array[Node] = []
		var p := Person.new()
		ground.add_child(p)
		p.dress(Person.outfit(7))
		var at: Vector3 = d[0]
		var v := Basis(Vector3.UP, float(d[1])) * Vector3(0, 0, -float(d[2]))
		var frames: Array[Image] = []
		cam.position = at + Vector3(3.4, 1.7, 0.4)
		for i in 20:
			p.pose(DT, _look(at, d[1], v, Body.Mode.GROUND))
		p.flinch(d[4], 1.2, d[3])
		v += (d[4] as Vector3) * 1.6
		for i in 260:
			if i < 5:
				p.pose(DT, _look(at, d[1], v, Body.Mode.GROUND))
			elif i < 170:
				p.pose(DT, _look(at, d[1], v, Body.Mode.DOWN, 2))
				var m := _slide(at, v)
				at = m[0]
				v = m[1]
			else:
				p.pose(DT, _look(at, d[1], Vector3.ZERO, Body.Mode.RISE if i < 240 else Body.Mode.GROUND, 0, minf((i - 170) / 69.0, 1.0)))
			if i in [4, 18, 32, 50, 160, 185, 203, 220]:
				cam.position = at + Vector3(3.4, 1.7, 0.4)
				cam.look_at(at + Vector3.UP * 0.7)
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				frames.append(get_viewport().get_texture().get_image())
		var w := frames[0].get_width()
		var h := frames[0].get_height()
		var sheet := Image.create(w / 2 * 4, h, false, frames[0].get_format())
		for i in frames.size():
			var f := frames[i]
			f.resize(w / 2, h / 2)
			sheet.blit_rect(f, Rect2i(0, 0, w / 2, h / 2), Vector2i(w / 2 * (i % 4), h / 2 * (i / 4)))
		sheet.save_png("res://build/shots/fall_%s.png" % name_)
		p.queue_free()
