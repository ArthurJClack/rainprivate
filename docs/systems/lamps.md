# Street lamps, traffic lights, windows

Everything that is lit in the street, and what decides that it is. Drawing the light on people and cars is `src/view/lamplight.gd` (weather.md).

## Street lamps (src/world/lamps.gd)

Real ones have a small sensor on top of the head. It closes at a certain light and opens again at roughly twice that, so a passing cloud
doesn't make it chatter, and no two agree. In here:

- `Weather.bright` is what a sensor sees: the daylight behind clouds and fog. Lamps come on one by one at dusk, go off later in
  the morning than they came on, and come on under a black sky by day.
- 340 m pieces of town got their LEDs together (warm or cool white); the rest is orange sodium, which starts dim and pinkish and takes minutes.
- Faults, about 7 in 100: dead; on all day (a real sensor fails that way on purpose); a worn out sodium lamp that goes out when hot, cools and starts
  over; an LED that has fits; an LED that has turned purple.
- A bullet in the head puts one out: `props.darken(i, at)`, flag `DARK`, told to everybody and saved. The city has put in a new one
  by ten the next morning, unless somebody is within 150 m (`mend()`).
- Dark is dark: `minds.shines` asks `lamps.now(i)`, so nobody is seen better under a lamp that is off.

Only broken ones are sent or saved. Everything else follows from the place, the weather and the clock, the same on every machine.
A new kind of lamp needs `head` and `pool` in its row of data/props.json, and a `glow` part with a shine below 0.

## Traffic lights (src/view/signals.gd)

Only posts within 650 m are looked at and drawn (`near`), chosen again every 40 m.
Poles with a mast arm at 6.2 m, black backplates with a yellow border, visors, 30 cm lenses, a green arrow of its own, and at 2.6 m the box for people on
foot: a white figure, a red hand, and the seconds left while the hand flashes. What they show comes from the road graph's plan, which the traffic
obeys too (traffic.md). Posts only stand where the graph has lights: a crossing of three roads gets some when its node says `lights: true`.

## Windows (src/render/facade.gdshader)

`hour` decides who is up. Homes: from dusk to between nine and one, from room to room, some with just the blue of
a TV, a few until morning, and early risers. Offices: they empty one by one, the cleaners go up floor by floor, a few floors never go dark.

Test: `lamps`. Pictures: `roofs.tscn` (the ones that begin with `lights_`).
