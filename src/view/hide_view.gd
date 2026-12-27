extends CanvasLayer
## What one sees and hears from inside a hiding place (src/crime/hideouts.gd): slats, a gap, a lid over the picture, drawn by
## src/render/hide.gdshader, and the own heart, which goes faster the closer an officer gets. And for everybody the sound of one that
## somebody gets into or looks into.

const Hideouts := preload("res://src/crime/hideouts.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Officer := preload("res://src/police/officer.gd")
const Look := preload("res://src/render/hide.gdshader")
const VIEWS := ["slats", "gap", "lid", "cloth"]
const TURNS := 1.05                # rad the head turns to either side
const NEAR := 11.0                 # m from which an officer makes the heart go faster

var hideouts: Hideouts
var guns: Node = null              # its `sound` says things: src/view/gun_view.gd
var near := INF                    # m to the closest officer
var _pane := ColorRect.new()
var _m := ShaderMaterial.new()
var _shut := 0.0
var _was: Dictionary = {}          # peer -> the number they are in
var _beat := 0.0                   # s until the next one
var _throb := 0.0


func _ready() -> void:
	layer = 0
	_m.shader = Look
	_pane.material = _m
	_pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pane.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pane.visible = false
	add_child(_pane)
	hideouts.opened.connect(func(i: int, _found: bool) -> void: _noise(i, 4.0))


## Every frame. shown: who is drawn (src/view/people.gd), look: yaw and pitch of the camera. Gives back the yaw it may have.
func update(delta: float, me: Body, shown: Dictionary, here: Vector3, look: Vector2) -> float:
	var i := me.spot if me.hidden() else -1
	if i != int(_was.get(0, -1)):
		_noise(i if i >= 0 else int(_was[0]), 0.0)
		_was[0] = i
	var row := hideouts.row(i) if i >= 0 else {}
	_shut = move_toward(_shut, 1.0 if not row.is_empty() else 0.0, delta / 0.22)
	_pane.visible = _shut > 0.0
	if row.is_empty():
		_m.set_shader_parameter("shut", _shut)
		return look.x
	near = INF
	for id: int in shown:
		if Officer.is_one(id):
			near = minf(near, (shown[id] as Node3D).position.distance_to(here))
	_heart(delta)
	var off := clampf(wrapf(look.x - float(row.yaw), -PI, PI), -TURNS, TURNS)
	_m.set_shader_parameter("kind", VIEWS.find(row.view))
	_m.set_shader_parameter("shut", _shut)
	_m.set_shader_parameter("beat", _throb)
	_m.set_shader_parameter("look", Vector2(off, clampf(look.y, -0.5, 0.5)))
	return wrapf(float(row.yaw) + off, -PI, PI)


func _heart(delta: float) -> void:
	var fear := 1.0 - smoothstep(2.0, NEAR, near)
	_throb = maxf(_throb - delta * 2.6, 0.0)
	_beat -= delta
	if fear <= 0.0 or _beat > 0.0:
		return
	_beat = lerpf(1.0, 0.48, fear)
	_throb = 0.3 + 0.7 * fear
	if guns != null:
		guns.sound.tick("dirt", lerpf(-26.0, -13.0, fear), 0.34)


func _noise(i: int, louder: float) -> void:
	var row := hideouts.row(i)
	if not row.is_empty() and guns != null:
		guns.sound.say(String(row.noise[0]), Vector3(row.x, float(row.y) + 0.8, row.z), float(row.noise[1]) + louder, 4.0, float(row.noise[2]))
