extends CanvasLayer
## For whoever builds this: F4 looks inside the person or car under the crosshair, F5 sets the hour and the weather, F6
## lays a heat map over the maps, F8 keeps the replay of this session as a bug report. Made on the first press of one of
## these keys, so a session that never uses them has nothing of it.

const VFont := preload("res://src/ui/vfont.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Residents := preload("res://src/pop/residents.gd")
const Days := preload("res://src/pop/days.gd")
const Ids := preload("res://src/core/ids.gd")
const Replay := preload("res://src/core/replay.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Heat := preload("res://src/debug/heat.gd")
const KEYS := [KEY_F4, KEY_F5, KEY_F6, KEY_F8]
const REPORTS := "user://reports"
const INK := Color(0.78, 0.9, 0.86)
const PICK := Color(1.0, 0.75, 0.35)

var play: Node
var inspect := false
var world := false
var heat := 0                      # 0 off, else 1 + its place in Heat.KINDS
var seen := 0                      # the id F4 is on
var row := 0                       # F5: hour or weather
var note := ""
var _note_s := 0.0
var _panel := Control.new()


func _init(p_play: Node) -> void:
	play = p_play
	layer = 91
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.draw.connect(_draw_all)
	add_child(_panel)


func _ready() -> void:
	Heat.now = Heat.new()
	Events.shot_fired.connect(func(s: Dictionary) -> void: _heat("shots", s.get("at", s.get("from", Vector3.INF))))
	Events.money_changed.connect(func(_p: int, _k: StringName, sum: int, _why: StringName) -> void: _heat("money", play.players.mine().at(), absf(sum)))
	if play.minds != null:
		play.minds.done.connect(func(_w: String, _by: int, at: Vector3, _c: int, _l: float) -> void: _heat("crimes", at))
	play.combat.hit.connect(func(id: int, _z: int, at: Vector3, _by: int, _t: float, health: float, _s: bool) -> void:
		if health <= 0.0:
			_heat("deaths", at))


func _heat(kind: String, at: Vector3, n: float = 1.0) -> void:
	if at == Vector3.INF:
		return
	Heat.now.add(kind, at.x, at.z, n)
	if heat > 0 and Heat.KINDS[heat - 1] == kind:
		play.hud.small.sheet.queue_redraw()
		play.hud.big.sheet.queue_redraw()


func press(key: int) -> void:
	match key:
		KEY_F4: inspect = not inspect
		KEY_F5:
			world = not world and Net.is_host() and Net.player_count() == 1      # the clock is everyone's
			if not world and Net.player_count() > 1:
				say("ONLY ALONE: THE CLOCK IS EVERYONE'S")
		KEY_F6:
			heat = (heat + 1) % (Heat.KINDS.size() + 1)
			say("HEAT MAP: " + ("OFF" if heat == 0 else String(Heat.KINDS[heat - 1]).to_upper()))
			play.hud.small.sheet.heat = null if heat == 0 else Heat.now
			play.hud.big.sheet.heat = play.hud.small.sheet.heat
			for s: Control in [play.hud.small.sheet, play.hud.big.sheet]:
				s.set("heat_kind", "" if heat == 0 else Heat.KINDS[heat - 1])
				s.queue_redraw()
		KEY_F8: say(report())


func say(t: String) -> void:
	note = t
	_note_s = 4.0


## Keeps what was recorded so far where the next session doesn't write over it.
func report() -> String:
	if not Replay.recording():
		return "NOTHING IS BEING RECORDED"
	Replay.now.save_now()
	DirAccess.make_dir_recursive_absolute(REPORTS)
	var to := "%s/%s.replay" % [REPORTS, Time.get_datetime_string_from_system().replace(":", "-")]
	var err := DirAccess.copy_absolute(Replay.now.path, to)
	return "REPORT KEPT: " + ProjectSettings.globalize_path(to) if err == OK else "NO REPORT: " + error_string(err)


func _unhandled_key_input(e: InputEvent) -> void:
	if not world or not e.is_pressed():
		return
	var by := 0
	match (e as InputEventKey).keycode:
		KEY_UP, KEY_DOWN: row = 1 - row
		KEY_LEFT: by = -1
		KEY_RIGHT: by = 1
		_: return
	get_viewport().set_input_as_handled()
	if by == 0:
		return
	if row == 0:
		Net.calls.send(&"debug_world", [maxf(Clock.game_s + by * 3600.0, 0.0), play.weather.kind])
	else:
		var kinds: Array = play.weather.rows().keys()
		Net.calls.send(&"debug_world", [Clock.game_s, kinds[posmod(kinds.find(play.weather.kind) + by, kinds.size())]])


func _process(delta: float) -> void:
	_note_s -= delta
	visible = inspect or world or _note_s > 0.0
	if visible:
		if inspect:
			seen = under()
		_panel.queue_redraw()


## Whoever stands or drives closest to the middle of the picture.
func under() -> int:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return seen
	var w: PackedFloat64Array = play.world.to_world(cam.global_position)
	var from := Vector3(w[0], w[1], w[2])
	var way := -cam.global_basis.z
	var best := 0
	var least := 0.12
	var look := func(id: int, at: Vector3) -> void:
		var to := at - from
		var d := to.length()
		if d < 1.5 or d > 120.0:
			return
		var off := way.angle_to(to) + d * 0.0004
		if off < least:
			least = off
			best = id
	for r: Cars.Row in play.cars.rows.values():
		look.call(r.id, r.at + Vector3.UP * 0.7)
	if play.residents != null:
		for l: Residents.Life in play.residents.out.values():
			look.call(l.one.id, l.at + Vector3.UP)
	for id: int in play.players.strays:
		look.call(id, (play.players.strays[id] as Body).at() + Vector3.UP)
	return best if best != 0 else seen


## Everything we know about it, a line each.
func about(id: int) -> PackedStringArray:
	var out := PackedStringArray()
	if id == 0:
		return PackedStringArray(["NOTHING UNDER THE CROSSHAIR"])
	out.append("%s %d   #%x" % [String(Ids.Kind.find_key(Ids.kind_of(id))), Ids.number_of(id), id])
	if play.cars.rows.has(id):
		var r: Cars.Row = play.cars.rows[id]
		var who := "PLAYER %s" % [r.riders.values()] if not r.riders.is_empty() else "TRAFFIC" if r.trip != null else "SOMEONE" if r.npc else "NOBODY"
		out.append("%s  COLOR %d  DRIVEN BY %s" % [r.model.to_upper(), r.color, who])
		out.append("%.1f M/S  %s  %s%s" % [r.vel.length(), "FULL PHYSICS" if r.car != null else "ON RAILS", "KEPT " if r.keep else "", "FAR" if r.far else ""])
		if r.shape != null:
			out.append("DENTS %d" % r.shape.number)
		if play.loads != null:
			out.append("TRUNK %d CASES  %.0f KG" % [play.loads.aboard(id).size(), play.loads.weight(id)])
		var bits: Array = Lock.NAMES.keys().filter(func(k: int) -> bool: return r.sec & k != 0).map(func(k: int) -> String: return Lock.NAMES[k])
		out.append("LOCK %d  %s  OWNER %s" % [r.sec & Lock.TIER, " ".join(bits), play.residents.lives[r.owner].one.name.to_upper() if play.residents != null and r.owner >= 0 else "NOBODY"])
		out.append("NET %s" % ("OURS" if play.cars.ours(r) else "THEIRS"))
	var l: Residents.Life = null
	if play.residents != null:
		for x: Residents.Life in play.residents.lives:
			if x.one.id == id:
				l = x
	if l != null:
		out.append("%s, %d, %s" % [l.one.name.to_upper(), l.one.age, l.one.title.to_upper() if l.one.title != "" else "NO JOB"])
		out.append("TIER %s  %s  SCARED %.0f S" % [Residents.Tier.find_key(l.tier), Residents.M.find_key(l.mode), l.scared])
		if l.k < l.plan.size():
			var s: Days.Step = l.plan[l.k]
			out.append("NOW %s UNTIL %s" % [Days.Act.find_key(s.act), _hour(s.until)])
			for n in range(l.k + 1, mini(l.k + 4, l.plan.size())):
				out.append("  %s %s" % [_hour(l.plan[n].at), Days.Act.find_key(l.plan[n].act)])
		var t := PackedStringArray()
		for k: String in l.one.traits:
			t.append("%s %.1f" % [k.to_upper().left(5), float(l.one.traits[k])])
		out.append("  ".join(t))
		if play.minds != null and play.minds.memory != null:
			for m: Dictionary in play.minds.memory.of(l.one.slot).slice(-4):
				out.append("KNOWS " + str(m).to_upper().left(90))
	for u: Object in (play.police.units if play.police != null else []):
		for o: Object in u.crew:
			if o.id == id or u.row != null and u.row.id == id:
				out.append("POLICE %s FOR %.0f S  CASE %s" % [play.police.S.find_key(u.state), u.t, "NONE" if u.case == null else u.case.what.to_upper()])
				break
	if play.combat.wounds.has(id):
		out.append("HEALTH %.0f" % play.combat.wounds[id].health)
	if play.police != null and Players.peer_of(id) > 0 and not Players.is_city(id):
		out.append("HEAT %d" % play.police.heat_of(Players.peer_of(id)))
	return out


static func _hour(s: float) -> String:
	return "%02d:%02d" % [int(fposmod(s, 86400.0) / 3600.0), int(fposmod(s, 3600.0) / 60.0)]


func _draw_all() -> void:
	var y := 60.0
	if _note_s > 0.0:
		_panel.draw_rect(Rect2(12, y, VFont.width(note, 10.0) + 20, 24), Color(0, 0, 0, 0.65))
		VFont.draw(_panel, Vector2(22, y + 7), note, 10.0, PICK)
		y += 32.0
	if world:
		y = _box([["HOUR      < %s >" % Clock.text(), row == 0], ["WEATHER   < %s >" % play.weather.kind.to_upper(), row == 1]], y)
	if inspect:
		var list: Array = []
		for t in about(seen):
			list.append([t, list.is_empty()])
		_box(list, y)
		_mark()


func _box(list: Array, y: float) -> float:
	var w := 0.0
	for l: Array in list:
		w = maxf(w, VFont.width(l[0], 9.0))
	_panel.draw_rect(Rect2(12, y, w + 20, list.size() * 14.0 + 12), Color(0, 0, 0, 0.65))
	for i in list.size():
		VFont.draw(_panel, Vector2(22, y + 8 + i * 14.0), list[i][0], 9.0, PICK if list[i][1] else INK)
	return y + list.size() * 14.0 + 20.0


## A cross on it, so there is no doubt who is meant.
func _mark() -> void:
	var at := Vector3.INF
	if play.cars.rows.has(seen):
		at = play.cars.rows[seen].at + Vector3.UP * 0.7
	elif play.players.strays.has(seen):
		at = play.players.strays[seen].at() + Vector3.UP
	elif play.residents != null and play.residents.out.has(seen):
		at = play.residents.out[seen].at + Vector3.UP
	var cam := get_viewport().get_camera_3d()
	if at == Vector3.INF or cam == null:
		return
	var p: Vector3 = play.world.from_world(at.x, at.y, at.z)
	if cam.is_position_behind(p):
		return
	var q := cam.unproject_position(p)
	_panel.draw_arc(q, 14.0, 0.0, TAU, 24, PICK, 1.5)
