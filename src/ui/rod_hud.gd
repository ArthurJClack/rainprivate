extends Control
## How hard a fish pulls at the line, next to the crosshair and only while one is on: full means it breaks. src/world/fishing.gd

const Look := preload("res://src/ui/look.gd")
const Icons := preload("res://src/ui/icons.gd")
const HARD := 0.72

var _pull := -1.0
var _said := -1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## x: our line as everybody sees it, [] while nothing is on it.
func tell(x: Array) -> void:
	_pull = float(x[3]) if not x.is_empty() else -1.0
	if not is_equal_approx(_pull, _said):
		_said = _pull
		queue_redraw()


func _draw() -> void:
	if _pull < 0.0:
		return
	var u := size.y / 720.0
	var hard := smoothstep(HARD, 0.95, _pull)
	var shake := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 2.5 * hard * u
	Icons.ring(self, "fish", size * 0.5 + Vector2(0.0, 92.0 * u) + shake, 21.0 * u, Look.INK.lerp(Look.LOW, hard), _pull)
