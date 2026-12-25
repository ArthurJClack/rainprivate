extends RefCounted
## The options, the same in the main menu and behind Esc: which there are, by page, what left and right do to them, and the keys.
## A new one is a row here and its default in data/settings_defaults.json.

const Look := preload("res://src/ui/look.gd")
const Controls := preload("res://src/view/controls.gd")

const PAGES := [["picture", "PICTURE"], ["sound", "SOUND"], ["controls", "MOUSE AND PAD"], ["keys", "KEYS"], ["play", "DRIVING AND HUD"]]
const ROWS := {
	"picture": [["video/fullscreen", "FULLSCREEN"], ["video/resolution", "RESOLUTION"], ["video/edges", "SMOOTH EDGES"], ["video/textures", "TEXTURES"], ["video/brightness", "BRIGHTNESS"], ["video/fov", "FIELD OF VIEW"],
		["video/sway", "CAMERA MOVEMENT"], ["video/vsync", "VSYNC"], ["video/ps2_filter", "PS2 LOOK"]],
	"sound": [["audio/master", "EVERYTHING"], ["audio/sfx", "EFFECTS"], ["audio/music", "CAR RADIO"], ["audio/city", "THE CITY AROUND YOU"], ["audio/steps", "FOOTSTEPS"]],
	"controls": [["aim/mouse", "MOUSE SPEED"], ["aim/scoped", "MOUSE SPEED AIMING"], ["aim/invert", "MOUSE UPSIDE DOWN"], ["aim/pad", "STICK SPEED"], ["aim/pad_invert", "STICK UPSIDE DOWN"], ["aim/slowdown", "STICK SLOWS ON PEOPLE"], ["aim/magnetism", "STICK FOLLOWS PEOPLE"]],
	"play": [["driving/handling", "HANDLING"], ["driving/auto_clutch", "AUTO CLUTCH"], ["driving/trailer", "TRAILER HELP"], ["driving/rumble", "RUMBLE"], ["map/turns", "SHOW WHEN TO TURN"], ["map/voice", "SAY WHEN TO TURN"], ["hud/show", "HUD"], ["hud/size", "TEXT SIZE"], ["hud/north_up", "MAP NORTH UP"], ["hud/cams", "CAMERA PICTURES"], ["hud/radio_words", "RADIO IN WORDS"], ["cams/share", "CREW SEES YOUR CAMERA"], ["game/blood", "BLOOD"]]}
const HINTS := {
	"video/edges": "TAKES THE STAIRS OUT OF SLANTED LINES. COSTS THE GRAPHICS CARD SOMETHING: TURN IT OFF FIRST IF THE GAME RUNS SLOWLY.",
	"video/resolution": "WHAT THE GAME IS DRAWN AT BEFORE IT FILLS YOUR SCREEN.",
	"video/fov": "HOW MUCH YOU SEE AT ONCE ON FOOT AND AT THE WHEEL.",
	"video/sway": "HOW MUCH THE CAMERA GOES ALONG WITH STEPS, LANDINGS AND BUMPS. 0% KEEPS IT STILL.",
	"video/vsync": "OFF: FASTER, BUT THE PICTURE CAN TEAR.",
	"audio/city": "THE HUM OF THE STREETS, GULLS, HORNS FAR OFF, THE NIGHT.",
	"aim/scoped": "ON TOP OF THE OTHER ONE, WHILE YOU AIM.",
	"hud/cams": "A SMALL PICTURE FROM EVERY CAMERA THAT SEES YOU.",
	"cams/share": "FRIENDS IN YOUR CREW MAY LOOK THROUGH YOUR BODY CAM.",
	"driving/trailer": "BACKING UP WITH A TRAILER, STEER WHERE THE TRAILER SHOULD GO. OFF: ALL BY HAND, THE WRONG WAY ROUND.",
	"driving/rumble": "TIRES, BUMPS AND GEARS THROUGH THE CONTROLLER WHILE YOU DRIVE.",
	"map/turns": "ARROWS OVER THE SMALL MAP WHILE YOU DRIVE TO A MARK.",
	"hud/show": "EVERYTHING SHOWS UP WHEN IT MATTERS AND GOES AGAIN. LESS: NO MAP, CARGO OR RADIO. NONE: NOTHING. U CHANGES IT IN THE GAME.",
	"hud/radio_words": "ON: WHAT THE POLICE SAY ON THE RADIO IS WRITTEN OUT, NOT ONLY A SYMBOL.",
	"hud/size": "HOW BIG THE TEXT, THE MAP AND THE PROMPTS ARE DRAWN.",
	"game/blood": "OFF: NO SPRAY, STAINS OR WOUNDS. WITNESSES STILL NOTICE A BLOODY JACKET.",
	"hud/north_up": "OFF: THE WAY YOU LOOK IS UP ON THE SMALL MAP.",
	"driving/handling": "ARCADE HELPS YOU CATCH A SLIDE. SIM LEAVES IT TO YOU. THE GEARBOX IS THE CAR'S OWN EITHER WAY.",
	"driving/auto_clutch": "WORKS THE PEDAL IN CARS WITH A STICK SHIFT. PICKING GEARS STAYS YOURS.",
	"keys": "ENTER, THEN THE NEW KEY OR MOUSE BUTTON. BACKSPACE GIVES BACK THE OLD ONE."}
