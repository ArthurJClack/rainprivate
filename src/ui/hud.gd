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
const FareHud := preload("res://src/ui/fare_hud.gd")
const RaceHud := preload("res://src/ui/race_hud.gd")
const Cargo := preload("res://src/ui/cargo_hud.gd")
const StoryHud := preload("res://src/ui/story_hud.gd")
const DipDial := preload("res://src/ui/dip_dial.gd")
const CardsHud := preload("res://src/ui/cards_hud.gd")
const RodHud := preload("res://src/ui/rod_hud.gd")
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
const Smithy := preload("res://src/ui/smithy.gd")
const GunCounter := preload("res://src/ui/gun_counter.gd")
const Busted := preload("res://src/ui/busted.gd")
const PlateMarks := preload("res://src/ui/plate_marks.gd")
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
var fare := FareHud.new()
var race := RaceHud.new()
var small := Minimap.new()
var prompts := Prompts.new()
var big := BigMap.new()
var story := StoryHud.new()
var dip := DipDial.new()
var theft := TheftHud.new()
var rod := RodHud.new()
var table := CardsHud.new()
var cams := CamHud.new()
var hints := Hints.new()
var wardrobe := Wardrobe.new()
var smithy := Smithy.new()
var counter := GunCounter.new()
var plates := PlateMarks.new()
var phone := PhoneHud.new()
var busted := Busted.new()
var pause := Pause.new()
var _bare := false


func _ready() -> void:
	pause.hints = hints
	pause.notices = notices
	pause.story = story
	for c: Object in [gun, foot, cargo, radio]:
		c.set(&"status", status)
	for c: Object in [plates, police, job, story]:
		c.set(&"notices", notices)
	hints.symbol.connect(notices.icon)
	add_child(hints)
	for c: Control in [fare, race, gun, plates, police, job, foot, car, cargo, radio, small, prompts, dip, theft, rod, table, cams, story, status, notices, big, phone, wardrobe, smithy, counter, busted, pause]:
		add_child(c)
	Settings.changed.connect(func(key: String) -> void:
		if key.begins_with("hud/"):
			apply())
	apply()


func apply() -> void:
	var s := String(Settings.value("hud/show"))
	for c: Control in [small, cargo, radio]:
		c.visible = s == "full"
	for c: Control in [fare, race, plates, police, job, foot, car, prompts, dip, theft, rod, table, cams, story, status, notices, phone]:
		c.visible = s != "none"
	for c: Control in [gun, police, job, foot, car, cargo, radio, small, prompts, dip, theft, rod, table, cams, story, status, notices, phone]:
		c.queue_redraw()


func _process(_delta: float) -> void:
	var peek := InputMap.has_action(&"p_wheel") and Controls.held("wheel")
	for c: Object in [plates, status, police, gun, job, story]:
		c.set(&"peek", peek)
	gun.top = police.below()
	prompts.help = hints.rows()
	var dash := car.rect()
	prompts.clear = dash
	var taken := car.size.y - dash.position.y if dash.has_area() and dash.position.x < car.size.x * 0.6 else 0.0
	radio.above = taken
	story.above = taken


func next() -> void:
	Settings.put("hud/show", SHOW[posmod(SHOW.find(String(Settings.value("hud/show"))) + 1, SHOW.size())])


## Only the wardrobe or BUSTED, while that is there.
func bare(on: bool) -> void:
	if on == _bare:
		return
	_bare = on
	apply()
	if on:
		for c: Control in [race, gun, plates, police, job, foot, car, cargo, radio, small, prompts, dip, theft, rod, table, cams, story, status, notices, phone]:
			c.visible = false


## The guns are away at the wheel, and with the HUD off.
func show_gun(on: bool) -> void:
	gun.visible = on and not _bare and String(Settings.value("hud/show")) != "none"
