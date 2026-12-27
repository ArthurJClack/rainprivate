extends Node3D
## On foot in a baked map: the world, everyone in it, a camera and the HUD. The rules are in src/actors/.
## Keys: data/controls.json. Esc goes back to the menu.

const Lamplight := preload("res://src/view/lamplight.gd")
const RooftopsView := preload("res://src/view/rooftops_view.gd")
const PowerView := preload("res://src/view/power_view.gd")
const Origin := preload("res://src/world/origin.gd")
const Baked := preload("res://src/world/baked_source.gd")
const Baker := preload("res://src/bake/baker.gd")
const Textures := preload("res://src/render/texture_sets.gd")
const SeaView := preload("res://src/view/sea_view.gd")
const SkyView := preload("res://src/view/sky.gd")
const District := preload("res://src/world/district.gd")
const Players := preload("res://src/actors/players.gd")
const People := preload("res://src/view/people.gd")
const StandsView := preload("res://src/view/stands_view.gd")
const Stands := preload("res://src/world/stands.gd")
const Encounters := preload("res://src/encounters/encounters.gd")
const Races := preload("res://src/races/races.gd")
const RacesView := preload("res://src/view/races_view.gd")
const HoseView := preload("res://src/view/hose_view.gd")
const Birds := preload("res://src/view/birds.gd")
const Wildlife := preload("res://src/view/wildlife.gd")
const Undergrowth := preload("res://src/view/undergrowth.gd")
const Controls := preload("res://src/view/controls.gd")
const Eyes := preload("res://src/view/eyes.gd")
const Hud := preload("res://src/ui/hud.gd")
const Combat := preload("res://src/combat/combat.gd")
const Arms := preload("res://src/combat/arms.gd")
const Body := preload("res://src/actors/body.gd")
const Scars := preload("res://src/view/scars.gd")
const GunView := preload("res://src/view/gun_view.gd")
const GunHud := preload("res://src/ui/gun_hud.gd")
const Crew := preload("res://src/crew/crew.gd")
const Lookout := preload("res://src/view/lookout.gd")
const Streets := preload("res://src/roads/streets.gd")
const Chart := preload("res://src/ui/chart.gd")
const Props := preload("res://src/props/props.gd")
const Things := preload("res://src/view/things.gd")
const Scrap := preload("res://src/vehicles/scrap.gd")
const ScrapView := preload("res://src/view/scrap_view.gd")
const LiquidView := preload("res://src/view/liquid_view.gd")
const Lifecycle := preload("res://src/pop/lifecycle.gd")
const MemorialView := preload("res://src/view/memorial_view.gd")
const StashView := preload("res://src/view/stash_view.gd")
const Sea := preload("res://src/world/sea.gd")
const Cost := preload("res://src/core/cost.gd")
const Docks := preload("res://src/world/docks.gd")
const Outfall := preload("res://src/world/outfall.gd")
const Sewers := preload("res://src/world/sewers.gd")
const SewerView := preload("res://src/view/sewer_view.gd")
const Moored := preload("res://src/world/moored.gd")
const MooredView := preload("res://src/view/moored_view.gd")
const Boats := preload("res://src/world/boats.gd")
const FerryView := preload("res://src/view/ferry_view.gd")
const BoatsView := preload("res://src/view/boats_view.gd")
const Drawbridge := preload("res://src/world/drawbridge.gd")
const DrawbridgeView := preload("res://src/view/drawbridge_view.gd")
const Doors := preload("res://src/doors/doors.gd")
const Gates := preload("res://src/view/gates.gd")
const Strays := preload("res://src/pop/strays.gd")
const Residents := preload("res://src/pop/residents.gd")
const ShopSigns := preload("res://src/view/shop_signs.gd")
const Social := preload("res://src/pop/social.gd")
const Intent := preload("res://src/combat/intent.gd")
const Rack := preload("res://src/items/gunrack.gd")
const Minds := preload("res://src/pop/minds.gd")
const Speech := preload("res://src/view/speech.gd")
const Police := preload("res://src/police/police.gd")
const Life := preload("res://src/vehicles/life/life.gd")
const Pockets := preload("res://src/crime/pockets.gd")
const Impound := preload("res://src/vehicles/life/impound.gd")
const LifeView := preload("res://src/view/car_life_view.gd")
const Beacons := preload("res://src/view/beacons.gd")
const Cameras := preload("res://src/police/cameras.gd")
const CamerasView := preload("res://src/view/cameras_view.gd")
const Identity := preload("res://src/identity/identity.gd")
const Masks := preload("res://src/clothing/masks.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const PursuitView := preload("res://src/view/pursuit_view.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const CargoView := preload("res://src/view/cargo_view.gd")
const JobHud := preload("res://src/ui/job_hud.gd")
const Holdup := preload("res://src/crime/holdup.gd")
const AtmView := preload("res://src/view/atm_view.gd")
const StrongboxView := preload("res://src/view/strongbox_view.gd")
const BoardView := preload("res://src/view/board_view.gd")
const WorkwearView := preload("res://src/view/workwear_view.gd")
const SkylightView := preload("res://src/view/skylight_view.gd")
const HideView := preload("res://src/view/hide_view.gd")
const CountingView := preload("res://src/view/counting_view.gd")
const InnView := preload("res://src/view/inn_view.gd")
const CasesView := preload("res://src/view/cases_view.gd")
const DyeView := preload("res://src/view/dye_view.gd")
const OwnSigns := preload("res://src/view/own_signs.gd")
const BrandSigns := preload("res://src/view/brand_signs.gd")
const JailView := preload("res://src/view/jail_view.gd")
const WardView := preload("res://src/view/ward_view.gd")
const CardsView := preload("res://src/view/cards_view.gd")
const Economy := preload("res://src/economy/cards.gd")
const WashersView := preload("res://src/view/washers_view.gd")
const VaultView := preload("res://src/view/vault_view.gd")
const Burglary := preload("res://src/interiors/burglary.gd")
const RoomView := preload("res://src/view/rooms.gd")
const Interiors := preload("res://src/interiors/interiors.gd")
const InteriorView := preload("res://src/view/interior_view.gd")
const Weather := preload("res://src/world/weather.gd")
const Rain := preload("res://src/view/rain.gd")
const Fishing := preload("res://src/world/fishing.gd")
const FishingView := preload("res://src/view/fishing_view.gd")
const SkiffsView := preload("res://src/view/skiffs_view.gd")
const TireFx := preload("res://src/view/tire_fx.gd")
const Steps := preload("res://src/view/steps.gd")
const Cries := preload("res://src/view/cries.gd")
const Ambience := preload("res://src/view/ambience.gd")
const Face := preload("res://src/ui/dash/face.gd")
const DashSounds := preload("res://src/view/dash_sounds.gd")
const GpsVoice := preload("res://src/view/gps_voice.gd")
const CarRadio := preload("res://src/view/car_radio.gd")
const Safehouse := preload("res://src/home/safehouse.gd")
const Intro := preload("res://src/story/intro.gd")
const Cast := preload("res://src/story/cast.gd")
const Tow := preload("res://src/vehicles/tow.gd")
const Town := preload("res://src/traffic/town.gd")
const Signals := preload("res://src/view/signals.gd")
const Assist := preload("res://src/view/assist.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Drive := preload("res://src/view/drive.gd")
const Feel := preload("res://src/view/feel.gd")
const Fleet := preload("res://src/view/fleet.gd")
const TowView := preload("res://src/view/tow_view.gd")
const Voices := preload("res://src/view/voices.gd")
const Chase := preload("res://src/view/chase.gd")
const Replay := preload("res://src/core/replay.gd")
const Fingerprint := preload("res://src/debug/fingerprint.gd")
const Tools := preload("res://src/debug/tools.gd")
const Telemetry := preload("res://src/telemetry/telemetry.gd")
const Security := preload("res://src/vehicles/security/security.gd")
const Theft := preload("res://src/vehicles/security/theft.gd")
const Garage := preload("res://src/economy/garage.gd")
const LocksView := preload("res://src/view/locks_view.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Phone := preload("res://src/phone/phone.gd")
const Feeds := preload("res://src/view/feeds.gd")
const BESIDE := 16.0               # m: whom we could talk to, call out to or steal from
const FAR := 600.0                 # m the crosshair reaches
const GunFeel := preload("res://src/view/gun_feel.gd")
const GunStore := preload("res://src/crime/gun_store.gd")
const Smith := preload("res://src/combat/smith.gd")
const Kit := preload("res://src/combat/kit.gd")

var _asked := ""                    # what _prompt() and _choices() found, and in which physics step
var _asked_at := -1
var _offers: Array = []
var _listed := false
var _does: Dictionary = {}           # what _doing() said last
var _ask_again := 0.0
var world: Origin
var sky: SkyView
var sea := SeaView.new()
var players: Players
var people: People
var controls := Controls.new()
var cam := Eyes.new()
var brand_signs: BrandSigns = null
var hud := Hud.new()
var _dead := false
var _purse := 0                    # $ we had on us while we were still alive
var combat: Combat
var smith: Smith = null            # work on guns
var grip := GunFeel.new()             # the gun in our own hands
var _room := 9.0                   # m to the wall in front of us
var _of_feel := ""
var guns: GunView
var scars: Scars                   # marks for whoever comes later
var gun_hud := hud.gun
var crew := Crew.new()
var dash_sounds := DashSounds.new()
var gps_voice := GpsVoice.new()
var car_radio := CarRadio.new()
var lookout := Lookout.new()
var assist := Assist.new()
var cars: Cars
var drive := Drive.new()
var feel := Feel.new()
var fleet: Fleet
var tows: TowView
var props: Props
var lamps: District.Lamps          # which street lamps are on
var things: Things
var scrap: Scrap                   # what came off cars
var pieces: ScrapView
var earth: StashView = null
var graves: MemorialView = null
var puddles: LiquidView = null
var stands: Stands = null          # food carts and street musicians
var open_air: StandsView = null    # and what they look like
var _stand: Stands.Stand = null    # the one we could buy from
var jets: HoseView = null          # water in the air
var doors: Doors = null            # null: none on this map
var strays: Strays
var residents: Residents = null    # null: nobody lives on this map
var shop_signs: ShopSigns = null
var social: Social = null          # GREET, TAUNT, CALM DOWN, PROVOKE
var intent: Intent = null
var rack: Rack = null
var _whom := 0                     # who we look at with the social key held
var _whom_at := Vector3.ZERO
var minds: Minds = null            # what they notice and say
var left: Node = null              # what lies about: src/core/persist.gd
var liquids: Node = null           # what is spilled, and fire: src/world/liquids.gd
var stashes: Node = null           # holes and loose bricks: src/items/stashes.gd
var lifecycle: Lifecycle = null    # hospital, jail, and who comes after the dead
var tempers: Node = null           # how angry they are: src/pop/tempers.gd
var police: Police = null
var cameras: Cameras = null         # who watches the streets
var eyes: CamerasView = null
var feeds: Feeds = null            # and what they see of us, small
var identity: Identity = null
var masks: Masks = null
var clothes: Clothes = null        # who wears what
var gun_store: GunStore = null     # guns and armor plates over the counter
var police_hud := hud.police
var theft_hud := hud.theft
var life: Life = null              # fuel, plates, tint: src/vehicles/life/life.gd
var impound: Impound = null
var pockets: Pockets = null        # other people's
var theft: Theft = null            # cloners, trackers, cars of one's own
var garage: Garage = null          # who buys cars
var phone: Phone = null            # everybody's
var _way := PackedVector2Array()    # to the mark on the map
var _scan_of := 0                  # the car the phone is held on
var _scan_t := 0.0
var beacons: Beacons
var lamplight: Lamplight
var rooftops: RooftopsView
var undergrowth: Undergrowth
var power: PowerView
var chores: LifeView = null        # plates, tint, hoses
var chases: PursuitView = null
var speech: Speech
var loads: Loads = null            # smuggled goods, and who wants them
var runs: Runs = null
var holdup: Holdup = null          # stores and who robs them
var rooms := RoomView.new()
var interiors: Interiors = null    # the rooms behind the front doors
var cash: Node = null              # cash machines and money on the ground
var rounds: Node = null            # the armored truck
var hoses: Node = null             # fire engines
var fares: Node = null             # the bus, and cabs
var races: Races = null            # street races
var flares: RacesView = null       # their gates and lines
var _starts: Array = []            # what one can do at the start line we stand at
var encounters: Encounters = null  # small things that happen near us
var _answers: Array = []           # what we can say to somebody in one: Encounters.offers()
var _grabs := 0.0                  # s the button was held over a musician's case
var _cab := 0                      # one we could wave down
var _hold_on := 0.0                # s the button to skip the ride is down
var atms: AtmView = null
var inn: Node = null               # hotel rooms
var strongbox: Node = null         # little safes behind pictures
var counting: Node = null          # who minds the money over a bar
var skylights: Node = null         # roof windows of attics
var hideouts: Node = null          # wardrobes, beds and dumpsters to hide in
var hiding: HideView = null        #   and what one sees from in there
var board: Node = null             # pictures of thieves by the till
var workwear: Node = null          # clothes one is taken for staff in
var cases: Node = null             # glass cases in shops
var ward: Node = null              # hospitals
var jail: Node = null
var cards: Economy = null         # card games
var _deal: Dictionary = {}         # what we can do at a card table now, like the board of a counter
var washers: Node = null           # the machines in a laundry
var fishing: Fishing = null        # rods, lines and what bites
var angling := FishingView.new()   # and how that looks
var _cast := Vector3.INF           # where a line would land
var _bait := -1                    # the stand with rods and bait we are at
var _reels := false
var _looks_t := 0.0
var firms: Node = null             # shops players own
var dye: Node = null               # packs of dye in stolen money
var vault: Node = null             # safes, wires and shelves in shops
var burglary: Node = null          # going in there uninvited
var cargo := CargoView.new()
var job_hud := hud.job
var weather := Weather.new()
var rain := Rain.new()
var steps := Steps.new()
var cries := Cries.new()
var _hailed := -1                  # tick until which somebody wants us to stop
var _floats := -1                  # the case in the water beside our boat, its number in props.gd
var skiffs := SkiffsView.new()     # wakes, spray, dry insides
var tire_fx := TireFx.new()        # smoke, dust, skid marks
var ambience := Ambience.new()
var wildlife: Wildlife = null      # cats, raccoons, deer, seals
var birds: Birds = null            # pigeons, gulls and crows
var home: Safehouse = null         # null: this map has none
var story: Intro = null            # the first hour
var tools: Tools = null            # F4 to F8, once one of them was pressed
var telemetry: Telemetry = null    # only with the setting on
var docks: Docks = null
var sewers: Sewers = null
var outfall: Outfall = null
var below: SewerView = null            # null: no drains under this map
var moored: Moored = null          # boats at the piers
var harbor := MooredView.new()
var boats: Boats = null
var bridges: Drawbridge = null
var tow: Tow = null
var locks: LocksView = null
var security: Security = null      # whose the parked cars are, and their locks
var afloat: Node = null             # other people's boats: src/traffic/afloat.gd
var town: Town = null              # null: a map without streets
var signals: Signals
var chase := Chase.new()
var prompts := hud.prompts
var car_hud := hud.car
var _riding := false
var _deck: Array = [null, 0.0]     # the boat we were on a frame ago, and which way it lay
var _seated := 0.0                 # s in this car
var _had: Array = []               # what was carried last frame, to draw what is new
var _sure: Dictionary = {}         # person -> time our own guess already marked a hit
var _near := 0                     # who we could talk to
var _near_at := Vector3.ZERO
var _hurt_car := 0.0               # s since a crash that counts, down to 0
var _pulled := 0.0                 # s, the same since a patrol car wanted us to stop
var _talk := 0                     # who we are talking to
var _dip: Dictionary = {}          # whose pocket is in reach: {id, what, at}
var _press := 0.0                  # s use has been held there,
var _tapped := false               #   and it was only a tap: talk to them
var _beside_ids: Array = []
var _beside_at := -1
var _on := false                   # someone is under the crosshair


func _ready() -> void:
	Controls.prepare()
	sky = SkyView.new(true, false)
	add_child(sky)
	add_child(weather)
	Sea.open(Game.map, Baker.dir_of(Game.map))
	world = Origin.new()
	add_child(world)
	world.add_child(cam)
	cam.make_current()
	var source := Baked.new(Baker.dir_of(Game.map))
	Streamer.start(world, source)
	var d := District.new()
	d.read_input = controls.command
	d.read_drive = drive.read
	d.build(self, world, weather, source)
	for part: String in District.PARTS:
		set(part, d.get(part))
	rooms.rooms = d.insides
	controls.yaw = players.mine().yaw
	cars.hit.connect(_crash)
	add_child(sea)
	sea.show_docks(world, docks)
	harbor.setup(moored)
	add_child(harbor)
	if not sewers.list.is_empty():
		below = SewerView.new()
		below.world = world
		below.sewers = sewers
		below.outfall = outfall
		below.players = players
		world.add_child(below)
	if not Boats.lines.is_empty():
		var ferries := FerryView.new()
		ferries.world = world
		ferries.boats = boats
		ferries.sea = sea
		ferries.weather = weather
		world.add_child(ferries)
	if not Boats.taxis().is_empty():
		var view := BoatsView.new()
		view.world = world
		view.boats = boats
		view.sea = sea
		world.add_child(view)
	if not bridges.spans.is_empty():
		var spans := DrawbridgeView.new()
		spans.world = world
		spans.bridges = bridges
		spans.cars = cars
		world.add_child(spans)
	Settings.changed.connect(func(_key: String) -> void: cars.settings())
	fleet = Fleet.new()
	fleet.world = world
	fleet.cars = cars
	fleet.players = players
	if Voices.works():
		fleet.voices = Voices.new()
		add_child(fleet.voices)
	world.add_child(fleet)
	if town != null:
		fleet.roads(town.graph)
	tows = TowView.new()
	tows.world = world
	tows.cars = cars
	tows.fleet = fleet
	world.add_child(tows)
	tire_fx.world = world
	tire_fx.fleet = fleet
	world.add_child(tire_fx)
	skiffs.world = world
	skiffs.fleet = fleet
	skiffs.sea = sea
	skiffs.fx = tire_fx
	world.add_child(skiffs)
	angling.world = world
	angling.sea = sea
	angling.steps = steps
	angling.skiffs = skiffs
	world.add_child(angling)
	if fishing != null:
		fishing.noted.connect(hud.story.note)
		angling.watch(fishing)
	beacons = Beacons.new()
	beacons.world = world
	beacons.fleet = fleet
	beacons.police = police
	world.add_child(beacons)
	if life != null:
		chores = LifeView.new()
		chores.world = world
		chores.fleet = fleet
		chores.life = life
		life.noted.connect(hud.story.note)
		cars.towing.parted.connect(func(l: Cars.Towing.Link, why: String) -> void:
			var r: Cars.Row = cars.rows.get(l.by)
			if why in ["snap", "knock", "roll"] and r != null and cars.towing.driver(r) == Net.my_peer():
				hud.story.note("THE STRAP SNAPPED" if l.kind == Cars.Towing.STRAP else "THE TRAILER CAME OFF"))
		if pockets != null:
			pockets.noted.connect(hud.story.note)
		world.add_child(chores)
	if police != null:
		chases = PursuitView.new()
		chases.world = world
		chases.police = police
		world.add_child(chases)
		eyes = CamerasView.new()
		eyes.world = world
		eyes.cameras = cameras
		world.add_child(eyes)
	rain.world = world
	rain.fleet = fleet
	world.add_child(rain)
	rooms.world = world
	world.add_child(rooms)
	if security != null:
		locks = LocksView.new()
		locks.world = world
		locks.fleet = fleet
		security.barked.connect(locks.bark)
		security.noted.connect(hud.story.note)
		theft.noted.connect(hud.story.note)
		theft.scanned.connect(theft_hud.scanned)
		theft.swept.connect(theft_hud.swept)
		theft.swept.connect(locks.sweep)
		world.add_child(locks)
	if burglary != null:
		burglary.noted.connect(hud.story.note)
	if vault != null:
		vault.noted.connect(hud.story.note)
	if cash != null:
		cash.noted.connect(hud.story.note)
		atms = AtmView.new()
		atms.world = world
		atms.cash = cash
		atms.left = left
		world.add_child(atms)
	cargo.fleet = fleet
	cargo.loads = loads
	people = People.new()
	angling.people = people
	people.fleet = fleet
	people.world = world
	people.players = players
	people.clothes = clothes
	people.masks = masks
	if lifecycle != null:
		people.marks = lifecycle.marks
	hud.wardrobe.clothes = clothes
	hud.smithy.wanted.connect(smith.ask)
	hud.smithy.clicked.connect(_click)
	hud.counter.wanted.connect(gun_store.ask)
	hud.counter.clicked.connect(_click)
	gun_store.sold.connect(hud.counter.done)
	gun_store.refused.connect(hud.counter.no)
	gun_store.changed.connect(hud.plates.tell)
	hud.plates.tell(Players.id_of(Net.my_peer()))
	hud.wardrobe.tried.connect(people.try_on)
	clothes.noted.connect(hud.story.note)
	clothes.changed.connect(func(id: int) -> void:
		if id == Players.id_of(Net.my_peer()):
			hud.wardrobe.again())
	world.add_child(people)
	steps.world = world
	steps.crowd = people.shown
	steps.me = Players.id_of(Net.my_peer())
	if interiors != null:
		steps.room = func(at: Vector3) -> String:
			var r := interiors.at(at)
			return "" if r == null else ("wood" if String(r.of.use) == "apartments" else "stone")
	world.add_child(steps)
	cries.world = world
	cries.crowd = people.shown
	cries.me = steps.me
	if liquids != null:
		cries.on_fire = func() -> Array: return liquids.torches
	world.add_child(cries)
	ambience.world = world
	add_child(ambience)
	if town != null:
		birds = Birds.new()
		birds.world = world
		birds.cars = cars
		birds.people = people.shown
		world.add_child(birds)
		wildlife = Wildlife.new()
		wildlife.world = world
		wildlife.cars = cars
		wildlife.people = people.shown
		wildlife.birds = birds
		world.add_child(wildlife)
		combat.shot.connect(func(_id: int, _gun: String, from: Vector3, _rays: PackedVector3Array, _mine: bool) -> void:
			birds.scare(from, 75.0)
			wildlife.scare(from, 75.0))
		if liquids != null:
			liquids.boomed.connect(func(at: Vector3, _power: float) -> void:
				birds.scare(at, 140.0)
				wildlife.scare(at, 140.0))
	guns = GunView.new()
	guns.world = world
	guns.combat = combat
	guns.people = people
	world.add_child(guns)
	guns.impacts.watch(liquids, weather)
	scars = Scars.new()
	scars.world = world
	scars.players = players
	scars.impacts = guns.impacts
	add_child(scars)
	things = Things.new()
	things.world = world
	tows.props = props
	things.props = props
	things.lamps = lamps
	things.guns = guns
	world.add_child(things)
	power = PowerView.new()
	power.world = world
	power.props = props
	power.things = things
	power.guns = guns
	world.add_child(power)
	lamplight = Lamplight.new()
	lamplight.world = world
	lamplight.things = things
	world.add_child(lamplight)
	rooftops = RooftopsView.new()
	rooftops.setup(world, players.spots.data.get("roofs", []))
	world.add_child(rooftops)
	undergrowth = Undergrowth.new()
	undergrowth.setup(world, players.spots.data.get("parcels", []))
	undergrowth.people = people.shown
	undergrowth.cars = cars
	world.add_child(undergrowth)
	pieces = ScrapView.new()
	pieces.world = world
	pieces.players = players
	pieces.cars = cars
	pieces.scrap = scrap
	pieces.things = things
	pieces.guns = guns
	world.add_child(pieces)
	puddles = LiquidView.new()
	puddles.world = world
	puddles.liquids = liquids
	puddles.guns = guns
	puddles.people = people
	world.add_child(puddles)
	if hoses != null and fleet != null:
		jets = HoseView.new()
		jets.world = world
		jets.hoses = hoses
		jets.fleet = fleet
		world.add_child(jets)
	if encounters != null:
		encounters.noted.connect(hud.story.note)
		encounters.sent.connect(func(at: Vector3) -> void: crew.put(at))
	if races != null:
		flares = RacesView.new()
		flares.world = world
		flares.races = races
		world.add_child(flares)
		drive.holds = races.holds
	if stands != null:
		open_air = StandsView.new()
		open_air.world = world
		open_air.stands = stands
		world.add_child(open_air)
	if stashes != null:
		earth = StashView.new()
		earth.world = world
		earth.stashes = stashes
		earth.left = left
		world.add_child(earth)
		stashes.noted.connect(hud.story.note)
		stashes.dug.connect(func(at: Vector3, what: String) -> void:
			var name_: String = {"hole": "dirt", "vent": "metal", "brick": "stone"}.get(what, "wood")
			for k in (4 if what == "hole" else 1):
				get_tree().create_timer(k * 0.55).timeout.connect(guns.sound.say.bind(name_, at, -9.0, 2.0, 0.7)))
	graves = MemorialView.new()
	graves.world = world
	graves.left = left
	graves.people = people
	world.add_child(graves)
	if doors != null:
		var gates := Gates.new()
		gates.world = world
		gates.doors = doors
		gates.guns = guns
		world.add_child(gates)
	if interiors != null:
		var view := InteriorView.new()
		view.world = world
		view.inside = interiors
		view.burglary = burglary
		world.add_child(view)
		people.hides = view.hides
	if vault != null:
		var safes := VaultView.new()
		safes.world = world
		safes.vault = vault
		safes.guns = guns
		safes.rounds = rounds
		world.add_child(safes)
		var glass := CasesView.new()
		glass.world = world
		glass.cases = cases
		glass.guns = guns
		world.add_child(glass)
		if inn != null:
			var plates := InnView.new()
			plates.world = world
			plates.inn = inn
			world.add_child(plates)
		var art := StrongboxView.new()
		art.world = world
		art.strongbox = strongbox
		art.guns = guns
		world.add_child(art)
		if skylights != null:
			var panes := SkylightView.new()
			panes.world = world
			panes.skylights = skylights
			panes.guns = guns
			panes.sky = sky
			world.add_child(panes)
		if hideouts != null:
			hiding = HideView.new()
			hiding.hideouts = hideouts
			hiding.guns = guns
			add_child(hiding)
		if board != null:
			var stills := BoardView.new()
			stills.world = world
			stills.board = board
			world.add_child(stills)
		if workwear != null:
			var hangs := WorkwearView.new()
			hangs.world = world
			hangs.workwear = workwear
			world.add_child(hangs)
		if counting != null:
			var heaps := CountingView.new()
			heaps.world = world
			heaps.counting = counting
			world.add_child(heaps)
	if dye != null:
		var smoke := DyeView.new()
		smoke.world = world
		smoke.dye = dye
		smoke.guns = guns
		world.add_child(smoke)
		dye.noted.connect(hud.story.note)
	if ward != null:
		var linen := WardView.new()
		linen.world = world
		linen.ward = ward
		linen.name = "WardView"
		world.add_child(linen)
		ward.noted.connect(hud.story.note)
	if jail != null:
		jail.noted.connect(hud.story.note)
		var bars := JailView.new()
		bars.world = world
		bars.jail = jail
		bars.name = "JailView"
		world.add_child(bars)
	if washers != null:
		var suds := WashersView.new()
		suds.world = world
		suds.washers = washers
		world.add_child(suds)
		washers.noted.connect(hud.story.note)
	if cards != null:
		var felt := CardsView.new()
		felt.world = world
		felt.cards = cards
		felt.name = "CardsView"
		world.add_child(felt)
		cards.noted.connect(hud.story.note)
	if firms != null:
		firms.noted.connect(hud.story.note)
		var boards := OwnSigns.new()
		boards.world = world
		boards.firms = firms
		boards.name = "OwnSigns"
		world.add_child(boards)
	if DisplayServer.get_name() != "headless" and not (players.spots.data.get("signs", []) as Array).is_empty():
		brand_signs = BrandSigns.new()
		brand_signs.world = world
		brand_signs.firms = firms
		brand_signs.setup(players.spots.data.signs)
		brand_signs.name = "BrandSigns"
		world.add_child(brand_signs)
	if town != null:
		signals = Signals.new()
		signals.world = world
		signals.props = props
		signals.graph = town.graph
		world.add_child(signals)
	if residents != null:
		shop_signs = ShopSigns.new()
		shop_signs.world = world
		shop_signs.residents = residents
		shop_signs.hiring = lifecycle.hiring
		shop_signs.firms = firms
		world.add_child(shop_signs)
		players.spots.taken = _taken
		speech = Speech.new()
		speech.people = people
		speech.fleet = fleet
		world.add_child(speech)
		minds.said.connect(speech.say)
		minds.petted.connect(func(id: int, who: int) -> void: people.dogs.pet(id, who, Minds.PETS))
	combat.struck.connect(_blow)
	controls.barrel = func() -> Vector3: return players.mine().barrel()
	players.fired.connect(_fired)
	combat.hit.connect(_hit)
	combat.hit.connect(cries.hit)
	combat.swung.connect(func(id: int, _gun: String) -> void: cries.effort(id))
	combat.heaved.connect(cries.effort)
	add_child(hud)
	crew.players = players
	add_child(crew)
	add_child(gps_voice)
	add_child(dash_sounds)
	add_child(car_radio)
	lookout.players = players
	lookout.cars = cars
	lookout.combat = combat
	lookout.town = town
	lookout.police = police
	lookout.runs = runs
	lookout.crew = crew
	lookout.theft = theft
	lookout.races = races
	hud.cargo.loads = loads
	if loads != null:
		loads.overboard.splash.connect(func(at: Vector3) -> void:
			var here := world.from_world(at.x, at.y, at.z)
			steps._play("splash", here, 1.0, 0.62)
			skiffs.plunge(here))
	if phone != null:
		phone.crew = crew
		phone.lookout = lookout
		lookout.cameras = cameras
		hud.phone.setup(phone)
		hud.phone.screen.sheet.places = players.spots.data
		hud.phone.screen.sheet.graph = town.graph if town != null else null
		people.glass = hud.phone.glass()
	if story != null:
		story.line.connect(hud.story.say)
		if phone == null:
			story.message.connect(hud.story.got)
		story.noted.connect(hud.story.note)
		hud.pause.messages = story.messages
		hud.pause.skip.connect(story.skip)
		add_child(story)
	hud.pause.leave.connect(Game.to_menu)
	hud.small.sheet.places = players.spots.data
	hud.small.sheet.graph = town.graph if town != null else null
	hud.big.setup(players.spots.data, town.graph if town != null else null)
	if life != null:
		for s: Dictionary in life.sites:
			hud.big.add_shop(String(s.brand), Vector3((float(s.x0) + float(s.x1)) * 0.5, 0, (float(s.z0) + float(s.z1)) * 0.5))
			lamplight.fixed.append_array(s.get("lamps", []))
		lookout.life = life
	if garage != null:
		hud.big.add_shop(String(Garage.table.place.name), garage.place())
	for p: Dictionary in players.spots.data.get("ramps", []):
		hud.big.add_shop("BOAT RAMP", Vector3(float(p.x), 0.0, float(p.z)))
	if police != null:
		police_hud.police = police
		police.noted.connect(police_hud.note)
		police.noted.connect(hud.busted.note)
		police.noted.connect(func(what: String, sum: int) -> void:
			if what == "out":          # with the door behind us
				controls.yaw = deg_to_rad(sum)
				controls.pitch = 0.0
			elif what == "pull":
				_hailed = Clock.tick_count + 45 * Clock.TICK_HZ
				_pulled = 6.0)
		police.heard.connect(hud.radio.hear)
	if cameras != null and DisplayServer.get_name() != "headless":
		feeds = Feeds.new()
		feeds.world = world
		feeds.cameras = cameras
		feeds.police = police
		feeds.people = people
		feeds.players = players
		feeds.cars = cars
		feeds.ride = phone.apps.get("ridealong") if phone != null else null
		add_child(feeds)
		Feeds.keep_out(cam)
		hud.cams.setup(feeds)
		combat.shot.connect(func(id: int, _gun: String, _from: Vector3, _rays: PackedVector3Array, _mine: bool) -> void: feeds.knock(id, 1.0))
	if runs != null:
		job_hud.runs = runs
		loads.bags.torn.connect(func(at: Vector3, sum: int) -> void:
			var p := world.from_world(at.x, at.y, at.z)
			things.notes(p, sum, p.y - 0.12))
		runs.noted.connect(job_hud.note)
		holdup.noted.connect(job_hud.note)
	if home != null:
		home.noted.connect(job_hud.note)
	Net.calls.on(&"debug_world", _set_world)
	Net.calls.on(&"notice", func(_from: int, text: String) -> void: hud.story.note(text))
	if bool(Settings.value("game/telemetry")):
		telemetry = Telemetry.new()
		add_child(telemetry)
		telemetry.setup(self)
	for a: Array in Game.arms:
		players.mine().arms.take(a[0], a[1], a[2])
	_tell_where(0.016)
	if Replay.now != null:
		Replay.now.begin(Fingerprint.of.bind(self), func() -> Vector3: return players.mine().at(), _put_back)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## A replay that has drifted.
func _put_back(at: Vector3) -> void:
	var me := players.mine()
	var r := cars.mine()
	if r != null:
		cars.put(r, at + r.xf() * Vector3.ZERO - me.at(), r.q)
	else:
		me.put(at)


func _tools() -> Tools:
	if tools == null:
		tools = Tools.new(self)
		add_child(tools)
	return tools


## F5, by way of a message so a replay has it: [game_s, weather].
func _set_world(_from: int, x: Array) -> void:
	Clock.game_s = float(x[0])
	if String(x[1]) != weather.kind:
		weather.turn(String(x[1]), true)


func _exit_tree() -> void:
	Net.calls.off(&"debug_world")
	Net.calls.off(&"notice")
	Controls.away = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if Replay.now != null:
		Replay.now.asks(cars)
	if Streamer.stats.swaps > 0:
		Textures.full()
	Textures.poll()
	var me := players.mine()
	if me == null:
		return
	if minds != null:
		_converse(me)
	_ride_along(delta, me)
	_race(delta)
	_tell_story(delta, me)
	controls.use_loads = _prompt() == "" and _near == 0
	controls.riding = me.mode == Body.Mode.RIDE
	controls.passenger = controls.riding and me.spot > 0
	controls.cannon = controls.riding and me.spot == 0 and hoses != null and hoses.is_one(cars.mine())
	controls.aiming = me.arms.armed() and me.arms.ads > 0.5
	_play_cards(delta)
	Controls.choosing = controls.talking or Controls.held("social") or not _board().is_empty() or not _starts.is_empty() or vault != null and not vault.more().is_empty() or rounds != null and not rounds.more().is_empty()
	controls.update(delta)
	feel.update(delta, cars.mine().car if cars.mine() != null else null)
	if controls.riding:
		if cars.mine() != null:
			drive.press(cars)
		elif me.spot > 0:
			_choose(me)
	else:
		_choose(me)
	_pick_from_board(me)
	_over_the_side(me)
	_fish(me, delta)
	sky.show_weather(weather, delta)
	if hiding != null:
		controls.yaw = hiding.update(delta, me, people.shown, cam.position, Vector2(controls.yaw, controls.pitch))
	var gun := me.arms.row()
	var down := me.mode == Body.Mode.DOWN
	var scope := me.arms.armed() and String((gun.get("sight", {}) as Dictionary).get("kind", "")) == "scope" and me.arms.ads > 0.0
	var riding := controls.riding and cars.rows.has(me.ride) and me.way_t > 0.45
	var first := (controls.first_person or scope or me.hidden()) and not hud.wardrobe.visible and not down and (riding or not controls.riding)
	var scoped := false                # nothing is drawn over the view any more: the glass is on the gun
	cam.zoom = float(gun.zoom)
	cam.ads = me.arms.ads
	people.first = {"first": first, "through": me.arms.ads if first else 0.0}
	if first:
		people.first.eye = cam.height()
	fleet.night = weather.gloomy
	fleet.rain = weather.values.rain
	if town != null:
		signals.update(cam.position)
	if brand_signs != null:
		brand_signs.update(cam.global_position)
	fleet.first = riding and first
	fleet.update(delta, cam)
	tows.update(delta, cam.global_position)
	if security != null:
		locks.update(delta)
	beacons.update(delta, cam.position)
	if chores != null:
		chores.update(cam.position, weather.gloomy)
	if chases != null:
		chases.update(delta, weather.gloomy)
		eyes.update(delta, me.at(), Controls.held("focus"))
		_scan(delta, me)
		if Controls.hit("call_car") and not controls.riding:
			Net.calls.send(&"call_car", 0, 1)
		_cover()
	_dress(me)
	rooms.update(cam.position)
	if loads != null:
		cargo.update()
	_turn_with(me)
	people.update(delta)
	if speech != null:
		speech.update(delta, cam.position)
	var own := people.own()
	cam.shoulder = controls.shoulder
	cam.mirror = hud.wardrobe.turn if hud.wardrobe.visible else INF
	if riding:
		var r: Cars.Row = cars.rows[me.ride]
		var xf := fleet.drawn(me.ride)
		if not _riding:
			chase.start(controls, xf.basis.get_euler().y)
		chase.leaning = me.aiming and not Cars.Models.open(r.model)
		chase.follow(delta, cam, controls, xf, r.vel, r.model, me.spot, first, Controls.held("look_back"), cars.towing.tail(r))
	else:
		cam.step = own.phase()
		cam.follow(delta, me, own.position, controls.yaw, controls.pitch, first, own.fallen())
	_riding = riding
	own.visible = not me.hidden()
	own.show_head(cam.blend < 0.6)
	_hands(delta, me, own, first and not me.hidden())
	sky.follow(cam.position)
	if below != null:
		below.update(delta, weather, get_viewport().get_camera_3d())
		sky.shut(below.under)
	_stir()
	skiffs.update(delta, cam.global_position)
	angling.update(delta, cam.global_position)
	sea.show_sea(get_viewport().get_camera_3d().global_transform, world.offset_x, world.offset_z, weather.daylight, delta)
	harbor.show_boats(get_viewport().get_camera_3d().global_position)
	_shower(delta, me, riding, first)
	tire_fx.update(delta, get_viewport().get_camera_3d())
	steps.update(cam.global_position)
	cries.update(delta, cam.global_position)
	ambience.update(delta, weather, cam.global_position, sea.sound.near, riding and first and not Cars.Models.open((cars.rows[me.ride] as Cars.Row).model) or below != null and below.under > 0.5, town != null)
	if birds != null:
		birds.update(delta, cam.global_position, weather, sea.sound.near)
		wildlife.update(delta, cam.global_position, weather, sea.sound.near)
	if not controls.riding:
		_look(me)
	guns.update(delta)
	things.update(delta, cam.position)
	power.update(delta, cam.position)
	lamplight.update(delta, cam.position)
	rooftops.update(cam.position)
	undergrowth.update(cam.position)
	var lit: Array = []
	if Lamplight.shows():
		fleet.lit(cam.position, lit)
		if signals != null:
			signals.lit(cam.position, Lamplight.MOVES, lit)
	lamplight.movers(lit)
	pieces.update(cam.position)
	puddles.update(delta, cam.position)
	if jets != null:
		jets.update(delta, cam.position)
	if open_air != null:
		open_air.update(delta, cam.position, 1.0 - weather.daylight)
	if earth != null:
		earth.update()
	if flares != null:
		flares.update(delta, cam.position)
	graves.update()
	var p := me.at()
	if shop_signs != null:
		shop_signs.update(delta, p)
	if atms != null:
		atms.update(delta, p)
	_tell_map(delta, me)
	if phone != null:
		_hold_phone(delta, me)
	hud.foot.tell(me.stamina, me.breath, not me.arms.armed() and (me.aiming or first), Streamer.state_of(Streamer.Cells.at(p.x, p.z)) != Streamer.State.FULL)
	_tell_car(delta, me)
	_tell_radio(delta, me)
	_tell_guns(delta, me, scoped, me.health <= 0.0)
	_tell_where(delta)
	_tell_cams(delta, me)


## The phone comes out where there is a hand for it, and goes away where there isn't one any more.
func _hold_phone(delta: float, me: Body) -> void:
	var p := hud.phone
	var can := me.mode in [Body.Mode.GROUND, Body.Mode.REST, Body.Mode.COVER, Body.Mode.RIDE, Body.Mode.AIR] and me.health > 0.0 and me.wire <= 0.0
	var busy := hud.pause.visible or hud.wardrobe.visible or hud.smithy.visible or hud.counter.visible or hud.big.visible
	phone.money = minds.money if minds != null else 0
	if p.on():
		if not can or busy or me.arms_full() or Controls.hit("phone"):
			p.put_away()
	elif Controls.hit("phone") and can and not busy and not (Controls.pad and _hops(me)):      # that button is for hopping on a bicycle
		if me.arms_full():
			hud.story.note("YOUR HANDS ARE FULL")
		else:
			p.take()
	controls.calling = p.calling()
	p.aside = 0.0
	var at := me.at()
	p.tell(delta, Vector2(at.x, at.z), lookout.marks, _way)


func _hops(me: Body) -> bool:
	return cars.rows.has(me.ride) and me.spot == 0 and me.mode == Body.Mode.RIDE and String(Cars.Models.row(cars.rows[me.ride].model).kind) in Cars.Bike.HOPS


## The cameras that have us and the crew's cams, and our plate.
func _tell_cams(delta: float, me: Body) -> void:
	var r := cars.mine()
	if r != null and life != null and Controls.hit("plates") and me.gear & Theft.Gear.FLIPPER != 0 and Life.flips(r):
		life.ask("flip")
	if feeds == null:
		return
	var out := hud.pause.visible or hud.wardrobe.visible or hud.big.visible
	if feeds.ride != null and not out:
		if Controls.hit("feed"):
			feeds.ride.next()
		if Controls.hit("feed_big") and feeds.ride.watching != 0:
			feeds.big = not feeds.big
		hud.cams.watchers = feeds.ride.watchers.size()
		hud.cams.mate = Phone.name_of(feeds.ride.watching)
	feeds.on = hud.cams.visible and not out
	feeds.night = weather.gloomy and weather.daylight < 0.35
	feeds.wet = float(weather.values.rain)
	feeds.update(delta, me, cam.position)
	hud.cams.calm = police.me.heat == 0
	hud.cams.aside = 0.0 if not hud.phone.on() else 330.0
	hud.cams.tell(delta, r, cameras.ahead(r) if r != null else {})


## A tap of the mask button turns the mask or the visor, held it is a wheel of everything there is to pull over a head.
func _cover() -> void:
	var id := Players.id_of(Net.my_peer())
	var bits := int(Masks.on.get(id, 0))
	var list := Masks.choices(Clothes.wear(id), bits) if controls.masking or Controls.held("mask") or Input.is_action_just_released(&"p_mask") else []
	var pick := controls.mask_let_go(maxi(list.size(), 1))
	if pick == -1:
		masks.tap()
	elif pick >= 0 and pick < list.size():
		masks.turn(list[pick][0])
	hud.gun.covers = list if controls.masking else []
	hud.gun.picks = controls.wheel_slot(maxi(list.size(), 1)) if controls.masking else -1


## The outer layer off and on, or the wardrobe where there is one.
func _dress(me: Body) -> void:
	var w := hud.wardrobe
	_work_on_guns(me)
	_shop(me)
	hud.busted.standing = players._stands(me)
	var dead := combat.is_down(Players.id_of(Net.my_peer()))
	if dead != _dead:
		hud.busted.note("died" if dead else "out", _purse)
		_dead = dead
	if not dead:
		_purse = minds.money if minds != null else 0
	hud.bare(w.visible or hud.smithy.visible or hud.counter.visible or hud.busted.on())
	if w.visible:
		w.money = minds.money if minds != null else 0
		if clothes.place(me) != w.place or hud.pause.visible:
			w.shut()
	elif Controls.hit("outer") and not hud.counter.visible and Engine.get_process_frames() - maxi(w.shut_at, hud.counter.shut_at) > 2 and not controls.riding and not controls.mapping:
		var p := clothes.place(me)
		if p == Clothes.Place.NONE:
			clothes.ask("outer")
			return
		var r := interiors.at(me.at()) if p == Clothes.Place.SHOP else null
		w.money = minds.money if minds != null else 0
		w.turn = cam.best_mirror(me, people.own().position)
		w.open(p, String(r.of.name) if r != null else ("WARDROBE" if p == Clothes.Place.HOME else "IN THE TRUNK"), Clothes.stock(r) if r != null else [])


func _click(what: String) -> void:
	guns.sound.tick("dry" if what == "tick" else what, -14.0 if what == "tick" else -8.0, 1.7 if what == "tick" else 1.0)


## Over the counter of a gun store.
func _shop(me: Body) -> void:
	var c := hud.counter
	var r := gun_store.store(me.at())
	if c.visible:
		c.money = minds.money if minds != null else 0
		c.arms = me.arms
		if r == null or hud.pause.visible or me.health <= 0.0 or controls.riding:
			c.shut()
	elif r != null and Controls.hit("outer") and Engine.get_process_frames() - c.shut_at > 2 and not controls.riding and not controls.mapping and me.health > 0.0 and me.mode == Body.Mode.GROUND:
		c.open(me.arms)


## The gun in hand on the table, or between the hands where there is none.
func _work_on_guns(me: Body) -> void:
	var s := hud.smithy
	var c: Dictionary = me.arms.carried[me.arms.cur]
	if s.visible:
		if hud.pause.visible or me.health <= 0.0 or controls.riding or s.slot != me.arms.cur or String(c.get("gun", "")) != s.gun or s.bench and not smith.bench(me):
			s.shut()
	elif Controls.hit("smith") and Engine.get_process_frames() - s.shut_at > 2 and not controls.riding and not controls.mapping and me.arms.armed() and Kit.has(me.arms.gun()) and me.arms.loading <= 0.0 and me.health > 0.0:
		s.open(me.arms.cur, me.arms.gun(), me.arms.kit(), smith.bench(me))


## The phone held on a car: focus, and the car in the middle of the picture.
func _scan(delta: float, me: Body) -> void:
	var best := 0
	if Controls.held("focus") and not controls.riding:
		var most := 0.93
		for r: Cars.Row in cars.near_:
			if r.at.distance_to(me.at()) > float(Theft.Gear.tools().scan.reach) or r.npc or r.trip != null:
				continue
			var to := (world.from_world(r.at.x, r.at.y + 0.3, r.at.z) - cam.position).normalized()
			var k := to.dot(-cam.global_basis.z)
			if k > most:
				most = k
				best = r.id
	if best != _scan_of:
		_scan_of = best
		_scan_t = 0.0
	elif best != 0 and _scan_t < 1.0:
		_scan_t += delta / float(Theft.Gear.tools().scan.s)
		if _scan_t >= 1.0:
			Net.calls.send(&"scan_it", best, 1)
	var wire := []
	if me.mode == Body.Mode.RIDE and me.wire > 0.0:
		var l := cars.lock(me.ride, me)
		if not (l.get("beeps", PackedFloat32Array()) as PackedFloat32Array).is_empty():
			wire = [me.wire, l.beeps, l.half, me.beeps_now(l)]
	theft_hud.tell(delta, _scan_t if best != 0 else 0.0, wire)


## On a boat we look the way it takes us.
func _turn_with(me: Body) -> void:
	var b := Boats.of(me.aboard)
	var now := b.hull.get_global_transform_interpolated().basis.get_euler().y if b != null else 0.0
	if b != null and _deck[0] == b:
		controls.yaw = wrapf(controls.yaw + angle_difference(float(_deck[1]), now), -PI, PI)
	_deck = [b, now]


## Who and what moves through the sea leaves rings and foam.
func _stir() -> void:
	for id: int in players.bodies:
		var b: Body = players.bodies[id]
		var at := b.at()
		if at.y < Sea.level + 0.4:
			var v := Vector2(b.velocity.x, b.velocity.z).length()
			if at.y > Sea.level - 2.6:
				sea.stir(at, 1.3, clampf(0.15 + v * 0.3, 0.0, 0.9))
	for id: int in cars.about:
		var r: Cars.Row = cars.about[id]
		if r.at.y < Sea.level + 0.6 and r.at.y > Sea.level - 2.0 and not Cars.Models.boat(r.model):      # those make waves of their own
			sea.stir(r.at, 4.2, clampf(0.25 + r.vel.length() * 0.1, 0.0, 1.0))


## Rain and snow, but none in the car we sit in.
func _shower(delta: float, me: Body, riding: bool, first: bool) -> void:
	People.Person.rain = weather.values.rain
	var eye := get_viewport().get_camera_3d().position
	if riding and not Cars.Models.boat((cars.rows[me.ride] as Cars.Row).model):
		var r: Cars.Row = cars.rows[me.ride]
		var shape: Dictionary = Cars.Models.row(r.model).shape
		var size := Vector3(float(shape.width), float(shape.height), float(shape.back) - float(shape.nose))
		var xf := fleet.drawn(me.ride)
		rain.update(delta, weather, eye, sky.tone, xf * Transform3D(Basis.IDENTITY, Vector3.UP * size.y * 0.5), size * 0.5, first)
	else:
		rain.update(delta, weather, eye, sky.tone)


## What the use button would do and everything else there is to do here. Working it out takes a look at every door, car and
## thing around, and a dozen places ask: once a physics step does for all of them.
func _prompt() -> String:
	_ask()
	return _asked


func _choices() -> Array:
	_ask()
	if not _listed:
		_listed = true
		var t0 := Cost.begin()
		_offers = players.mine().choices(_asked)
		Cost.end(&"prompts", t0)
	return _offers


func _ask() -> void:
	var now := Engine.get_physics_frames()
	if now != _asked_at:
		_asked_at = now
		_listed = false
		var t0 := Cost.begin()
		_asked = players.mine().prompt()
		Cost.end(&"prompts", t0)


# ---------------------------------------------------------------------------------------------------------- talking
## Ids of whoever is drawn close enough to have anything to do with, asked once a frame.
func _beside(me: Body) -> Array:
	var now := Engine.get_process_frames()
	if now != _beside_at:
		_beside_at = now
		_beside_ids.clear()
		var here := world.from_world(me.at().x, me.at().y, me.at().z)
		for id: int in people.shown:
			if (people.shown[id] as People.Person).position.distance_squared_to(here) < BESIDE * BESIDE:
				_beside_ids.append(id)
	return _beside_ids


## Who stands in front of us, and what we say to them. E starts it, then 1 to 5 or the d-pad.
func _converse(me: Body) -> void:
	if _address(me):
		_near = 0
		_talk = 0
		controls.talking = true
		return
	_fingers(me)
	var best := 0
	var least := Minds.TALK_FAR if _talk != 0 else 2.6
	_at_stand(get_process_delta_time(), me)
	if _stand == null and not Controls.phone and me.mode in [Body.Mode.GROUND, Body.Mode.REST] and me.arms.raised <= 0.0 and not me.aiming and me.holds == 0 and me.health > 0.0:
		var at := me.at()
		var tick := players.view_tick()
		var dir := Vector3(-sin(controls.yaw), 0, -cos(controls.yaw))
		for id: int in _beside(me):
			if not Players.is_city(id) or Police.Officer.is_one(id) or not Game.people.has(id) or combat.is_down(id) or encounters != null and encounters.casts(id):
				continue
			var p := Game.people.position(id, tick)
			var to := Vector3(p[0], p[1], p[2]) - at
			var d := to.length()
			if id == _talk and d < Minds.TALK_FAR:
				d *= 0.4               # stay with whoever it is
			elif d > 2.6 or (to * Vector3(1, 0, 1)).normalized().dot(dir) < 0.55:
				continue
			if d < least:
				least = d
				best = id
				_near_at = Vector3(p[0], p[1] + (1.45 if _talk == 0 else 0.95), p[2])
	_near = best
	if _talk != 0 and _near != _talk:
		_talk = 0
	controls.talking = _talk != 0 or police != null and not police.window.is_empty()
	if police != null and not police.window.is_empty():
		for i in (police.window[0] as Array).size():
			if Controls.hit("say_%d" % (i + 1)):
				Net.calls.send(&"window_say", String(police.window[0][i]), 0 if not Net.is_host() else Net.my_peer())
				police.window = []
				break
	_answers = encounters.offers(me, players.view_tick(), minds.money) if encounters != null and _talk == 0 and not Controls.phone and (police == null or police.window.is_empty()) and not Controls.held("social") else []
	if not _answers.is_empty():        # somebody wants something from us
		controls.talking = true
		_near = 0
		for i in _answers.size():
			if Controls.hit("say_%d" % (i + 1)):
				encounters.answer(_answers[i])
				_answers = []
				break
		return
	controls.offering = _talk != 0 and _may_hire()
	if _near == 0:
		return
	if _talk == 0:
		if _prompt() == "" and (Controls.hit("use") and _dip.is_empty() or _tapped):
			_talk = _near
			if _near == Garage.id():
				garage.page = ""
				garage.ask("hello")
			elif Cast.is_one(_near):
				story.ask(_near, -1)
				if story.options(_near).is_empty():
					_talk = 0
			elif Runs.is_one(_near):
				runs.ask(_near, -1)
			else:
				minds.speak(_near, "greet")
		elif _prompt() == "" and people.dogs.all.has(_near) and not people.dogs.pets(Players.id_of(Net.my_peer())) and Controls.hit("enter") and me.arms.raised <= 0.0:
			minds.speak(_near, "pet")
		return
	if _near == Garage.id():
		for i in garage.options().size():
			if Controls.hit("say_%d" % (i + 1)):
				if not garage.pick(i):
					_talk = 0
				return
		return
	if Cast.is_one(_near):
		if not story.options(_near).is_empty() and Controls.hit("say_1"):
			story.ask(_near, 0)
			_talk = 0
		return
	if Runs.is_one(_near):
		for i in runs.options(_near).size():
			if Controls.hit("say_%d" % (i + 1)):
				if not runs.ask(_near, i):
					_talk = 0
				return
		return
	for i in range(1, Minds.LISTED):
		if Controls.hit("say_%d" % i):
			minds.speak(_near, Minds.SAYS[i])
	if _may_hire() and Controls.hit("enter"):
		minds.speak(_near, "job")


## A shop of our own, so there is something to offer.
func _may_hire() -> bool:
	return firms != null and not firms.mine.is_empty() and Players.is_city(_near) and _prompt() == ""


## The social key held: whoever is nearest to the middle of the screen, as far as a voice goes. True: 1 to 4 are ours.
func _address(me: Body) -> bool:
	_whom = 0
	if social == null or Controls.phone or not Controls.held("social") or not me.mode in [Body.Mode.GROUND, Body.Mode.REST, Body.Mode.COVER] or me.health <= 0.0:
		return false
	var at := me.at()
	var dir := Vector3(-sin(controls.yaw), 0, -cos(controls.yaw))
	var tick := players.view_tick()
	var best := 0.0
	for id: int in _beside(me):
		if id == Players.id_of(Net.my_peer()) or not Game.people.has(id) or combat.is_down(id):
			continue
		var p := Game.people.position(id, tick)
		var to := Vector3(p[0], p[1], p[2]) - at
		var d := to.length()
		var on := (to * Vector3(1, 0, 1)).normalized().dot(dir)
		if d > float(social.row.far) or on < 0.8 and d > 2.0 or on < 0.3:
			continue
		var good := on * 1.5 + (1.0 - d / float(social.row.far)) * 0.4
		if good > best:
			best = good
			_whom = id
			_whom_at = Vector3(p[0], p[1] + 1.2, p[2])
	if _whom != 0:
		for i in Social.WAYS.size():
			if Controls.hit("say_%d" % (i + 1)):
				social.speak(_whom, i)
				controls.nod([1, 4, 0, 2][i])
				break
	return true


func _other_prompts(list: Array, me: Body) -> void:
	var g := me.arms.row()
	for a: Array in [["social", "TALK TO SOMEBODY", social != null], ["stash", "POCKETS", pockets != null], ["outer", "JACKET OFF OR ON", clothes.place(me) == Clothes.Place.NONE and gun_store.store(me.at()) == null], ["drop", "PUT IT DOWN", me.holds != 0 or me.arms.cur != 0],
			["lamp", "FLASHLIGHT", me.arms.armed() and (bool(g.get("light", false)) or bool(g.get("laser", false)))], ["select", "SINGLE OR AUTO", me.arms.armed() and String(g.get("mode", "")) == "auto"],
			["call_car", "CALL YOUR CAR", true], ["hud", "MORE OR LESS ON SCREEN", true]]:
		if bool(a[2]):
			list.append({"act": a[0], "text": a[1], "hold": a[0] == "social", "at": Vector2.INF})


func _address_prompts(list: Array) -> void:
	var p := world.from_world(_whom_at.x, _whom_at.y, _whom_at.z)
	if cam.is_position_behind(p):
		return
	for i in Social.NAMES.size():
		list.append({"act": "say_%d" % (i + 1), "text": Social.NAMES[i], "hold": false, "at": cam.unproject_position(p)})


## Whose pocket can we get at, and the hand in it: hold use at their back, let go on the green. A tap still talks.
func _fingers(me: Body) -> void:
	_tapped = false
	if pockets == null:
		return
	if vault != null and not vault.mine.is_empty():       # a dial or a lock instead
		var g: Vector3 = doors.handle(int(vault.mine.leaf)) if vault.mine.what == "door" else vault.safe_at(vault.all[int(vault.mine.i)])
		var s := world.from_world(g.x, g.y, g.z)
		hud.dip.tell(vault.mine, cam.unproject_position(s) if not cam.is_position_behind(s) else get_viewport().get_visible_rect().size * 0.5)
		if not Controls.held("use"):
			vault.finish()
			hud.dip.tell({}, Vector2.INF)
		_press = 9.0
		return
	var busy := not pockets.mine.is_empty()
	var was := _dip
	_dip = {}
	if (_talk == 0 or busy) and not Controls.phone and me.health > 0.0 and me.mode == Body.Mode.GROUND and (busy or _prompt() == ""):
		var tick := players.view_tick()
		var dir := Vector3(-sin(controls.yaw), 0, -cos(controls.yaw))
		var least := 1.9
		for id: int in _beside(me):
			if busy and id != int(pockets.mine.id) or not Players.is_city(id) or Police.Officer.is_one(id) or Cast.is_one(id) or Runs.is_one(id) or not Game.people.has(id):
				continue
			var p := Game.people.position(id, tick)
			var x := Game.people.extra(id)
			var at := Vector3(p[0], p[1], p[2])
			var to := (at - me.at()) * Vector3(1, 0, 1)
			if to.length() > least and not busy or x.size() != Players.LOOKS or not busy and to.length() > 0.3 and to.normalized().dot(dir) < 0.4:
				continue
			var gone := int(pockets.bare.get(id, 0))
			var easy := combat.is_down(id) or x[5] & 15 == Pockets.Residents.HANDS
			var what := "wallet" if easy and gone != 7 else ("" if easy else Pockets.in_reach(me, at, x[0] / 256.0 * TAU, gone))
			if what != "" or busy:
				least = to.length()
				_dip = {"id": id, "what": what, "easy": easy, "at": at + Vector3.UP * (0.25 if combat.is_down(id) else 0.95)}
	var at_ := Vector2.INF
	if busy:
		if not Controls.held("use"):
			if bool(pockets.mine.loose):
				pockets.leave()
			else:
				pockets.finish()
		elif not _dip.is_empty():
			var q := world.from_world(_dip.at.x, _dip.at.y, _dip.at.z)
			if not cam.is_position_behind(q):
				at_ = cam.unproject_position(q)
		_press = 9.0
	elif not _dip.is_empty() and Controls.held("use"):
		if Controls.hit("use"):
			_press = 0.0
		var before := _press
		_press += get_process_delta_time()
		if before <= 0.2 and _press > 0.2:
			pockets.begin(int(_dip.id), String(_dip.what))
	else:
		_tapped = _press > 0.0 and _press <= 0.2 and not was.is_empty() and _near != 0
		_press = 0.0
	hud.dip.tell(pockets.mine, at_)


func _dip_prompts(list: Array) -> void:
	var p := world.from_world(_dip.at.x, _dip.at.y, _dip.at.z)
	if cam.is_position_behind(p):
		return
	var at := cam.unproject_position(p)
	if not pockets.mine.is_empty():
		list.append({"act": "", "text": "GOING THROUGH THEIR POCKETS" if bool(pockets.mine.loose) else "LET GO ON THE GREEN", "hold": false, "at": at})
	elif _prompt() == "" and _dip.what != "":
		list.append({"act": "use", "text": "GO THROUGH THEIR POCKETS" if bool(_dip.easy) else "HOLD TO LIFT THE " + String(Pockets.table().pockets[_dip.what].name), "hold": true, "at": at})


## In a robbery: what is still needed.
func _holdup_prompts(list: Array) -> void:
	var s := holdup.at(players.mine().at()) if holdup != null else null
	if s == null or s.by != Net.my_peer() or not s.phase in [Holdup.P.FROZEN, Holdup.P.FILL]:
		return
	var g: Vector3 = s.room.spot(s.room.row.register) + Vector3.UP * 0.5
	var p := world.from_world(g.x, g.y, g.z)
	if cam.is_position_behind(p):
		return
	if s.phase == Holdup.P.FILL:
		list.append({"act": "aim", "text": "KEEP THEM COVERED  %d%%" % roundi(s.filled * 100.0), "hold": false, "at": cam.unproject_position(p)})
	else:
		list.append({"act": "say_4", "text": "SHOUT AT THEM", "hold": false, "at": cam.unproject_position(p)})
		if Controls.hit("say_4") and _near != 0 and _talk == 0:
			minds.speak(_near, "threaten")


func _talk_prompts(list: Array) -> void:
	var p := world.from_world(_near_at.x, _near_at.y, _near_at.z)
	if cam.is_position_behind(p):
		return
	var at := cam.unproject_position(p)
	if _talk == 0:
		if _prompt() == "":
			if people.dogs.all.has(_near) and not people.dogs.pets(Players.id_of(Net.my_peer())):
				list.append({"act": "enter", "text": "PET THE DOG", "hold": false, "at": at + Vector2(0, 34)})
			list.append({"act": "use", "text": "GO ON" if Cast.is_one(_near) and _near != Garage.id() and bool(story.me.get("talk", false)) else "TALK", "hold": false, "at": at})
		return
	if Runs.is_one(_near) or Cast.is_one(_near):
		var what: Array = garage.options() if _near == Garage.id() else (runs.options(_near) if Runs.is_one(_near) else story.options(_near))
		for i in what.size():
			list.append({"act": "say_%d" % (i + 1), "text": what[i], "hold": false, "at": at})
		return
	for i in range(1, Minds.LISTED):
		list.append({"act": "say_%d" % i, "text": ["", "CHAT", "ASK THE WAY", "INSULT", "THREATEN", "BRIBE ($%d ON YOU)" % minds.money][i], "hold": false, "at": at})
	if _may_hire():
		list.append({"act": "enter", "text": "OFFER A JOB", "hold": false, "at": at})


## Does one of the locals sit there?
func _taken(seat: int) -> bool:
	for id: int in Game.people.ids():
		if Players.is_city(id):
			var x := Game.people.extra(id)
			if x.size() == Players.LOOKS and x[3] & 15 == Body.Mode.REST and x.decode_s16(7) == seat:
				return true
	return false


# ------------------------------------------------------------------------------------------------------------- guns
## Which gun is wanted: keys, the mouse wheel, the wheel on screen, or whatever was just picked up.
func _choose(me: Body) -> void:
	var a := me.arms
	var have: Array = []
	for i in Arms.SLOTS:
		have.append(String((a.carried[i] as Dictionary).get("gun", "")))
	if _had.size() == have.size():
		for i in Arms.SLOTS:
			if have[i] != _had[i] and have[i] != "":
				controls.slot = i
		if a.cur == 0 and controls.slot != 0 and have[controls.slot] == "":
			controls.slot = 0          # dropped or lost
	_had = have
	for i in range(1, Arms.SLOTS):
		if _talk == 0 and _answers.is_empty() and not (social != null and Controls.held("social")) and _board().is_empty() and (vault == null or vault.more().size() < i) and Controls.hit("slot_%d" % i) and have[i] != "":
			controls.slot = i
	if Controls.hit("holster") and cars.mine() == null:      # at the wheel that key is the GPS
		controls.slot = 0
	var by := int(Controls.hit("next")) - int(Controls.hit("last"))
	var glass := people.own().rig if people.own() != null else null
	if by != 0 and a.ads > 0.5 and glass != null and glass.turn(-by):
		guns.sound.tick("dry", -16.0, 1.6)
		by = 0
	if by != 0:
		for n in Arms.SLOTS:
			controls.slot = posmod(controls.slot + by, Arms.SLOTS)
			if have[controls.slot] != "" or controls.slot == 0:
				break
	if Input.is_action_just_released(&"p_wheel"):
		var pick := controls.wheel_slot(Arms.SLOTS)
		if pick >= 0:
			var slot: int = GunHud.WHEEL[pick]
			if slot == 0 or have[slot] != "":
				controls.slot = slot
	if Controls.hit("wheel"):
		controls.wheel_at = Vector2.ZERO


## The food cart or the musician in front of us: E buys or tips, held it takes what is in the case.
func _at_stand(delta: float, me: Body) -> void:
	_stand = null
	if stands != null and _talk == 0 and _dip.is_empty() and _prompt() == "" and me.mode == Body.Mode.GROUND and me.health > 0.0 and me.holds == 0 and not Controls.phone and _choices().is_empty() and not me.arms.armed():
		var s: Stands.Stand = stands.by(me.at())
		if s != null and ((s.at - me.at()) * Vector3(1, 0, 1)).normalized().dot(Vector3(-sin(controls.yaw), 0, -cos(controls.yaw))) > 0.45:
			_stand = s
	if _stand == null:
		_grabs = 0.0
		return
	if _stand.sells():
		if Controls.hit("use"):
			stands.buy(_stand)
			controls.nod(1)
	elif Controls.held("use"):
		_grabs += delta
		if _grabs > 0.9 and _stand.tips > 0:
			_grabs = -9.0
			stands.take(_stand)
	else:
		if _grabs > 0.0 and _grabs < 0.35:
			stands.buy(_stand)
			controls.nod(1)
		_grabs = 0.0


## On the bus or in a cab, and waving one down.
func _ride_along(delta: float, me: Body) -> void:
	_cab = 0
	if fares == null:
		return
	var ground := me.mode == Body.Mode.GROUND and me.health > 0.0 and me.holds == 0
	if ground and _near == 0 and _talk == 0 and _whom == 0 and _choices().is_empty() and not me.arms.armed() and (police == null or int(police.me.heat) == 0):
		_cab = fares.in_sight(me.at() + Vector3.UP * me.eye(), -cam.global_basis.z)
	if _stand != null:
		_cab = 0
	if _cab != 0 and Controls.hit("use"):
		fares.wave(_cab)
		controls.nod(1)
	if Controls.held("social") and not Controls.phone:
		var says: Array = fares.says()
		for i in says.size():
			if Controls.hit("say_%d" % (i + 1)):
				fares.speak(says[i][0])
				controls.nod(1)
				break
	fares.head_for(lookout.goal())
	fares.dark = maxf(float(fares.dark) - delta, 0.0)
	_hold_on = _hold_on + delta if fares.can_skip() and Controls.held("use") else 0.0
	if _hold_on > 0.8:
		_hold_on = -9.0
		fares.skip()
	var meter: Array = fares.cab
	hud.fare.tell(delta, int(meter[2]) if not meter.is_empty() and int(meter[1]) != fares.S.THERE else -1, float(meter[3]) if not meter.is_empty() else 0.0, float(fares.dark))


## At a start line, at the wheel; and how our own race goes.
func _race(delta: float) -> void:
	_starts = []
	if races == null:
		return
	var r := cars.mine()
	if r != null and (police == null or police.window.is_empty()):
		if races.racing():
			if Controls.held("wheel"):
				_starts = [["out", "LEAVE THE RACE"]]
		elif not Controls.phone:
			var id := races.grid(r)
			if id != "":
				_starts = races.offers(id, players.mine())
	for i in _starts.size():
		if Controls.hit("say_%d" % (i + 1 + int(races.racing()))):
			races.ask(String(races.run.id) if races.racing() else races.grid(r), String(_starts[i][0]))
			controls.nod(1)
			break
	hud.race.tell(delta, races)


func _fare_prompts(list: Array, me: Body) -> void:
	var add := func(act: String, text: String, hold: bool = false, at: Vector2 = Vector2.INF) -> void: list.append({"act": act, "text": text, "hold": hold, "at": at})
	if _cab != 0:
		var at := fleet.drawn(_cab).origin + Vector3.UP * 1.3
		if not cam.is_position_behind(at):
			add.call("use", "WAVE THE CAB DOWN", false, cam.unproject_position(at))
	var r: Cars.Row = cars.rows.get(me.ride) if me.mode == Body.Mode.RIDE and me.way_t >= 1.0 else null
	if r == null or not Cars.fare(r, me.spot):
		return
	var meter: Array = fares.cab
	if not meter.is_empty() and Controls.held("social"):
		var says: Array = fares.says()
		for i in says.size():
			add.call("say_%d" % (i + 1), says[i][1])
		return
	if not meter.is_empty() and (_seated < 14.0 or Controls.held("wheel")):
		add.call("social", "TALK", true)
	if not meter.is_empty() and lookout.goal() == Vector3.INF and not hud.big.visible:
		add.call("map", "WHERE TO")
	if fares.can_skip() and (_seated < 14.0 or Controls.held("wheel") or _hold_on > 0.0):
		list.append({"act": "use", "text": "SKIP THE RIDE", "hold": true, "fill": clampf(_hold_on / 0.8, 0.0, 1.0), "at": Vector2.INF})
	if r.vel.length() > 0.9 and me.wire >= 0.0 and (_seated < 14.0 or Controls.held("wheel")):
		add.call("enter", "PULL OVER" if not meter.is_empty() else "RING THE BELL")
	elif r.vel.length() <= 0.9 and (_seated < 8.0 or not meter.is_empty() and int(meter[1]) == fares.S.THERE):
		add.call("enter", "GET OUT")


## Beside the head of somebody, on screen.
func _over(id: int) -> Vector2:
	var p := Game.people.position(id, players.view_tick())
	var at := world.from_world(p[0], p[1] + 1.2, p[2])
	return cam.unproject_position(at) if not cam.is_position_behind(at) else Vector2.INF


func _stand_prompts(list: Array) -> void:
	var over := world.from_world(_stand.front().x, _stand.at.y + (1.15 if _stand.sells() else 0.5), _stand.front().z)
	var at := cam.unproject_position(over) if not cam.is_position_behind(over) else Vector2.INF
	list.append({"act": "use", "text": "%s FOR $%d" % [_stand.row.name, int(_stand.row.price)], "hold": false, "at": at})
	if not _stand.sells() and _stand.tips > 0:
		list.append({"act": "use", "text": "TAKE $%d OUT OF THE CASE" % _stand.tips, "hold": true, "fill": clampf(_grabs / 0.9, 0.0, 1.0), "at": Vector2.INF})


## The first hour on screen, and help with what is being done for the first time.
func _tell_story(delta: float, me: Body) -> void:
	var out := hud.pause.visible or hud.wardrobe.visible or hud.smithy.visible or hud.counter.visible
	Controls.away = out or hud.phone.writing()
	if DisplayServer.get_name() != "headless":
		var want := Input.MOUSE_MODE_VISIBLE if out else Input.MOUSE_MODE_CAPTURED
		if Input.mouse_mode != want:
			Input.mouse_mode = want
	if story != null:
		var mark := Vector2.INF
		var g := lookout.story_at()
		var busy := runs != null and not runs.job.is_empty()
		lookout.story = story.me
		hud.pause.skips = not story.me.is_empty()
		people.mates.clear()
		if int(story.me.get("car", 0)) != 0:
			people.mates[int(story.me.car)] = int(story.me.ike)
		if encounters != null:
			for n: int in encounters.shows:
				if int(encounters.shows[n].car) != 0:
					people.mates[int(encounters.shows[n].car)] = int(encounters.shows[n].rider)
		if g != Vector3.INF and not busy:
			var p := world.from_world(g.x, g.y + 1.2, g.z)
			if not cam.is_position_behind(p):
				mark = cam.unproject_position(p)
				mark = mark if get_viewport().get_visible_rect().grow(-20.0).has_point(mark) else Vector2.INF
		var at := me.at()
		hud.story.tell(delta, story.me if not busy else {}, at, mark)
		hud.story.visible = not hud.pause.visible      # it has a page of its own for what was said
	if not out:
		_hurt_car -= delta
		_pulled -= delta
		_ask_again -= delta
		if _ask_again <= 0.0:              # nobody needs a hint sooner than this
			_ask_again = 0.12
			_does = _doing(me)
		hud.hints.watch(delta, _does)


## What goes on right now, by the names data/hints.json has a line for.
func _doing(me: Body) -> Dictionary:
	var out := {}
	var add := func(what: String, yes: bool) -> void:
		if yes:
			out[what] = true
	var ground := me.mode == Body.Mode.GROUND
	var r := cars.mine()
	add.call("walk", ground and Vector2(me.velocity.x, me.velocity.z).length() > 1.0)
	add.call("hang", me.mode == Body.Mode.HANG)
	add.call("cover", me.mode == Body.Mode.COVER)
	add.call("ablaze", ground and liquids != null and (liquids.torches as Array).has(steps.me) and me.stance != Body.Stance.PRONE)
	add.call("swim", me.mode == Body.Mode.SWIM)
	add.call("talk", _talk != 0 and not Runs.is_one(_talk) and not Cast.is_one(_talk))
	add.call("story", story != null and bool(story.me.get("talk", false)))
	var two := r != null and Cars.Models.bike(r.model)
	var wet := r != null and Cars.Models.boat(r.model)
	add.call("drive", r != null and r.car != null and not two and not wet and not r.car.manual() and _seated > 0.0)
	add.call("street", r != null and not two and not wet and town != null and r.car != null and _seated > 25.0 and r.vel.length() > 4.0)
	add.call("bike", two and r.car != null and _seated > 0.0)
	add.call("bike_lean", two and r.car != null and _seated > 14.0 and r.vel.length() > 6.0)
	add.call("pedal", two and r.car != null and _seated > 8.0 and Cars.Models.pedal(r.model) and not (r.car as Cars.Bike).row.shape.has("stand"))
	add.call("stick", r != null and r.car != null and r.car.manual() and not (two and Cars.Models.pedal(r.model)))
	add.call("locked", ground and _choices().any(func(c: Dictionary) -> bool: return String(c.text).begins_with("LOCKED")))
	add.call("cold", r != null and r.car != null and r.car.cold and _seated > 0.0)
	add.call("beeps", r != null and theft_hud.beeping())
	add.call("dealer", r != null and theft != null and _seated > 0.0 and r.trip == null and r.id != theft.my_car and me.keys.has(r.id))
	add.call("garage", garage != null and ground and garage.place().distance_to(me.at()) < 6.0)
	add.call("own", theft != null and theft.my_car != 0)
	add.call("ride", controls.riding and r == null and _seated > 0.0)
	add.call("crash", controls.riding and _hurt_car > 0.0)
	add.call("low_fuel", r != null and r.car != null and life != null and not Cars.Models.pedal(r.model) and Life.share(r) < 0.15)
	add.call("flat", ground and _prompt().contains("SPARE"))
	add.call("plate", ground and _prompt().contains("PLATE"))
	var site: Dictionary = life._site_at(me.at()) if life != null and ground else {}
	add.call("station", not site.is_empty())
	add.call("held", not site.is_empty() and site.kind == "impound")
	add.call("pocket", not _dip.is_empty() and not bool(_dip.easy))
	add.call("pockets", pockets != null and not pockets.items.is_empty() and ground)
	add.call("leans", me.mode == Body.Mode.RIDE and me.spot > 0 and me.arms.armed())
	add.call("dark", r != null and r.car != null and weather.gloomy and r.car.light_mode == 0)
	add.call("carry", me.holds != 0 and loads != null)
	add.call("bag", me.holds != 0 and me._grip(me.holds) == "back")
	add.call("job", runs != null and not runs.job.is_empty())
	add.call("gun", ground and me.arms.armed())
	add.call("gun_eyes", ground and me.arms.armed() and me.arms.ads > 0.6 and bool(people.first.get("first", false)))
	var s := holdup.at(me.at()) if holdup != null else null
	add.call("rob", s != null and s.by == Net.my_peer() and s.phase in [Holdup.P.FROZEN, Holdup.P.FILL])
	add.call("pulled", _pulled > 0.0)
	add.call("window", police != null and not police.window.is_empty())
	add.call("wanted", police != null and int(police.me.heat) > 0)
	add.call("watched", cameras != null and cameras.mine & 3 != 0 and ground)
	add.call("wardrobe", ground and clothes.place(me) != Clothes.Place.NONE)
	add.call("masked", ground and Masks.cover(Players.id_of(Net.my_peer())) >= Masks.HIDDEN)
	add.call("soaked", ground and Clothes.soil_of(Players.id_of(Net.my_peer()), Clothes.WET) > 0.5)
	add.call("bloody", Clothes.soil_of(Players.id_of(Net.my_peer()), Clothes.BLOOD) >= Clothes.SHOWS)
	add.call("dyed", Clothes.soil_of(Players.id_of(Net.my_peer()), Clothes.DYE) >= Clothes.SHOWS)
	add.call("long_gun", ground and me.back != "")
	add.call("reader", cameras != null and cameras.mine & 4 != 0 and int(police.me.heat) > 0)
	if burglary != null and ground:
		var in_: Variant = burglary.inside.at(me.at())
		var theirs: bool = in_ != null and burglary.trespasses(Net.my_peer(), in_)
		add.call("break_in", not theirs and _choices().any(func(c: Dictionary) -> bool: return String(c.text).contains("PICK")))
		add.call("panel", theirs and burglary.state(in_) != null and int(burglary.state(in_).alarm) == Burglary.A.COUNTS)
		add.call("burglar", theirs)
		add.call("swag", not burglary.mine.is_empty() and not theirs)
	if cash != null and ground:
		var there: int = cash.near(me)
		add.call("atm", there > 0 and there < cash.MONEY)
		add.call("armored", there >= cash.TRUCK)
		add.call("rich", phone != null and int(phone.money) > 2500)
	if vault != null:
		add.call("basket", not vault.basket.is_empty())
		add.call("casing", vault.fresh > 0.0)
		add.call("dial", ground and _prompt().contains("DIAL"))
	add.call("map", hud.big.visible)
	add.call("phone", not hud.phone.on() and not hud.phone.shell.fresh().is_empty())
	add.call("phone_out", hud.phone.on())
	add.call("flipper", r != null and me.gear & Theft.Gear.FLIPPER != 0)
	add.call("rides", feeds != null and feeds.ride != null and not feeds.ride.can.is_empty())
	add.call("home", home != null and ground and home.room.holds(me.at() + Vector3.UP * 0.5))
	return out


## Whatever a bullet or a fist lands on feels it.
func _blow(at: Vector3, normal: Vector3, material: String, what: String, bullet: Combat.Ballistics.Bullet) -> void:
	if material == "flesh" or material == "water" or what in ["out", "plate"]:
		return
	if bullet == null:
		props.blow(at, -normal * 32.0, Props.BLOW)
		if material == "glass":
			cars.bodywork.punched(at, -normal)
	else:
		props.blow(at, bullet.vel * bullet.mass * 1.5, bullet.energy())
		if doors != null:
			doors.blow(at, bullet.energy())
		if what == "in" and material in ["glass", "sheet_metal"]:
			cars.bodywork.shot(at, bullet.vel)


## Cases over the side of a boat, and out of the water again.
func _over_the_side(me: Body) -> void:
	_floats = -1
	if loads == null or controls.phone or me.mode != Body.Mode.RIDE:
		return
	var r := loads.overboard.boat_of(me)
	if r == null:
		return
	_floats = loads.overboard.beside(r)
	if loads.overboard.has(r) and Controls.hit("overboard"):
		Net.calls.send(&"overboard", 0, 1)
	elif _floats >= 0 and Controls.hit("use") and me.wire <= 0.0:
		Net.calls.send(&"haul_in", _floats, 1)


## A line in the water: cast, strike, reel. And the stand at the dock.
func _fish(me: Body, delta: float) -> void:
	_bait = -1
	if fishing == null:
		return
	var mine: Array = fishing.seen.get(Net.my_peer(), [])
	hud.rod.tell(mine if mine.size() > 3 and int(mine[2]) == Fishing.S.FIGHT else [])
	if not mine.is_empty():
		_cast = Vector3.INF
		var held := Controls.held("use") and not controls.phone
		if int(mine[2]) == Fishing.S.FIGHT:
			if held != _reels:
				_reels = held
				Net.calls.send(&"fish_reel", held, 1)
		elif Controls.hit("use") and not controls.phone:
			_reels = true              # until we see that we let go
			Net.calls.send(&"fish_use", 0.0, 1)
		return
	_looks_t -= delta
	if controls.phone or hud.wardrobe.visible or _floats >= 0 or _answers.size() > 0:
		_cast = Vector3.INF
		return
	_bait = fishing.at_stand(me)
	if _bait >= 0:
		_cast = Vector3.INF
		if Controls.hit("use"):
			Net.calls.send(&"fish_shop", 0, 1)
		return
	if _looks_t <= 0.0:                # a few rays, a few times a second
		_looks_t = 0.2
		var free := fishing.has_rod(me) and (me.mode == Body.Mode.RIDE or _near == 0 and _prompt() == "")
		_cast = fishing.spot(me, controls.yaw) if free else Vector3.INF
	if _cast != Vector3.INF and Controls.hit("use"):
		Net.calls.send(&"fish_use", controls.yaw, 1)


func _fish_prompts(list: Array) -> void:
	if fishing == null:
		return
	var mine: Array = fishing.seen.get(Net.my_peer(), [])
	if not mine.is_empty():
		match int(mine[2]):
			Fishing.S.WAIT:
				list.append({"act": "use", "text": "LINE IN", "hold": false, "at": Vector2.INF})
			Fishing.S.BITE:
				list.append({"act": "use", "text": "STRIKE", "hold": false, "at": Vector2.INF})
			Fishing.S.FIGHT:
				list.append({"act": "use", "text": "REEL IT IN", "hold": true, "at": Vector2.INF})
	elif _bait >= 0:
		var fish: Array = fishing.mine.get("fish", [])
		if not fish.is_empty():
			list.append({"act": "use", "text": "SELL YOUR FISH, $%d" % Fishing.worth(fish), "hold": false, "at": Vector2.INF})
		elif not bool(fishing.mine.get("rod", false)):
			list.append({"act": "use", "text": "BUY A ROD, $%d" % int(Fishing.table.rod), "hold": false, "at": Vector2.INF})
	elif _cast != Vector3.INF:
		list.append({"act": "use", "text": "CAST A LINE", "hold": false, "at": Vector2.INF})


func _side_prompts(list: Array, me: Body) -> void:
	var r := loads.overboard.boat_of(me) if loads != null else null
	if r == null:
		return
	if _floats >= 0:
		var p: Vector3 = loads.props.middle(_floats + 1)
		var at := world.from_world(p.x, p.y + 0.2, p.z)
		list.append({"act": "use" if loads.fits_in(loads._goods(_floats + 1), r.id) else "", "text": loads.overboard.word(r, _floats), "hold": false, "at": cam.unproject_position(at) if not cam.is_position_behind(at) else Vector2.INF})
	# Only when it matters: somebody is after us, or we ask what there is to do.
	if loads.overboard.has(r) and (Controls.held("wheel") or police != null and (not police.window.is_empty() or int(police.me.heat) > 0 or Clock.tick_count < _hailed)):
		list.append({"act": "overboard", "text": "THROW A CASE OVERBOARD", "hold": false, "at": Vector2.INF})


## A counter, a car wash, a glovebox: the numbers pick from what it says there.
func _pick_from_board(me: Body) -> void:
	if life == null:
		return
	if pockets != null and (me.mode == Body.Mode.RIDE or me.health <= 0.0):
		pockets.open = false
	if Controls.hit("stash") and me.mode == Body.Mode.GROUND and pockets != null:
		pockets.show()
	if Controls.hit("stash") and me.mode == Body.Mode.RIDE and me.way_t >= 1.0:
		life.ask("stash")
	if me.mode == Body.Mode.RIDE and cars.mine() != null and Life.trouble(cars.mine()) != "" and Controls.held("wheel") and (Controls.hit("say_1") or Controls.pad and Controls.hit("feed_big")):
		life.ask("help")
		return
	if _talk != 0 or social != null and Controls.held("social") or police != null and not police.window.is_empty():
		return
	var more: Array = vault.more() if vault != null else []
	for i in more.size():
		if Controls.hit("say_%d" % (i + 1)):
			vault.ask(String(more[i][0]))
			return
	more = rounds.more() if rounds != null else []
	if not more.is_empty() and Controls.hit("say_1"):
		rounds.ask(String(more[0][0]))
		return
	var list: Array = _board().get("list", [])
	for i in list.size():
		if String(list[i][0]) != "" and Controls.hit("say_%d" % (i + 1)):
			if not _deal.is_empty():
				cards.ask(String(list[i][0]))
			elif cash != null and not cash.board.is_empty():
				cash.ask(String(list[i][0]))
			elif life.board.is_empty():
				pockets.ask(String(list[i][0]))
			else:
				life.ask(String(list[i][0]))
			return


## At a card table: our hand, and what we could do with it.
func _play_cards(delta: float) -> void:
	_deal = {}
	var mine := cards.seat_of(Players.id_of(Net.my_peer())) if cards != null and players.mine().mode == Body.Mode.REST else []
	if mine.is_empty():
		hud.table.tell(delta, {})
		return
	var t: Economy.Table = mine[0]
	var s := t.seats[int(mine[1])]
	var ours := t.turn == int(mine[1])
	hud.table.tell(delta, {"hand": cards.hand, "board": t.board, "sleeve": cards.sleeve, "watched": cards.watched, "pot": t.pot, "stack": s.stack,
		"left": snappedf(clampf(t.t / float(Economy.table().turn), 0.0, 1.0), 0.02) if ours else -1.0})
	var list: Array = [["", ""], ["", ""], ["", ""], ["", ""]]
	for c: Array in cards.choices():
		list[int(c[0]) - 1] = [c[1], c[2]]
	if list.any(func(x: Array) -> bool: return x[0] != ""):
		_deal = {"title": "", "list": list}


## What there is to pick from: a counter first, then what is in our own pockets.
func _board() -> Dictionary:
	if not _deal.is_empty():
		return _deal
	if cash != null and not cash.board.is_empty():
		return cash.board
	if life != null and not life.board.is_empty():
		return life.board
	return pockets.board() if pockets != null else {}


## What the crosshair is on, past our own head, and help for a thumbstick.
func _look(me: Body) -> void:
	var dir := -(cam.basis * Basis(Vector3.UP, grip.off.x) * Basis(Vector3.RIGHT, grip.off.y)).z
	var barrel := me.barrel()
	var eye := world.from_world(barrel.x, barrel.y, barrel.z)
	var from := cam.position + dir * maxf((eye - cam.position).dot(dir), 0.05)
	var w := world.to_world(from)
	var a := Vector3(w[0], w[1], w[2])
	var to := a + dir * FAR
	var wall := combat._wall(a, to)
	_room = 9.0
	if not wall.is_empty():
		to = wall.at
		_room = a.distance_to(to)
	var tick := players.view_tick()
	var me_id := Players.id_of(Net.my_peer())
	var t := combat.targets.trace(a, to, tick, {me_id: true})
	_on = not t.is_empty() and not combat.is_down(int(t.id))
	controls.target = t.at if not t.is_empty() else to
	controls.help = Vector3.ZERO
	if me.arms.armed() and Input.get_connected_joypads().size() > 0:
		var near: Dictionary = {}
		for id: int in combat.targets.ids():
			if id != me_id and not combat.is_down(id):
				var c: Vector3 = (combat.targets.when(id, tick)[0] as Vector3) + Vector3.UP * 1.25
				if c.distance_to(barrel) < Assist.REACH and combat._wall(barrel, c).is_empty():
					near[id] = world.from_world(c.x, c.y, c.z)
		controls.help = assist.update(get_process_delta_time(), cam.position, controls.yaw, controls.pitch, near, float(Settings.value("aim/slowdown")), float(Settings.value("aim/magnetism")))


## The gun in front of our own eyes, after the camera has its place.
func _hands(delta: float, me: Body, own: People.Person, first: bool) -> void:
	var a := me.arms
	var g := a.row()
	if not first or not a.armed() or own.rig == null:
		grip.off = Vector2.ZERO
		_of_feel = ""
		if own.rig != null:
			own.rig.shine(Vector3.INF)
		return
	if _of_feel != a.gun():
		_of_feel = a.gun()
		grip.fresh()
	var speed := Vector2(me.velocity.x, me.velocity.z).length()
	var hold := Controls.held("sprint") and speed < 0.6
	grip.update(delta, g, a.ads, Vector2(controls.yaw, controls.pitch), me.velocity if not controls.riding else Vector3.ZERO, me.stance, me.stamina, _room, hold, a.loaded(), a.busy,
		speed > 4.9 and a.raised <= 0.0 and not me.aiming)
	own.in_eyes(cam.transform, grip.place, a)
	var w := controls.target
	own.rig.shine(people.to_global(world.from_world(w.x, w.y, w.z)) if a.lit and bool(g.get("laser", false)) and w != Vector3.INF and a.loading <= 0.0 else Vector3.INF)


## Any car that ran into something.
func _crash(r: Cars.Row, dv: float, _at: Vector3) -> void:
	if r.id == players.mine().ride and dv > 1.0:
		cam.shake = minf(cam.shake + dv * 0.18, 1.6)
		if dv > 4.0:
			_hurt_car = 5.0


func _fired(peer: int, s: Arms.Shot, _seen: float) -> void:
	if peer == Net.my_peer():
		controls.kick(s.kick)
		grip.kick(s.kick, float(s.row.get("weight", 2.0)))
		cam.shake = minf(cam.shake + s.kick.y * 0.35, 1.6)


## Our own hits mark at once, on our own word; the host's answer only adds what we couldn't know.
func _hit(id: int, zone: int, at: Vector3, by: int, _took: float, health: float, sure: bool) -> void:
	var me_id := Players.id_of(Net.my_peer())
	var now := Time.get_ticks_msec()
	var head := zone == Combat.Targets.Zone.HEAD
	if by == me_id and id != me_id:
		if not sure:
			_sure[id] = now
		if health == 0.0 or not sure or now - int(_sure.get(id, -10000)) > 600:
			gun_hud.mark(health == 0.0, head)
			guns.sound.tick("mark_down" if health == 0.0 else "mark", -8.0, 1.25 if head else 1.0)
	elif id == me_id and sure and by != me_id and people.shown.has(by):
		var d: Vector3 = (people.shown[by] as Node3D).position - people.own().position
		gun_hud.hurt_from(atan2(-d.x, -d.z))
		cam.shake = minf(cam.shake + 0.8, 1.6)


func _tell_guns(delta: float, me: Body, scoped: bool, down: bool) -> void:
	var a := me.arms
	var mine: Dictionary = a.carried[a.cur]
	var g := a.row()
	if a.dry:
		guns.sound.tick("dry", -6.0)
		a.dry = false
	var speed := Vector2(me.velocity.x, me.velocity.z).length()
	var cone := tan(deg_to_rad(a.cone(speed, me.stance, me.mode == Body.Mode.AIR))) / tan(deg_to_rad(cam.fov * 0.5)) * 360.0
	hud.show_gun(not controls.riding or me.aiming or me.spot > 0 and a.armed())
	gun_hud.tell(delta, {"gun": a.gun(), "mag": mine.get("mag", 0), "spare": mine.get("spare", 0), "loading": snappedf(1.0 - a.loading / float(g.get("reload", 1.0)), 0.02) if a.loading > 0.0 else -1.0,
		"cone": snappedf(cone, 0.5), "aiming": me.aiming, "scoped": scoped, "sights": bool(people.first.get("first", false)) and a.armed() and (a.ads > 0.4 or a.loading > 0.0 or grip.lowered()), "off": (grip.off * -360.0 / tan(deg_to_rad(cam.fov * 0.5))).snapped(Vector2.ONE), "health": roundf(me.health), "down": down, "on": _on, "wheel": controls.wheel, "pick": controls.wheel_slot(Arms.SLOTS) if controls.wheel else -1,
		"carried": a.carried.duplicate(true) if controls.wheel else [], "cur": a.cur, "yaw": snappedf(controls.yaw, 0.02)})
	var p := me.barrel()
	combat.ear = p


## In rooms where somebody lives who isn't us.
func _strange_home(me: Body) -> bool:
	var r: Object = interiors.at(me.at()) if interiors != null else null
	return r != null and String(r.of.get("use", "")) == "apartments"


## What the buttons do, each at its thing on screen, and the car around us.
func _tell_car(delta: float, me: Body) -> void:
	var list: Array = []
	var r := cars.mine()
	_seated = _seated + delta if controls.riding else 0.0
	if controls.cannon and _seated < 12.0:
		list.append({"act": "fire", "text": "WATER CANNON", "hold": true, "at": Vector2.INF})
	for one: Dictionary in _choices():
		var c := one.duplicate()          # the list is shared, the place on screen is only ours
		var at: Vector3 = c.at
		c.at = Vector2.INF
		if at != Vector3.INF:
			var p := world.from_world(at.x, at.y, at.z)
			if cam.is_position_behind(p):
				continue
			c.at = cam.unproject_position(p)
		list.append(c)
	var nook := me.hide_near() if hideouts != null and police != null and (int(police.me.heat) > 0 or _strange_home(me)) else -1
	if nook >= 0:
		var h := me.spots.row(nook)
		var p := world.from_world(float(h.x), float(h.y) + clampf(float(h.eye), 0.5, 1.2), float(h.z))
		if not cam.is_position_behind(p):
			list.append({"act": "cover", "text": "HIDE", "hold": false, "at": cam.unproject_position(p)})
	if not _dip.is_empty():
		_dip_prompts(list)
	if _whom != 0:
		list.clear()
		_address_prompts(list)
	elif _near != 0 and (pockets == null or pockets.mine.is_empty()):
		_talk_prompts(list)
	elif not controls.riding:
		if me.arms.armed() and Kit.has(me.arms.gun()) and smith.bench(me):
			list.append({"act": "smith", "text": "GUNSMITH", "hold": false, "at": Vector2.INF})
		var store := gun_store.store(me.at())
		if store != null and store.row.has("register"):
			var g := store.spot(store.row.register) + Vector3.UP * 0.4
			var p := world.from_world(g.x, g.y, g.z)
			var ahead := not cam.is_position_behind(p) and me.at().distance_to(g) < 5.0
			list.append({"act": "outer", "text": "GUNS AND ARMOR", "hold": false, "at": cam.unproject_position(p) if ahead else Vector2.INF})
		var where := clothes.place(me)
		if where != Clothes.Place.NONE:
			var g := clothes.handle(where, me)
			var p := world.from_world(g.x, g.y, g.z)
			if where == Clothes.Place.SHOP or not cam.is_position_behind(p):
				list.append({"act": "outer", "text": ["", "CHANGE CLOTHES", "CHANGE CLOTHES", "TRY SOMETHING ON"][where], "hold": false, "at": cam.unproject_position(p) if where != Clothes.Place.SHOP else Vector2.INF})
	if controls.wheel and _whom == 0:      # what else there is, while it is held
		_other_prompts(list, me)
	if not _board().is_empty() and _talk == 0:
		var board := _board()
		if String(board.title) != "":
			list.append({"act": "", "text": String(board.title), "hold": false, "at": Vector2.INF})
		var on: Array = board.list
		for i in on.size():
			if String(on[i][1]) == "":
				continue
			list.append({"act": "say_%d" % (i + 1) if String(on[i][0]) != "" else "", "text": on[i][1], "hold": false, "at": Vector2.INF})
	if police != null and not police.window.is_empty():
		var says: Dictionary = Police.AtWindow.rows().says
		for i in (police.window[0] as Array).size():
			list.append({"act": "say_%d" % (i + 1), "text": String(says[police.window[0][i]]).format({"n": int(police.window[1])}), "hold": false, "at": Vector2.INF})
	if r != null and r.car != null:
		var c := r.car
		var add := func(act: String, text: String, hold: bool = false) -> void: list.append({"act": act, "text": text, "hold": hold, "at": Vector2.INF})
		# The gears of a manual are ours to change: said when it's time, not all the time.
		var g := c.gear_now()
		if c.manual() and g == 0 and _seated > 0.5:
			add.call("gear_up", "FIRST GEAR")
			add.call("gear_down", "REVERSE")
		elif c.manual() and _seated < 90.0 and g > 0 and g < c.drivetrain.gears.size() and c.rpm() > c.drivetrain.redline * 0.88:
			add.call("gear_up", "SHIFT UP")
		var state := cars.lock(r.id, me)
		var lock := Lock.word(r.sec, me.keys.has(r.id), me.gear, float(state.get("jam", 0.0)), bool(state.get("app", false))) if me.spot == 0 else ["", ""]
		if lock[1] != "":
			add.call("", lock[1])
		if lock[0] != "" and me.way_t >= 1.0:
			list.append({"act": "use", "text": lock[0], "hold": true, "fill": me.wire, "at": Vector2.INF})
		var bike := Cars.Models.bike(r.model)
		var boat := Cars.Models.boat(r.model)
		if not c.drivetrain.running and not c.drivetrain.no_start and _seated > 2.0 and r.sec & Lock.COLD == 0:
			add.call("engine", "START THE ENGINE")
		var hook := cars.towing.seat_word(r)
		if hook == "HITCH" or hook != "" and Controls.held("wheel"):
			add.call("unhitch", hook)
		if weather.gloomy and c.light_mode == 0 and not (boat and Cars.Models.pedal(r.model)):
			add.call("lights", "HEADLIGHTS")
		if Controls.held("wheel"):         # everything this car has
			for a: Array in [["lights", "LIGHTS"], ["signal_left", "LEFT SIGNAL"], ["signal_right", "RIGHT SIGNAL"], ["hazards", "HAZARDS"], ["horn", "HORN"], ["engine", "ENGINE"], ["window", "WINDOW"], ["handbrake", "HANDBRAKE"], ["gps", "GPS"], ["radio", "RADIO"], ["view", "VIEW"], ["look_back", "LOOK BACK"]] + ([["plates", "PLATES"]] if me.gear & Theft.Gear.FLIPPER != 0 and Life.flips(r) else []) + ([["lean_back", "WEIGHT BACK"], ["lean_forward", "WEIGHT FORWARD"], ["hop", "HOP"]] if bike else []):
				if (bike or boat) and a[0] == "window" or boat and (a[0] in ["signal_left", "signal_right", "hazards", "handbrake"] or a[0] in ["lights", "horn"] and Cars.Models.pedal(r.model)) or a[0] == "radio" and not CarRadio.has(r.model) or a[0] == "hop" and not String(Cars.Models.row(r.model).kind) in Cars.Bike.HOPS or a[0] == "engine" and c.drivetrain.no_start:
					continue
				add.call(a[0], a[1] if not bike or a[0] != "handbrake" else "REAR BRAKE")
			if Cars.Models.row(r.model).shape.has("police"):
				add.call("siren", "LIGHTS AND SIREN")
			if not c.manual() and not bike and not boat:
				add.call("gear_up", "LEVER UP")
				add.call("gear_down", "LEVER DOWN")
			if life != null and not bike and not boat:
				add.call("stash", "GLOVEBOX")
			if Life.trouble(r) != "":
				add.call("say_1", "CALL ROADSIDE HELP, $60")
			add.call("enter", "GET OUT" if not bike else "GET OFF")
		elif _seated > 1.0 and _seated < 7.0:
			add.call("enter", "GET OUT" if not bike else "GET OFF")
			add.call("wheel", "MORE", true)
		if Life.trouble(r) != "" and not Controls.held("wheel"):
			add.call("wheel", {"fuel": "NOTHING IN THE TANK. HELP", "battery": "THE BATTERY IS DEAD. HELP", "flat": "A FLAT AND NO SPARE. HELP"}[Life.trouble(r)], true)
	elif controls.riding and _seated > 1.5 and _seated < 7.0 and not (cars.rows.has(me.ride) and Cars.fare(cars.rows[me.ride], me.spot)):
		list.append({"act": "enter", "text": "GET OUT", "hold": false, "at": Vector2.INF})
	if fares != null:
		_fare_prompts(list, me)
	for i in _starts.size():
		list.append({"act": "say_%d" % (i + 1 + int(races.racing())), "text": _starts[i][1], "hold": false, "at": Vector2.INF})
	_side_prompts(list, me)
	_fish_prompts(list)
	if _stand != null:
		_stand_prompts(list)
	for i in _answers.size():
		list.append({"act": "say_%d" % (i + 1), "text": _answers[i][2], "hold": false, "at": _over(int(_answers[i][3])) if not controls.riding else Vector2.INF})
	_holdup_prompts(list)
	var more: Array = vault.more() if vault != null else []
	if more.is_empty() and rounds != null:
		more = rounds.more()
	for i in more.size():
		list.append({"act": "say_%d" % (i + 1), "text": more[i][1], "hold": false, "at": Vector2.INF})
	prompts.tell(delta, list)
	if runs != null:
		var mark := Vector2.INF
		if not runs.job.is_empty():
			var g := JobHud.goal(runs.job)
			var p := world.from_world(g.x, g.y, g.z)
			if not cam.is_position_behind(p):
				mark = cam.unproject_position(p)
				mark = mark if get_viewport().get_visible_rect().grow(-20.0).has_point(mark) else Vector2.INF
		job_hud.tell(delta, me.at(), mark)
	car_hud.beside = hud.small.rect().end.x
	car_hud.tell(delta, r, fleet.first, weather.gloomy, weather.snow_line < me.at().y + 40.0)
	dash_sounds.tell(delta, r.id if r != null and r.car != null else 0, r.model if r != null else "", car_hud.dash.reads)
	fleet.cluster(r.id if r != null and fleet.first and not Cars.Models.bike(r.model) and not Cars.Models.pedal(r.model) else 0, car_hud)
	hud.cargo.tell(r.id if r != null else 0, r.model if r != null else "")


## The radio of the car we sit in, from any seat, and the ones that go by.
func _tell_radio(delta: float, me: Body) -> void:
	var r: Cars.Row = cars.rows.get(me.ride) if me.mode == Body.Mode.RIDE and me.way_t >= 1.0 else null
	var current := false
	if r != null and r.car != null and CarRadio.has(r.model):
		var drives := cars.mine() == r
		current = car_hud.dash.reads.on if drives else r.look[16] & Cars.F.RUNNING != 0
		var pressed := Controls.hit("radio")
		if pressed and life != null and current and not hud.big.visible and (drives or not me.arms.armed()):
			var to := CarRadio.after(r)
			r.life.r = to                  # ours at once, the host's word follows
			life.ask("radio%d" % to)
			hud.story.note("RADIO: %s" % CarRadio.stations()[to - 1].name if to > 0 else "RADIO OFF")
	var up := bridges != null and bridges.spans.any(func(s: Drawbridge.Span) -> bool: return s.shut())
	car_radio.interiors = interiors
	car_radio.update(delta, r, current, cars.near_, cam.global_position, {"weather": weather.kind, "heat": int(police.me.get("heat", 0)) if police != null else 0,
		"at": me.at(), "bridge": up, "graph": town.graph if town != null else null})


## The maps: M opens the big one. While it is open the mouse is the cross on it, and what we do with our hands waits.
func _tell_map(delta: float, me: Body) -> void:
	if Controls.hit("hud"):
		hud.next()
	var at := me.at()
	var quick := controls.riding and cars.mine() != null and not hud.big.visible and Controls.hit("gps")
	if quick:
		_quick(at)
	elif Controls.hit("map"):
		if hud.big.visible:
			hud.big.shut()
			if Controls.pad:           # MENU twice: the map, then the menu
				hud.pause.open()
		else:
			hud.big.open(Vector2(at.x, at.z))
	controls.mapping = hud.big.visible
	if phone != null:
		lookout.cab = phone.apps.curbline.cab
	lookout.firms = firms
	lookout.encounters = encounters
	if lookout.update(delta, me, _eye()):
		var line := PackedVector2Array()
		for p in lookout.way:
			line.append(Vector2(p.x, p.z))
		_way = line
		for s: Control in [hud.small.sheet.way, hud.big.sheet.way]:
			s.set(&"points", line)
			s.queue_redraw()
	hud.small.marks = lookout.marks
	hud.big.marks = lookout.marks
	var r: Cars.Row = cars.rows.get(me.ride) if me.mode == Body.Mode.RIDE else null
	_guide(r, me)
	if hud.small.visible:
		hud.small.tell(delta, Vector2(at.x, at.z), cam.global_rotation.y, r.vel.length() if r != null else -1.0)
	if hud.big.visible:
		hud.big.way_left = lookout.left
		hud.big.move(controls.cross * 1.0)
		controls.cross = Vector2.ZERO
		hud.big.closer(float(int(Controls.hit("last")) - int(Controls.hit("next"))) + (float(int(Controls.held("cover")) - int(Controls.held("wheel"))) * delta * 6.0 if Controls.pad else 0.0))
		if Controls.hit("fire"):
			var to := hud.big.snapped_to()
			var y := town.graph.nodes[0].pos.y as float if town != null else 0.0
			if town != null:
				var n := Streets.nearest(town.graph, Vector3(to.x, at.y, to.y))
				y = float((n.at as Vector3).y) if not n.is_empty() else y
			crew.put(Vector3(to.x, y, to.y))
		elif Controls.hit("aim"):
			crew.put(Vector3.INF)
		hud.big.tell(town.graph if town != null else null)


## The GPS of the car we sit in: what comes next on it, and its voice.
func _guide(r: Cars.Row, me: Body) -> void:
	var small := hud.small
	var gps := String((Face.rows().get(r.model, {}) as Dictionary).get("gps", "none")) if r != null else ""
	small.device = gps if gps != "none" else ""
	small.night = weather.gloomy
	small.left = lookout.left if lookout.way.size() > 1 else 0.0
	small.takes = lookout.guide.takes(lookout.left) if small.left > 0.0 else 0.0
	small.limit = lookout.limit if r != null and not Cars.Models.pedal(r.model) and not Cars.Models.boat(r.model) else 0.0
	small.next = lookout.guide.next(lookout.left) if r != null and small.left > 0.0 and bool(Settings.value("map/turns")) else {}
	small.needed = small.left > 0.0 or police != null and int(police.me.get("heat", 0)) > 0 or hud.big.visible
	if small.device == "" or small.left <= 0.0:
		return
	var ahead := -Basis(r.q).z if r.vel.length() < 1.5 else r.vel
	var line := lookout.guide.update(lookout.left, me.at(), ahead * Vector3(1, 0, 1), r.vel.length())
	if bool(Settings.value("map/turns")) and small.visible:
		gps_voice.say(line, small.device)


## The GPS button goes through the places everybody needs, and takes us there at once.
func _quick(at: Vector3) -> void:
	var list: Array = hud.small.Guide.table().quick
	var i := hud.small.picked if hud.small.picking() else -1
	for n in list.size():
		i = (i + 1) % list.size()
		var to := _quick_at(String(list[i][1]), at)
		if to == Vector3.INF and list[i][1] != "off":
			continue                   # not on this map
		hud.small.pick(i)
		crew.put(to)
		return


func _quick_at(what: String, at: Vector3) -> Vector3:
	match what:
		"home":
			return home.room.at if home != null and home.room != null else Vector3.INF
		"garage":
			return garage.place() if garage != null else Vector3.INF
		"gas":
			var r := cars.mine()
			var s: Dictionary = life.nearest("charge" if r != null and not (Cars.Models.row(r.model).get("electric", []) as Array).is_empty() else "dock" if r != null and Cars.Models.boat(r.model) else "gas", at) if life != null else {}
			return Vector3((float(s.x0) + float(s.x1)) * 0.5, at.y, (float(s.z0) + float(s.z1)) * 0.5) if not s.is_empty() else Vector3.INF
	return Vector3.INF


## The camera, world.
func _eye() -> Vector3:
	var w := world.to_world(cam.position)
	return Vector3(w[0], w[1], w[2])


func _tell_where(_delta: float) -> void:
	var me := players.mine()
	var p := me.at()
	var vel: Vector3 = (cars.rows[me.ride] as Cars.Row).vel if me.mode == Body.Mode.RIDE and cars.rows.has(me.ride) else me.velocity
	Streamer.set_viewer(Net.my_peer(), p.x, p.z, vel.x, vel.z)
	Net.set_view(p.x, p.y, p.z)


func _input(e: InputEvent) -> void:
	Controls.notice(e)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.is_pressed() and not e.is_echo() and (e as InputEventKey).keycode in Tools.KEYS:
		_tools().press((e as InputEventKey).keycode)
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		controls.mouse((e as InputEventMouseMotion).relative, minf(cam.fov / cam.fov_, 1.0) * _finer())
	elif e.is_action_pressed(&"ui_cancel"):
		if hud.big.visible:
			hud.big.shut()
		elif e is InputEventJoypadButton:      # B is for crouching
			pass
		else:
			hud.pause.open()
			get_viewport().set_input_as_handled()


## How much slower the look turns behind a glass that magnifies.
func _finer() -> float:
	var own := people.own()
	return 1.0 if own == null or own.rig == null or not own.rig.scope() else lerpf(1.0, 1.25 / pow(own.rig.times() + 0.25, 0.8), players.mine().arms.ads)
