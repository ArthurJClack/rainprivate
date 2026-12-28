extends RefCounted
## Everything that runs in a district, in the order it has to be made, without a picture or a player at the keyboard: the
## game's scene (src/view/play.gd) and the server (src/server/server.gd) build the same one. No rules in here.

const Origin := preload("res://src/world/origin.gd")
const Baked := preload("res://src/world/baked_source.gd")
const Baker := preload("res://src/bake/baker.gd")
const Spots := preload("res://src/actors/spots.gd")
const Players := preload("res://src/actors/players.gd")
const Combat := preload("res://src/combat/combat.gd")
const GunStore := preload("res://src/crime/gun_store.gd")
const Smith := preload("res://src/combat/smith.gd")
const Liquids := preload("res://src/world/liquids.gd")
const Moving := preload("res://src/world/moving.gd")
const Props := preload("res://src/props/props.gd")
const Haul := preload("res://src/actors/haul.gd")
const Jostle := preload("res://src/actors/jostle.gd")
const Persist := preload("res://src/core/persist.gd")
const Stashes := preload("res://src/items/stashes.gd")
const Scrap := preload("res://src/vehicles/scrap.gd")
const Docks := preload("res://src/world/docks.gd")
const Sewers := preload("res://src/world/sewers.gd")
const Outfall := preload("res://src/world/outfall.gd")
const Moored := preload("res://src/world/moored.gd")
const Boats := preload("res://src/world/boats.gd")
const Drawbridge := preload("res://src/world/drawbridge.gd")
const Doors := preload("res://src/doors/doors.gd")
const Strays := preload("res://src/pop/strays.gd")
const Residents := preload("res://src/pop/residents.gd")
const Walks := preload("res://src/pop/walks.gd")
const Minds := preload("res://src/pop/minds.gd")
const Social := preload("res://src/pop/social.gd")
const Intent := preload("res://src/combat/intent.gd")
const Rack := preload("res://src/items/gunrack.gd")
const Tempers := preload("res://src/pop/tempers.gd")
const Lifecycle := preload("res://src/pop/lifecycle.gd")
const Police := preload("res://src/police/police.gd")
const Afloat := preload("res://src/traffic/afloat.gd")
const Bags := preload("res://src/items/bags.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const Cash := preload("res://src/economy/cash.gd")
const Rounds := preload("res://src/economy/rounds.gd")
const Hoses := preload("res://src/world/hoses.gd")
const Stands := preload("res://src/world/stands.gd")
const Encounters := preload("res://src/encounters/encounters.gd")
const Fares := preload("res://src/traffic/fares.gd")
const Races := preload("res://src/races/races.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Vault := preload("res://src/crime/store_security.gd")
const Burglary := preload("res://src/interiors/burglary.gd")
const Interiors := preload("res://src/interiors/interiors.gd")
const Weather := preload("res://src/world/weather.gd")
const Safehouse := preload("res://src/home/safehouse.gd")
const Intro := preload("res://src/story/intro.gd")
const Tow := preload("res://src/vehicles/tow.gd")
const Town := preload("res://src/traffic/town.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Cameras := preload("res://src/police/cameras.gd")
const Lamps := preload("res://src/world/lamps.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Identity := preload("res://src/identity/identity.gd")
const Masks := preload("res://src/clothing/masks.gd")
const Security := preload("res://src/vehicles/security/security.gd")
const Theft := preload("res://src/vehicles/security/theft.gd")
const CarLife := preload("res://src/vehicles/life/life.gd")
const Pockets := preload("res://src/crime/pockets.gd")
const Impound := preload("res://src/vehicles/life/impound.gd")
const Cases := preload("res://src/crime/cases.gd")
const Strongbox := preload("res://src/crime/strongbox.gd")
const Counting := preload("res://src/crime/counting.gd")
const Board := preload("res://src/crime/board.gd")
const Workwear := preload("res://src/crime/workwear.gd")
const Skylights := preload("res://src/crime/skylights.gd")
const Hideouts := preload("res://src/crime/hideouts.gd")
const Dye := preload("res://src/economy/dye.gd")
const Ward := preload("res://src/pop/ward.gd")
const Jail := preload("res://src/pop/jail.gd")
const Fishing := preload("res://src/world/fishing.gd")
const Cards := preload("res://src/economy/cards.gd")
const Inn := preload("res://src/economy/inn.gd")
const Breakfast := preload("res://src/economy/breakfast.gd")
const Maids := preload("res://src/economy/maids.gd")
const Supper := preload("res://src/economy/supper.gd")
const Washers := preload("res://src/economy/washers.gd")
const Firms := preload("res://src/economy/firms.gd")
const Phone := preload("res://src/phone/phone.gd")
const Garage := preload("res://src/economy/garage.gd")
## What build() makes, by name; play.gd has a variable for each.
const PARTS := ["workwear", "skylights", "hideouts", "cases", "counting", "board", "strongbox", "dye", "washers", "cards", "inn", "firms", "ward", "jail", "players", "left", "combat", "smith", "cars", "props", "lamps", "liquids", "doors", "docks", "sewers", "outfall", "boats", "moored", "bridges", "home", "strays", "scrap", "town", "afloat", "fishing", "residents", "minds", "lifecycle", "tempers", "police", "social", "intent", "cameras", "masks", "clothes", "gun_store", "identity", "security", "theft", "life", "impound", "pockets", "cash", "rounds", "hoses", "fares", "races", "stands", "encounters", "loads", "stashes", "runs", "garage", "holdup", "interiors", "burglary", "vault", "phone", "story", "tow", "rack"]

var world: Origin
var weather: Weather
var read_input := Callable()       # what our own player presses, empty = there is none
var read_drive := Callable()
var players: Players = null
var left: Persist = null           # what lies about
var combat: Combat = null
var smith: Smith = null            # what is on the guns
var gun_store: GunStore = null     # where they are sold, and armor plates
var cars: Cars = null
var props: Props = null
var haul: Haul = null              # who drags whom
var jostle: Jostle = null          # people and things that run into people
var liquids: Liquids = null        # what is spilled, and what burns
var doors: Doors = null            # null: none on this map
var docks := Docks.new()
var sewers := Sewers.new()
var outfall := Outfall.new()
var moored := Moored.new()         # boats at the piers
var boats := Boats.new()           # the water taxis
var bridges := Drawbridge.new()
var home: Safehouse = null         # null: this map has none
var strays: Strays = null
var scrap: Scrap = null                 # what came off cars
var town: Town = null              # null: a map without streets
var residents: Residents = null    # null: nobody lives on this map
var social: Social = null          # what is said across the street, and who minds a gun that shows
var intent: Intent = null          # what shots past somebody, or into a leg, do
var rack: Rack = null              # long guns in the trunk of one's own car
var tempers: Tempers = null        # what makes them angry, and what they do then
var minds: Minds = null            # what they notice and say
var police: Police = null
var afloat: Afloat = null
var fishing: Fishing = null        # rods, lines and what bites
var lifecycle: Lifecycle = null    # hospital, jail, the dead and whoever comes after them
var lamps: Lamps = null             # the street lamps: which are on
var cameras: Cameras = null         # who watches the streets
var masks: Masks = null
var identity: Identity = null      # who the police think somebody is
var clothes: Clothes = null        # who wears what
var security: Security = null      # whose the parked cars are, and their locks
var theft: Theft = null            # cloners, trackers, cars of one's own
var life: CarLife = null           # fuel, tires, plates, tint
var pockets: Pockets = null        # wallets, phones and keys of other people
var impound: Impound = null        # where cars may stand, and where they go otherwise
var garage: Garage = null          # who buys cars
var loads: Loads = null            # smuggled goods, and who wants them
var loose_bricks: Array = []       # in the storm drains, where
var stashes: Stashes = null        # holes in the ground, loose bricks
var runs: Runs = null
var cash: Cash = null              # cash machines, what pockets hold, what is lost with them
var fares: Fares = null            # riding the bus, and cabs
var races: Races = null            # street races
var stands: Stands = null          # food carts and street musicians
var encounters: Encounters = null  # small things that happen near players
var hoses: Hoses = null            # fire engines, and what comes out of them
var rounds: Rounds = null          # the armored truck that fills them
var holdup: Holdup = null          # stores and who robs them
var story: Intro = null            # the first hour. Whoever builds this puts it in the tree, once somebody listens to it
var tow := Tow.new()
var interiors: Interiors = null    # the rooms behind all the other front doors
var vault: Vault = null            # safes, alarm companies and shelves of the shops
var counting: Counting = null      # who minds the money over a bar
var skylights: Skylights = null    # roof windows one climbs through
var hideouts: Hideouts = null      # wardrobes and dumpsters to hide in
var board: Board = null            # pictures of thieves by the till
var workwear: Workwear = null      # clothes one is taken for staff in
var strongbox: Strongbox = null    # the little safes behind pictures
var cases: Cases = null            # glass cases, and what is in them
var ward: Ward = null              # hospitals: who lies in them, and the desk
var jail: Jail = null              # who sits in the cells, bail, one's things
var inn: Inn = null                # rooms for the night in hotels
var cards: Cards = null            # card games in bars
var washers: Washers = null        # the machines in a laundry, and its books
var firms: Firms = null            # shops players own
var dye: Dye = null                # packs of dye in stolen money
var burglary: Burglary = null      # going in there uninvited
var phone: Phone = null            # everybody's, and what is in them
var insides: Array[Rooms.Room] = []


## Into `to`, one after the other. `world` and `weather` are in the tree already.
func build(to: Node, p_world: Origin, p_weather: Weather, source: Baked) -> void:
	world = p_world
	weather = p_weather
	players = Players.new()
	var spots := Spots.load_map(Baker.dir_of(Game.map))
	Stands.plan(spots.data)
	Races.keep_free(spots.data, Game.map)
	players.setup(world, spots, source)
	players.read_input = read_input
	var den := Safehouse.find(Rooms.of(players.spots.data, null))
	if den != null and Net.is_host():
		players.spawns = [Safehouse.start(den)]
	if not Net.is_host():
		# Next to the host, wherever they are.
		players.spawns = [{"x": float(Net.info.x), "y": float(Net.info.y), "z": float(Net.info.z), "yaw": float(Net.info.get("yaw", 0.0))}]
	to.add_child(players)
	masks = Masks.new()
	masks.players = players
	to.add_child(masks)
	var spares: Array = Loads.spares() + Bags.spares() + Supper.spares() if players.spots.data.has("blocks") else []
	var cargo: Array = Town.Hauls.pool() if players.spots.data.has("roads") else []
	if Net.is_host() and Game.state != null:
		Props.prepare()
		var standing := (players.spots.data.get("props", []) as Array).filter(func(p: Array) -> bool: return Props.rows.has(p[0])).size()
		Moving.settle(Game.state, Game.map, standing, spares.size() + cargo.size())
		if not spares.is_empty():
			Loads.renumber(Game.state, standing)
	left = Persist.new()
	left.setup(players)
	to.add_child(left)
	combat = Combat.new()
	combat.left = left
	combat.setup(world, players, Game.map)
	to.add_child(combat)
	smith = Smith.new()
	smith.setup(players, combat.range_, den)
	to.add_child(smith)
	cars = Cars.new()
	cars.setup(world, players)
	cars.read_drive = read_drive
	to.add_child(cars)
	props = Props.new()
	props.setup(world, players, cars, players.spots.data.get("props", []), spares, cargo)
	players.spots.gone = func(i: int) -> bool: return props.flags(i) != 0 or props.moved.has(i) or Game.props.has(i + 1)
	to.add_child(props)
	if not (players.spots.data.get("gates", []) as Array).is_empty():
		doors = Doors.new()
		doors.setup(world, players, cars, players.spots.data.gates)
		to.add_child(doors)
	docks.setup(world, players.spots.data.get("docks", []))
	to.add_child(docks)
	sewers.setup(world, players.spots.data.get("sewers", []))
	sewers.weather = weather
	to.add_child(sewers)
	outfall.setup(world, sewers.list)
	to.add_child(outfall)
	players.entered.connect(func(peer: int) -> void: (players.bodies[peer] as Players.Body).drain = sewers)
	for b: Players.Body in players.bodies.values():
		b.drain = sewers
	moored.setup(world, Game.map, docks)
	to.add_child(moored)
	boats.setup(world, docks, players)
	to.add_child(boats)
	bridges.setup(world, players.spots.data.get("bridges", []))
	bridges.busy = _on_bridge
	to.add_child(bridges)
	if den != null:
		home = Safehouse.new()
		home.setup(players, combat, den)
		to.add_child(home)
	lamps = Lamps.new()
	lamps.setup(props, combat, weather)
	to.add_child(lamps)
	strays = Strays.new()
	strays.setup(world, players, cars)
	strays.left = left
	to.add_child(strays)
	scrap = Scrap.new()
	scrap.setup(world, players, cars)
	scrap.left = left
	to.add_child(scrap)
	if players.spots.data.has("roads"):
		town = Town.new()
		town.setup(cars, players, players.spots.data.roads)
		town.weather = weather
		cars.weather = weather
		town.props = props
		town.strays = strays
		town.combat = combat
		bridges.changed.connect(_bridge_changed)
		to.add_child(town)
		if players.spots.data.has("blocks"):
			var places := players.spots.data
			residents = Residents.new()
			residents.setup(players, cars, strays, Walks.new(town.graph, places.doors, places.seats, Walks.blocks_of(places)))
			residents.town = town
			town.residents = residents
			left.off_street = residents.walks.off
			residents.weather = weather
			var inside := Rooms.of(places, doors)
			for r in inside:
				if r.ready:
					residents.rooms[r.door] = r
			to.add_child(residents)
			minds = Minds.new()
			minds.weather = weather
			minds.setup(residents, combat, doors, places.get("props", []))
			minds.shines = lamps.now
			minds.sewers = sewers
			to.add_child(minds)
			tempers = Tempers.new()
			tempers.setup(minds)
			to.add_child(tempers)
			police = Police.new()
			police.setup(town, residents, minds, combat)
			police.sewers = sewers
			afloat = Afloat.new()
			afloat.setup(cars, players, combat, minds)
			afloat.weather = weather
			to.add_child(afloat)
			fishing = Fishing.new()
			fishing.setup(players, cars, combat)
			to.add_child(fishing)
			if Net.is_host():
				police.flotilla.setup(police, afloat)
				police.flotilla.fishing = fishing
			to.add_child(police)
			left.found.connect(func(n: int) -> void:
				if left.things[n].k == "body":
					police.come_across(left.things[n].at))
			intent = Intent.new()
			intent.setup(minds, tempers)
			intent.police = police
			police.intent = intent
			to.add_child(intent)
			social = Social.new()
			social.setup(minds, tempers, police, places.get("names", []))
			social.intent = intent
			police.social = social
			to.add_child(social)
			lifecycle = Lifecycle.new()
			lifecycle.setup(minds, tempers, police, left)
			to.add_child(lifecycle)
			cameras = Cameras.new()
			cameras.setup(police, places, inside)
			to.add_child(cameras)
			security = Security.new()
			security.setup(cars, minds)
			to.add_child(security)
			theft = Theft.new()
			theft.setup(security, police, places.parking)
			to.add_child(theft)
			loads = Loads.new()
			loads.setup(players, props, cars)
			loads.left = left
			to.add_child(loads)
			runs = Runs.new()
			runs.setup(town, loads, places.parking)
			runs.police = police
			to.add_child(runs)
			garage = Garage.new()
			garage.setup(town, theft, loads, combat)
			to.add_child(garage)
			police.loads = loads
			police.flotilla.watch(loads)
			life = CarLife.new()
			life.setup(cars, players)
			life.loads = loads
			life.minds = minds
			life.theft = theft
			life.police = police
			life.weather = weather
			life.town = town
			to.add_child(life)
			police.life = life
			rack = Rack.new()
			for part: String in ["players", "cars", "loads", "theft", "life"]:
				rack.set(part, get(part))
			to.add_child(rack)
			impound = Impound.new()
			impound.setup(life, doors, props)
			to.add_child(impound)
			if home != null:
				home.police = police
			holdup = Holdup.new()
			holdup.setup(minds, props, doors, inside, loads)
			holdup.police = police
			to.add_child(holdup)
			insides = inside.filter(func(r: Rooms.Room) -> bool: return r.ready)
			if doors != null:
				interiors = Interiors.new()
				interiors.setup(world, players, doors, residents, inside)
				interiors.holdup = holdup
				to.add_child(interiors)
				if Net.is_host():
					police.rooms = Police.Indoors.new()
					police.rooms.setup(police, interiors)
				burglary = Burglary.new()
				burglary.setup(interiors, minds, holdup, props)
				burglary.police = police
			vault = Vault.new()
			for part: String in ["burglary", "cameras", "police", "theft", "tempers"]:
				vault.set(part, get(part))
			vault.setup(holdup)
			police.vault = vault
			if burglary != null:
				burglary.vault = vault
				to.add_child(burglary)
			to.add_child(vault)
			cases = Cases.new()
			cases.setup(vault, combat)
			to.add_child(cases)
			strongbox = Strongbox.new()
			strongbox.setup(vault)
			to.add_child(strongbox)
			if burglary != null:
				counting = Counting.new()
				counting.setup(vault)
				to.add_child(counting)
			hideouts = Hideouts.new()
			hideouts.setup(interiors, players, props)
			hideouts.police = police
			police.hideouts = hideouts
			to.add_child(hideouts)
			skylights = Skylights.new()
			skylights.setup(interiors, players)
			skylights.burglary = burglary
			skylights.police = police
			skylights.minds = minds
			police.skylights = skylights
			to.add_child(skylights)
			board = Board.new()
			board.setup(vault)
			to.add_child(board)
			pockets = Pockets.new()
			pockets.vault = vault
			for part: String in ["players", "residents", "minds", "tempers", "security", "burglary", "police", "weather"]:
				pockets.set(part, get(part))
			to.add_child(pockets)
			cash = Cash.new()
			for part: String in ["combat", "police", "cameras", "burglary", "residents", "loads", "left"]:
				cash.set(part, get(part))
			cash.graph = town.graph
			var around: Array = (places.blocks as Array) + (places.get("props", []) as Array).map(func(p: Array) -> Array: return [p[1], p[3], 0.3]) + (places.seats as Array).map(func(s: Dictionary) -> Array: return [s.x, s.z, 0.5])
			cash.setup(players, world, inside, around)
			police.cash = cash
			if burglary != null:
				burglary.cash = cash
			to.add_child(cash)
			stashes = Stashes.new()
			stashes.setup(left, loads, places)
			stashes.inside = interiors
			stashes.home = den
			var bricks := stashes.below(sewers.list)
			loose_bricks = bricks
			to.add_child(stashes)
			if home != null:
				story = Intro.new()
				story.setup(combat, cars, loads, runs, home, police)
	clothes = Clothes.new()
	clothes.setup(players, combat, den)
	clothes.weather = weather
	clothes.residents = residents
	clothes.interiors = interiors
	clothes.theft = theft
	if home != null:
		home.rested.connect(clothes.rested)
	to.add_child(clothes)
	if vault != null and residents != null:
		workwear = Workwear.new()
		workwear.setup(vault, clothes, social)
		to.add_child(workwear)
	gun_store = GunStore.new()
	gun_store.setup(combat, clothes, interiors, smith)
	to.add_child(gun_store)
	identity = Identity.new()
	for part: String in ["cars", "players", "masks", "clothes", "police", "minds", "residents", "interiors", "theft", "weather"]:
		identity.set(part, get(part))
	to.add_child(identity)
	if residents != null:
		phone = Phone.new()
		for part: String in ["players", "residents", "minds", "police", "town", "runs", "garage", "theft", "clothes", "cameras", "home", "weather", "identity", "vault", "cash"]:
			phone.set(part, get(part))
		to.add_child(phone)
		if strongbox != null:
			strongbox.phone = phone
		if story != null:
			story.phone = phone
	liquids = Liquids.new()
	if afloat != null and Net.is_host():
		liquids.boomed.connect(afloat.blast)
	liquids.setup(world, players, combat, cars, props)
	liquids.loads = loads
	liquids.minds = minds
	liquids.weather = weather
	liquids.residents = residents
	if strays != null:
		strays.ablaze = liquids.ablaze
	if loads != null:
		loads.bags.fuel = liquids
	if vault != null:
		vault.liquids = liquids
	to.add_child(liquids)
	if cash != null and town != null and loads != null and vault != null:
		rounds = Rounds.new()
		for part: String in ["cash", "loads", "police", "liquids", "players", "cars", "life", "combat", "burglary", "theft", "minds", "town"]:
			rounds.set(part, get(part))
		rounds.works = town.works
		to.add_child(rounds)
	if loads != null and vault != null:
		dye = Dye.new()
		for part: String in ["loads", "players", "cars", "holdup", "vault", "rounds", "cash", "burglary", "clothes", "combat", "minds", "residents"]:
			dye.set(part, get(part))
		to.add_child(dye)
	if vault != null and burglary != null and clothes != null:
		washers = Washers.new()
		for part: String in ["vault", "burglary", "clothes"]:
			washers.set(part, get(part))
		if cash != null:
			cash.washers = washers
		to.add_child(washers)
	if vault != null and residents != null and minds != null:
		cards = Cards.new()
		cards.vault = vault
		to.add_child(cards)
		if burglary != null:
			inn = Inn.new()
			inn.setup(vault)
			for part: String in ["pockets", "clothes", "combat"]:
				inn.set(part, get(part))
			to.add_child(inn)
			var maids := Maids.new()
			maids.setup(inn, world)
			to.add_child(maids)
			var breakfast := Breakfast.new()
			breakfast.setup(inn)
			to.add_child(breakfast)
			var supper := Supper.new()
			supper.setup(inn, props)
			to.add_child(supper)
	if vault != null and burglary != null and pockets != null and phone != null:
		firms = Firms.new()
		for part: String in ["vault", "burglary", "pockets", "phone"]:
			firms.set(part, get(part))
		firms.loads = loads
		firms.police = police
		if loads != null:
			loads.counters = firms
		pockets.firms = firms
		phone.firms = firms
		to.add_child(firms)
	if vault != null and lifecycle != null:
		ward = Ward.new()
		for part: String in ["residents", "lifecycle", "minds", "police", "combat", "players", "vault"]:
			ward.set(part, get(part))
		to.add_child(ward)
	if vault != null and lifecycle != null and police != null and phone != null:
		jail = Jail.new()
		for part: String in ["residents", "lifecycle", "minds", "police", "players", "vault", "phone"]:
			jail.set(part, get(part))
		to.add_child(jail)
	if residents != null and minds != null:
		stands = Stands.new()
		stands.setup(players, props, residents)
		stands.minds = minds
		stands.combat = combat
		stands.weather = weather
		stands.sewers = sewers
		stands.loose = loose_bricks
		if police != null:
			police.camps = stands
		to.add_child(stands)
		if phone != null:
			phone.stands = stands
	if town != null and combat != null:
		hoses = Hoses.new()
		for part: String in ["liquids", "players", "cars", "combat", "minds", "residents"]:
			hoses.set(part, get(part))
		hoses.works = town.works
		to.add_child(hoses)
	if town != null and town.traffic != null or not Net.is_host() and town != null:
		fares = Fares.new()
		for part: String in ["players", "cars", "town", "police", "minds", "phone", "weather"]:
			fares.set(part, get(part))
		to.add_child(fares)
		if phone != null:
			phone.fares = fares
		races = Races.new()
		for part: String in ["players", "cars", "town", "police", "minds", "theft", "security", "weather"]:
			races.set(part, get(part))
		to.add_child(races)
		if phone != null:
			phone.races = races
	if social != null and town != null and (town.works != null and lifecycle != null or not Net.is_host()):
		encounters = Encounters.new()
		for part: String in ["players", "residents", "minds", "tempers", "social", "police", "combat", "intent", "lifecycle", "ward", "cash", "burglary", "left", "cars", "town", "stands", "story"]:
			encounters.set(part, get(part))
		to.add_child(encounters)
	tow.setup(cars, players)
	tow.loads = loads
	tow.home = den.at if den != null else Vector3.INF
	if impound != null:
		impound.home = tow.home
	to.add_child(tow)
	jostle = Jostle.new()
	jostle.name = "Jostle"
	jostle.setup(players, combat, props)
	jostle.residents = residents
	if tempers != null:
		jostle.barged.connect(tempers.barged)
	if town != null:
		jostle.door_hit.connect(town.derail)
	to.add_child(jostle)
	haul = Haul.new()
	haul.name = "Haul"
	haul.setup(world, players)
	haul.combat = combat
	haul.minds = minds
	haul.strays = strays
	haul.loads = loads
	haul.left = left
	haul.cars = cars
	to.add_child(haul)
	cars.ran_over.connect(combat.run_over)
	cars.came_off.connect(combat.came_off)


## Is somebody between the arms? Then the bridge waits.
func _on_bridge(s: Drawbridge.Span) -> bool:
	for id: int in players.bodies:
		if Drawbridge.on(s, Vector3(players.bodies[id].at())):
			return true
	for r: Cars.Row in cars.near_:
		if Drawbridge.on(s, r.at):
			return true
	if town != null:
		for t in town.traffic.trips:
			if Drawbridge.on(s, t.at):
				return true
	return false


func _bridge_changed(s: Drawbridge.Span) -> void:
	if town.traffic != null:
		town.traffic.close(s.mid, Drawbridge.GATE + 2.5, s.shut())
