extends "res://tools/shots/rules.gd"
## Birds, up close and going up: build/shots/rules_birds*.png.   godot --path . res://tools/shots/birds.tscn

const Birds := preload("res://src/view/birds.gd")


func _pictures() -> Array:
	return [["birds", _s_birds], ["cycle", _s_cycle]]


func _s_birds() -> void:
	var birds: Birds = play.birds
	var p := _near_lane(110.0)
	var s := p.length * 0.5
	var at := _walkway(p, s, 6.0)
	await _set_up(_walkway(p, s - 16.0, 7.0))
	var out := (at - (p.at(s)[0] as Vector3)).normalized()
	for row: Array in [["pigeon", 9], ["gull", 4], ["crow", 3]]:
		birds.flocks.clear()
		birds._new = 99.0
		var f := birds.settle(row[0], birds._ground(play.world.from_world(at.x, at.y + 2.0, at.z), 5.0), row[1], false)
		_look(at + out * 2.6 + Vector3(0.6, 0.75, 0.4), at + Vector3.UP * 0.1)
		await get_tree().create_timer(2.5).timeout
		await _shot(row[0])
		_look(at + out * 5.0 + Vector3(0, 0.9, 0), at + Vector3.UP * 1.5)
		birds.flush(f, f.home + Vector3(1.0, 0, 0.4))
		await get_tree().create_timer(0.45).timeout
		Engine.time_scale = 0.01
		var up: Vector3 = f.birds[0].at
		var a: Array = play.world.to_world(up)
		_look(Vector3(a[0], a[1], a[2]) + out * 3.0 + Vector3(0.8, 0.9, 0), Vector3(a[0], a[1], a[2]))
		await _shot(row[0] + "_up")
		Engine.time_scale = 1.0


## Somebody on a bicycle, and a car going round them.
func _s_cycle() -> void:
	var p := _near_lane(110.0)
	await _set_up(_walkway(p, 60.0, 8.0))
	var r: Cars.Row = town.send_out("rainline", p, 34.0, 4.5, 0)
	r.trip.legs = 4.5
	var c: Cars.Row = town.send_out("marquess", p, 14.0, 8.0, 1)
	await _when(func() -> bool: return c.trip == null or r.trip == null or c.trip.s > r.trip.s - 1.5 and r.trip.s > 40.0, 14.0)
	Engine.time_scale = 0.01
	var way: Vector3 = p.at(r.trip.s)[1] if r.trip != null else Vector3.FORWARD
	var out := Vector3(-way.z, 0, way.x)
	_look(r.at + way * 5.0 + out * 2.4 + Vector3.UP * 1.3, r.at + Vector3.UP * 0.6)
	await _shot("cycle")
	_look(r.at - way * 5.5 + out * 0.6 + Vector3.UP * 1.8, r.at + way * 3.0 + Vector3.UP * 0.6)
	await _shot("cycle_back")
	Engine.time_scale = 1.0
