# Saves

`state.save.register_section(name, version, write, read, upgrade)`. `write` returns plain data and must return a copy,
because a worker encodes it after the world has moved on. `upgrade(from, data)` goes up one version at a time.

- `user://saves/<world>/world.sav`, with `world.1.sav` and `world.2.sav` before it, and `slot_01` to `slot_15`.
- Written to a temp file and swapped in. A damaged section is skipped and listed in `report`; a damaged file falls back to the one before.
- Autosave every 5 real minutes, on leaving a world and on closing the window. Only the host saves the world.

The always-on world writes differently: a log of what changed, docs/systems/server.md.

Not done: manual slots have no screen yet. Collecting 10,000 entities takes about 20 ms on the main thread, more than one
60 fps frame, so it has to be spread over frames before worlds get that big.
