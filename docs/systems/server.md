# The world server

One world that is always on. It runs the same district as the game (`src/world/district.gd`) with no picture, no sound and no player of
its own, and players come and go. Test: `server`. Solo and hosted games work as before and don't use any of this.

    godot --headless --path . res://scenes/server.tscn -- --world <folder>
    Rainshadow-game.exe --headless -- --server --world <folder>

Join it from the menu: MULTIPLAYER, JOIN, the address (127.0.0.1 on the same PC). PASSWORD and CHARACTER (1 or 2) are rows there.

## On a Windows PC
`RainshadowServer.exe` (every release has it) opened by hand installs itself: a service that starts with Windows, runs as LocalService
below normal priority, looks for a new build every five minutes and restarts the world with ten minutes' notice when there is one (at once
if nobody is there). It starts the world again after a crash, less and less often if it keeps falling over.
- Everything is in `%ProgramData%\RainshadowServer`: `world\server.cfg`, `world\world\` (the save), `builds\`, `launcher.log`.
- Open it again for the console window: how it is, who is there, orders, settings, removing it. Removing keeps the world.
- A newer RainshadowServer.exe offers to take the installed one's place. It never replaces itself: only an administrator can write there.
- The firewall lets home networks in on UDP 27490. Nothing is opened to the internet, and the router needs no port.
- Players from outside are meant to come through Steam's relays, which hide this PC's address. **That isn't there yet**: it needs the
  GodotSteam addon and an app id. Until then it is this PC and the home network.
- `tools/server/Server.cs`, built with `tools/server/build.ps1`, tested by `tools/server/test.ps1` in the release workflow.

On Linux: `tools/server/rainshadow.service`. Needs a Linux export preset, which there isn't one of yet.

## Orders
`who`, `stats`, `log`, `say`, `kick`, `ban`, `unban`, `send <n> home`, `send <n> to <m>`, `save`, `restart [minutes]`, `stop [minutes]`,
`cancel`. One line to 127.0.0.1:27491, the answer ends with a dot on its own line. From elsewhere: `ssh -L 27491:127.0.0.1:27491`.
Exit code 75 asks to be started again, 0 means stay down, anything else was a crash.

## Who is who
The game makes itself a secret the first time (`user://identity.cfg`); the server keeps only its hash. An account has two characters, each
with a number of its own from 2 to 250 that never changes, which is also its peer number, so everything keyed by player keeps working.
Money, bags, the room, the story, what people remember: all under that number. Lose identity.cfg and the characters are out of reach.
Steam ids take its place once Steam is in. The secret goes over the line as it is: fine at home, not across the internet by address.

- Leaving: the body stands there for 10 s (`linger`), a minute with the police after it. Then where they were, their health and what is on
  them is kept. They come back on that spot, or at home if there is no room to stand there any more. Something held in the hands stays there.
- The car they left in stays where it is while they are gone; tow trucks leave it alone.
- Full: they wait in line and see their place in it. A restart: their game says so and comes back in by itself.

## What is on disk
`src/server/journal.gd`. A round every second or so goes through everything, a little per tick, and appends what changed to
`world.<n>.log`. Every 10 minutes there is a full `world.<n>.snap` and a new log; the pair before it stays. Compressing and writing happen on
a thread. Loading takes the newest snapshot that is whole and plays its log on top, stopping at the first broken line, so a crash costs the
last two seconds at most. Files aren't flushed to the platter each time: a power cut can cost more.
A world it can't read at all stops the server and changes nothing.

`backup_to` in server.cfg names a folder on another drive for a copy after every restart (14 kept). Moving to another machine: stop, copy
the world folder, start there.

## What it costs
Measured Dec 24 2026 on a shared cloud machine with eight players on it: a third of one core, 210 MB, 30 ticks a second. The journal takes
about 1 ms of the ticks it works in. Being up takes about a second once the map is built. `stats` shows it live.
