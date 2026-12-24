extends "res://tools/tests/test_base.gd"
## The car simulation against the game it came from. First the compiled core against the scripts, number by number. Then
## all 12 cars drive the same 32 seconds that were written down in Shitbox Rally (tools/cars/dump.gd.txt): flat out, brakes,
## bends, a handbrake slide, a hard stop. Every car has a flat pad of its own, all at the same time.

const Car := preload("res://src/vehicles/car/car.gd")
const Native := preload("res://src/vehicles/car/native/native.gd")
const Under := preload("res://src/world/underfoot.gd")

var drives: Dictionary
var cars: Array = []
var tick := -1                    # the cars written down had already fallen for one tick at 0
var off: Dictionary = {}
var spent := PackedFloat32Array()
var _t0 := 0


func _ready() -> void:
	Under.wetness = 0.0
	Under.pools = 0.0
	check(Native.available(), "the compiled core loads and agrees with the scripts: " + Native.status())
	note(Native.status())
	drives = JSON.parse_string(FileAccess.get_file_as_string("res://tools/tests/data/car_drives.json"))
	drives.erase("_schema")
	var only := OS.get_environment("CAR")
	for id: String in drives:
		if only != "" and id != only:
			continue
		# A physics space of its own each: they all start at zero, like the ones they are compared with.
		var room := SubViewport.new()
		room.own_world_3d = true
		add_child(room)
		var pad := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4000, 2, 4000)
		cs.shape = box
		cs.position.y = -1
		pad.add_child(cs)
		pad.set_meta(&"surface", "tarmac")
		room.add_child(pad)
		var c := Car.new()
		c.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/car_specs/%s.json" % id)))
		c.bare = true
		c.damage = null
		room.add_child(c)
		c.set_physics_process(false)
		c.global_position = Vector3(0, 0.75, 0)
		cars.append([id, c])
		off[id] = Vector3.ZERO


func _physics_process(dt: float) -> void:
	var t := tick / 60.0
	_t0 = Time.get_ticks_usec()
	for e: Array in cars:
		var c: Car = e[1]
		if tick >= 0 and tick % 30 == 0:
			_compare(e[0], c, tick / 30)
		c.throttle_input = 1.0 if t >= 1.0 and t < 13.0 else (0.35 if t >= 15.0 and t < 19.0 else (0.5 if t >= 19.0 and t < 23.0 else (0.6 if t >= 24.0 and t < 27.0 else 0.0)))
		c.brake_input = 1.0 if t < 1.0 or t >= 27.0 else (0.45 if t >= 13.0 and t < 15.0 else 0.0)
		c.steer_input = 0.0 if t < 15.0 or t >= 27.0 else (0.12 if t < 19.0 else (-0.2 if t < 23.0 else (-0.35 if t < 24.0 else 0.1)))
		c.handbrake_input = 1.0 if t >= 23.0 and t < 24.0 else 0.0
		if c.throttle_input > 0.0 and c.drivetrain.gear == 0 and not c.drivetrain.is_shifting():
			c.drivetrain.shift_to(1, c.speed)
		c.drivetrain.update_auto(c.throttle_input, absf(c.speed) / maxf(c.wheels[2].radius, 0.1))
		c.step(dt)
	spent.append((Time.get_ticks_usec() - _t0) / 1000.0 / cars.size())
	tick += 1
	if tick >= 32 * 60:
		set_physics_process(false)
		_finish()


func _compare(id: String, c: Car, row: int) -> void:
	var r: Array = drives[id][row]
	var p := c.global_position
	var from := Vector3(float(r[0]), float(r[1]), float(r[2]))
	var o: Vector3 = off[id]
	o.x = maxf(o.x, p.distance_to(from))
	o.y = maxf(o.y, absf(c.speed - float(r[3])))
	if OS.get_environment("CAR") != "":
		print("%4.1f  at %s | %s  v %.2f %.2f  rpm %.0f %.0f  gear %d %d  load %.0f %.0f / %.0f %.0f  yaw %.1f %.1f" % [row * 0.5, p, from, c.speed, r[3], c.rpm(), r[4], c.drivetrain.gear, r[5], c.wheels[0].load, r[6], c.wheels[3].load, r[7], rad_to_deg(c.rotation.y), r[8]])
	if row <= 38:
		o.z = o.x                      # through the brakes and the first bend, before the tail lets go
	off[id] = o


func _finish() -> void:
	for id: String in off:
		var o: Vector3 = off[id]
		note("%-12s %.3f m off at 19 s, %.3f m at the end, %.3f m/s" % [id, o.z, o.x, o.y])
		# 400 m of tire slip: a last digit that rounds the other way grows, most of all in a slide.
		check(o.z < 0.3 and o.x < 2.5 and o.y < 0.5, "%s drives as it did: %.2f m at 19 s, %.2f m at the end, %.2f m/s off" % [id, o.z, o.x, o.y])
	spent.sort()
	note("%.3f ms a car a tick, p95 %.3f" % [spent[spent.size() / 2], p95(spent)])
	check(spent[spent.size() / 2] < 0.8, "a car costs under 0.8 ms a tick")
	done("CAR DRIVE")
