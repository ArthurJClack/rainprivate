extends "res://tools/shots/cash.gd"
## Talking across the street, a fight, hands up, guns that show: build/shots/talk_*.png. Names after -- take just those.

const Residents := preload("res://src/pop/residents.gd")
const Tempers := preload("res://src/pop/tempers.gd")
const Players := preload("res://src/actors/players.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Strays := preload("res://src/pop/strays.gd")
const AT := Vector3(-200, 4.05, 20)
const ALL := ["talk_menu", "talk_fight", "talk_hands", "talk_rifles", "talk_hip"]


func _go() -> void:
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Engine.max_fps = 60
	get_viewport().disable_3d = true
	Game.to_play("waterfront")
	Game.state.police.clear()
	Clock.game_s = 9.0 * Days.DAY + 14.0 * Days.H
	while get_tree().current_scene == null or get_tree().current_scene.name != &"Play":
		await get_tree().process_frame
	play = get_tree().current_scene
	play.town.set_busy(0.0)
	play.weather.hold(14.0)
	var me: Body = play.players.mine()
	var cmd := Cmd.new()
	play.players.read_input = func() -> Cmd: return cmd
	var want := OS.get_cmdline_user_args()
	for s: String in ALL:
		if not want.is_empty() and not want.has(s):
			continue
		me.put(AT)
		cmd.slot = 0
		cmd.buttons = 0
		await _load()
		tilt = -0.06
		await _aim(cmd, 0.0)
		var a := _stage(20 + ALL.find(s) * 2, AT + Vector3(-0.7, 0, -4.5), PI * 0.5)
		var b := _stage(21 + ALL.find(s) * 2, AT + Vector3(0.6, 0, -4.5), -PI * 0.5)
		match s:
			"talk_menu":
				a.at = AT + Vector3(0.2, 0, -4.0)
				a.yaw = PI
				b.at += Vector3(4, 0, -5)
				await _wait(0.6)
				Input.action_press(&"p_social")
				await _wait(0.4)
				play.social.speak(a.one.id, 1)
				await _wait(0.3)
			"talk_fight":
				play.tempers._fight(a, b.one.id, Tempers.How.FISTS)
				play.tempers._fight(b, a.one.id, Tempers.How.FISTS)
				Input.action_press(&"p_social")
				await _wait(1.4)
				play.social.speak(a.one.id, 2)
				await _wait(0.3)
			"talk_hands":
				b.at += Vector3(5, 0, -6)
				a.one.gun = "harbor_9"
				a.one.traits.brave = 0.6
				me.arms.take("harbor_9")
				cmd.slot = 1
				play.tempers._fight(a, Players.id_of(1), Tempers.How.GUN)
				await _wait(0.4)
				cmd.buttons = Cmd.B.AIM
				var to: Vector3 = play.strays.players.strays[a.one.id].at() + Vector3.UP * 1.2 - me.barrel()
				tilt = atan2(to.y, Vector2(to.x, to.z).length())
				await _aim(cmd, atan2(-to.x, -to.z))
				play.intent.press(a.one.id, 1.2, Players.id_of(1), me.at())
				await _wait(0.7)
			"talk_rifles", "talk_hip":
				var w := Outfit.dressed(3)
				Outfit.take_off(w, Outfit.OUTER)
				if s == "talk_hip":
					Outfit.take_off(w, Outfit.MID)
					for i in me.arms.carried.size():
						me.arms.carried[i] = {}
					me.arms.take("harbor_9")
				else:
					me.arms.take("timberline")
					me.arms.take("foundry_15")
				Clothes.sets[Players.id_of(1)] = w
				play.people.crowd.redress(Players.id_of(1))
				await _wait(0.9)
		await _take(s)
		Input.action_release(&"p_social")
	Game.close_world()
	get_tree().quit()


func _stage(slot: int, at: Vector3, yaw: float) -> Residents.Life:
	var folk: Residents = play.residents
	var l := folk.lives[slot]
	folk._vanish(l)
	folk._work(l, -1)
	folk._leave_seat(l)
	var s := Days.Step.new()
	s.act = Days.Act.STROLL
	s.place = folk.walks.nearest(at)
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.plan = [s, l.plan[-1]] as Array[Days.Step]
	l.k = 0
	folk._arrive(l)
	s.until = Clock.game_s + 5.0 * Days.DAY
	l.at = at
	l.yaw = yaw
	l.look = yaw
	l.one.traits.brave = 0.8
	l.one.traits.calm = 0.35
	folk._rank(l)
	return l
