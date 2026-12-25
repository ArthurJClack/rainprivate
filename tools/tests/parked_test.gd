extends "res://tools/tests/test_base.gd"
## A car nobody sits in stays where it is: every one, given a shove, on the flat and on a hill.

const Car := preload("res://src/vehicles/car/car.gd")
const Models := preload("res://src/vehicles/models.gd")

func _ready() -> void:
	await _shoved(0.0)
	await _shoved(0.09)
	done("PARKED")


func _shoved(hill: float) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(4000, 1, 4000)
	c.shape = s
	c.position.y = -0.5
	b.add_child(c)
	add_child(b)
	b.rotation.x = hill
	var x := -180.0
	var cars := {}
	for id: String in Models.ids():
		for v: float in [2.0, -2.0]:
			var k: Car = Car.new()
			k.setup(Models.spec(id), 1)
			k.fit_box(id)
			add_child(k)
			x += 8.0
			k.put(Transform3D(Basis(Vector3.RIGHT, hill), Vector3(x, 0.8, 0)))
			k.engine_off()
			k.park()
			cars["%s %.0f" % [id, v]] = [k, v]
	for i in 90:
		await get_tree().physics_frame
	for n: String in cars:
		cars[n][0].wake()
		cars[n][0].linear_velocity = Vector3(0, 0, cars[n][1])
	for i in 600:
		await get_tree().physics_frame
	for n: String in cars:
		var k: Car = cars[n][0]
		if k.linear_velocity.length() > 0.05 or absf(k.position.z) > 12.0:
			check(false, "%s rolls off: %.1f m, %.2f m/s, wheels %s" % [n, k.position.z, k.linear_velocity.z, k.wheels.map(func(w: Object) -> float: return snappedf(w.omega, 0.1))])
		k.queue_free()
	check(cars.size() > 30, "%d cars shoved on a slope of %.2f" % [cars.size(), hill])
	b.queue_free()
	await get_tree().physics_frame
