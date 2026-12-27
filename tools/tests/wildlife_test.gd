extends "res://tools/tests/traffic_rules_test.gd"
## Animals (src/view/wildlife.gd) and dogs out of models (src/view/dog_mesh.gd). `-- only <part>`.

const Wildlife := preload("res://src/view/wildlife.gd")
const DogMesh := preload("res://src/view/dog_mesh.gd")
const Kit := preload("res://src/render/kit_models.gd")

var wild: Wildlife


func _name_() -> String:
	return "WILDLIFE"


func _parts() -> Array:
	return [["models", _models], ["about", _about], ["people", _people], ["noise", _noise], ["dogs", _dogs]]


func _clear() -> void:
	wild = play.wildlife
	wild._new = 9999.0
	for a: Wildlife.Animal in wild.all.duplicate():
		wild._forget(a)


## n of them somewhere near `at`, world.
func _some(kind: String, at: Vector3, n: int) -> Array[Wildlife.Animal]:
	_clear()
	await _when(func() -> bool: return wild._read(kind), 10.0)
	for k in 60:
		var here := wild.place(kind, play.world.from_world(at.x + cos(k * 2.4) * k * 0.06, at.y, at.z + sin(k * 2.4) * k * 0.06))
		if here != Vector3.INF:
			return wild.settle(kind, here, n)
	return []


func _models() -> void:
	wild = play.wildlife
	var none: Array = []
	for kind: String in wild._rows:
		var row: Dictionary = wild._rows[kind]
		for id: String in ([row.one] if row.has("one") else [kind] + (row.poses as Dictionary).keys()):
			if Kit.count("animals", id) == 0:
				none.append(id)
	check(none.is_empty(), "a model for all of them %s" % [none])


func _about() -> void:
	me.put(AT)
	await _wait(0.5)
	var got := await _some("cat", AT + Vector3(6, 0, 0), 1)
	check(got.size() == 1, "a cat on the walk")
	if got.is_empty():
		return
	var a := got[0]
	a.row = a.row.duplicate()
	a.row.stay = [0.3, 0.6]
	a.left = 0.1
	var from := a.at
	var far := [0.0]
	await _until(func() -> bool:
		far[0] = maxf(far[0], a.at.distance_to(from))
		return false, 9.0)
	check(float(far[0]) > 0.6 and wild._ground(a.at + Vector3.UP * 0.4, 0.8) != Vector3.INF, "it walks about, %.1f m, on the ground" % float(far[0]))
	check(Cost.avg(&"wildlife") < 0.35, "at %.3f ms a frame" % Cost.avg(&"wildlife"))


func _people() -> void:
	me.put(AT)
	await _wait(0.5)
	var got := await _some("raccoon", AT + Vector3(7, 0, 0), 2)
	await _wait(1.0)
	check(not got.is_empty() and got.all(func(a: Wildlife.Animal) -> bool: return a.s != Wildlife.S.FLEE), "raccoons don't mind somebody 7 m off")
	if got.is_empty():
		return
	var at: Vector3 = got[0].at
	var w: PackedFloat64Array = play.world.to_world(at)
	me.put(Vector3(w[0] + 1.6, w[1] + 0.2, w[2]))
	check(await _when(func() -> bool: return got[0].s == Wildlife.S.FLEE, 3.0), "right beside them they run")
	check(await _when(func() -> bool: return got[0] not in wild.all or got[0].at.distance_to(at) > 5.0, 6.0), "and are off")


func _noise() -> void:
	me.put(AT)
	await _wait(0.5)
	var got := await _some("cat", AT + Vector3(9, 0, 0), 1)
	play.combat.shot.emit(1, "harbor_9", AT, PackedVector3Array([Vector3.UP]), false)
	check(not got.is_empty() and got[0].s == Wildlife.S.FLEE, "a shot, and the cat is gone")


func _dogs() -> void:
	check(Kit.count("animals", "dog") == DogMesh.KINDS.size() * DogMesh.COATS, "three coats for each of %d kinds" % DogMesh.KINDS.size())
	var odd: Array = []
	for i in DogMesh.KINDS.size():
		var kind: Dictionary = DogMesh.KINDS[i]
		var legs: Array = []
		var d := DogMesh.build(kind, Color.WHITE, Color.BLACK, false, legs, i)
		for path: String in ["Body", "Head", "Head/Tongue", "Tail"]:
			if not d.has_node(path):
				odd.append("%s has no %s" % [kind.name, path])
		for k in legs.size():
			DogMesh.bend(legs[k], 0.4, 0.3)
			var hip: Node3D = legs[k]
			DogMesh.bend(hip, 0.0, 0.0)
			var low: Node3D = hip.get_node(^"Low")
			var paw: Node3D = low.get_node(^"Paw")
			var y := hip.position.y + low.position.y + paw.position.y + Kit.box("animals", "dog_fore_paw" if k < 2 else "dog_hind_paw", i * DogMesh.COATS).position.y
			if absf(y) > 0.02:
				odd.append("%s: a paw %.3f m off the ground" % [kind.name, y])
		if legs.size() != 4:
			odd.append("%s has %d legs" % [kind.name, legs.size()])
		d.free()
	check(odd.is_empty(), "they stand on four paws, with a head and a tail that move %s" % [odd])
