extends RefCounted
## The C++ car physics core (addons/sbr_native, source in native/): the same maths as wheel.gd and
## drivetrain.gd, compiled. Found by name at run time, so nothing here needs the library to parse:
## no library for this platform, an old one (the buffer layouts differ: `abi`), SBR_NATIVE=0 or
## `enabled = false` and the scripts do the work as they always did.
## (No class_name: preload("res://src/vehicles/car/native/native.gd").)

const L := preload("res://src/vehicles/car/native/layout.gd")
const DIR := "res://addons/sbr_native"

## Kill switch, live: benches and tests flip it to compare the two paths in one run.
static var enabled := true
## Self-check (SBR_NATIVE_CHECK=1, native_parity_test): the scripts stay in charge, the core is run
## beside them on the same inputs every tick and every number it gives is compared to theirs.
static var check := false
static var checked := 0          # numbers compared
static var differ := 0           # ... that weren't the same to the last bit
static var worst := 0.0          # biggest relative difference seen
static var worst_at := ""
static var _core: RefCounted
static var _tried := false


## The core, or null when the scripts should do the work.
static func core() -> RefCounted:
	if not _tried:
		_load()
	return _core if enabled else null


## Check mode: one number from the core against the scripts'.
static func same(what: String, native: float, script: float) -> void:
	checked += 1
	if native == script or (is_nan(native) and is_nan(script)):
		return
	differ += 1
	var rel := absf(native - script) / maxf(maxf(absf(native), absf(script)), 1e-12)
	if is_nan(rel) or rel > worst:
		worst = INF if is_nan(rel) else rel
		worst_at = "%s: core %s, scripts %s" % [what, String.num(native, 17), String.num(script, 17)]


## Whether the library was found and matches (whatever `enabled` says).
static func available() -> bool:
	if not _tried:
		_load()
	return _core != null


## One line for logs: which path the physics is on, and why.
static func status() -> String:
	if not _tried:
		_load()
	if _core == null:
		return "scripts (%s)" % _why
	return "c++ core, abi %d, self-test %s" % [L.ABI, self_test] if enabled else "scripts (switched off)"


static var _why := "not looked for yet"
static var self_test := ""       # the start-up self-test's result, for logs
const SELF_CASES := 120
const SELF_TOL := 1e-9


## This platform's library file in the source tree ("" = none; an export keeps it next to the exe instead).
static func _lib_file() -> String:
	var lib := "%s.%s" % [OS.get_name().to_lower(), Engine.get_architecture_name()]
	var ext := {"windows.x86_64": "dll", "linux.x86_64": "so", "macos.arm64": "dylib", "macos.x86_64": "dylib"}
	if not ext.has(lib):
		return ""
	var e: String = ext[lib]
	if lib.begins_with("macos."):
		lib = "macos.universal"   # one file for Apple Silicon + Intel (native/build_macos.sh)
	var f := "%s/bin/sbr_native.%s.%s" % [DIR, lib, e]
	return f if FileAccess.file_exists(f) else ""


## Whether there is a library to use here at all (found in the tree, or already loaded by the engine).
static func has_library() -> bool:
	return ClassDB.class_exists(&"SbrNative") or _lib_file() != ""


## The library itself whatever `enabled` says (the parity test), or null.
static func raw() -> RefCounted:
	if not _tried:
		_load()
	return _core


static func _load() -> void:
	_tried = true
	_core = null
	if OS.get_environment("SBR_NATIVE") == "0":
		_why = "SBR_NATIVE=0"
		return
	if not ClassDB.class_exists(&"SbrNative"):
		# Run from source in a folder the editor hasn't scanned since the library arrived (a fresh
		# checkout, the AI lab's copy, a headless box): the engine's list of extensions doesn't have
		# it yet, so it is loaded here. (Exports always list it.)
		if _lib_file() != "" and not GDExtensionManager.is_extension_loaded(DIR + "/sbr_native.gdextension"):
			GDExtensionManager.load_extension(DIR + "/sbr_native.gdextension")
	if not ClassDB.class_exists(&"SbrNative") or not ClassDB.can_instantiate(&"SbrNative"):
		_why = "no library for this platform"
		return
	var o: Variant = ClassDB.instantiate(&"SbrNative")
	if not (o is RefCounted):
		_why = "library didn't start"
		return
	var c: RefCounted = o
	var abi: int = c.call(&"abi")
	if abi != L.ABI:
		_why = "library is abi %d, the scripts are %d" % [abi, L.ABI]
		return
	# The self-test: a few hundred random cars through the library and through the scripts. On the
	# machines it was built against every number is the same to the last bit; another maths library
	# (pow, exp, sin...) may round a last digit differently, which is fine. Anything more and this
	# machine drives on the scripts.
	_core = c
	var t0 := Time.get_ticks_msec()
	var p: RefCounted = load("res://src/vehicles/car/native/parity.gd").new()
	p.set("tol", SELF_TOL)
	var ok: bool = p.call("run", c, SELF_CASES, 20261119)
	self_test = "%d numbers, %d differ in the last digits (worst %s), %d ms" % [int(p.get("compared")), int(p.get("differ")),
		String.num(float(p.get("worst")), 17), Time.get_ticks_msec() - t0]
	if not ok:
		_core = null
		_why = "self-test failed: %s" % String(p.get("first"))
		push_warning("sbr_native: %s - driving on the scripts" % _why)
		return
	check = OS.get_environment("SBR_NATIVE_CHECK") == "1"
