# The first hour

`src/story/` runs the opening: a passenger wakes up on the ferry Caldera, meets Wren and Ike, loses a repo truck, sleeps in the
first room, fetches a bag, does a small run, and the city is theirs. Nothing in it is a tutorial screen. You are your own character;
Wren and Ike are people you work with.

## Data
- `data/story/intro.json`: who is in it, the three cars, and the steps in order. A step has a kind (`do`: reach, talk, drive, lose, rest,
  fetch, run, side, over), a goal line, who stands where (`here`), what they say (`lines`) and where you go on from (`start`). `_schema` has the rest.
- `data/hints.json`: the hints and the pages of HOW DOES THIS WORK. A line is one sentence; `[use]` in it becomes the key or button.

## Who runs it
- The host. `intro.gd` keeps groups in `Game.state.story`: players who start together are one group, and a friend who joins someone in the
  opening is in it with them, on the same step. Everybody gets `story` (their step, goal, mark) and `story_line` (someone speaks) through
  `Net.calls`. The world outside goes on: the opening has no pause, no lock on the streets, and other players walk through it.
- Only a new player who comes in from the menu gets it (`Intro.on`). Tests and `res://` scenes begin in the room.
- Wren and Ike are not residents (`cast.gd`): own ids from `Outfit.STORY` on, one pair for every group. Shot, they get up again after 7 s.

## Failing
Shot, drowned or arrested: back at the step's `start`, with the car and the bag as new. The truck gets hold of the car when it stands still
near it for a few seconds, and then you are back at the car. Closing the game keeps the step. Esc, SKIP THE BEGINNING ends it for you, not for your friends.
The truck gets slower the longer it follows, so nobody is stuck in the chase.

## Hints
`src/ui/hints.gd` gets a list of what is going on from the scene (`_doing` in play.gd) every frame and shows one line at a time. Doing a
thing for the first time brings the hint, never a clock. At most three times each, counted per player in `user://hints.cfg`, on their machine.
A hint seen once opens its page in the pause menu.

## Esc
The pause menu (`src/ui/pause.gd`) doesn't stop the world. Messages, pages, skip, leave.

## Events
`story_step(group, step)`.

## Tests
`first_hour_test`: a bot plays it five times (parts: whole shot caught arrested closed), then skip, hints, pause, pal. Pictures: `res://tools/shots/story.tscn`.

## Not yet
The Caldera stands at its pier and never sails; the water taxis do (docs/systems/water.md). Wren and Ike speak in text. What the three messages lead to comes with the missions.
