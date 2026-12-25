extends RefCounted
## Finding one's way on the phone: the first page with the icons, the pages of an app one behind the other, what is picked on
## each, notifications, and writing. No pixels and no rules: src/ui/phone_screen.gd shows it, src/phone/phone.gd has the apps.

const Phone := preload("res://src/phone/phone.gd")
const ACROSS := 3                  # icons in a row
const FRESH := 9.0                 # s a notification can be opened with the button that takes the phone out

signal moved()                     # something looks different
const LETTERS := " abcdefghijklmnopqrstuvwxyz0123456789.,!?'-"      # what a controller goes through, up and down

var phone: Phone
var on := false                    # it is in our hand
var app := ""                      # "" = the first page
var stack: Array = []              # [[page, argument, picked row], ...], the last one is on top
var page: Dictionary = {}
var pick := 0                      # a row that can be pressed, or an icon
var typing: Dictionary = {}        # {what, hint, arg, text} while something is written
var slide := 0                     # rows to go up or down where nothing more can be picked; whoever draws takes it
var notes: Array = []              # [{app, title, text, go, at (s)}, ...] newest first
var _time := 0.0


func setup(p_phone: Phone) -> void:
	phone = p_phone
	phone.changed.connect(func(which: String) -> void:
		if which == app or app == "":
			refresh())
	phone.buzzed.connect(_buzz)


func _buzz(which: String, title: String, text: String, go: Array) -> void:
	notes.push_front({"app": which, "title": title, "text": text, "go": go, "at": _time, "seen": on})
	notes.resize(mini(notes.size(), 12))
	moved.emit()


## The newest one, as long as it is on the screen: what is shown when the phone is away, or over the page when it isn't.
func fresh() -> Dictionary:
	return notes[0] if not notes.is_empty() and _time - float(notes[0].at) < FRESH else {}


func step(delta: float) -> void:
	var was := not fresh().is_empty()
	_time += delta
	if was and fresh().is_empty():
		moved.emit()


## The button that takes it out: straight to what just came in, if something did.
func take() -> void:
	on = true
	var n := fresh()
	if not n.is_empty() and not bool(n.seen):
		n.seen = true
		notes[0].at = -99.0
		if not (n.go as Array).is_empty():
			stack.clear()
			run(n.go, String(n.app))
			return
	refresh()


func put_away() -> void:
	on = false
	typing = {}
	moved.emit()


func _app() -> RefCounted:
	return phone.apps.get(app)


func open(id: String, name_: String = "", arg: Variant = null) -> void:
	app = id
	stack.clear()
	var f: Array = _app().call(&"first")
	stack.append([f[0], f[1], 0])
	if name_ != "" and name_ != String(f[0]):
		stack.append([name_, arg, 0])
	pick = 0
	refresh()
	_settle()


## The page again, with what is new on it.
func refresh() -> void:
	if app != "" and not stack.is_empty():
		var top: Array = stack[-1]
		page = _app().call(&"page", String(top[0]), top[1])
		if page.is_empty():            # it isn't there any more
			back()
			return
		pick = clampi(pick, 0, maxi(live().size() - 1, 0))
	moved.emit()


## A thread is read from its end, everything else from the top.
func _settle() -> void:
	if bool(page.get("end", false)):
		pick = maxi(live().size() - 1, 0)
		moved.emit()


## The rows a press does something on, by number.
func live() -> Array:
	var out: Array = []
	var rows: Array = page.get("rows", [])
	for i in rows.size():
		if not (rows[i].get("go", []) as Array).is_empty():
			out.append(i)
	return out


func picked() -> int:
	var l := live()
	return l[pick] if pick < l.size() else -1


func move(x: int, y: int) -> void:
	if not typing.is_empty():
		return
	if app == "":
		pick = clampi(pick + x + y * ACROSS, 0, phone.apps.size() - 1)
	elif x != 0:
		_tab(x)
		return
	else:
		var n := live().size()
		if pick + y < 0 or pick + y >= n:
			slide += y
		else:
			pick += y
	moved.emit()


func _tab(by: int) -> void:
	var tabs: Array = page.get("tabs", [])
	if tabs.is_empty():
		return
	var i := 0
	for k in tabs.size():
		if tabs[k][0] == stack[-1][0]:
			i = k
	stack[-1] = [tabs[posmod(i + by, tabs.size())][0], null, 0]
	pick = 0
	refresh()
	_settle()


func choose() -> void:
	if not typing.is_empty():
		_send()
	elif app == "":
		open(String(phone.apps.keys()[pick]))
	elif picked() >= 0:
		run(page.rows[picked()].go, app)


## What a row does. from: the app it is in.
func run(go: Array, from: String) -> void:
	match String(go[0]):
		"go":
			if app != from or stack.is_empty():
				open(from, String(go[1]), go[2] if go.size() > 2 else null)
				return
			stack[-1][2] = pick
			stack.append([String(go[1]), go[2] if go.size() > 2 else null, 0])
			pick = 0
			refresh()
			_settle()
		"app":
			open(String(go[1]), String(go[2]), go[3] if go.size() > 3 else null)
		"ask":
			phone.ask(from, String(go[1]), go[2] if go.size() > 2 else null)
		"do":
			_did(from, String(go[1]), go[2] if go.size() > 2 else null)
		"back":
			back()
		"type":
			typing = {"what": String(go[1]), "hint": String(go[2]), "arg": go[3] if go.size() > 3 else null, "text": "", "app": from}
			moved.emit()
		"call":
			open("burnr", "call", go[1])
			phone.ask("burnr", "call", go[1])
		"route":
			if phone.crew != null:
				phone.crew.call(&"put", go[1])
			open("waypoint")


func _did(from: String, what: String, arg: Variant) -> void:
	var then: Array = phone.apps[from].call(&"did", what, arg)
	if then.is_empty():
		refresh()
	else:
		run(then, from)


## One step back. false: there was none, the phone can go away.
func back() -> bool:
	if not typing.is_empty():
		typing = {}
	elif app == "":
		return false
	elif stack.size() > 1:
		var gone: Array = stack.pop_back()
		if String(gone[0]) == "call":
			phone.ask("burnr", "hang_up")
		pick = int(stack[-1][2])
		refresh()
		return true
	else:
		pick = maxi(phone.apps.keys().find(app), 0)
		app = ""
		stack.clear()
		page = {}
	moved.emit()
	return true


# ----------------------------------------------------------------------------------------------------------------- writing
func letter(s: String) -> void:
	if not typing.is_empty() and String(typing.text).length() < Phone.LONGEST:
		typing.text = String(typing.text) + s
		moved.emit()


## Writing with a controller: the last letter turns into the one after it, or the one before.
func roll(by: int) -> void:
	if typing.is_empty():
		return
	var text := String(typing.text)
	var at := LETTERS.find(text.right(1).to_lower()) if text != "" else (0 if by > 0 else 1)
	var c := LETTERS[posmod(at + by, LETTERS.length())]
	typing.text = text.left(-1) + (c.to_upper() if text.length() < 2 else c)
	moved.emit()


func rub_out() -> void:
	if not typing.is_empty():
		typing.text = String(typing.text).left(-1)
		moved.emit()


func _send() -> void:
	var text := Phone.clean(typing.text)
	var t := typing
	typing = {}
	if text != "":
		if String(t.what).begins_with("="):          # stays on this machine
			_did(String(t.app), String(t.what).trim_prefix("="), [text, t.arg])
		else:
			phone.ask(String(t.app), String(t.what), [text, t.arg])
	moved.emit()
