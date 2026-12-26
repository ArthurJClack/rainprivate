# Phone

`src/phone/`: `phone.gd` (what is in everybody's phone, on the host, and the way between), `shell.gd` (home page, pages, what is
picked, notifications, writing), `app.gd` (what an app is made of), `apps/<id>/app.gd`. Screen: `src/ui/phone_hud.gd` (the phone
in the corner and its keys), `src/ui/phone_screen.gd` (draws pages). Money: `src/economy/bank.gd`. Test: `phone`.
Pictures: `res://tools/shots/phone.tscn`.

## Using it
P (d-pad up) takes it out, where there is a hand for it: on foot, leaning, at the wheel. Walking, driving and looking around go
on. The wheel, the mouse buttons and the arrows are the phone's while it is out (`Controls.phone`), guns stay away, no sprint.
Left click or Enter presses, right click or Backspace goes back, Esc puts it away. While something is written every key is a letter.
If something came in within the last nine seconds, P opens that.

Others see it: gesture 14 is reading it, 8 is at the ear. The phone in our own hand shows the real screen (one SubViewport, drawn
again only when something moved).

## An app
A folder with an `app.gd`, a row in `data/phone/apps.json` (name, color, icon as strokes on a 10 x 10 grid) and a file of its own
in `data/phone/`. Nothing else has to know about it. It gives `page(name, argument)`: a title, maybe tabs or a map, and rows made
with `line`, `head`, `big`, `words`, `button`, `end` (a red button), `caller`, `bubble`, `post`. `["back"]` as a `go` is one step back. A row's `go` says what pressing it does:

| go | |
|---|---|
| `["go", page, argument]` | another page of this app |
| `["app", app, page, argument]` | a page of another one |
| `["ask", what, argument]` | to the host: `asked(peer, what, argument)` |
| `["do", what, argument]` | stays here: `did(what, argument)` |
| `["type", what, hint, argument]` | write something first, then ask (or do, if `what` starts with `=`) |
| `["call", who]`, `["route", Vector3]` | Burnr, Waypoint |

On the host `asked` checks everything that comes in. `say(peer, app, what, x)` answers, `buzz` makes a notification.
`rec(peer, app)` is what one character's phone has saved, `shared(app)` what there is once for the town (`Game.state.people.phones`).
`pages()` lists what the test opens: every new page belongs in it.

## The apps
- **Waypoint**: the map, places by kind or name, opening hours, four ways to pick a route (`map/route`: fastest, shortest, no
  freeway, back streets around plate readers), and turns over the small map at the wheel (`map/turns`).
- **Burnr**: texts and calls. Other players, 911 (two false calls a day, then nobody comes), Lowtide Auto, the skipper after the
  first job, people from the story, and residents who like you enough after a few chats. Friends warn you when they hear who the police look for.
- **Cedar Federal**: an account, $350 to begin with. Cash goes in and out at a branch (offices called FEDERAL or TRUST) while it is
  open; money between accounts any time. What is in the bank is safe when you are arrested or robbed.
- **Slackwater**: what smuggled goods go for where and why, buyers who asked for something, suppliers and how far they trust us (smuggling.md).
- **Swapline**: shops one can buy (firms.md). Residents sell clothes and cars, take less if asked nicely, and leave clothes at their door. Cars without papers
  are cheaper and reported stolen. Your own clothes and car go on it too, for residents or other players.
- **Puddle**: the feed. Witnesses write about what they saw, owners about their stolen cars, and in between it is weather, work and
  sandwiches, their own hobbies, quirks and animals (lines in data/pop/gen/mind.json). Whatever was said longest ago comes round first.
  Posts about a place can be put on the map.
- **ScanCat**: the city dispatcher, 40 seconds late, for free. Pro is every agency, live, and where, and buzzes for calls near you.
- **Curbline**: sends a cab to where you stand, shows it coming on the maps, buzzes when it is there, and follows if you walk on
  (`fares.order(peer)`, docs/systems/traffic.md). `lookout.cab` is the mark.

Not in yet: the phone as evidence, real voices in calls.
