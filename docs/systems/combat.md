# Guns

Try them on Pier 42 (menu, PORT HALLOWAY, 120 m north along the water): a table with every gun and endless ammo, dummies, and panels of drywall, wood, a car door and steel.

- `data/guns.json`: calibers and guns, down to the boxes of their models and what they sound like. `data/materials.json`: what bullets do to walls. `data/range.json`: the range: guns, dummies, what stands about (`dress`; models in tools/blender/models/alley.py) and what of it stops bullets.
- `src/combat/arms.gd`: what someone carries (two handguns, two long guns, one thing to swing) and what their hands do: trigger, reloads, bloom, recoil. Part of `Body`, so
  it runs from the same commands and goes through the same snapshots; ammo is the host's.
- `src/combat/ballistics.gd`: drag, drop, going through, glancing off. Plain functions, no world.
- `src/combat/targets.gd`: people as seven capsules, and where they were over the last 40 ticks.
- `src/combat/wounds.gd`: health, bleeding, a leg that slows you. Heals by itself, but not all the way after a bad one.
- `src/combat/combat.gd`: every bullet in the air, who it hits, guns on the ground.
- View: `gun_view.gd` (flashes, streaks, bits in the air, the range), `impacts.gd` (holes, chips, blood: impacts.md), `gun_mesh.gd`, `gun_sound.gd` (all sound is computed at start-up), `assist.gd` (thumbsticks only,
  settings `aim/slowdown` and `aim/magnetism`), `src/ui/gun_hud.gd`.

**Bullets travel**, one physics step at a time. A material costs `resist x thick x area` joules, more at a slant; what is left flies on, slower. Damage is the square root
of the energy at arrival times the zone, so a round that went through a door hurts less without a rule for it. A wall's material is baked per triangle
(`CellData.kinds`, looked up by the ray's face index); a body of its own says it with `set_meta("material", id)`.

**Online**: the shooter's body fires on its own screen at once, with flash, kick, streak and a guess at the hit. The command carries where the crosshair is and the packet
which tick was on screen. The host fires the same shot from the same command and looks at where people were at that tick, at most 500 ms back: 200 of line, some waiting for its turn, and the 100 (up to 300 on a shaky line) that others
are always shown late. `hurt` goes to everyone, reliable; the shot itself goes out unreliable and is flown again for show. The plan had a separate message per shot;
the command stream already says it all, and nobody can claim a shot their gun couldn't fire. The spread comes from the shot's number, so both sides get the same one.

Down means five seconds on the ground and back at the start, until hospitals exist. A dropped gun lies there for five minutes.

Tests: `guns` (rules: penetration table, drop at 100 and 300 m, rewinding, hands) and `shootout` (on the range, then two processes at 150 ms and 2% loss).

What is put on a gun, and how it looks through the eyes: gunsmith.md.

Not here yet: treating wounds, breaking glass, bullets into rooms (buildings are hollow only on paper), vehicles as targets (1.5), and
who hears a shot (1.8).
