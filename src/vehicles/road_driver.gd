extends RefCounted
## Drives a car along a route: looks ahead along the lane, steers at that point, and brakes for the bends it can see.

const Graph := preload("res://src/roads/graph.gd")
const Origin := preload("res://src/world/origin.gd")
const Car := preload("res://src/vehicles/proving_car.gd")
const CORNER := 4.2                # m/s2 it takes bends at
const SLOW := 3.8                  # m/s2 it plans to brake at

var graph: Graph
var route := PackedInt32Array()
var top := 40.0                    # m/s
var done := false
var s := 0.0                       # m along the route
var length := 0.0
var off := 0.0                     # m from the lane's middle
var _starts := PackedFloat32Array()
var _at := 0                       # which lane of the route
var _limit := PackedFloat32Array() # the bends' speed every 10 m


func _init(g: Graph, lanes: PackedInt32Array, top_speed: float) -> void:
	graph = g
	route = lanes
	top = top_speed
	for l: int in route:
		_starts.append(length)
		length += float(graph.edges[int(graph.lanes[l].edge)].length)
	var n := int(length / 10.0) + 1
	for i in n:
		var a := point(i * 10.0 - 12.0)
		var b := point(i * 10.0)
		var c := point(i * 10.0 + 12.0)
		var turn := Vector2(b.x - a.x, b.z - a.z).angle_to(Vector2(c.x - b.x, c.z - b.z))
		_limit.append(minf(sqrt(CORNER / maxf(absf(turn) / 12.0, 0.0001)), top))
	# Backwards, so every spot knows about the braking it takes for the next one.
	for i in range(n - 2, -1, -1):
		_limit[i] = minf(_limit[i], sqrt(_limit[i + 1] * _limit[i + 1] + 2.0 * SLOW * 10.0))


## A world position on the route.
func point(at: float) -> Vector3:
	var d := clampf(at, 0.0, length - 0.01)
	var i := clampi(_starts.bsearch(d, false) - 1, 0, route.size() - 1)
	return graph.lane_point(route[i], d - _starts[i])[0]


func drive(car: Car, world: Origin) -> void:
	var w := world.to_world(car.global_position)
	var here := Vector3(w[0], w[1], w[2])
	# The closest spot near where we were last time.
	var best := INF
	var found := s
	for k in range(-2, 9):
		var d := here.distance_squared_to(point(s + k))
		if d < best:
			best = d
			found = s + k
	s = found
	var p := point(s)
	off = Vector2(here.x - p.x, here.z - p.z).length()
	if s >= length - 25.0:
		done = true
		car.throttle = 0.0
		car.brake = 1.0
		return
	var v := car.speed()
	var aim := point(s + 5.0 + maxf(v, 0.0) * 0.45)
	var local := car.global_basis.inverse() * (aim - here)
	# Pure pursuit: the arc through the aim point, for a 2.6 m wheelbase.
	var bend := 2.0 * local.x / maxf(local.x * local.x + local.z * local.z, 1.0)
	car.steer = clampf(atan(bend * 2.6 * (1.0 + v * v * 0.0006)) / Car.LOCK, -1.0, 1.0)
	var want := _limit[clampi(int((s + v * 0.3) / 10.0), 0, _limit.size() - 1)]
	car.throttle = clampf((want - v) * 0.5, 0.0, 1.0)
	car.brake = clampf((v - want - 0.5) * 0.35, 0.0, 1.0)
