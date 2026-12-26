# Who people are

src/pop/generator.gd, rows in data/pop/gen/, test: `generator`. Pictures: `res://tools/shots/gen.tscn`.

A person is a number. Everything about them comes out of it the same way on every machine, so nothing of it is sent or
saved. Two things a number can't know travel with the kit (src/clothing/clothes.gd `kits`, from bit 8 on; `Gen.told`): how old
they are, and the salt: how many times they were made up again because somebody in the neighborhood looked the same.

## Outside (look.json, tastes.json)
- 8 builds (belly, chest, hips, height), 12 skins, 9 hair colors that go gray with age, 13 cuts, tattooed arms.
- A beard grows by the day and some shave once a week: `Gen.beard(body, day)`.
- 12 walks (swing, bounce, sway, feet, back) and 9 habits for standing around: hands in the pockets, arms crossed, a look at the
  watch. src/view/person.gd, only for those who live here.
- Taste: 9 kinds. On top of the kit of their work it decides which pieces they like and in which colors.
- `Gen.combo(look)`: hair, build, walk and clothes as one string. `Folk._no_twins()` sees to it that nobody within 700 m has the
  same. Faces don't count: nobody ever sees one.
- Witnesses say the cut too ("long brown hair", "no hair") and tattooed arms, when sleeves don't cover them.

## Inside (mind.json, voices.json, story.json, regulars.json)
- Hobby, quirk, fear, value, pet. They shift the traits, and what somebody does with a free afternoon (`one.likes`, days.gd).
- Voice: 40 kinds with pitch, roughness, breath and speed, five ways of putting things, eleven tics. There are no recordings yet,
  so what shows is how the lines are worded (`Gen.says`).
- Life: a line from every chapter (from, came, before, family, turn, dream), told one at a time to whoever keeps talking to them
  (talk.gd `life_of`). The last one, a secret, only to somebody they like.
- Regulars: 16 written by hand, each put into a life that fits (title, age). When they die nobody takes over the part.
- A car they can pay for and that suits them: `Gen.car`.

## Dogs
Whoever has a dog takes it along on a walk from home and back: a bit in `Residents.looks`. src/view/dogs.gd keeps it at heel on a leash
and lets it run when something happens to its person. src/view/dog_mesh.gd: thirteen breeds (a row each in `KINDS`), the police dog is one of them; coats, spots and tufts, and legs that
bend (`DogMesh.bend(leg, swing, fold)`). They are models in three coats each (tools/blender/models/animals.py `DOGS`, `COATS`: keep the kinds in the
same order), or drawn in code where there are none. Standing about they sniff, sit, look round and look up at their person (`Dogs._mood`).

## Numbers
8,000 people in under 3 s on worker threads (test). The city has 3,000 of them (data/pop/templates.json `most`): that is what
the server's tick is budgeted for, and person numbers have room for 4,095 lives.

## Not in yet
Recorded voices, dogs that bark or can be petted, and anybody going to a barber.
