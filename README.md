# RAINSHADOW

An open-world crime game about smuggling in the rainy State of Cascara. Working title, early days.

**Play it (Windows):** download [Rainshadow.exe](https://github.com/ArthurJClack/rainprivate/releases/latest/download/Rainshadow.exe) and open it. It gets the newest build each time.

To work on it, open the folder in Godot 4.7 and press play. PORT HALLOWAY builds the city (about a minute, once) and puts you there on foot: WASD, mouse, Shift sprint, Space over and up things, C crouch (hold: prone), Q cover, E use, V first person, X shoulder, 1 to 4 gestures. A pad works too. SKERROW ISLAND builds the test island (a few seconds, once) and flies over it: WASD, Q/E, Shift, N for night, F3 for stats. TEST CITY is the gray streaming test. MULTIPLAYER hosts or joins by address.

`python tools/run_tests.py` runs the checks.

`godot --path . res://tools/perf/gate.tscn` measures how it runs on your machine.
