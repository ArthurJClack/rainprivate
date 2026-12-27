# Who they think you are

`src/clothing/masks.gd` (what is over a head right now), `src/view/head_mesh.gd` (what that looks like), `src/identity/identity.gd`
(how a stranger gets a name, and who minds a covered face), `src/identity/aliases.gd` (other names). Extends the police's files
(`src/police/dossier.gd`, `book.gd`). Screen: the wheel in `src/ui/gun_hud.gd`, the app `src/phone/apps/nobody`. Data:
`data/clothing/pieces.json` (slots face and helmet), `data/identity/aliases.json`. Test: `identity`. Pictures: `res://tools/shots/masks.tscn`.

## A face has three parts
Head (a quarter), eyes (a quarter), lower face (half). Every piece has `zones`; `Masks.cover` adds up what is in place.
- Each quarter makes the face take more detail to recognize (`Senses.COVERS`), so somebody has to be closer. From three quarters on
  nobody can, however close. A bandana alone still fails at arm's length; with a cap it doesn't.
- From half on, the face isn't part of what is seen at a glance (`Minds.worn`), and what hides it is: `mask`, "black ski mask".
  A covered lower face takes the beard with it, a covered head the hair. `mask` never counts for or against a match.
- A `false_face` is somebody else's: whoever sees it remembers that one, and it is the same one next time.

Two pieces go together when they don't share a zone or one of them is `thin` (`Outfit.clash`, asked by the wardrobe and the host).
A dark visor hides the eyes until it is up. Hoods are part of a jacket (`hood`) and don't go over a helmet.

What one wears is in the set of clothes; what of it is in place is a few bits per person (`Masks.on`), kept by the host and sent
when they change. K turns the mask, or the visor when a helmet is on; held it is a wheel. Whoever has no mask finds a cloth.
A fall or a hit to the head can cost a mask, never a helmet. Helmets take `stops` of a hit to the head; `crash` is for bikes (2.13).

## From a stranger to you
A masked robbery ends in a file with `face` 0. It gets a name when
- an officer or a city camera of that agency sees a **bare face in the same jacket, pants and build** within three days
  (`Book.link`). Shop cameras don't compare anything. Changing clothes before the mask comes off is what helps.
- they **run the plate** of a car that is on your name (`identity._run_plates`, a minute or so after it is in a file or case).
Two files that turn out to be one person become one. The screen says THEY KNOW IT'S YOU and which agency, its box says KNOWS YOU or
UNKNOWN SUSPECT, and the app Nobody shows for each agency what is open that fits you and what would give you away.

## Who minds
`normal` says where a piece is nothing special: `any`, `cold` (weather), `bike` (one nearby), `festival` (Saturday nights). Without it
and with half a face covered (`identity.strange`): people stare and say so, a patrol may pull you over, a shop asks for your face and
calls after a while if you don't leave, a bank calls within seconds (`suspicion` in aliases.json).

## Other names
Nobody sells papers in three qualities. The one in use is what an officer at the window reads: as likely as it `passes` they let you go
even with a warrant out, else it is an arrest for false papers. They don't help in a stolen car. A car goes on the name in use when
Birdie does its papers. A name is burned when you are caught with it or its plate is run: every car on it is on every agency's list then.

Not in yet: voices, gloves and fingerprints, a crew member who talks (when there are ones to hire), bank accounts and rentals on another name,
a mask that is lost lying about as evidence.

## Dressed for the job
src/crime/workwear.gd (part `workwear`, `vault.workwear`), data/crime/workwear.json, test `workwear`, pictures `res://tools/shots/workwear.tscn`.
Four roles, each a list of pieces and what they count: a repair crew passes in any place but the jail, hospital staff in hospitals, clinics,
dentists and pharmacies, housekeeping in hotels (guests in their rooms believe it too), a jailer in the jail. 1.0 together is enough, more
pieces buy more time. What a closed coat covers doesn't count.

- `lets(peer, l, p, dt)` is asked wherever somebody would throw a stranger out: `_staff_only` in store_security.gd, the guard upstairs in
  counting.gd (never by the money), guests and maids in burglary.gd. A new place that minds strangers should ask it as well.
- Everybody who sees us has a doubt of their own, 0 to 1. At `asks` they ask something; a friendly word (hold T) takes most of it away, once
  each. Guards are quicker, a repair crew at night is odd, sneaking and running are odder.
- **Officers** who are after us fall for it as well (`fools(o, c, id, b, how, dt)`, asked in `police._watch` and by whoever looks out of a roof
  window): only if we were out of sight for `cops.unseen` seconds and wear something else than what they have down. Up close and with a face
  they know it goes faster. They ask too, and greeting them helps once. Once they are sure, the new clothes are in the case.
- On a roof nobody reports a repair crew between the hours in `roof` (`roofer(peer, b)`, skylights.gd).
- A gun in the hand or on the back, blood, dye, a covered face or hands on what isn't ours end it at once. That place remembers the role
  for `burned` seconds of game time. Whoever was told off before they changed stays told off until they leave.
- **On a hook** in the back rooms of places in `hangs` is a set, one every `new` seconds: `Workwear.free_wall(room)` finds a bit of wall that
  is free and can be reached, the same on every machine, nothing is baked. A jacket that would hide it goes over the arm. Hardware shops
  sell the pieces of a repair crew and the scrubs too.
- A new role is a row, a line `cover_ask_<role>` in data/pop/lines.json, and what it looks like on the hook in src/view/workwear_view.gd.
