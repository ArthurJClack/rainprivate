extends Control
## The gunsmith's screen: build/shots/smithy_*.png.   godot --path . res://tools/shots/smithy.tscn -- [name ...]

const Kit := preload("res://src/combat/kit.gd")
const Guns := preload("res://src/combat/guns.gd")
const Smithy := preload("res://src/ui/smithy.gd")
const Controls := preload("res://src/view/controls.gd")
## name -> [gun, kit, place picked, at a bench, through the sights, steps of the scope]
const SHOTS := {"rifle_sight": ["foundry_15", "", "sight", true, false, 0], "rifle_far": ["foundry_15", "far", "muzzle", true, false, 0], "rifle_eye": ["foundry_15", "far", "sight", true, true, 2], "wasp_front": ["wasp", "", "front", false, false, 0],
	"pistol_load": ["harbor_9", "close", "load", true, false, 0], "bolt_zero": ["timberline", "far", "zero", true, false, 0], "shot_stock": ["breakwater", "close", "stock", true, false, 0], "six_trigger": ["tillicum_six", "", "trigger", true, false, 0]}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Guns.prepare()
	Kit.prepare()
	Controls.prepare()
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var s := Smithy.new()
	add_child(s)
	var want := OS.get_cmdline_user_args()
	for n: String in SHOTS:
		if not want.is_empty() and not want.has(n):
			continue
		var d: Array = SHOTS[n]
		s.open(1, d[0], Kit.named(d[0], d[1]), d[3])
		s.at = maxi(s.spots.find(d[2]), 0)
		if d[4]:
			Input.action_press(&"p_aim")
			s.peek = 1.0
			s._rig.turn(d[5])
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shots/smithy_%s.png" % n)
		Input.action_release(&"p_aim")
		s.shut()
	get_tree().quit()
