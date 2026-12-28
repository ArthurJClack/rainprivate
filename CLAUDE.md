# RAINSHADOW: notes for Claude

An original open-world crime game about smuggling, in the fictional PNW State of Cascara. The title is a working title.
Godot 4.7, GDScript, Jolt, GL Compatibility. Read docs/ARCHITECTURE.md and docs/systems/<system>.md first.

## Rules
- Sim and view split: src/<system>/ is headless rules, drawing goes in src/view/.
- Entities by stable id (src/core/ids.gd). Never keep node paths across frames, saves or the network.
- Content is rows in data/*.json (first key `_schema` describes the row). Adding content must not need code.
- Systems talk through `Events.post()`, never by calling into each other.
- Typed GDScript: `var x: float = d.x`, never inferred from a Variant. `preload()` instead of a new `class_name`.
- 30 Hz sim tick, 60 Hz physics, SI units. Random numbers only from `Game.state.rng.stream("<system>")`.
- Every system reports its ms through src/core/cost.gd and saves only its own section.
- Multiplayer from day one: the host owns the state, solo is a one-player session. Send world coordinates.
- Interactivity and world detail beat visuals when budgets compete. Fun first, no chores.
- Every name, brand, character and place is original.

## Working
- `python tools/run_tests.py` runs everything (about 9 minutes, most of it the 10 km streaming run and the performance gate). `... core save` runs just those.
- New system: src/<system>/, tools/tests/<system>_test.gd + .tscn (extend test_base.gd), docs/systems/<system>.md.
- Models, textures and sounds come in through docs/systems/assets.md and need a credits row.
- Props, furniture, items and signs are built by code (tools/blender/models/, docs/systems/models.md), not by hand.
- Screenshots: `godot --path . res://tools/shots/shots.tscn` writes build/shots/.
- On foot in the district: menu, PORT HALLOWAY. `res://tools/shots/onfoot.tscn` and `people.tscn` take pictures of it, `guns.tscn` of the range,
  `cars.tscn` of every car, `driving.tscn` of getting in and driving, `props.tscn` of what stands about and breaks, `traffic.tscn` of the traffic,
  `damage.tscn` of wrecked cars, `moves.tscn` of climbing, gates and carjacking, `city.tscn` of the residents through the day,
  `minds.tscn` of talking and holding people up, `police.tscn`, `search.tscn` (officers in buildings), `hide.tscn` (hiding places), `agencies.tscn` and `chases.tscn` of the police, `cameras.tscn` of the cameras, `smuggle.tscn` of smuggling, `store.tscn` of the corner store, `hud.tscn` of the HUD and maps, `weather.tscn` of the weather, `rain.tscn` of rain on glass, metal and stone, `water.tscn` of the sea, `bags.tscn` of bags, `story.tscn` of the first hour, `boats.tscn` of the water taxis, `home.tscn` of the safehouse, `locks.tscn` of breaking into cars, `theft.tscn` of cloners, trackers and the garage, `inside.tscn` of the rooms behind the front doors, `loft.tscn` of attics, `skylight.tscn` of roof windows, `clothes.tscn` of clothes and the wardrobe, `phone.tscn` of the phone, `heist.tscn` of breaking into shops, `left.tscn` of what lies about, `liquids.tscn` of spills and fire, `masks.tscn` of masks and helmets, `bikes.tscn` of every bike, `riding.tscn` of riding them, `pockets.tscn` of picking pockets, `carlife.tscn` of gas stations, chargers and the impound lot, `kits.tscn` of what goes on guns, `eyes.tscn` of guns in first person, `smithy.tscn` of the bench, `armor.tscn` of gun stores and plates, `blood.tscn` of hits and blood, `cash.tscn` of cash machines, `rounds.tscn` of the armored truck, `jeweler.tscn` of jewelers and dye packs, `washers.tscn` of laundries, `inn.tscn` of hotel rooms, `tunnels.tscn` of ways between basements, `sewers.tscn` of the storm drains, `cards.tscn` of card games, `strongbox.tscn` of the safes behind pictures, `firms.tscn` of owning a shop, `ward.tscn` of the hospital, `jail.tscn` of the jail, `gen.tscn` of who the generator makes, `after.tscn` of hospitals, candles and signs, `around.tscn` of the whole city from the street, `gait.tscn` of how people move, `bridges.tscn` of the drawbridges, `tumble.tscn` of people going down, `dashes.tscn` of the dashes and the GPS, `talk.tscn` of talking fights down, `poles.tscn` of bent posts, `wires.tscn` of power poles, `skiffs.tscn` of the boats one drives, `afloat.tscn` of other people's boats and the Coastal Patrol, `fishing.tscn` of fishing, `slips.tscn` of the launch ramp and boats on trailers, `landing.tscn` of cars on boats, `ferry.tscn` of the car ferry, `encounters.tscn` of random encounters, `roofs.tscn` of roofs, lamps, traffic lights and windows at night, `menus.tscn` of the main menu and its pages, `windows.tscn` of rooms behind windows, `races.tscn` of street races.
- `python tools/film.py walk` (or turn, skid, rain, street ...) films a scene with sound and lays its frames out on a sheet: build/film/.
- Maps bake themselves from the menu; `godot --headless --path . res://tools/bake.tscn` does it by hand. Raise `VERSION` in src/bake/baker.gd when bake code changes.
- A push to main publishes a build that players' Rainshadow.exe picks up by itself: docs/systems/release.md.
- The test `guest` compares what the host and a friend who joined see (docs/systems/playtest.md).
- `python tools/bots.py --seeds 1-6 --minutes 5` lets bots play and lists what broke. Rules read `Clock`, never `Time`, wait with `Clock.after(s, what)`, never a scene tree timer, and give what a thread makes a tick to arrive at, or replays split.
- The world server: `godot --headless --path . res://scenes/server.tscn -- --world <folder>`.
- On screen: symbols, not words, and only while they matter; words on buttons (one to three), in speech and in menus. A new notice or a long prompt needs a row in data/ui.json (docs/systems/hud.md).
- Leave with `Game.quit(code)`, never `get_tree().quit()` once a world was open: the engine drops our sound library before its sound thread stops. `MALLOC_PERTURB_=165` makes such mistakes crash every time on Linux.
- F3 in game: frame time, ms per system, streaming, memory.
- `anchors`: in `_ready()` use `set_anchors_and_offsets_preset`; `set_anchors_preset` keeps the old size of 0.

## Status
Phase 0 is in (0.1 to 0.12), except two things: 60 fps on real hardware hasn't been measured (run the gate there), and the test road is
driven by a stand-in car (docs/systems/perf.md).
Phase 1: 1.1 the waterfront, 1.2 buildings (docs/systems/waterfront.md), 1.3 on foot (docs/systems/player.md),
1.4 guns (docs/systems/combat.md; try them on Pier 42),
1.8 and 1.8b people, hit reactions, ragdolls, crowds (docs/systems/people.md). 1.5 cars (docs/systems/cars.md; F at any car door),
1.8c things that move and break (docs/systems/props.md),
1.6 cars online, crashes too (docs/systems/cars.md). 1.7 traffic (docs/systems/traffic.md).
1.8d car damage (docs/systems/damage.md). 1.8e climbing, gates, pulling drivers out (docs/systems/moves.md).
1.9 residents: 300 people with homes, jobs and days (docs/systems/residents.md).
1.10 what they notice, remember and say (docs/systems/minds.md; E in front of someone).
1.11 the police: calls, patrols, chases, arrests (docs/systems/police.md).
1.12 smuggling: loads, a job from the pier, traffic stops (docs/systems/smuggling.md).
Suppliers one after the other, prices that move, cases of one's own, orders (docs/systems/smuggling.md; test `market`; `runs.market.price(region, good)`, `runs.knows(key, sid)`; pictures `suppliers.tscn`).
1.13 the corner store and robbing it (docs/systems/holdup.md).
1.14 HUD, minimap, big map, police radio (docs/systems/hud.md).
1.15 weather, wet roads, day and night, rain on everything it lands on (docs/systems/weather.md; `open_sky()` in src/render/drops.gdshaderinc). 
1.16 the whole slice: safehouse, tow trucks, a State Patrol car, friends join beside you (docs/systems/safehouse.md; test `slice`).
1.17 the sea: tides, waves, swimming, floating, sinking cars, docks (docs/systems/water.md).
The water taxis: two boats on a timetable that only the clock decides, decks that take everybody along (docs/systems/water.md; test `boats`; `Boats.pose(k, tick)`, `Body.aboard`, `Body.speed()` = over the ground).
1.18 bags: carry, sling, throw, pack (docs/systems/bags.md).
1.19 the first hour: ferry, Wren and Ike, hints, pause menu (docs/systems/story.md). 
1.20 replays, bots, debug keys F4 to F8 (docs/systems/playtest.md). 
1.21 locked cars: slim jims, windows, wires, alarms, owners (docs/systems/security.md; test `lock`).
1.22 the always-on world server: accounts, journal, console, Windows service (docs/systems/server.md; test `server`). Phase 1 is done.
Phase 2: 2.1 the whole city, map `halloway` (docs/systems/city.md; tests `city_bake`, `city_life`). `waterfront` is the small map most tests use.
2.2 three police agencies, files on suspects, heat 0 to 6 each (docs/systems/police.md; test `agencies`).
2.3 talking at the car window, box-ins, PIT, spike strips, roadblocks, helicopter, dog (docs/systems/police.md; test `stops`).
2.4 shop cameras, city domes, plate readers, a bandana (docs/systems/cameras.md; test `cameras`).
2.22 cameras that can be broken, readers one can be too fast for, a plate flipper, pictures of what sees us, the crew's body cams (docs/systems/cameras.md; tests `cameras`, `phone`; `cameras.reads(c, r)`, `feeds.gd`, layers bit 17 and 18 are its).
2.5 key cloners, relay boxes, trackers, a garage that buys cars, a car of your own (docs/systems/theft.md; test `theft`).
2.6 rooms behind every front door, a second floor in bigger homes, and basements, back rooms or one or two floors upstairs in shops, each cut up its own way, burglary, alarms, pawn shops (docs/systems/interiors.md; test `interiors`; `Plan.climb(of)`, `Plan.floors(of)`, `Plan.extras`, src/interiors/suite.gd).
2.7 clothing: ten layers, wardrobe, shops, rain, blood, what witnesses say (docs/systems/clothing.md; test `clothing`; `Clothes.look(id)` / `says(id)`).
2.8 the phone (P): maps, texts and calls, a bank, a marketplace, a feed, a scanner (docs/systems/phone.md; test `phone`; a new app = a folder and a row).
2.9 population 3,000 with a thread that thinks for them, tempers, fights, armed civilians, filming, panic, gossip (docs/systems/residents.md, tempers.md; tests `pop2k`, `tempers`).
2.10 what is left behind stays: guns, the dead, car parts, holes, loose bricks (docs/systems/persist.md; test `persist`).
2.11 liquids and fire: spills, leaking barrels and cars, gas trails, explosions, jerrycans (docs/systems/liquids.md; test `liquids`; `liquids.spill(kind, at, ml)`, `liquids.blast(at, power, who)`).
2.12 masks, helmets, unknown suspects, fake papers (docs/systems/identity.md; test `identity`; `Masks.cover(id)`, `identity.strange`).
2.13 motorcycles, scooters, bicycles: 19 bikes, leaning, slides, wheelies, coming off (docs/systems/bikes.md; test `bike`; `Models.bike(id)`, `Models.pedal(id)`; `Models.ids()` is cars only).
2.14 car life: gas, charging, flats, batteries, plates as things, tint, car wash, tickets, the impound lot, glovebox, leaning out (docs/systems/carlife.md; test `car_life`; `Life.through/legible/trouble(r)`, small state in `Row.life`).
2.15 pickpocketing: wallets, phones, keys that fit the real car and home (docs/systems/pockets.md; test `pickpocket`; `security.car_of(slot)`, `Body.latch`).
2.16 traffic rules: kinds of drivers, signs and lights as things, tow trucks, crews, an officer in the crossing, road rage, curb parking, buses (docs/systems/traffic.md; test `traffic_rules`; `tools/shots/rules.tscn`).
2.17 hospitals, jail, death, newcomers, visitors (docs/systems/lifecycle.md; test `lifecycle`; `residents.send_away(l, why, until)`; slots from `folk.locals` on are visitors).
2.18 who people are: bodies, hair, walks, habits, taste, voices, minds, life stories, dogs (docs/systems/generator.md; test `generator`; everything comes out of `one.n` through src/pop/generator.gd, `Gen.told` holds age and salt).
2.19 store security: three tiers, back doors with pins, codes, wires, recorders, safes, guards, shoplifting, the Jotter app (docs/systems/store_security.md; test `store`; `StoreRules.tier/has`, `Room.spot([x, z])` knows the stairs).
A dash for every car and a GPS: a new car needs a row in data/dashes.json (docs/systems/dash.md; test `dash`).
Jewelers with glass cases to smash, and dye packs in stolen money (docs/systems/jewelers.md; test `jeweler`; `Cases.of(p)`, `clothes.paint(id, how)`, `play.dye.luck = 0.0` where a test counts money).
A hospital one can walk into: who we hurt lies in it, the desk patches us up, one wakes up outside it (docs/systems/lifecycle.md; test `ward`; `residents.lay(l, door, k)`, `combat.wakes`, `Residents.SLEEP`).
BUSTED: an arrest ends the attempt with a screen of its own and settles every warrant (docs/systems/police.md; test `police_v0` part `caught`; `police._clean`, `Wounds.safe`, src/ui/busted.gd; pictures `busted.tscn`).
A jail one can walk into: people in its cells, bail, keys to break them out, one's guns back after an arrest (docs/systems/lifecycle.md; test `jail`; `jail.place`, `lifecycle.locked`, `police.searched`).
Card games for real money at every card table, with bluffs, tells and a card up the sleeve (docs/systems/cards.md; test `cards`; `Cards.on(id, over, k, day)`, `row.tables` in the plan of a room).
The manager's own safe behind a picture in offices upstairs, in basements and back rooms (docs/systems/store_security.md; test `strongbox`; `Strongbox.spot(room)`, `Strongbox.holds(id, kind, tier, n)`).
Shops that remember a thief: a picture by the till, in the whole chain, staff that wants its money or calls quietly, ways off the list (docs/systems/store_security.md; test `board`; `board.put(p, what, peer, desc, worth, taped)`, `board.of(p)`, deeds in data/crime/board.json; pictures `board.tscn`).
The counting room over some bars: money that grows by the hour, somebody hired to mind it, ways past them (docs/systems/store_security.md; test `counting`; `counting.pile(p)`, `row.watch`, `Residents.heavy(l)`; pictures `counting.tscn`).
Hotels with rooms upstairs: a key from the desk, bed, bath, doors that lock, other guests' suitcases, a card for every room, maids with a cart in the morning, room service in the evening (a tray in one's hands opens doors: `supper.lets`), breakfast in the lobby (docs/systems/inn.md; test `inn`; `Inn.rooms(room)`, `inn.own(peer, room)`, `row.inn`, `Doors.knobs`, `maids.of(l)`, `breakfast.of(l)`).
Tunnels between basements of neighbors, with a steel door that opens from one side (docs/systems/tunnels.md; test `tunnels`; `of.links`, `Room.mouth(p)`).
Storm drains under the avenues with a manhole in most blocks: worked out from the streets, water that follows the rain (docs/systems/sewers.md; test `sewers`; `sewers.at(p)`, `Sewers.depth()`, places.json `sewers`, ladders with `lid`; officers follow whoever they saw go down: src/police/drains.gd, `sewers.push(p)`, `sewers.light(p)`; people who live there, sell soup and lie to officers: kind `camp` in data/world/stands.json, `Sewers.camp(r, k)`; doors from basements: test `hatches`, `of.drain`, `Room.culvert(p)`; pictures `sewers.tscn`; one opens on the ship canal, with a float for boats: src/world/outfall.gd, `mouth` of a row, `sewers.outside(p)`, test `outfall`, pictures `outfall.tscn`).
Officers come into buildings: after whoever they saw go in, and after a call, room by room, through locked doors, tunnels and drains (docs/systems/police.md; test `indoors`; `Case.den`, `police.rooms`, `Footing.make(solids, start).way(a, b)` = how one walks through any room, stairs too; people in there open, point or lie: `police.rooms.people.side(l, case, room)`; pictures `search.tscn`).
Work clothes one is taken for staff in, and sets of them on hooks in back rooms (docs/systems/identity.md; test `workwear`; `workwear.lets(peer, l, p, dt)`, a new role = a row in data/crime/workwear.json; pictures `workwear.tscn`).
Hiding in wardrobes, lockers, under beds, in dumpsters: officers look into some (docs/systems/police.md; test `hide`; `Body.hidden()`, `hideouts.near(p)`, a new kind = a row in data/crime/hides.json; pictures `hide.tscn`).
Laundries: machines for red bills and bloody jackets, books for marked ones (docs/systems/cash.md; test `washers`; `Washers.of(p)`, `Washers.keeps_books(room)`).
Shops one can buy and run: takings, books for marked bills, questions from the staff, a sign of one's own, partners, hiring people off the street, smuggled cases under the counter (docs/systems/firms.md; test `firms`; `firms.for_sale(p)`, `vault.owned(b, p)`, event `shop_robbed`, `residents.trade(a, b)`).
2.20 cash: pockets that fill up, cash machines, what is lost when busted or dead, hot goods and fences, a crew account, stakes (docs/systems/cash.md; test `cash`; `Cash.hot(name)`, `Wallet.room(peer)`).
2.21 greet, taunt, calm, provoke (hold T), who started it, warning and wounding shots, guns that show, a trunk rack (docs/systems/talk.md; test `talk`; `social.judge`, `intent.how(id)`, `strays.nerve`). Phase 2 is done.
Bus riders, dogs that bark and can be petted, all-night diners (docs/systems/residents.md; tests `traffic_rules` part bus, `minds`, `pop`; `residents.riders`; pictures `dogs.tscn`).
The fire engine: comes when something burns, a hose, a water cannon on the roof (docs/systems/liquids.md; test `hoses`; `works.call_fire`).
Riding the bus and yellow cabs: a cab one waves down drives to the map's mark, with a meter, and can be skipped (docs/systems/traffic.md; test `fares`; `Models.fare(id)`, `Cars.fare(r, seat)`, `town.ways().closest(at)`; by phone `fares.order(peer)`, app Curbline; pictures `rides.tscn`).
Boats one drives: a rowing skiff, a work skiff, a runabout and a 900 hp smuggler, tied up at the docks (docs/systems/skiffs.md; test `skiffs`; `Models.boats()`, `Models.boat(id)`, data/boats.json, `cars.holed`, `Sea.hold` stops the tide's current too).
Cars on boats: a landing craft with a bow ramp, launches on both sides of the lake (docs/systems/skiffs.md; test `landing`; `cars.decks`, `boat.deck` in data/boats.json, `launches` in a map's json, `Car.STOP`; pictures `landing.tscn`).
The car ferry over the lake: a timetable, spans that follow the tide, traffic that comes along, a cabin upstairs (docs/systems/ferry.md; test `ferry`; `crossings` in a map's json, `Boats.lines`, `Boats.taxis()`, `Towing.sails(r)`; pictures `ferry.tscn`).
Other people's boats and the Coastal Patrol: skippers, fishing, stops and chases at sea (docs/systems/afloat.md; test `afloat`; `Skipper.wet(x, z)`, `afloat.launch(at, plan)`, data/water/boaters.json; an agency with `afloat` is run by src/police/flotilla.gd and has to be the last row; `sails(b, cars)` = somebody in a boat).
Fishing from docks and boats, gas pumps at the docks, cases overboard (docs/systems/fishing.md, smuggling.md, carlife.md; test `fishing`, `afloat` parts `dump unseen haul gas`; `fishing.over(peer)`, `loads.overboard`; pictures `fishing.tscn`).
Boats on trailers and the launch ramp (docs/systems/towing.md; test `slips`; `cradle` in data/trailers.json, `places.ramps`, `towing._water(trailer)`, `Stops._behind(car)` = all it pulls; pictures `slips.tscn`).
Food carts and street musicians, run by residents without a job (docs/systems/residents.md; test `stands`; `Stands.plan(places)`, `residents.hire(l, ...)`; pictures `stands.tscn`).
Undergrowth: grass, ferns, brambles, flowers and stones on bare ground near the eye, weeds in cracks, and the dressed quay (docs/systems/city.md; test `undergrowth`; rows in `data/world/undergrowth.json`, `data/shoreline.json`, `data/forecourts.json` for lots along a street, `data/grounds.json` for what lies behind campus blocks and strips of shops, `data/landings.json` for the shore at the ferries; pictures `around.tscn -- at:x:y:z:yaw:hour:up`).
Animals: cats, raccoons, opossums, rats, deer, coyotes, seals and herons (docs/systems/weather.md; test `wildlife`; rows in `data/world/wildlife.json`; pictures `wildlife.tscn`). Birds that scatter (test `birds`; `birds.scare(at, reach)`) and bicycles in the traffic (docs/systems/traffic.md; test `traffic_rules` part `pedal`). `parked` checks that every car stays put when nobody is in it.
The armored truck that fills the cash machines, and robbing it (docs/systems/rounds.md; test `rounds`; `works.call_cash`, `Row.life.seal`).
Losing one's feet: reeling, tripping, over hoods and roofs, through the windshield, tackles, reflexes, dragging (docs/systems/tumble.md; test `tumble`; `Combat.stagger(id, push, s)`, `Body.drags`, `Hull.here`).
Car physics on top (docs/systems/cars.md): automatics that think (`car/auto_box.gd`, data/vehicles/gearboxes.json; test `auto_box`), slipstream.
Towing: four trailers, straps, winches, by hand and online (docs/systems/towing.md; tests `towing`, `towing_net`; `tools/shots/towing.tscn`, `trailers.tscn`; `Models.trailer(id)`, `Row.tows/pulled/decked`, `cars.towing.train(r)`; things tied down in beds `props.ties`, test `ties`; traffic that pulls and carries `town.hauls`, data/traffic/hauls.json, test `hauls`; `Models.bare(id)` = no cabin: a bike or a trailer).
The gunsmith and guns in first person: 84 parts, sights that slide, real scopes (docs/systems/gunsmith.md; test `gunsmith`; `Kit` is 14 bytes, `Guns.row(gun, kit)`).
Gun stores and armor plates that crack (docs/systems/armor.md; test `armor`; `GunStore.set_of(id)`).
Hits and blood: holes by material, chips, spray, drips, prints, wounds that show (docs/systems/impacts.md; test `impacts`; numbers in data/blood.json; option BLOOD).
The car radio: 7 stations, R (docs/systems/radio.md; test `radio`; `CarRadio.on(r)`, songs from tools/radio/compose.py).
Random encounters: ten little scenes near players, played by residents (docs/systems/encounters.md; test `encounters`; `encounters.start(id, peer)`, a new one = a row in data/encounters/scenes.json).
Drawbridges, gardens, poles and wires: docs/systems/city.md (test `bridges`).
Rough streets, styled signs, little scenes on every block, grime, 15 more kinds of shops, things on every wall (docs/systems/streetlife.md; tests `bumps`, `humps`, `clutter`; `Under.relief(x, z, surface)`, rows in `data/scenes.json`, `data/signs.json`, `data/interiors/decor.json`; pictures `rooms.tscn`, `signs.tscn`).
21 kinds of houses with their own roofs, porches, bays, dormers, towers and garages, no two neighbors alike (docs/systems/homes.md; test `homes`; rows in `data/homes.json`, `lot.home`; pictures `houses.tscn`).
Attics one can climb up to, cut out of each house's own roof, and third floors in the biggest (docs/systems/interiors.md; test `loft`; `of.loft`, `Loft.over(u, z)`; pictures `loft.tscn`).
Roof windows in attics, out onto the roof and back in (docs/systems/interiors.md; test `roof`; `Skylights.of_room(of, row)`, `spots.skies`, `Room.over_roof(l)`; pictures `skylight.tscn`).
Shop names, 25 chains and signs that get finer up close (docs/systems/streetlife.md; test `names`; `Trades.words(name)` = what a shop sells, never read a trade out of its name; `places.signs`, src/view/brand_signs.gd, rows in `data/trade_names.json`, `chain` in `data/brands.json`).
Roofs after the real ones: six kinds that age, moss, ponds and drains, 17 kinds of things on them (docs/systems/roofs.md; test `lamps`; `Roofs.dress`, rows in `data/rooftops.json`).
Street lamps with sensors, sodium and LED, faults, that can be shot out to hide; traffic lights with countdowns; windows by the hour (docs/systems/lamps.md; test `lamps`; `lamps.now(i)`, `props.darken(i, at)`, `Weather.bright`).
Sidewalks with ramps, round corners, slabs lifted by roots, gutters and drains, streets of concrete slabs (docs/systems/streetlife.md; test `sidewalks`; `"surface": "tarmac_slabs"` on a street that runs along x).
Highways: concrete lanes, shoulders, rumble strips one feels, guardrails, exit signs, mile posts, noise walls, power lines (docs/systems/highways.md; test `highway`; rows in `data/highways.json`; `Highway.room(p, own)`; pictures `around.tscn -- hwy_...`).
Furnished rooms behind every window: 62 kinds, 392 pictures with depth, by flat, tenant or hotel, and the real ones where one can walk in (docs/systems/windows.md; test `windows`; rows in `data/interiors/window_rooms.json`, `Windows.program(use, name, loft)`; pictures `windows.tscn`).
Street races: six courses with rivals, a pot, races for the cars, time trials, friends in the same race (docs/systems/races.md; test `races`; a new race = a row in `data/races/courses.json`, `points` for roads that bend; `races.fill(id)`, `Racer` is a `Row.pilot`; pictures `races.tscn`).
Nobody ever has a visible face: the mosaic in src/render/face_mosaic.gdshader covers every one, in every view.
