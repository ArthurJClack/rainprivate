extends Control
## Every symbol of data/icons.json on one sheet, big and as small as the HUD draws them: build/shots/icons.png.

const Icons := preload("res://src/ui/icons.gd")
const Look := preload("res://src/ui/look.gd")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	get_viewport().get_texture().get_image().save_png("res://build/shots/icons.png")
	get_tree().quit()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.42, 0.47, 0.5))
	Icons.prepare()
	var n := 0
	for i: String in Icons.rows:
		var at := Vector2(55 + n % 13 * 95, 45 + n / 13 * 112)
		Icons.draw(self, i, at, 24, Look.INK)
		Icons.ring(self, i, at + Vector2(-14, 46), 13, Look.INK, 0.7)
		Icons.draw(self, i, at + Vector2(16, 46), 8, Look.LOW)
		Look.write(self, i, at + Vector2(0, 72), 12, Look.INK, 0)
		n += 1
