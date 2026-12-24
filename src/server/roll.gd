extends RefCounted
## Who may come in, and as whom. An account is whoever holds a secret (their game made it; only its hash is kept here), with
## a character or two. A character has a number for good, which is its player's number whenever it is here, so everything the
## world remembers about it stays true. In the save: Game.state.accounts and .characters.

const Ids := preload("res://src/core/ids.gd")
const FIRST := 2                   # 1 is whoever sits at the keyboard of a world that isn't a server's
const LAST := 250                  # a number has to fit in a byte (src/vehicles/cars.gd look())
const EACH := 2                    # characters

var most := 24                     # players at a time
var password := ""
var banned: Array = []             # names and account hashes
var here := Callable()             # () -> Array of numbers in the world
var _queue: Array = []             # [account, when it last asked (ms)]


static func hash_of(secret: String) -> String:
	return secret.sha256_text().left(32)


## {n, name} or {refuse}. Their account and character are made on the first visit.
func admit(hello: Dictionary, now: int) -> Dictionary:
	if password != "" and String(hello.password) != password:
		return {"refuse": "PASSWORD: this world wants one, or another one"}
	if String(hello.secret).length() < 16:
		return {"refuse": "that didn't sound like this game"}
	var key := hash_of(hello.secret)
	var called := clean(hello.name)
	if banned.has(key) or banned.has(called):
		return {"refuse": "you are not welcome here"}
	var accounts: Dictionary = Game.state.accounts
	var a: Dictionary = accounts.get(key, {})
	var slot := clampi(int(hello.character), 0, EACH - 1)
	var n := int((a.get("slots", []) as Array)[slot]) if a.has("slots") else 0
	var others: Array = here.call()
	if a.has("slots"):                     # one account, one body
		for m: int in a.slots:
			if m != 0 and m != n and others.has(m):
				return {"refuse": "your other character is still out there, give it a moment"}
	if not others.has(n) and not _turn(key, others.size(), now):
		return {"refuse": "QUEUE %d" % (_place(key) + 1)}
	if a.is_empty():
		a = {"slots": [0, 0], "name": called, "made": int(Time.get_unix_time_from_system())}
		accounts[key] = a
	a.name = called
	if n == 0:
		n = _free()
		if n == 0:
			return {"refuse": "every place in this world is taken"}
		a.slots[slot] = n
		Game.state.characters[n] = {"name": called, "account": key, "at": null}
	(Game.state.characters[n] as Dictionary).name = called
	return {"n": n, "name": called}


static func clean(called: String) -> String:
	var s := ""
	for c in called.strip_edges().left(24):
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			s += c
	return s if s != "" else "SOMEBODY"


static func _free() -> int:
	for n in range(FIRST, LAST + 1):
		if not Game.state.characters.has(n):
			return n
	return 0


## Is there room for them now? Whoever asked first goes first; whoever stops asking loses their place.
func _turn(key: String, count: int, now: int) -> bool:
	for i in range(_queue.size() - 1, -1, -1):
		if now - int(_queue[i][1]) > 20_000 and _queue[i][0] != key:
			_queue.remove_at(i)
	var i := _place(key)
	if i < 0:
		_queue.append([key, now])
		i = _queue.size() - 1
	_queue[i][1] = now
	if i >= most - count:
		return false
	_queue.remove_at(i)
	return true


func _place(key: String) -> int:
	for i in _queue.size():
		if _queue[i][0] == key:
			return i
	return -1
