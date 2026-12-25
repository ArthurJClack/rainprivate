extends Control
## At the wheel: the car's own dash along the bottom of the picture (src/ui/dash/dash.gd). It comes up when we sit down, and is gone
## in the cockpit, where the real one is: there `glass()` goes onto the panel behind the steering wheel.

const Look := preload("res://src/ui/look.gd")
const Cost := preload("res://src/core/cost.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Dash := preload("res://src/ui/dash/dash.gd")
const GAP := 10.0                  # units to whatever is beside it
const SHAKES := 2.2                # units it may jump, at most

var dash := Dash.new()
var beside := 0.0                  # px from the left that the GPS takes
var _shake := 0.0                  # units it is off its place, and how fast
var _shake_v := 0.0
var _vy := 0.0
var _up := 0.0                     # 0 away .. 1 there


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dash)
	dash.visible = false


## r: the car we drive, or null. first: we look out of its windshield.
func tell(delta: float, r: Cars.Row, first: bool, dark: bool, cold: bool) -> void:
	var t0 := Cost.begin()
	var at_wheel := r != null and r.car != null
	_up = move_toward(_up, 1.0 if at_wheel and not first else 0.0, delta * (4.0 if at_wheel else 6.0))
	if first and at_wheel:
		_up = 0.0
	if at_wheel:
		var k := Look.k(self)
		var units: Vector2 = dash.units()
		var room := size.x - beside - GAP * 2.0 * k
		if units.x > 0.0 and units.x * k > room:      # big text on a narrow screen
			k = room / units.x
		dash.tell(delta, r, k, dark, cold)
		_jolt(delta, r.vel.y)
	if not (at_wheel and first):
		dash.glass_off()
	dash.visible = _up > 0.0
	if dash.visible:
		var wide := dash.size
		var x := maxf((size.x - wide.x) * 0.5, beside + GAP * Look.k(self))
		x = minf(x, size.x - wide.x)
		dash.position = Vector2(x, size.y - wide.y * smoothstep(0.0, 1.0, _up) + (_shake + SHAKES * 0.5) * Look.k(self)).round()
	Cost.end(&"car_hud", t0)


## Bumps and curbs come through to it.
func _jolt(delta: float, vy: float) -> void:
	var dt := minf(delta, 0.05)
	_shake_v += clampf(vy - _vy, -2.5, 2.5) * 22.0
	_vy = vy
	_shake_v += (-_shake * 900.0 - _shake_v * 22.0) * dt
	_shake = clampf(_shake + _shake_v * dt, -SHAKES * 0.5, SHAKES * 0.5)


## Where it is on the screen, px; nothing while it is away.
func rect() -> Rect2:
	return Rect2(dash.position, dash.size) if visible and _up > 0.0 else Rect2()


func glass() -> Texture2D:
	return dash.glass()
