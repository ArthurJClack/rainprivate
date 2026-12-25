extends "res://tools/tests/towing_test.gd"
## Every car drives off, stops and waits at a red light: nothing may rock or creep.

func _ready() -> void:
	Under.wetness = 0.0
	Under.pools = 0.0
	Models.prepare()
	var ids: Array = Models.ids()
	for id: String in ids:
		_left += 1
		_one(id)
	while _left > 0:
		await get_tree().physics_frame
	done("STILL")


func _one(id: String) -> void:
	var c := _car(_pad(), id, 0.0)
	c.driven = true
	c.throttle_input = 0.5
	c.steer_input = 0.1
	await _steps([c], 3.0)
	c.throttle_input = 0.0
	c.steer_input = 0.0
	c.brake_input = 0.7
	await _steps([c], 6.0)
	var w := [0.0, 0.0, 0.0]
	await _steps([c], 2.0, func(_n: int) -> void:
		var l := c.global_transform.basis.inverse() * c.angular_velocity
		w[0] = maxf(w[0], absf(l.z))
		w[1] = maxf(w[1], absf(l.x))
		w[2] = maxf(w[2], c.linear_velocity.length()))
	check(float(w[0]) < 0.01 and float(w[1]) < 0.01 and float(w[2]) < 0.02, "%s stands still (rocks at %.3f, %.3f rad/s, moves at %.3f m/s)" % [id, w[0], w[1], w[2]])
	_left -= 1
