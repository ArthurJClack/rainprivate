extends RefCounted
## The options, the same in the main menu and behind Esc: which there are, by page, what left and right do to them, and the keys.
## A new one is a row here and its default in data/settings_defaults.json.

const Look := preload("res://src/ui/look.gd")
const Controls := preload("res://src/view/controls.gd")

const PAGES := [["picture", "PICTURE"], ["sound", "SOUND"], ["controls", "MOUSE AND PAD"], ["keys", "KEYS"], ["play", "DRIVING AND HUD"]]
const ROWS := {
	"picture": [["video/fullscreen", "FULLSCREEN"], ["video/resolution", "RESOLUTION"], ["video/edges", "SMOOTH EDGES"], ["video/corners", "SOFT SHADOWS"], ["video/textures", "TEXTURES"], ["video/brightness", "BRIGHTNESS"], ["video/fov", "FIELD OF VIEW"],
		["video/sway", "CAMERA MOVEMENT"], ["video/vsync", "VSYNC"], ["video/ps2_filter", "PS2 LOOK"]],
	"sound": [["audio/master", "EVERYTHING"], ["audio/sfx", "EFFECTS"], ["audio/music", "CAR RADIO"], ["audio/city", "THE CITY AROUND YOU"], ["audio/steps", "FOOTSTEPS"]],
	"controls": [["aim/mouse", "MOUSE SPEED"], ["aim/scoped", "MOUSE SPEED AIMING"], ["aim/invert", "MOUSE UPSIDE DOWN"], ["aim/pad", "STICK SPEED"], ["aim/pad_invert", "STICK UPSIDE DOWN"], ["aim/slowdown", "STICK SLOWS ON PEOPLE"], ["aim/magnetism", "STICK FOLLOWS PEOPLE"]],
	"play": [["driving/handling", "HANDLING"], ["driving/auto_clutch", "AUTO CLUTCH"], ["driving/trailer", "TRAILER HELP"], ["driving/rumble", "RUMBLE"], ["map/turns", "SHOW WHEN TO TURN"], ["hud/show", "HUD"], ["hud/size", "TEXT SIZE"], ["hud/north_up", "MAP NORTH UP"], ["hud/cams", "CAMERA PICTURES"], ["hud/radio_words", "RADIO IN WORDS"], ["cams/share", "CREW SEES YOUR CAMERA"], ["game/blood", "BLOOD"]]}
const HINTS := {
	"video/edges": "Takes the stairs out of slanted lines. Costs the graphics card something: turn it off first if the game runs slowly.",
	"video/corners": "Shade in corners and under things. Costs the graphics card something.",
	"video/resolution": "What the game is drawn at before it fills your screen.",
	"video/fov": "How much you see at once on foot and at the wheel.",
	"video/sway": "How much the camera goes along with steps, landings and bumps. 0% keeps it still.",
	"video/vsync": "On: as many pictures a second as your screen shows. Off: as many as it can.",
	"audio/city": "The hum of the streets, gulls, horns far off, the night.",
	"aim/scoped": "On top of the other one, while you aim.",
	"hud/cams": "A small picture from every camera that sees you.",
	"cams/share": "Friends in your crew may look through your body cam.",
	"driving/trailer": "Backing up with a trailer, steer where the trailer should go. Off: all by hand, the wrong way round.",
	"driving/rumble": "Tires, bumps and gears through the controller while you drive.",
	"map/turns": "Arrows over the small map while you drive to a mark.",
	"hud/show": "Everything shows up when it matters and goes again. Less: no map, cargo or radio. None: nothing. U changes it in the game.",
	"hud/radio_words": "On: what the police say on the radio is written out, not only a symbol.",
	"hud/size": "How big the text, the map and the prompts are drawn.",
	"game/blood": "Off: no spray, stains or wounds. Witnesses still notice a bloody jacket.",
	"hud/north_up": "Off: the way you look is up on the small map.",
	"driving/handling": "Arcade helps you catch a slide. Sim leaves it to you. The gearbox is the car's own either way.",
	"driving/auto_clutch": "Works the pedal in cars with a stick shift. Picking gears stays yours.",
	"keys": "Enter, then the new key or mouse button. Backspace gives back the old one."}
