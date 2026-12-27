# Highways

`src/bake/highway.gd` puts up what stands along the freeways of the big map, `road_bake.gd` makes their ground, `src/render/road.gdshader`
their surface. What is where: `data/highways.json` (signs, exit numbers, miles, lamps, billboards, a closed shoulder) and `freeways`, `exits` in
`data/districts/halloway.json`. A new sign, lamp stretch or billboard is a row, no code.

**The ground.** 10 m of lanes, flat (`tarmac`: recorded drives need that), then on solid ground a shoulder of asphalt: 2.4 m on the right, 1.2 m on the
left (`PAVED`), 3 cm lower at its edge so that a ramp wins where they overlap. In it a rumble strip, 40 cm wide, a groove every 30.5 cm: a surface of its
own, `tarmac_rumble`, which wheels feel (`Underfoot.relief`) and hear (`car_sound.gd`). Where a ramp leaves, the lanes go straight on and keep their
lines, the one on the right dotted, and the ramp fans out beside them (`_split`). The land has a swale down the middle and a ditch on either side
(`_ditch` in `city.gd`). Bridges have no shoulders; the foot of their walls slopes out.

**The surface.** `"poured": true` on a freeway = concrete: slabs 4.6 m long with joints sawn askew, fine lines from grinding, now and then a slab that was
replaced, slots in the wheel tracks where joints were pinned again, dark wheel tracks and a stripe of oil between them, skid marks. Without it asphalt.
Every bridge deck is concrete, with a steel joint every 32 m. Yellow line left, white line right, reflectors between the dashes. `from` of an edge
says how far along the freeway it begins, so joints and dashes go on from piece to piece.

**Along it.** `plan()` runs once, before the map is written; `room(p, own)` = m to the closest other road, asked for everything that has a post.
- Guardrails on banks, before bridges, by the pillars of roads overhead and on some stretches without a reason. Cables down the middle.
- Overhead signs a quarter mile before each exit and right before it, a small one in the fork, the road's number after each on-ramp.
- Miles every fifth, reflecting posts where there is no rail, walls against the noise where there are lots, barbed wire round the fields.
- Power poles and rails along the roads that lead to the freeways (class `main` without sidewalks).
- Props: lamps (kind `lamp`: they bend, can be shot out, and lose power), billboards, junk on the shoulder, the closed shoulder.

Signs and reflectors have UV2.y = -9 in `painted.gdshader`: at night they throw light back at whoever looks at them head on.

**Cheap.** Counted with `tools/perf/count.tscn -- halloway`: 898 draws all round on the freeway, 874 before; the same elsewhere. One material (`glow`, joined into `paint`), one strip per rail, posts as copies, one kind for each use; thin things end at 170 m. Reflectors on
rails and shreds of tires are part of the big mesh, or each would be another draw. Far cells only get the walls.

Sizes: rumble strips from the federal highway administration's page on their design (5 to 7 inches wide, 12 to 16 long, half an inch deep, about 12 apart),
31 inches of guardrail from Washington's design manual. Spacing of posts, signs, reflectors and slabs is common practice from memory, not measured off plans,
and exits here are closer together than real ones.

Test: `highway`. Pictures: `around.tscn -- hwy_lanes hwy_sign hwy_fork hwy_over hwy_median hwy_float hwy_farm hwy_night ...` (names in `around.gd`).
