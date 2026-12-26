extends RefCounted
## One app on the phone. What a page shows is data: {title, rows: [...], tabs: [[page, label], ...], empty: what it says without
## any rows, map: true for the map on top}. The shell (src/phone/shell.gd) walks through the rows, src/ui/phone_screen.gd draws
## them, and neither knows any app. A row is made with one of the functions below; `go` in it is what a press does:
##
##   ["go", page, argument]        a page further in
##   ["app", app, page, argument]  into another app
##   ["ask", what, argument]       tells the host: asked() there
##   ["type", what, hint, argument]  writes something, then the same with [text, argument]
##   ["do", what, argument]        something on this machine only: did()
##   ["call", who]                 rings them (Burnr)
##   ["route", Vector3, name]      sets our mark there
##
## page(), pages(), did() and got() are for the machine that holds the phone, asked(), second() and welcome() for the host.

const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Bank := preload("res://src/economy/bank.gd")

var phone: Node                    # src/phone/phone.gd
var id := ""
var row: Dictionary = {}           # of data/phone/<id>.json


func start() -> void:
	pass


func stop() -> void:
	pass


## What it opens with: [page, argument].
func first() -> Array:
	return ["home", null]


func page(_name: String, _arg: Variant) -> Dictionary:
	return {"title": "", "rows": []}


## Every page there is to see right now, as [name, argument], for the test and for prying eyes.
func pages() -> Array:
	return [first()]


## The number on its icon.
func badge() -> int:
	return 0


## May say where to go from here, like a row.
func did(_what: String, _arg: Variant) -> Array:
	return []


## From the host.
func got(_what: String, _x: Variant) -> void:
	pass


func asked(_peer: int, _what: String, _arg: Variant) -> void:
	pass


## Host: once a second.
func second() -> void:
	pass


## Host: somebody joined, or we ourselves.
func welcome(_peer: int) -> void:
	pass


# --------------------------------------------------------------------------------------------------------------- the rows
static func line(text: String, sub: String = "", right: String = "", go: Array = [], dot: bool = false) -> Dictionary:
	return {"t": "line", "text": text, "sub": sub, "right": right, "go": go, "dot": dot}


static func head(text: String) -> Dictionary:
	return {"t": "head", "text": text}


static func big(text: String, sub: String = "") -> Dictionary:
	return {"t": "big", "text": text, "sub": sub}


## Who we talk to, on the page of a call. rings: nobody has picked up yet.
static func caller(text: String, sub: String, rings: bool) -> Dictionary:
	return {"t": "caller", "text": text, "sub": sub, "rings": rings}


static func words(text: String) -> Dictionary:
	return {"t": "words", "text": text}


static func button(text: String, go: Array, off: bool = false) -> Dictionary:
	return {"t": "button", "text": text, "go": go if not off else [], "off": off}


## A button that ends something.
static func end(text: String, go: Array) -> Dictionary:
	return button(text, go).merged({"ends": true})


static func bubble(text: String, mine: bool) -> Dictionary:
	return {"t": "bubble", "text": text, "mine": mine}


static func post(who: String, handle: String, text: String, right: String, foot: String, go: Array = []) -> Dictionary:
	return {"t": "post", "who": who, "handle": handle, "text": text, "right": right, "foot": foot, "go": go}


# ------------------------------------------------------------------------------------------------------------------ words
static func money(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-$" if n < 0 else "$") + s + out


## "2 min", "3 h", "Tue": how long ago in the game's time.
static func ago(at: float) -> String:
	var s := Clock.game_s - at
	if s < 90.0:
		return "now"
	if s < 3600.0:
		return "%d min" % int(s / 60.0)
	if s < 86400.0:
		return "%d h" % int(s / 3600.0)
	return "%d d" % int(s / 86400.0)


static func far(m: float) -> String:
	var ft := m * 3.28084
	return "%d ft" % (roundi(ft / 10.0) * 10) if ft < 1000.0 else "%.1f mi" % (ft / 5280.0)


## Names are written in capitals on signs: "SALT & IRON" -> "Salt & Iron".
static func title(s: String) -> String:
	var out := PackedStringArray()
	for w in s.to_lower().split(" "):
		out.append(w.left(1).to_upper() + w.substr(1))
	return " ".join(out)


static func pick(list: Array, dice: RandomNumberGenerator) -> String:
	return String(list[dice.randi() % list.size()])