## [least, most, step], for everything that isn't 0 .. 1 in tenths.
const RANGE := {"hud/size": [Look.LEAST, Look.MOST, 0.1], "video/fov": [55.0, 95.0, 1.0], "video/brightness": [0.6, 1.6, 0.05], "video/sway": [0.0, 1.5, 0.1], "aim/mouse": [0.1, 3.0, 0.05], "aim/scoped": [0.2, 2.0, 0.05], "aim/pad": [0.3, 2.5, 0.1]}
const CHOICES := {"video/textures": ["low", "high"], "driving/handling": ["arcade", "sim"], "video/edges": ["off", "2x", "4x"], "hud/show": ["full", "less", "none"]}
## What can be moved to another key: [action, what it is], a few that share one go together.
const KEYS := [["forward", "WALK FORWARD"], ["back", "WALK BACK"], ["left", "WALK LEFT"], ["right", "WALK RIGHT"], ["sprint", "RUN"], ["walk", "WALK SLOWLY"], ["jump", "JUMP, CLIMB"], ["crouch", "CROUCH"], ["prone", "LIE DOWN"], ["cover", "COVER"], ["use", "USE, TALK"],
	["enter", "GET IN, GET OUT"], ["fire", "SHOOT, HIT"], ["aim", "AIM"], ["reload", "RELOAD"], ["drop", "DROP, PUT DOWN"], ["holster", "GUN AWAY"], ["wheel", "GUN WHEEL"], ["shoulder", "OTHER SHOULDER"], ["view", "FIRST PERSON"], ["sling", "BAG ON THE BACK"], ["mask", "MASK"], ["outer", "JACKET, WARDROBE"],
	["focus", "FOCUS"], ["phone", "PHONE"], ["map", "MAP"], ["hud", "HUD"], ["throttle", "GAS"], ["brake", "BRAKE"], ["steer_left", "STEER LEFT"], ["steer_right", "STEER RIGHT"], ["handbrake", "HANDBRAKE"], ["gear_up", "GEAR UP"], ["gear_down", "GEAR DOWN"], ["clutch", "CLUTCH"], ["horn", "HORN"],
	["lights", "LIGHTS"], ["signal_left", "SIGNAL LEFT"], ["signal_right", "SIGNAL RIGHT"], ["hazards", "HAZARDS"], ["window", "WINDOW"], ["unhitch", "HITCH, UNHITCH"], ["overboard", "BOX OVERBOARD"], ["radio", "RADIO"], ["engine", "ENGINE"], ["siren", "SIREN"], ["look_back", "LOOK BACK"]]


static func has(page: String) -> bool:
	return ROWS.has(page) or page == "keys"


static func title(page: String) -> String:
	for p: Array in PAGES:
		if p[0] == page:
			return p[1]
	return "OPTIONS"


## [[id, text], ...] with a way back.
static func rows(page: String) -> Array:
	var out: Array = []
	if page == "options":
		out = PAGES.duplicate()
	elif page == "keys":
		for k: Array in KEYS:
			out.append(["key:" + String(k[0]), k[1]])
		out.append(["key_reset", "ALL AS THEY WERE"])
	else:
		out = (ROWS[page] as Array).duplicate()
	out.append(["back", "BACK"])
	return out


static func hint(id: String) -> String:
	return HINTS["keys"] if id.begins_with("key:") else String(HINTS.get(id, ""))


static func value_text(id: String) -> String:
	if id.begins_with("key:"):
		return Controls.name_of(id.trim_prefix("key:"))
	if not id.contains("/"):
		return ""
	var v: Variant = Settings.value(id)
	if v is bool:
		return "ON" if v else "OFF"
	if id in ["net/character", "video/fov"]:
		return str(int(v))
	if v is float:
		return "%d%%" % roundi(float(v) * 100.0)
	return String(v).to_upper()


static func choice(id: String) -> bool:
	return CHOICES.has(id) or id == "video/resolution"


## How far up a number is, 0 to 1. -1: not a number.
static func share(id: String) -> float:
	if not id.contains("/") or id == "net/character" or not Settings.value(id) is float:
		return -1.0
	var r: Array = RANGE.get(id, [0.0, 1.0, 0.1])
	return clampf((float(Settings.value(id)) - float(r[0])) / (float(r[1]) - float(r[0])), 0.0, 1.0)


static func put_share(id: String, s: float) -> void:
	var r: Array = RANGE.get(id, [0.0, 1.0, 0.1])
	Settings.put(id, clampf(snappedf(lerpf(float(r[0]), float(r[1]), clampf(s, 0.0, 1.0)), float(r[2])), float(r[0]), float(r[1])))


## One step to the left or right.
static func change(id: String, by: int) -> void:
	if not id.contains("/"):
		return
	var v: Variant = Settings.value(id)
	if v is bool:
		Settings.put(id, not bool(v))
	elif id == "net/character":
		Settings.put(id, 3.0 - float(v))
	elif v is float:
		var r: Array = RANGE.get(id, [0.0, 1.0, 0.1])
		Settings.put(id, clampf(snappedf(float(v) + by * float(r[2]), float(r[2])), float(r[0]), float(r[1])))
	else:
		var all: Array = CHOICES.get(id, Settings.RESOLUTIONS.keys() if id == "video/resolution" else [])
		if not all.is_empty():
			Settings.put(id, all[posmod(all.find(String(v)) + by, all.size())])


## Waiting for a key for `id`: true once this event was it, or gave up.
static func take(id: String, e: InputEvent) -> bool:
	if not e.is_pressed() or e.is_echo():
		return false
	var a := id.trim_prefix("key:")
	if e is InputEventKey:
		var k := (e as InputEventKey).physical_keycode if (e as InputEventKey).physical_keycode != KEY_NONE else (e as InputEventKey).keycode
		if k == KEY_ESCAPE:
			return true
		Settings.put_key(a, "" if k == KEY_BACKSPACE else "k%d" % k)
	elif e is InputEventMouseButton:
		Settings.put_key(a, "m%d" % (e as InputEventMouseButton).button_index)
	else:
		return false
	Controls.again()
	return true


static func reset_keys() -> void:
	for k: Array in KEYS:
		Settings.put_key(k[0], "")
	Controls.again()
