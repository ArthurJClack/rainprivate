# The car radio

Every car but patrol cars has one; bikes don't. R turns the dial (on a pad MORE + view), past the last station is off. Any seat may.
On screen only the name of the station, for a moment. How loud: options, `audio/music`.

| File | Does |
|---|---|
| `data/audio/radio.json` | the stations in the order of the dial, their songs and lines, what the owner of each model likes, the news |
| `src/view/car_radio.gd` | plays it: ours, and the two loudest cars that go by, through a low-pass (bus "Leak") |
| `tools/radio/compose.py` | writes and plays all the music, from numbers. `python tools/radio/compose.py low_tide` makes one song again |
| `assets/audio/radio/*.ogg` | what comes out of it, 32 kHz |

- **One second for everybody**: `CarRadio.program(station, Clock.play_s)` says which song a station plays and how far in. Nothing is sent. Turn away and back, and the song went on.
- **Which station**: `Row.life.r` (life.gd: 0 = what the owner likes, n = the nth station, -1 = off). It is saved with the car and everybody sees it, so a crew shares one radio.
- **Voices**: the computer's own speech, like the GPS. A machine without voices only has the music. The music goes down while somebody talks.
- **KCAS 90.3** is news: the time, the weather there is, the police looking for us (`police.me`), an open drawbridge, and odd things from the city.
- **Passing cars**: three drivers in ten have it on loud; with the driver's window down, always.

- **Shelves**: a shop, a bar or a flat whose dice put a `radio` shelf up (data/interiors/decor.json) plays one of `rooms` in radio.json while
  the lamps are on in there. From the street only the bass comes through.
- **Under a bridge or a roof** a car's radio gets quiet and crackles.

**A new song**: a function in compose.py and in its `SONGS`, a run of the script, and a pair [name, length] in radio.json (the test compares the length). **A new station**: a row.

Test: `radio`. **Not yet**: a song that stops when the car is wrecked.
