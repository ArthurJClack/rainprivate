extends CanvasLayer
## Everything drawn over the picture: symbols, each only while it matters; words only on buttons, in what people say and in
## menus. hud/show is full, less (no map, cargo or radio) or none, U goes round. Holding the wheel button shows what has
## faded. Each panel redraws only when what it shows changes. docs/systems/hud.md

const Foot := preload("res://src/ui/foot_hud.gd")
const Gun := preload("res://src/ui/gun_hud.gd")
const CarHud := preload("res://src/ui/car_hud.gd")
const PoliceHud := preload("res://src/ui/police_hud.gd")
const Job := preload("res://src/ui/job_hud.gd")
const Prompts := preload("res://src/ui/prompts.gd")
const Minimap := preload("res://src/ui/minimap.gd")
const BigMap := preload("res://src/ui/big_map.gd")
const Radio := preload("res://src/ui/radio_hud.gd")
const Cargo := preload("res://src/ui/cargo_hud.gd")
const StoryHud := preload("res://src/ui/story_hud.gd")
const DipDial := preload("res://src/ui/dip_dial.gd")
const TheftHud := preload("res://src/ui/theft_hud.gd")
const CamHud := preload("res://src/ui/cam_hud.gd")
const Hints := preload("res://src/ui/hints.gd")
const PhoneHud := preload("res://src/ui/phone_hud.gd")
const Status := preload("res://src/ui/status.gd")
const Notices := preload("res://src/ui/notices.gd")
const Look := preload("res://src/ui/look.gd")
const Controls := preload("res://src/view/controls.gd")
const Pause := preload("res://src/ui/pause.gd")
const Wardrobe := preload("res://src/ui/wardrobe.gd")
const SHOW := ["full", "less", "none"]

var status := Status.new()
var notices := Notices.new()
var gun := Gun.new()
var police := PoliceHud.new()
var job := Job.new()
var foot := Foot.new()
var car := CarHud.new()
var cargo := Cargo.new()
var radio := Radio.new()
var small := Minimap.new()
var prompts := Prompts.new()
var big := BigMap.new()
var story := StoryHud.new()
var dip := DipDial.new()
var theft := TheftHud.new()
var cams := CamHud.new()
var hints := Hints.new()
var wardrobe := Wardrobe.new()
var phone := PhoneHud.new()
var pause := Pause.new()
var _bare := false


func _ready() -> void:
	pause.hints = hints
	pause.notices = notices
	pause.story = story
	for c: Object in [gun, foot, cargo, radio]:
		c.set(&"status", status)
	for c: Object in [police, job, story]:
		c.set(&"notices", notices)
	hints.symbol.connect(notices.icon)
	add_child(hints)
	for c: Control in [gun, police, job, foot, car, cargo, radio, small, prompts, dip, theft, cams, story, status, notices, big, phone, wardrobe, pause]:
		add_child(c)
	Settings.changed.connect(func(key: String) -> void:
		if key.begins_with("hud/"):
			apply())
	apply()


func apply() -> void:
	var s := String(Settings.value("hud/show"))
	for c: Control in [small, cargo, radio]:
		c.visible = s == "full"
	for c: Control in [police, job, foot, car, prompts, dip, theft, cams, story, status, notices, phone]:
		c.visible = s != "none"
	for c: Control in [gun, police, job, foot, car, cargo, radio, small, prompts, dip, theft, cams, story, status, notices, phone]:
		c.queue_redraw()


func _process(_delta: float) -> void:
	var peek := InputMap.has_action(&"p_wheel") and Controls.held("wheel")
	for c: Object in [status, police, gun, job, story]:
		c.set(&"peek", peek)
	gun.top = police.below()
	prompts.help = hints.rows()
	var dash := Rect2()
	if car.visible and car.has_method(&"rect"):
		dash = car.call(&"rect")
	elif car.visible and not (car.get(&"_now") as Array).is_empty():      # speed and gear, bottom right
		dash = Rect2(car.size - Vector2(202, 104) * Look.k(car), Vector2(202, 104) * Look.k(car))
	prompts.clear = dash
	var taken := car.size.y - dash.position.y if dash.has_area() and dash.position.x < car.size.x * 0.6 else 0.0
	radio.above = taken
	story.above = taken


func next() -> void:
	Settings.put("hud/show", SHOW[posmod(SHOW.find(String(Settings.value("hud/show"))) + 1, SHOW.size())])


## Only the wardrobe, while it is open.
func bare(on: bool) -> void:
	if on == _bare:
		return
	_bare = on
	apply()
	if on:
		for c: Control in [gun, police, job, foot, car, cargo, radio, small, prompts, dip, theft, cams, story, status, notices, phone]:
			c.visible = false


## The guns are away at the wheel, and with the HUD off.
func show_gun(on: bool) -> void:
	gun.visible = on and not _bare and String(Settings.value("hud/show")) != "none"
