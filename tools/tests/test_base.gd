extends Node
## Base for the headless tests: check() what should hold, then done(). Prints FAIL lines or "<NAME> TEST: PASS";
## the exit code is the number of failures.

var fails := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL: ", what)


func note(text: String) -> void:
	print("  ", text)


func done(system: String) -> void:
	if checks == 0:
		check(false, "the test checked nothing")
	print("%s TEST: %s" % [system, "PASS (%d checks)" % checks if fails == 0 else "FAIL (%d of %d)" % [fails, checks]])
	get_tree().quit(mini(fails, 100))


static func p95(values: PackedFloat32Array) -> float:
	var s := values.duplicate()
	s.sort()
	return s[int(s.size() * 0.95)] if s.size() > 0 else 0.0
