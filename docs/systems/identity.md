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
