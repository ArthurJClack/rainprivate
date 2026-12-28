# Street races

Six races on the streets of Port Halloway. Somebody waits at each start: more of them after dark. Drive up to the line, put in the
stake, five seconds, go. The winner takes the pot. Friends in the same world can drive up and be in the same race.

Code: `src/races/` (part `races` of the district), pictures of it on the street `src/view/races_view.gd`, on the screen
`src/ui/race_hud.gd`, on the phone `src/phone/apps/lineup/`. The races: `data/races/courses.json`.
Tests: `races` (`-- only course meet lap clear start pot pinks clock quit steal guest`; the parts run on the small map) and
`races_city` (every start of the big one; `THROUGH=1` drives one car through each, `-- only seven` takes just that). Pictures: `tools/shots/races.tscn`.

## A race is a row
`via` holds the corners it goes round, in world meters. The row of waiting cars begins at the first point and the line is 46 m
further on (`Course.GRID`), so that stretch has to be straight and free of bus stops (`Races.keep_free` keeps parked cars off it).
Everything else is worked out from that: corners are rounded, checkpoints lie before and after each, and a worker thread finds the
fast line between the curbs. `points` instead of `via` is the way itself, a point every few meters with its height: that is what
touge roads and tracks will use, and what `city-redesign/state/races.json` of the new state map holds. `map` says which maps have
these roads. The words are listed in `_schema`; a new race needs no code.

## A new course
Add the row, then `THROUGH=1 ... races_city -- only <id>`: it says how long the plan takes, where the car is off its line and what is
near when it is stuck; `TRACE=700,800` prints every half second between those meters, with what the tires stand on. Cars that slide
on a dry corner: look at the surface first. A ramp in the air once had the grip of the grass under it (`Underfoot._lies`).

## The parts
- `course.gd`: where it goes. No nodes, no state. `at(s)`, `dir(s)`, `near(at, s)`, `gate(n)`, `passes(gate, from, to)`,
  `still(gate, at)` = m to go, `line` = the fast line, `pace(grip, stop, top)` = m/s along it.
- `racer.gd`: one of the others, a pilot like the ones in traffic (`Row.pilot`). Brakes for what its tires hold, goes round what
  stands or drives in the way, makes a mistake now and then, backs out when stuck. `grip` in the data was measured per model on a
  bench; a new fast car wants a number there. It drives with a player's stability control, tight traction control (`tc_room`) and 1.3 times the tires' grip
  (`GRIP`; a player's help has 1.15): with the player's settings they spun out of slow corners. It plans for how wet the road is,
  and again when that changes. The part `lap` of the test checks one car with `MODEL=raijin WET=1` in the environment. With the
  arcade help on, the wheel asks for a share of the tires' grip.
- `races.gd`: the host's rules. `EMPTY, WAIT, SOON, RUN, OVER` for each start; `One` is somebody in it, by car.

## Rules
- At the line: `Race $200`, `Time Trial`, and `Race for Cars` where a row has `pinks` and the car is ours (`theft.own`).
- `pinks`: the loser's car is the winner's. They get out and leave the key in it. If we lose, it is handed over where we stand.
- Whoever is `far` off the way, `gone` from the car or `late` behind the first is out. The pot is split by `split`.
- The further behind the others are the harder they try, 7 % at most, and the more often one wins there the better they get.
- `heat`: how likely somebody calls the police while it runs (deed `street_race`). Nothing calls it off then.
- `_hold_traffic`: cars wait outside the start from the countdown until 7 s after the green light. A waiting car is 43 cm from a
  truck in the lane beside it. Before this was in, two of about 50 starts threw one off the road; a truck clipping it is the
  likely reason, not a proven one. The test `pot` watches for it (`_flung`) and says what was around.
- A car of theirs that no longer runs, or was set back on the road four times, is out.
- `RAINSHADOW_STILL=1` (all tests): nobody comes to the starts by themselves. `races.fill(id)` brings them.

## On the screen
Only during a race: place, checkpoint, laps and time as symbols and numbers, three lights at the start. On the minimap the way
and the next checkpoint; a flag on the map for each start. Flares stand at both sides of the next two checkpoints.

## Online
The host runs all of it, and the others' cars are ordinary cars. `race_word` [state, who, ...] says how a start stands, `race_run`
[gate, place, ...] goes to each driver three times a second and at each checkpoint, `race_done` says how it ended, `race_mine` holds one's
own best times and wins, `race_ask` comes from a guest: which start, and what they want. The green light is a tick, not a message,
so it is green for everybody at once. Saved: best times and wins, by player (`races` in the state).
Events: `race_started`, `race_ended`.

Before the lights the lanes at the start are shut, and whoever already waits past that point makes off, over a red light too once the
crossing is empty (`Traffic.clear_off`): rivals used to sit behind the queue. A car that only drives by doesn't take a rival's place (`_in_the_way`).
