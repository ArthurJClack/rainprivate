extends RefCounted
## What is said through a car's window when the police have stopped it, as rules without a world: the officer has a mood and a
## suspicion, whoever sits at the wheel answers, and at the end they drive on, pay, or have the trunk looked at. The one
## asking is src/police/stops.gd. Lines and numbers: data/police/window.json.
##
##   PAPERS    what now? hand them over, talk, slip a bill in between, or say nothing
##   LOOK      "mind if I look in the back?" let them, or refuse
##   DOG       no reason to search and no permission: a dog walks round the car
##   SEARCH    the lid is up
##   DONE      `end` says how

enum Step { PAPERS, LOOK, DOG, SEARCH, DONE }

const TABLE := "res://data/police/window.json"
const PATIENCE := 9.0              # s until no answer is an answer

static var _rows: Dictionary = {}

var step := Step.PAPERS
var why := ""                      # what they were stopped for
var end := ""                      # warning, ticket, free, arrest
var crime := ""                    # what the arrest is for: bribery, car_theft; whatever is in the trunk is the caller's to say
var suspicion := 0.0               # 0 .. 1
var mood := 0.5                    # 0 sour .. 1 kind
var cause := false                 # they may search without asking
var smell := 0.0                   # 0 .. 1 how much there is to notice
var loaded := false                # is there something to find
var hot := false                   # the car is reported stolen, and it shows once the papers are run
var fake := 1.0                    # how good their papers are, 1 = their own
var wanted := false                # so is the driver
var search := 0.0                  # 0 .. 1, how often this agency wants to see the trunk for no reason
var priors := 0
var corrupt := 0.0                 # 0 .. 1, of the agency
var dog_near := true
var bribe := 0                     # $ on offer
var said := ""                     # what the officer says now: a key of the lines
var t := 0.0                       # s in this step
var talked := false
var dice: RandomNumberGenerator


static func rows() -> Dictionary:
	if _rows.is_empty():
		_rows = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _rows


## x: {why, smell, loaded, hot, priors, corrupt, open: the load lies in plain view}
func begin(x: Dictionary, p_dice: RandomNumberGenerator) -> void:
	dice = p_dice
	why = String(x.why)
	smell = float(x.get("smell", 0.0))
	loaded = bool(x.get("loaded", false))
	hot = bool(x.get("hot", false))
	priors = int(x.get("priors", 0))
	corrupt = float(x.get("corrupt", 0.0))
	wanted = bool(x.get("wanted", false))
	fake = float(x.get("papers", 1.0))
	search = float(x.get("search", 0.0))
	dog_near = bool(x.get("dog", true))
	mood = dice.randf_range(0.15, 0.9)
	if float(x.get("mood", -1.0)) >= 0.0:
		mood = float(x.mood)
	suspicion = float((rows().start as Dictionary).get(why, 0.1)) + minf(priors * 0.12, 0.36)
	bribe = int(rows().bribe[0]) + int(rows().bribe[1]) * int(suspicion > 0.4)
	if bool(x.get("open", false)) and loaded or dice.randf() < smell:
		cause = true
	said = "license_" + why if (rows().lines as Dictionary).has("license_" + why) else "license"


## What there is to answer, in the order of the keys. money: what they have on them.
func options(money: int) -> Array:
	match step:
		Step.PAPERS:
			var out := ["papers", "talk"]
			if money >= bribe:
				out.append("bribe")
			out.append("silent")
			return out if not talked else out.filter(func(o: String) -> bool: return o != "talk")
		Step.LOOK:
			return ["let", "refuse"]
	return []


## The answer. True when it was one.
func answer(what: String) -> bool:
	if step == Step.PAPERS:
		match what:
			"papers":
				suspicion -= 0.08
				if fake < 1.0 and dice.randf() > fake:
					crime = "false_papers"
					_finish("arrest", "fake")
					return true
				if fake < 1.0:         # somebody nobody is looking for
					wanted = false
				_judge()
				return true
			"talk":
				talked = true
				if dice.randf() < 0.25 + mood * 0.5 - suspicion * 0.35:
					suspicion -= 0.15
					mood = minf(mood + 0.25, 1.0)
					said = "charmed"
				else:
					suspicion += 0.12
					mood = maxf(mood - 0.2, 0.0)
					said = "annoyed"
				t = 0.0
				return true
			"bribe":
				if dice.randf() < corrupt * (1.6 - suspicion):
					_finish("paid", "bribed")
				else:
					crime = "bribery"
					_finish("arrest", "insulted")
				return true
			"silent":
				suspicion += 0.15
				mood = maxf(mood - 0.15, 0.0)
				_judge()
				return true
	elif step == Step.LOOK:
		match what:
			"let":
				_go(Step.SEARCH, "open")
				return true
			"refuse":
				# Nobody has to. It makes them wonder, and there may be a dog.
				suspicion += 0.1
				if dog_near and dice.randf() < 0.35 + suspicion:
					_go(Step.DOG, "dog")
				else:
					_finish(_ticket(), "go")
				return true
	return false


## The papers are back: what now?
func _judge() -> void:
	if hot:
		crime = "car_theft"
		_finish("arrest", "stolen")
	elif wanted:
		_finish("arrest", "wanted")
	elif cause:
		_go(Step.SEARCH, "smell")
	elif dice.randf() < maxf(clampf(suspicion * 1.5 - 0.1, 0.0, 0.95), search):
		_go(Step.LOOK, "look")
	else:
		_finish(_ticket(), "go")


func _ticket() -> String:
	return "warning" if dice.randf() < mood * 0.6 - suspicion * 0.3 or why in ["cargo", "look", "plate"] else "ticket"


func pass_time(dt: float) -> void:
	t += dt
	if step == Step.PAPERS and t > PATIENCE:
		answer("silent")
	elif step == Step.LOOK and t > PATIENCE:
		answer("refuse")
	elif step == Step.DOG and t > 6.0:
		var nose := 0.92 if loaded else 0.05
		if dice.randf() < nose:
			cause = true
			_go(Step.SEARCH, "alert")
		else:
			_finish(_ticket(), "clean")


## The trunk was looked at.
func searched() -> void:
	if loaded:
		_finish("arrest", "found")
	else:
		_finish(_ticket(), "clean")


func _go(s: Step, line: String) -> void:
	step = s
	said = line
	t = 0.0


func _finish(how: String, line: String) -> void:
	end = how
	_go(Step.DONE, line)
