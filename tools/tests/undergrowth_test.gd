extends "res://tools/tests/traffic_rules_test.gd"
## What grows on bare ground near the eye (src/view/undergrowth.gd). `-- only <part>`.

const Undergrowth := preload("res://src/view/undergrowth.gd")
const Underfoot := preload("res://src/world/underfoot.gd")

const HILL := Vector3(440.0, 44.0, 100.0)      # the slope over the town

var green: Undergrowth


func _name_() -> String:
	return "UNDERGROWTH"


func _parts() -> Array:
	return [["shapes", _shapes], ["grows", _grows], ["same", _same], ["leaves", _leaves]]


func _wake() -> void:
	green = play.undergrowth
	if not green.awake:
		green.wake()


func _shapes() -> void:
	_wake()
	var bad: Array = []
	for k in green.kinds:
		var box := k.many.mesh.get_aabb()
		if k.many.mesh.get_surface_count() != 1 or box.position.y < -0.4 or box.end.y < 0.05 or box.size.length() > 6.0:
			bad.append([k.id, box])
	check(green.kinds.size() >= 12 and bad.is_empty(), "%d kinds, every one with a mesh that stands on the ground %s" % [green.kinds.size(), bad])


## Somewhere green.
func _field() -> Vector3:
	for k in 400:
		var a := k * 2.4
		var at := HILL + Vector3(cos(a), 0.0, sin(a)) * k * 0.3
		var from: Vector3 = play.world.from_world(at.x, 160.0, at.z)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 200.0, 1)
		var hit: Dictionary = play.world.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and (hit.collider as Object).has_meta(&"grid") and Underfoot.surface(hit.collider, hit.shape, hit.face_index, hit.position) in ["grass", "forest_floor", "dirt"]:
			return hit.position
	return Vector3.INF


func _all() -> Dictionary:
	var out: Dictionary = {}
	for t: Undergrowth.Tile in green.tiles.values():
		for which: int in t.grown:
			for xf: Transform3D in t.grown[which]:
				out[xf.origin.snapped(Vector3.ONE * 0.01)] = which
	return out


func _fill(eye: Vector3) -> void:
	for k in 4000:
		green.update(eye)
		if green._todo.is_empty():
			return


func _grows() -> void:
	_wake()
	me.put(HILL)
	await _when(func() -> bool: return _field() != Vector3.INF, 20.0)
	var eye := _field()
	check(eye != Vector3.INF, "there is grass somewhere")
	if eye == Vector3.INF:
		return
	_fill(eye + Vector3.UP * 1.7)
	var all := _all()
	check(all.size() > 60, "%d plants round there" % all.size())
	var off := 0
	for at: Vector3 in all:
		var here: Vector3 = play.world.from_world(at.x, at.y, at.z)
		var q := PhysicsRayQueryParameters3D.create(here + Vector3.UP * 0.6, here + Vector3.DOWN * 0.6, 1)
		if play.world.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			off += 1
	check(off * 50 < all.size() + 50, "they stand on the ground, not in the air (%d don't)" % off)
	var over: Array = []
	for k in green.kinds:
		if k.used - k.free.size() >= k.many.instance_count:
			over.append(k.id)
	check(over.is_empty(), "there is room for all of them %s" % [over])


func _same() -> void:
	_wake()
	me.put(HILL)
	await _when(func() -> bool: return _field() != Vector3.INF, 20.0)
	var eye := _field()
	await _when(func() -> bool: return Streamer.idle(), 20.0)
	await _wait(1.0)
	_fill(eye + Vector3(900.0, 0.0, 0.0))      # what grew while its ground was still coming stands a little differently at the seams
	_fill(eye + Vector3.UP * 1.7)
	var before := _all()
	_fill(eye + Vector3(900.0, 0.0, 0.0))
	_fill(eye + Vector3.UP * 1.7)
	var after := _all()
	var lost := 0
	for at: Vector3 in before:
		if after.get(at, -1) != before[at]:
			lost += 1
	check(before.size() > 60 and lost == 0, "coming back, every plant is where it was (%d of %d are not)" % [lost, before.size()])


func _leaves() -> void:
	_wake()
	me.put(HILL)
	await _when(func() -> bool: return _field() != Vector3.INF, 20.0)
	_fill(_field() + Vector3.UP * 1.7)
	green.update(Vector3(90000.0, 0.0, 90000.0))
	var left := 0
	for k in green.kinds:
		left += k.used - k.free.size()
	check(left == 0, "far away nothing of it is kept (%d)" % left)
