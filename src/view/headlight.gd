extends MeshInstance3D
## The light a car's lamps throw on the road, painted on whatever lies there (src/render/headlight.gdshader). Hangs on the car,
## its middle half its reach ahead of the bumper, on the ground.

const LOOK := preload("res://src/render/headlight.gdshader")
const Mats := preload("res://src/view/materials.gd")
const LOW := 34.0                  # m
const HIGH := 78.0
const SIDE := 26.0
const TALL := 5.0

var _m := ShaderMaterial.new()
var _on := -1
var _dead := -1


func _init() -> void:
	mesh = BoxMesh.new()
	_m.shader = LOOK
	_m.render_priority = -1            # under the glass, so windows and drops show it
	material_override = _m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## on: 0 off, 1 low, 2 high. dead: bit 0 the left one is broken, bit 1 the right one. foot: the ground under the bumper. one: a bike.
func tell(on: int, dead: int, foot: Vector3, one: bool) -> void:
	visible = on > 0 and dead != 3 and Mats.night_now > 0.02
	if not visible:
		return
	_m.set_shader_parameter("power", Mats.night_now * (1.0 if on == 1 else 1.35))
	if on == _on and dead == _dead:
		return
	_on = on
	_dead = dead
	var reach := LOW if on == 1 else HIGH
	(mesh as BoxMesh).size = Vector3(SIDE, TALL, reach)
	position = foot + Vector3(0.0, 0.0, -reach * 0.5)
	_m.set_shader_parameter("reach", reach)
	_m.set_shader_parameter("angle", 2.3 if on == 1 else 3.2)
	_m.set_shader_parameter("wide", 0.0 if one else 0.62)
	_m.set_shader_parameter("lamps", Vector2(1.0 - (dead & 1), 1.0 - (dead >> 1 & 1)) * (0.75 if one else 1.0))
