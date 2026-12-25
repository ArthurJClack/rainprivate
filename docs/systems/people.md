# People on screen

Everything here is view: it reads where someone is and what they do, and never writes back.

- `src/view/person_mesh.gd`: the mesh and its 17 bones, made in code. `build_far()` is the cheap one.
- `src/view/person.gd`: one person. `pose(delta, look)` works the pose out from rules, no clips: planted feet, hands on ladders and guns, sitting, leaning, falling, getting up.
- `src/view/ragdoll.gd`: someone falling.
- `src/view/crowd.gd`: who is drawn how, by distance. Everyone goes through it: `begin()`, `show_one(id, look, outfit)`, `finish()`. So do the residents.
- `src/view/people.gd`: the players, handed to the crowd.
- `data/anim/reactions.json`: what hits do. Its `_schema` explains each number.

## Distance

| As seen from the camera | Drawn as |
|---|---|
| up to 30 m, at most 24 at once | posed every frame, feet on the real ground |
| up to 80 m | the same person, posed 30 times a second |
| up to 400 m | all in one draw call, poses from a texture |

A scope counts: someone 250 m off seen at 8 degrees is near. The far poses are baked at the start from the same rules, a row per frame with the matrices of the bones
(not the vertices: 17 bones are smaller, and one mesh with one texture serves every build). What they wear is a row in a second texture. The step goes along across a border.
Far ones carry no gun, cast no shadow and have no mosaic: there is nothing on their heads to hide, just skin color.

`outfit` can set `tall` (1 = 1.80 m) and `bulk`. Players stay at 1, because the hit zones in `src/combat/targets.gd` don't scale yet. Do that before NPCs that can be shot get heights.

## Hits and falls

- Hit but standing: each bone near the hit is thrown and springs back over the pose, so they keep walking.
- The host decides who goes over (`combat.gd`): a lot of damage within 0.2 s, a leg shot at a run, a landing over 14 m/s. `Combat.knock(id, push, how)` is for anything else, cars included.
  Landings over 12 m/s cost health.
- Off their feet, `Body.Mode.DOWN` slides to a stop and `Mode.RISE` (1.15 s) gets up. Both are part of the body, so the client predicts them and they replay.
- The ragdoll is fifteen points held at their distances (position-based), not rigid bodies on joints: it can't blow up, and it starts from the pose of that moment. Arms, legs and
  head keep pulling toward that pose for a moment, longer when alive. The hips stay within 22 cm of the body, so nothing has to be sent and screens agree. It sleeps after half a
  second of rest or six seconds in all. With more than 24 falling at once they take turns.
- Getting up starts from how they lie, front or back, and turns toward where the body faces.

Tests: `ragdoll` (100 hits on a floor, stairs, a wall and an edge) and `puppet` (200 people, cost, both borders). Both take pictures with `-- shots`: build/shots/fall_*.png, crowd_*.png.
`shootout` has knockdowns, trips and falls in the real game.

Not here: motion matching (1.8a), which needs recorded clips we don't have, so walking stays by rules. Staggering, cars, tackles and what people do while they fall: docs/systems/tumble.md.
