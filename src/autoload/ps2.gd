extends CanvasLayer
## The optional PS2 output look over everything on screen (src/render/ps2_post.gdshader): halation, color bleed,
## ordered dither. Off by default: the game's own grade is realistic. Setting: video/ps2_filter.

var _rect: ColorRect


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://src/render/ps2_post.gdshader")
	_rect.material = m
	add_child(_rect)
	Settings.changed.connect(func(_key: String) -> void: _sync())
	_sync()


func _sync() -> void:
	_rect.visible = bool(Settings.value("video/ps2_filter"))
