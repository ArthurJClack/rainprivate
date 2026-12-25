extends Control
## What is left of the plates we wear, under how we are, top left: there for a moment after one of them was hit or put in,
## or while the wheel button is held (`peek`).

const GunStore := preload("res://src/crime/gun_store.gd")
const Counter := preload("res://src/ui/gun_counter.gd")
const Plates := preload("res://src/combat/plates.gd")
const Players := preload("res://src/actors/players.gd")
const Look := preload("res://src/ui/look.gd")
const FOR := 5.0                   # s
const GONE := 0.6

var peek := false:
	set(v):
		if v != peek:
			peek = v
			queue_redraw()
var _left := 0.0
var _set := PackedByteArray()
var _hot: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func tell(id: int) -> void:
	if id != Players.id_of(Net.my_peer()):
		return
	var now := GunStore.set_of(id)
	if _set.size() == now.size() and _set != now and GunStore.carries(id):
		_left = FOR
		_hot = range(Plates.FACES).filter(func(i: int) -> bool: return _set[i * 2 + 1] != now[i * 2 + 1])
	_set = now
	queue_redraw()


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	var was := _left
	_left = maxf(_left - delta, 0.0)
	if _left < GONE or was > FOR - 0.5:
		queue_redraw()


func _draw() -> void:
	if _left <= 0.0 and not (peek and not Plates.is_empty(_set) and GunStore.carries(Players.id_of(Net.my_peer()))):
		return
	var k := Look.k(self)
	Counter.set_marks(self, Vector2(76.0 * k, 90.0 * k), 34.0 * k, _set, minf(_left / GONE, 1.0) if not peek else 1.0, _hot if _left > FOR - 0.4 else [])
