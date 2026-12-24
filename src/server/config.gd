extends RefCounted
## server.cfg, next to the world it is about. Written with its defaults the first time.

const DEFAULTS := {
	"port": [27490, "the port players come in on"],
	"slots": [24, "players at a time, up to 100; the others wait in line"],
	"name": ["PORT HALLOWAY", "what players see"],
	"password": ["", "empty: anyone who has the address"],
	"banned": [[], "names, or accounts as the console lists them"],
	"town": ["halloway", "which map: halloway is the whole city, waterfront just its first district"],
	"day_minutes": [48.0, "real minutes in a day of the world"],
	"restart": ["04:00", "every day at this time of this machine's clock, with ten minutes' notice. Empty: never"],
	"snapshot_minutes": [10.0, "between two full copies of the world"],
	"backup_to": ["", "a folder, on another drive if there is one: a copy of the world after every restart"],
	"backups": [14, "how many of those to keep"],
	"linger": [10.0, "s a body stays when its player leaves, six times that with the police behind it"],
	"console_port": [27491, "orders from RainshadowServer.exe or nc, from this machine only. 0: none"],
}

var path := ""
var values: Dictionary = {}


func _init(p_path: String) -> void:
	path = p_path
	var c := ConfigFile.new()
	var known := c.load(path) == OK
	for k: String in DEFAULTS:
		var usual: Variant = DEFAULTS[k][0]
		var v: Variant = c.get_value("server", k, usual)
		values[k] = v if typeof(v) == typeof(usual) or v is int and usual is float else usual
	if not known:
		save()


func save() -> void:
	var out := "; The world server. It reads this when it starts.\n\n[server]\n"
	for k: String in DEFAULTS:
		if DEFAULTS[k][1] != "":
			out += "\n; %s\n" % DEFAULTS[k][1]
		out += "%s=%s\n" % [k, var_to_str(values[k])]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(out)


func of(key: String) -> Variant:
	return values[key]
