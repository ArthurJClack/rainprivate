extends Node
## Every state of the HUD without the game behind it: build/shots/state_*.png. A picture to lie under it after --.
##   godot --path . res://tools/shots/hud_states.tscn -- [picture.png] [state ...]

const Hud := preload("res://src/ui/hud.gd")
const Controls := preload("res://src/view/controls.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const Arms := preload("res://src/combat/arms.gd")
const STATES := ["calm", "door", "drive", "wanted", "gun", "wheel", "scan", "talk", "pad"]

var hud := Hud.new()
var gun := {"gun": "harbor_9", "mag": 12, "spare": 45, "loading": -1.0, "cone": 14.0, "aiming": true, "scoped": false, "health": 62.0, "down": false, "on": false, "wheel": false, "pick": -1, "carried": [], "cur": 1, "yaw": 0.0}


class FakePolice extends Node:
	var me := {"heat": 0, "seen": false, "cuff": 0.0, "left": 0.6}
	var knows: Array = []


func _ready() -> void:
	Controls.prepare()
	Loads.prepare()
	Runs.prepare()
	var args := OS.get_cmdline_user_args()
	var back := ColorRect.new()
	back.color = Color(0.33, 0.38, 0.40)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	if not args.is_empty() and args[0].contains("."):
		var pic := TextureRect.new()
		pic.texture = ImageTexture.create_from_image(Image.load_from_file(args[0]))
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(pic)
		args.remove_at(0)
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	for s: String in STATES:
		if args.is_empty() or args.has(s):
			await _state(s)
	get_tree().quit()


func _state(s: String) -> void:
	hud = Hud.new()
	add_child(hud)
	hud.small.visible = false
	var police := FakePolice.new()
	add_child(police)
	hud.phone.set_process(false)
	hud.phone.visible = false
	hud.police.police = police
	var mid := Vector2(get_window().size) * 0.5
	var items: Array = []
	var g := gun.duplicate()
	var add := func(act: String, text: String, hold := false, at := Vector2.INF, fill := -1.0) -> void:
		items.append({"act": act, "text": text, "hold": hold, "at": at})
		if fill >= 0.0:
			items[-1]["fill"] = fill
	g.gun = "fists"
	match s:
		"door":
			var at := mid + Vector2(90, -20)
			add.call("enter", "LOCKED: WORK A SLIM JIM IN", true, at, 0.6)
			add.call("use", "SMASH THE WINDOW", false, at)
			hud.story.note("YOUR HANDS ARE FULL")
			hud.job.note("paid", 280)
		"drive":
			add.call("enter", "GET OUT")
			add.call("wheel", "MORE", true)
			hud.prompts.help = [["throttle", "Gas"], ["brake", "Brake / Reverse"]]
			hud.story.note("RUNNING LOW ON GAS. PUMPS ON THE MAP")
			hud.status.put("load", "box", 0.55, hud.Look.LOW, true)
			hud.story.say(0, "IKE", "Get in. Drive. I'll tell you about it when he's gone.", 60.0)
		"wanted":
			police.me = {"heat": 3, "seen": false, "cuff": 0.45, "left": 0.6}
			police.knows = [["PHPB", 3, [["", true, "face"], ["", false, "top"], ["", true, "pants"], ["", true, "hat"], ["", true, "car"], ["", false, "plate"]], "", ""]]
			g.gun = "wasp"
			hud.police.note("known", 0)
		"gun":
			g.gun = "foundry_15"
			g.mag = 4
			hud.foot.tell(0.5, 0.2, false, false)
			hud.gun.hurt_from(1.2)
			hud.gun.mark(false, true)
			add.call("reload", "RELOAD")
		"wheel":
			g.merge({"gun": "harbor_9", "wheel": true, "pick": 5, "carried": [{}, {"gun": "harbor_9", "mag": 12, "spare": 45}, {"gun": "tillicum_six", "mag": 1, "spare": 18}, {"gun": "pry_bar", "mag": 0, "spare": 0}, {"gun": "timberline", "mag": 5, "spare": 20}, {"gun": "breakwater", "mag": 6, "spare": 24}]}, true)
			g.carried.resize(maxi(Arms.SLOTS, 6))
			for i in g.carried.size():
				if g.carried[i] == null:
					g.carried[i] = {}
		"scan":
			hud.theft.scanned({"name": "X", "value": 9900, "plate": "ABC 123", "tier": 3, "alarm": true, "mine": false, "odds": 0.6, "owner": true, "hot": true, "wants": true})
			hud.theft.swept(0.7)
		"talk", "pad":
			Controls.pad = s == "pad"
			for i: Array in [["say_1", "CHAT"], ["say_2", "ASK THE WAY"], ["say_3", "INSULT"], ["say_4", "THREATEN"]]:
				add.call(i[0], i[1], false, mid + Vector2(-60, -90))
			if s == "pad":
				add.call("use", "TALK")
				add.call("jump", "CLIMB UP")
				add.call("aim", "KEEP THEM COVERED  40%")
			else:
				add.call("fire", "THROW")
				add.call("aim", "AIM")
				add.call("jump", "CLIMB UP")
			hud.story.tell(0.0, {"goal": "TALK TO THE ONE WAVING AT YOU", "at": [0, 0, 30]}, Vector3.ZERO, mid + Vector2(-180, -60))
	for i in 30:
		var help := hud.prompts.help
		hud.prompts.tell(0.03, items)
		hud.gun.tell(0.02, g)
		if s == "gun":
			hud.gun.mark(false, true)
		hud.theft.tell(0.02, 0.0, [0.42, [0.2, 0.45, 0.8], 0.04, true] if s == "scan" else [])
		if s in ["talk", "pad"]:
			hud.story.tell(0.03, {"goal": "TALK TO THE ONE WAVING AT YOU", "at": [0, 0, 30]}, Vector3.ZERO, mid + Vector2(-180, -60))
		await get_tree().process_frame
		hud.prompts.help = help
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/state_%s.png" % s)
	Controls.pad = false
	hud.free()
	police.free()
