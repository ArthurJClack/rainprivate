extends "res://src/vehicles/car/car.gd"
## Something with wheels and no engine. Tires, springs and brakes are the car's; here is what it has instead of a driver: a
## jack to stand on while nothing pulls it. src/vehicles/towing/towing.gd hangs it on a ball and works its brakes.

const Spec := preload("res://src/vehicles/towing/spec.gd")
var row: Dictionary
var jack: CollisionShape3D


func setup_row(p_row: Dictionary, rng_seed: int = 1) -> void:
	row = p_row
	setup(Spec.build(row), rng_seed)
	drivetrain.no_start = true
	drivetrain.running = false
	drivetrain.omega_e = 0.0
	fuel_l = fuel_tank
	_hull()
	stand(true)


## Down when it is on its own.
func stand(down: bool) -> void:
	jack.set_deferred(&"disabled", not down)


## Where the cup is that goes over the ball, its own space.
func cup() -> Vector3:
	return cup_of(row)


static func cup_of(p_row: Dictionary) -> Vector3:
	var c: Array = p_row.trailer.coupler
	return Vector3(0, float(c[1]) - float(p_row.shape.ride), float(c[0]))


func _hull() -> void:
	for cs: Node in get_children():
		if cs is CollisionShape3D:
			remove_child(cs)
			cs.free()
	set_meta(&"guards", [])            # the bars were among them: hull.gd
	var t: Dictionary = row.trailer
	var ride := float(row.shape.ride)
	var wide := float(row.shape.width)
	var z0 := float(t.box[0])
	var z1 := float(t.box[1])
	var floor_ := float(t.box[2]) - ride
	var wall := float(t.box[3])
	var cup_at := cup()
	var made: Array = []
	var add := func(size: Vector3, at: Vector3, what: String) -> CollisionShape3D:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		cs.shape = box
		cs.position = at
		add_child(cs)
		made.append(what)
		return cs
	var long := z1 - z0
	add.call(Vector3(wide * (0.8 if not row.shape.has("cradle") else 0.5), 0.14, long * 0.96), Vector3(0, floor_ - 0.07, (z0 + z1) * 0.5), "sheet_metal")
	if row.shape.has("cargo"):
		add.call(Vector3(wide * 0.86, wall, long), Vector3(0, floor_ + wall * 0.5, (z0 + z1) * 0.5), "sheet_metal")
	elif wall > 0.0:
		for k: float in [-1.0, 1.0]:
			add.call(Vector3(0.06, wall, long), Vector3(k * wide * 0.4, floor_ + wall * 0.5, (z0 + z1) * 0.5), "sheet_metal")
		add.call(Vector3(wide * 0.8, wall, 0.06), Vector3(0, floor_ + wall * 0.5, z0), "sheet_metal")
	# The drawbar stops short of the car, so it can fold as far as its body lets it.
	var from := cup_at.z + 0.35
	add.call(Vector3(0.24, 0.12, z0 - from), Vector3(0, cup_at.y - 0.02, (z0 + from) * 0.5), "sheet_metal")
	jack = add.call(Vector3(0.16, cup_at.y + ride - 0.02, 0.16), Vector3(0, (cup_at.y - ride + 0.02) * 0.5, cup_at.z + 0.45), "sheet_metal")
	set_meta(&"shapes", made)
