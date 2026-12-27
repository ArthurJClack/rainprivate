extends Control
## BUSTED: an arrest ends the attempt. The color runs out of the picture, the word slams down with what it cost, everything
## goes dark, and it gets light again outside the station. Only our own screen: the world goes on for everybody else.
## The host says when it starts and when we are out (police.gd `noted`: arrested, out). Drawn with the HUD off, too.
## Dying is the same in white, LIGHTS OUT, and it gets light again where one wakes up (play.gd: died, out).

const Look := preload("res://src/ui/look.gd")
const Icons := preload("res://src/ui/icons.gd")
const Locks := preload("res://src/view/locks_view.gd")
const Cost := preload("res://src/core/cost.gd")
const SHADER := preload("res://src/ui/busted.gdshader")
const KINDS := {"arrested": ["BUSTED", "cuffs", Look.LOW], "died": ["LIGHTS OUT", "skull", Look.INK]}
const WORD_AT := 0.45              # s until the word lands
const SUM_AT := 1.15
const DARK_AT := 3.9               # police.gd JAIL and combat.gd DOWN_FOR are a second later
const DARKENS := 0.7               # s
const HOLDS := 0.5                 # s it stays dark once we are out, for the ground to be there
const WAITS := 6.0                 # s it waits for the ground at most
const LIGHTENS := 0.9              # s
const LOST := 14.0                 # s until it gives up on being let out

var standing := true               # is there ground under us?
var t := -1.0                      # s since the cuffs, below 0: not busted
var _out := -1.0                   # s since we are out
var _light := -1.0                 # s since it gets light again
var _sum := 0
var _kind := "arrested"
var _sounds := {}                  # kind -> what it sounds like
var _back := ColorRect.new()
var _word := Control.new()
var _voice := AudioStreamPlayer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var m := ShaderMaterial.new()
	m.shader = SHADER
	_back.material = m
	for c: Control in [_back, _word]:
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_word.draw.connect(_draw_word)
	_voice.bus = &"SFX"
	_voice.volume_db = -4.0
	add_child(_voice)
	if DisplayServer.get_name() != "headless":      # now, not in the middle of an arrest
		for k: String in KINDS:
			_sounds[k] = Locks._wav(2.6, _hit.bind(k == "arrested"))


func note(what: String, sum: int) -> void:
	if KINDS.has(what):
		_kind = what
		t = 0.0
		_out = -1.0
		_light = -1.0
		_sum = sum
		visible = true
		if _sounds.has(what):
			_voice.stream = _sounds[what]
			_voice.play()
	elif what == "out" and t >= 0.0:
		_out = 0.0


## Does it have the screen to itself? Not any more while it gets light again.
func on() -> bool:
	return t >= 0.0 and _light < 0.0


## 0 .. 1
func dark() -> float:
	if t < 0.0:
		return 0.0
	return 1.0 - smoothstep(0.0, LIGHTENS, _light) if _light >= 0.0 else smoothstep(DARK_AT, DARK_AT + DARKENS, t)


func _process(delta: float) -> void:
	if t < 0.0:
		return
	t += delta
	if _light >= 0.0:
		_light += delta
		if _light >= LIGHTENS:
			t = -1.0
			visible = false
			return
	elif _out >= 0.0:
		_out += delta
		if dark() >= 1.0 and _out > HOLDS and (standing or _out > WAITS):
			_light = 0.0
	elif t > LOST:
		_light = 0.0
	var gray := smoothstep(0.0, 0.5, t) if _light < 0.0 else 0.0
	var m := _back.material as ShaderMaterial
	m.set_shader_parameter(&"gray", gray)
	m.set_shader_parameter(&"near", 0.07 * smoothstep(0.0, DARK_AT + DARKENS, t) if _light < 0.0 else 0.0)
	m.set_shader_parameter(&"flash", 0.55 * exp(-(t - WORD_AT) * 9.0) if t >= WORD_AT else 0.0)
	m.set_shader_parameter(&"dark", dark())
	_word.visible = _light < 0.0
	_word.queue_redraw()


func _draw_word() -> void:
	if t < WORD_AT:
		return
	var t0 := Cost.begin()
	var k := Look.k(self)
	var mid := size * Vector2(0.5, 0.34)
	var a := 1.0 - dark()
	var lands := clampf((t - WORD_AT) / 0.16, 0.0, 1.0)
	var big := 128.0 * k * (1.0 + 0.7 * (1.0 - lands) * (1.0 - lands))
	Look.write(_word, String(KINDS[_kind][0]), mid + Vector2(0.0, big * Look.CAP * 0.5), big, Color(KINDS[_kind][2] as Color, a * lands), 0)
	var s := smoothstep(SUM_AT, SUM_AT + 0.3, t) * a
	if s > 0.0:
		var h := 34.0 * k
		var r := 17.0 * k
		var label := "-$%d" % _sum if _sum > 0 else ""
		var wide := r * 2.0 + (9.0 * k + Look.wide(label, h) if label != "" else 0.0)
		var at := mid + Vector2(-wide * 0.5, 92.0 * k)
		Icons.ring(_word, String(KINDS[_kind][1]), at + Vector2(r, 0.0), r, Color(Look.INK, s), -1.0)
		Look.write(_word, label, at + Vector2(r * 2.0 + 9.0 * k, h * 0.35), h, Color(Look.INK, s))
	Cost.end(&"hud", t0)


## Two clicks of the cuffs, then the word: a low blow and a door far down a corridor.
static func _hit(s: float, d: RandomNumberGenerator, cuffs: bool) -> float:
	var out := 0.0
	for at: float in [0.02, 0.17]:
		if cuffs and s > at:
			var u := s - at
			out += (sin(u * TAU * 2300.0) * 0.18 + (d.randf() - 0.5) * 0.3) * exp(-u * 75.0)
	var v := s - WORD_AT
	if v > 0.0:
		out += sin(TAU * (46.0 * v + 34.0 * (1.0 - exp(-v * 14.0)) / 14.0)) * exp(-v * 2.4) * 0.62
		out += (d.randf() - 0.5) * exp(-v * 26.0) * 0.5
		out += (sin(v * TAU * 143.0) * 0.6 + sin(v * TAU * 395.0) * 0.3) * exp(-v * 3.6) * 0.16
	return out