## [least, most, step], for everything that isn't 0 .. 1 in tenths.
const RANGE := {"hud/size": [Look.LEAST, Look.MOST, 0.1], "video/fov": [55.0, 95.0, 1.0], "video/brightness": [0.6, 1.6, 0.05], "video/sway": [0.0, 1.5, 0.1], "aim/mouse": [0.1, 3.0, 0.05], "aim/scoped": [0.2, 2.0, 0.05], "aim/pad": [0.3, 2.5, 0.1]}
const CHOICES := {"video/textures": ["low", "high"], "driving/handling": ["arcade", "sim"], "video/edges": ["off", "2x", "4x"], "hud/show": ["full", "less", "none"]}
## What can be moved to another key: [action, what it is], a few that share one go together.
const KEYS := [["forward", "WALK FORWARD"], ["back", "WALK BACK"], ["left", "WALK LEFT"], ["right", "WALK RIGHT"], ["sprint", "RUN"], ["walk", "WALK SLOWLY"], ["jump", "JUMP, CLIMB"], ["crouch", "CROUCH"], ["prone", "LIE DOWN"], ["cover", "COVER"], ["use", "USE, TALK"],
	["enter", "GET IN, GET OUT"], ["fire", "SHOOT, HIT"], ["aim", "AIM"], ["reload", "RELOAD"], ["drop", "DROP, PUT DOWN"], ["holster", "GUN AWAY"], ["wheel", "GUN WHEEL"], ["shoulder", "OTHER SHOULDER"], ["view", "FIRST PERSON"], ["sling", "BAG ON THE BACK"], ["mask", "MASK"], ["outer", "JACKET, WARDROBE"],
	["focus", "FOCUS"], ["phone", "PHONE"], ["map", "MAP"], ["hud", "HUD"], ["throttle", "GAS"], ["brake", "BRAKE"], ["steer_left", "STEER LEFT"], ["steer_right", "STEER RIGHT"], ["handbrake", "HANDBRAKE"], ["gear_up", "GEAR UP"], ["gear_down", "GEAR DOWN"], ["clutch", "CLUTCH"], ["horn", "HORN"],
	["lights", "LIGHTS"], ["signal_left", "SIGNAL LEFT"], ["signal_right", "SIGNAL RIGHT"], ["hazards", "HAZARDS"], ["window", "WINDOW"], ["unhitch", "HITCH, UNHITCH"], ["radio", "RADIO"], ["engine", "ENGINE"], ["siren", "SIREN"], ["look_back", "LOOK BACK"]]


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
