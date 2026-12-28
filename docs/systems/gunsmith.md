# Gunsmith and guns in first person

6 with a gun in hand opens it: at a bench (the table on Pier 42, the safehouse, a gun store) every part can be changed, anywhere else
only what slides and the distance the sights are set for. V is first person.

- `data/gunsmith.json`: every part, where it goes on each gun, the ready-made builds. Its `_schema` explains the rows. A new part is a row; never reuse an `n`.
- `src/combat/kit.gd`: a build is 14 bytes: which part in each place, how far along the rail it sits, the distance. `Kit.clean` turns
  nonsense into a build that fits, `Guns.row(gun, kit)` gives the numbers of the gun with everything on it.
- `src/combat/smith.gd`: the host's word. Only it changes a gun, and tells everyone what is on the guns people carry.
- `src/view/gun_rig.gd`: our own gun, with slide, bolt, magazine, hammer and trigger as pieces of their own, glass, lamp and laser.
- `src/view/gun_feel.gd`: springs. Weight decides how far a gun lags, sways and climbs. The recoil the bullets know about is still `Arms`'.
- `src/ui/smithy.gd` the bench, `src/ui/gun_marks.gd` its symbols. No words but the ones beside keys.

**Sights.** A sight stands on the rail by its clamp, in steps of a centimeter; the default place is the one that puts the eye
at the sight's own `relief`. A dot is parallel to the bore, so it stays on the target when the eye isn't behind the middle of the glass
(`dot_sight.gdshader`). A scope is a second camera behind the lens (`scope_glass.gdshader`): slide it to the wrong distance from the eye and the picture
shrinks to a hole, the way it does. Only while it is looked through is that camera on. Iron sights with a front half: the longer the way between
the two, the finer one can aim. `zero`: the angle that brings the bullet back to the line at that distance.

**The renderer**: with GL Compatibility a SubViewport's picture is sRGB already. The scope reads it without `source_color`, makes it linear itself,
and an unshaded ALBEDO is taken as sRGB again.

**Looks**: what has a model in `assets/guns` wears it, the rest its boxes (docs/systems/models.md). The boxes stay the measure for both.

**Up close.** `src/render/gun.gdshader` draws steel, polymer and wood by where on the gun they are: brushed grain, finish that wears through on the slanted edges,
grips shiny from hands. It fades out within 3 m. Cases leave our own gun at `gun_rig.port()` and bounce on the ground. `gun_rig.heat` fills with every shot and
fades in about 14 s; above 0.3 the barrel smokes (looks only).

**Keys**: 6 gunsmith, Y how it fires, L lamp and laser, Shift holds the breath, the wheel changes a scope's magnification while aiming.

Pictures: `kits.tscn` every gun and build, `eyes.tscn` through the eyes, `smithy.tscn` the bench. Test: `gunsmith`.

Guns wear the kit's shader with `held` (`Models.material("", {}, false, true)`): black parts get a little lift and a bright rim at flat angles, or a gun is a hole in the picture.
