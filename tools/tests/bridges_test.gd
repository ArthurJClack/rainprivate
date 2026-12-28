extends "res://tools/tests/test_base.gd"
## The bridges to the port (docs/systems/city.md): a deck to drive on while they are down, a bell and arms before they move,
## nobody lifted who is still on them, cars that wait, and the same tilt from the same tick.

const Days := preload("res://src/pop/days.gd")
const Bridges := preload("res://src/world/drawbridge.gd")
const Cmd := preload("res://src/actors/cmd.gd")

var play: Node


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	get_tree().current_scene = null
	Game.to_play("halloway")
	Clock.game_s = 9.0 * Days.DAY + 14.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.players.read_input = func() -> Cmd: return Cmd.new()
	var all: Array = play.bridges.spans
	check(all.size() == 2, "two of them (%d)" % all.size())
	var s: Bridges.Span = all[0]
	s.next = 9999.0
	all[1].next = 9999.0
	check(absf(s.a.distance_to(s.mid) - 16.0) < 0.6 and absf(s.b.distance_to(s.mid) - 16.0) < 0.6, "16 m each way")
	var me: Variant = play.players.mine()
	me.put(s.mid + s.dir() * 5.0 + Vector3.UP * 0.5)
	await _until(func() -> bool: return Streamer.idle(), 40.0)
	await _wait(3.0)
	check(absf(me.at().y - s.mid.y) < 0.8, "one stands on it (%.2f m off)" % (me.at().y - s.mid.y))
	check(_gap(s) < 0.06, "flush with the road (%.3f m)" % _gap(s))

	# Somebody came here from far away, and the origin of everything moved on the way.
	play.world.recenter(Vector3(1300.0, 0.0, 900.0), 10.0)
	await _wait(0.3)
	var view: Node3D = null
	for n: Node in play.world.get_children():
		if n.get_script() == preload("res://src/view/drawbridge_view.gd"):
			view = n
	check(view != null and view._looks[0].leaves[0].global_position.distance_to(s.leaves[0].global_position) < 0.1, "what one sees is what one drives on")

	play.bridges.open(0)
	await _wait(1.0)
	var shut: Dictionary = play.town.traffic.shut
	check(s.shut() and shut.size() >= 2, "the lanes are closed (%d)" % shut.size())
	var ok := true
	for p: RefCounted in shut:
		var q: Vector3 = p.at(float(shut[p]))[0]
		ok = ok and absf(Vector2(q.x - s.mid.x, q.z - s.mid.z).length() - Bridges.GATE - 2.5) < 2.0
	check(ok, "before the arms")
	await _wait(17.0)
	check(s.state == Bridges.Is.WARNS and s.tilt == 0.0 and s.arms == 1.0, "arms down, and it waits for us")
	me.put(s.mid - s.dir() * 40.0 + Vector3.UP * 0.5)
	await _until(func() -> bool: return s.state == Bridges.Is.UP, 6.0)
	check(s.state == Bridges.Is.UP, "then it goes up")
	await _wait(Bridges.LIFT_FOR + 1.0)
	check(absf(s.tilt - Bridges.STEEP) < 0.01, "all the way")
	var top := Bridges.place(s, 0) * Vector3(0, 0, -16.0)
	check(top.y - s.mid.y > 13.0, "the tip is %.0f m above the road" % (top.y - s.mid.y))
	check(absf(top.x - s.mid.x) + absf(top.z - s.mid.z) > 8.0, "and out of the ship's way")
	check(play.town.traffic.trips.all(func(t: RefCounted) -> bool: return not Bridges.on(s, t.at)), "no car on it")
	await _until(func() -> bool: return s.state == Bridges.Is.DOWN, 90.0)
	check(s.state == Bridges.Is.DOWN and s.tilt == 0.0 and _gap(s) < 0.06, "and down again")
	var left: Array = shut.keys().filter(func(p: RefCounted) -> bool: return s.mid.distance_to(p.at(float(shut[p]))[0]) < 60.0)      # the car ferry shuts its own
	check(left.is_empty(), "the lanes are open")
	done("BRIDGES")


## m between a half's hinge end and the road there, at worst.
func _gap(s: Bridges.Span) -> float:
	var worst := 0.0
	for k in 2:
		var xf := Bridges.place(s, k)
		var tip := xf * Vector3(0, 0, -s.a.distance_to(s.mid))
		worst = maxf(worst, absf(tip.y - s.mid.y))
	return worst


func _until(ok: Callable, s: float) -> void:
	var t0 := Clock.tick_count
	while not bool(ok.call()) and (Clock.tick_count - t0) * Clock.DT < s:
		await get_tree().physics_frame


func _wait(s: float) -> void:
	var t0 := Clock.tick_count
	while (Clock.tick_count - t0) * Clock.DT < s:
		await get_tree().physics_frame
