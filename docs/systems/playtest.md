# Playtest kit

Replays, bots, the debug keys and local telemetry. All of it is for finding out what is broken or dull before a person has to.

## Replays
`src/core/replay.gd` writes down what went in: the world as it was, then every button, pedal, packet and tick in the order the host saw them.
Played back, the same rules make the same world. Every second there is a mark (where we are, every tenth one a hash of each part of the
world, `src/debug/fingerprint.gd`), so a playback that goes another way says when and in what.
- `game/replays` (on): the host's last three sessions are kept in `user://replays/` (`last.replay`, `last.1`, `last.2`), about 25 kB a minute.
- F8 keeps the running one as a bug report in `user://reports/`. That file and the version it was made with are all it takes.
- `godot --headless --fixed-fps 60 --path . res://tools/bots/replay.tscn -- <file> [report.json]` plays one. Exit code 1: another world, or an error.
- Strict ones (bots, tests) are equal to the last bit in a process of their own. One from somebody's game isn't: map squares arrive when a thread is
  done, so its marks also put our body back where it was. `pulls` counts how often that was needed.
- New input that doesn't go through `players.cmd`, `cars.drive`, `cars.act` or a message has to be recorded too, or replays split. A message a friend may send
  (`Net.calls.on(name, what, true)`) is recorded by itself when it is sent between the ticks: that is a menu, the phone or a key, not the rules. `Replay.VERBS` are the
  ones recorded wherever they come from.
- Rules must not read `Time` (use `Clock.play_s`), must not use a timer of the scene tree (use `Clock.after(s, what)`), and must not go by when a thread is done: give what it
  makes a tick to arrive at, like the rooms in `src/interiors/interiors.gd`. `RAINSHADOW_LATE=150` slows those threads down, which shows such a mistake at once.

## Bots
`tools/bots/bot.gd` plays with buttons and words only. Goals: walk, drive, errands (phone, cab, clothes), rob, smuggle, flee.
- `python tools/bots.py --seeds 1-6 --minutes 5 [--goals drive,rob] [--check]`: each seed is a new world at another hour. The list says what failed, where one got
  stuck, every kind of error, how much of the time a step took too long. Replays stay in `build/bots/`. `--check` plays each back.
- One alone: `res://tools/bots/run.tscn -- <seed> <minutes> <file without ending> [goals] [host|join]`. With `host` others can come in; `join` is one that does.

## Debug keys
- F3: frame time, ms per system. F4: what is under the crosshair, person or car: id, tier, what they do and will do, what they know, health, police case, load, whose it is on the network.
- F5: hour and weather, with the arrow keys. Only alone: with others in it, the clock is everyone's.
- F6: heat map on both maps: crimes, shots, money, deaths since the first debug key of this session.
- F8: keep a bug report. Until one of these keys is pressed, `src/debug/tools.gd` doesn't exist.

## Telemetry
`src/telemetry/telemetry.gd`, only with the setting `game/telemetry` on (off by default). A line of JSON per thing that happened (jobs, chases, deaths, crashes, menus, where we were
every 15 s, what we were at when we stopped) in `user://telemetry/`. It never leaves the machine and has no names in it. `python tools/telemetry.py <folder>` adds the files up.
Off, nothing is connected.

## Tests
`playtest_kit_test`: `session` (two minutes of a bot, played back in another process), `errands` (the same with the phone and clothes, played back with slow threads), `friends` (the same with a second bot on the network), `keys`, `telemetry`.

`guest` lets a second player join and compares what both see: prompts in every kind of room, phone pages, map marks, and, for one who joins late, doors, props, cars, cameras, signs and spills.
A new thing a friend should see belongs in there.
