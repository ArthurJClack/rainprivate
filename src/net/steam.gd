extends RefCounted
## Sessions over Steam: lobbies, invites, joining from the friends list, a lobby browser. Needs the GodotSteam addon in
## addons/godotsteam (not in the repository). Everything is looked up at run time, so without it this still parses and
## present() is false.

const LOBBY_FRIENDS := 1
const LOBBY_PUBLIC := 2
const GAME_KEY := "rainshadow"     # lobby data, so the browser only shows ours
const APP_ID := 480                # Valve's test app, until there is a real one

signal failed(why: String)
signal opened(peer: MultiplayerPeer, hosting: bool)
signal invited(lobby: int)         # an accepted invite, or "join game" in the friends list
signal listed()

var steam: Object = null
var ok := false
var error := ""
var lobby := 0
var lobbies: Array = []            # the browser's last answer: [{id, name, players, version}]
var _hosting := false
var _version := ""


static func present() -> bool:
	return Engine.has_singleton("Steam") and ClassDB.class_exists(&"SteamMultiplayerPeer")


func start(version: String) -> bool:
	if ok:
		return true
	if not present():
		error = "the Steam addon isn't installed"
		return false
	_version = version
	steam = Engine.get_singleton("Steam")
	OS.set_environment("SteamAppId", str(APP_ID))
	OS.set_environment("SteamGameId", str(APP_ID))
	# The signature moved between GodotSteam releases.
	var argc := 0
	for m: Dictionary in steam.get_method_list():
		if m.name == "steamInitEx":
			argc = (m.args as Array).size()
	var res: Variant = null
	match argc:
		0: res = steam.call("steamInitEx")
		1: res = steam.call("steamInitEx", false)
		2: res = steam.call("steamInitEx", APP_ID, false)
		_: res = steam.call("steamInitEx", false, APP_ID, false)
	if not res is Dictionary or int((res as Dictionary).get("status", 1)) != 0:
		error = "Steam didn't start. Is it running?"
		return false
	ok = true
	steam.connect("lobby_created", _created)
	steam.connect("lobby_joined", _joined)
	steam.connect("lobby_match_list", _list)
	steam.connect("join_requested", func(id: int, _friend: int) -> void: invited.emit(id))
	# Started by an invite while the game was closed: +connect_lobby <id>
	var args := OS.get_cmdline_args()
	for i in args.size() - 1:
		if args[i] == "+connect_lobby" and args[i + 1].is_valid_int():
			invited.emit.call_deferred(int(args[i + 1]))
	return true


func poll() -> void:
	if ok:
		steam.call("run_callbacks")


func persona() -> String:
	return String(steam.call("getPersonaName")) if ok else ""


func host(friends_only: bool, max_players: int) -> void:
	_hosting = true
	steam.call("createLobby", LOBBY_FRIENDS if friends_only else LOBBY_PUBLIC, max_players)


func join(id: int) -> void:
	_hosting = false
	steam.call("joinLobby", id)


func leave() -> void:
	if ok and lobby != 0:
		steam.call("leaveLobby", lobby)
	lobby = 0
	_hosting = false


func invite() -> void:
	if ok and lobby != 0:
		steam.call("activateGameOverlayInviteDialog", lobby)


func browse() -> void:
	if ok:
		steam.call("addRequestLobbyListStringFilter", GAME_KEY, "1", 0)       # 0 = equal
		steam.call("requestLobbyList")


func _created(result: int, id: int) -> void:
	if result != 1:
		failed.emit("Steam couldn't make a lobby (%d)" % result)
		return
	lobby = id
	steam.call("setLobbyJoinable", id, true)
	steam.call("setLobbyData", id, GAME_KEY, "1")
	steam.call("setLobbyData", id, "name", persona())
	steam.call("setLobbyData", id, "version", _version)
	_open(["create_host", 0], ["host_with_lobby", id], true)


func _joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if _hosting:
		return                         # the host "joins" its own lobby too
	if response != 1:
		failed.emit("couldn't join the lobby (%d)" % response)
		return
	lobby = id
	_open(["create_client", int(steam.call("getLobbyOwner", id)), 0], ["connect_lobby", id], false)


## Two families of GodotSteam name these differently.
func _open(a: Array, b: Array, hosting: bool) -> void:
	var p: MultiplayerPeer = ClassDB.instantiate(&"SteamMultiplayerPeer")
	var how := a if p.has_method(String(a[0])) else b
	var err := int(p.callv(String(how[0]), how.slice(1)))
	if err != OK:
		failed.emit("Steam networking didn't start (%s)" % error_string(err))
		return
	opened.emit(p, hosting)


func _list(ids: Array) -> void:
	lobbies = []
	for id: int in ids:
		lobbies.append({"id": id, "name": String(steam.call("getLobbyData", id, "name")),
			"players": int(steam.call("getNumLobbyMembers", id)), "version": String(steam.call("getLobbyData", id, "version"))})
	listed.emit()
