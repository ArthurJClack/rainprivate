extends Node
## What a session was like, for whoever wants to know why it was dull: a line per thing that happened, into a file on this
## machine and nowhere else. Only with the setting game/telemetry on; otherwise nobody makes one of these and it costs
## nothing. tools/telemetry.py adds the files up.
##
## A line: {"t": s played, "what": ..., "x", "z": where we were, ...}. Names of players and what they say are never in it.

const Players := preload("res://src/actors/players.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const DIR := "user://telemetry"
const QUICK := 2.0                 # s: a menu shut this fast was opened by mistake or not understood
const WALK := 15.0                 # s between two dots of the trail

var path := ""
var lines := 0
var _play: Node
var _f: FileAccess
var _t0 := 0.0
var _chase := -1.0                 # when it began
var _open: Dictionary = {}         # menu -> when it was opened
var _next := WALK
var _by := ["", -100.0]            # what hurt us last, and when
var _run := false
var _busy := false


func setup(play: Node, dir: String = DIR) -> void:
	_play = play
	DirAccess.make_dir_recursive_absolute(dir)
	path = "%s/%s.jsonl" % [dir, Time.get_datetime_string_from_system().replace(":", "-")]
	_f = FileAccess.open(path, FileAccess.WRITE)
	_t0 = Clock.play_s
	put("start", {"version": Net.version(), "host": Net.is_host()})
	play.combat.hit.connect(_hurt)
	if play.police != null:
		play.police.noted.connect(func(what: String, sum: int) -> void: put("police_" + what, {"sum": sum}))
	if play.runs != null:
		play.runs.noted.connect(func(what: String, sum: int) -> void: put("run_" + what, {"sum": sum}))
	if play.holdup != null:
		play.holdup.noted.connect(func(what: String, sum: int) -> void: put("store_" + what, {"sum": sum}))
	if play.story != null:
		play.story.told.connect(func() -> void: put("story", {"step": String(play.story.me.get("step", "over"))}))
	play.cars.hit.connect(func(r: Object, dv: float, _at: Vector3) -> void:
		if dv > 4.0 and r == play.cars.mine():
			put("crash", {"dv": snappedf(dv, 0.1), "model": r.model}))


func put(what: String, more: Dictionary = {}) -> void:
	if _f == null:
		return
	var at: Vector3 = _play.players.mine().at() if _play.players.mine() != null else Vector3.ZERO
	var d := {"t": snappedf(Clock.play_s - _t0, 0.1), "what": what, "x": roundi(at.x), "z": roundi(at.z)}
	d.merge(more)
	_f.store_line(JSON.stringify(d))
	_f.flush()
	lines += 1


func _hurt(id: int, _zone: int, _at: Vector3, by: int, _took: float, health: float, sure: bool) -> void:
	if not sure or id != Players.id_of(Net.my_peer()):
		return
	var t := Clock.play_s
	var how := "fall or car" if by == 0 else "player" if not Players.is_city(by) else "police" if _play.police != null and by in _play.players.strays and _play.players.strays[by].arms.armed() else "someone"
	if health <= 0.0 and (_by[0] != "dead" or t - float(_by[1]) > 5.0):
		put("death", {"by": how, "heat": _play.police.heat_of(Net.my_peer()) if _play.police != null else 0})
		_by = ["dead", t]


## Four times a second is plenty.
func _process(_dt: float) -> void:
	if Engine.get_process_frames() % 15 != 0:
		return
	var t := Clock.play_s - _t0
	var heat := int(_play.police.me.get("heat", 0)) if _play.police != null and _play.police.me is Dictionary else 0
	if heat > 0 and _chase < 0.0:
		_chase = t
		put("chase", {"heat": heat})
	elif heat == 0 and _chase >= 0.0:
		put("chase_over", {"s": snappedf(t - _chase, 0.1)})
		_chase = -1.0
	var has: bool = _play.runs != null and not _play.runs.job.is_empty()
	if has != _run:
		_run = has
		put("job" if has else "job_gone")
	for m: Array in [["map", _play.hud.big.visible], ["pause", _play.hud.pause.visible]]:
		if bool(m[1]) and not _open.has(m[0]):
			_open[m[0]] = t
		elif not bool(m[1]) and _open.has(m[0]):
			var s := t - float(_open[m[0]])
			_open.erase(m[0])
			put("menu", {"which": m[0], "s": snappedf(s, 0.1), "quick": s < QUICK})
	if t >= _next:
		_next = t + WALK
		put("at", {"ride": _play.cars.mine() != null})


func _exit_tree() -> void:
	# Where and in the middle of what they stopped.
	put("quit", {"step": String(_play.story.me.get("step", "")) if _play.story != null else "", "job": _run, "chase": _chase >= 0.0})
	if _f != null:
		_f.close()
		_f = null
