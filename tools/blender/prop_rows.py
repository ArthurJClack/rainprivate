"""Writes the rows of data/props.json for the props in NEW that have none yet: how big from its model, the rest from here.

    python tools/blender/prop_rows.py
"""
import json
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
CLOTH, WOOD, METAL, STONE = "drywall", "wood", "sheet_metal", "concrete"      # rows of data/materials.json
# id: name, kg, made of, kJ that tear it off, J that break it, blocks people, color, how much of its box one bumps into, more
NEW = {
    "tent": ("TENT", 9, CLOTH, 0.4, 900, True, (.04, .16, .24), .85, {"pieces": 12, "floats": 1.4}),
    "tent__lean": ("LEAN-TO", 14, CLOTH, 0.4, 900, True, (.03, .09, .3), .8, {"pieces": 12, "floats": 1.4}),
    "tent__down": ("TENT", 9, CLOTH, 0, 0, False, (.04, .18, .07), .7, {"floats": 1.4}),
    "sleeping_bag": ("SLEEPING BAG", 3, CLOTH, 0, 0, False, (.04, .07, .14), .9, {"floats": 1.4}),
    "sleeping_bag__rolled": ("SLEEPING BAG", 2, CLOTH, 0, 0, False, (.14, .04, .02), .95, {"floats": 1.6, "carry": True}),
    "mattress": ("MATTRESS", 22, CLOTH, 0, 0, False, (.45, .42, .36), .97, {"floats": 1.3}),
    "mattress__leaning": ("MATTRESS", 22, CLOTH, 0, 0, True, (.5, .46, .4), .95, {"floats": 1.3}),
    "mattress__folded": ("MATTRESS", 22, CLOTH, 0, 0, True, (.45, .42, .36), .92, {"floats": 1.3}),
    "tires": ("TIRE", 9, CLOTH, 0, 0, False, (.012, .012, .012), .93, {"floats": 0.8, "carry": True}),
    "tires__stack": ("TIRES", 44, CLOTH, 0, 0, True, (.012, .012, .012), .93, {"floats": 0.8}),
    "tires__burnt": ("BURNT TIRES", 26, CLOTH, 0, 0, False, (.01, .009, .009), .7, {}),
    "shopping_cart": ("SHOPPING CART", 24, METAL, 0, 0, True, (.3, .31, .32), .95, {}),
    "shopping_cart__tipped": ("SHOPPING CART", 24, METAL, 0, 0, True, (.3, .31, .32), .92, {}),
    "cardboard": ("CARDBOARD", 4, CLOTH, 0, 0, False, (.4, .27, .13), .85, {"floats": 2.4, "carry": True}),
    "cardboard__home": ("CARDBOARD", 7, CLOTH, 0, 200, True, (.4, .27, .13), .95, {"floats": 2.4, "pieces": 8}),
    "rubble": ("RUBBLE", 260, STONE, 0, 0, False, (.3, .24, .2), .6, {}),
    "scrap": ("SCRAP", 70, METAL, 0, 0, False, (.18, .08, .04), .7, {}),
    "scrap__washer": ("WASHING MACHINE", 62, METAL, 0, 0, True, (.6, .6, .56), .9, {}),
    "scrap__bike": ("BIKE FRAME", 9, METAL, 0, 0, False, (.03, .16, .09), .85, {"carry": True}),
    "scrap__radiator": ("RADIATOR", 74, METAL, 0, 0, True, (.45, .43, .36), .95, {}),
    "burnt_car": ("BURNT CAR", 720, METAL, 0, 0, True, (.12, .05, .025), .84, {}),
    "burnt_car__van": ("BURNT VAN", 1100, METAL, 0, 0, True, (.12, .05, .025), .84, {}),
    "car_part__bumper": ("BUMPER", 11, METAL, 0, 0, False, (.5, .5, .5), .95, {"carry": True}),
    "car_part__wheel": ("WHEEL", 19, METAL, 0, 0, False, (.02, .02, .02), .93, {"carry": True}),
    "car_part__hubcap": ("HUBCAP", 1.2, METAL, 0, 0, False, (.6, .6, .6), .9, {"carry": True}),
    "car_part__hood": ("HOOD", 17, METAL, 0, 0, False, (.18, .03, .02), .95, {"carry": True}),
    "car_part__muffler": ("MUFFLER", 8, METAL, 0, 0, False, (.18, .07, .03), .9, {"carry": True}),
    "car_part__battery": ("CAR BATTERY", 16, METAL, 0, 0, False, (.02, .02, .02), .98, {"carry": True}),
    "suitcase": ("SUITCASE", 6, CLOTH, 0, 0, False, (.03, .1, .13), .95, {"floats": 1.6, "carry": True}),
    "suitcase__open": ("SUITCASE", 5, CLOTH, 0, 0, False, (.19, .08, .03), .9, {"floats": 1.4, "carry": True}),
    "memorial": ("MEMORIAL", 8, WOOD, 0, 0, False, (.6, .52, .4), .8, {}),
    "memorial__bike": ("GHOST BIKE", 14, METAL, 1, 0, True, (.8, .8, .78), .9, {}),
    "payphone": ("PAYPHONE", 95, METAL, 14, 0, True, (.03, .04, .035), .9, {"spill": 14, "coins": True}),
    "vending_machine": ("VENDING MACHINE", 290, METAL, 0, 0, True, (.04, .09, .25), .97, {"spill": 12, "coins": True}),
    "sandwich_board": ("SANDWICH BOARD", 9, WOOD, 0, 700, False, (.16, .07, .03), .95, {"carry": True, "pieces": 8, "floats": 1.6}),
    "jersey_barrier": ("BARRIER", 1500, STONE, 0, 0, True, (.4, .39, .36), .92, {}),
    "bollard": ("BOLLARD", 60, METAL, 55, 0, True, (.5, .3, .02), .95, {}),
    "bike_rack": ("BIKE RACK", 28, METAL, 9, 0, True, (.35, .36, .37), .97, {}),
    "bike_rack__wave": ("BIKE RACK", 46, METAL, 12, 0, True, (.03, .14, .19), .97, {}),
    "portable_toilet": ("PORTABLE TOILET", 88, CLOTH, 0, 0, True, (.03, .14, .3), .93, {"floats": 1.4}),
    "portable_toilet__tipped": ("PORTABLE TOILET", 88, CLOTH, 0, 0, True, (.04, .19, .1), .9, {"floats": 1.4}),
    "crab_pot": ("CRAB POT", 24, METAL, 0, 0, False, (.05, .055, .05), .9, {}),
    "crab_pot__stack": ("CRAB POTS", 120, METAL, 0, 0, True, (.05, .055, .05), .9, {}),
    "buoy": ("BUOY", 30, CLOTH, 0, 0, True, (.6, .12, .03), .8, {"floats": 2.6}),
    "anchor": ("ANCHOR", 130, METAL, 0, 0, False, (.16, .07, .04), .7, {}),
    "cleat": ("CLEAT", 90, METAL, 60, 0, False, (.03, .03, .035), .8, {}),
    "rope_coil": ("COIL OF ROPE", 18, CLOTH, 0, 0, False, (.4, .33, .22), .7, {"floats": 1.2}),
    "net_pile": ("NETS", 160, CLOTH, 0, 0, True, (.02, .1, .07), .7, {}),
    "fish_tote": ("FISH TOTE", 190, CLOTH, 0, 0, True, (.2, .28, .36), .98, {"floats": 1.2}),
    "cable_spool": ("CABLE SPOOL", 95, WOOD, 0, 0, True, (.3, .22, .13), .92, {}),
    "pipe_stack": ("PIPES", 1400, METAL, 0, 0, True, (.3, .2, .15), .93, {}),
    "lumber_stack": ("LUMBER", 900, WOOD, 0, 0, True, (.35, .24, .13), .97, {}),
    "cement_mixer": ("CEMENT MIXER", 85, METAL, 0, 0, True, (.5, .2, .02), .85, {}),
    "wheelbarrow": ("WHEELBARROW", 17, METAL, 0, 0, False, (.03, .14, .07), .85, {}),
    "ladder": ("LADDER", 12, METAL, 0, 0, False, (.4, .3, .2), .9, {}),
    "gas_cylinder": ("GAS CYLINDER", 62, METAL, 0, 0, True, (.1, .15, .07), .92, {}),
    "generator": ("GENERATOR", 78, METAL, 0, 0, True, (.3, .1, .03), .95, {}),
    "hand_truck": ("HAND TRUCK", 11, METAL, 0, 0, False, (.3, .03, .02), .8, {"carry": True}),
    "pallet_jack": ("PALLET JACK", 74, METAL, 0, 0, True, (.5, .3, .02), .8, {}),
    "gas_pump": ("GAS PUMP", 210, METAL, 34, 0, True, (.5, .48, .42), .85, {}),
    "atm": ("CASH MACHINE", 240, METAL, 26, 0, True, (.35, .37, .38), .93, {}),
    "ev_charger": ("CHARGER", 150, METAL, 24, 0, True, (.6, .6, .57), .85, {}),
    "picnic_table": ("PICNIC TABLE", 88, WOOD, 0, 9000, True, (.27, .17, .08), .95, {"pieces": 14, "floats": 1.6}),
    "basketball_hoop": ("HOOP", 130, METAL, 30, 0, True, (.6, .6, .58), 1, {}),
    "playground__slide": ("SLIDE", 260, METAL, 40, 0, True, (.03, .09, .3), 1, {}),
    "playground__swing": ("SWINGS", 170, METAL, 36, 0, True, (.03, .09, .3), 1, {}),
    "playground__orca": ("SPRING ORCA", 45, METAL, 16, 0, True, (.02, .02, .025), .8, {}),
    "drinking_fountain": ("DRINKING FOUNTAIN", 110, METAL, 16, 0, True, (.03, .04, .035), .9, {}),
    "statue": ("STATUE", 3200, STONE, 160, 0, True, (.3, .3, .27), .9, {}),
    "road_sign": ("SIGN", 12, METAL, 4, 0, False, (.4, .42, .43), 1, {}),
    "parking_block": ("PARKING BLOCK", 80, STONE, 0, 0, False, (.4, .39, .36), .97, {}),
    "guardrail": ("GUARDRAIL", 160, METAL, 48, 0, True, (.35, .37, .38), 1, {}),
    "utility_pole": ("UTILITY POLE", 520, WOOD, 90, 0, True, (.16, .11, .07), 1, {}),
    "standpipe": ("STANDPIPE", 34, METAL, 22, 0, True, (.35, .02, .015), .9, {}),
    "ac_unit": ("AIR CONDITIONER", 60, METAL, 4, 0, True, (.5, .5, .47), .8, {}),
    "satellite_dish": ("DISH", 9, METAL, 1, 0, False, (.5, .5, .48), .85, {}),
    "vent": ("VENT", 22, METAL, 5, 0, True, (.35, .37, .38), .9, {}),
    "water_tank": ("WATER TANK", 5200, WOOD, 200, 0, True, (.18, .11, .06), .95, {}),
    "flagpole": ("FLAGPOLE", 90, METAL, 30, 0, True, (.5, .52, .53), 1, {}),
    "utility_box": ("SWITCH CABINET", 190, METAL, 30, 0, True, (.09, .13, .09), .95, {}),
    "shipping_container": ("CONTAINER", 2300, METAL, 0, 0, True, (.24, .03, .015), 1, {}),
    "shipping_container__open": ("CONTAINER", 2300, METAL, 0, 0, True, (.15, .14, .12), 1, {}),
    "oil_drum": ("DRUM", 180, METAL, 0, 0, True, (.02, .08, .2), .95, {}),
    "oil_drum__tipped": ("DRUM", 60, METAL, 0, 0, True, (.2, .03, .01), .9, {}),
    "light_tower": ("LIGHT TOWER", 820, METAL, 0, 0, True, (.7, .4, .02), .3, {}),
    "planter": ("PLANTER", 210, STONE, 0, 0, True, (.4, .39, .36), .8, {}),
    "planter__barrel": ("PLANTER", 70, WOOD, 0, 0, True, (.1, .05, .02), .8, {}),
    "planter__box": ("PLANTER", 85, WOOD, 0, 0, True, (.2, .09, .03), .85, {}),
    "yard_gate": ("GATE", 95, METAL, 12, 0, True, (.35, .37, .38), 1, {}),
    "conveyor": ("CONVEYOR", 160, METAL, 0, 0, True, (.03, .14, .06), .95, {}),
    "pallet_goods": ("PALLET", 380, WOOD, 0, 0, True, (.4, .27, .13), .97, {}),
    "propane_cage": ("PROPANE", 190, METAL, 0, 0, True, (.6, .6, .55), .97, {}),
    "roof_antenna": ("ANTENNA", 24, METAL, 5, 0, False, (.35, .37, .38), .5, {}),
    "clothesline": ("CLOTHESLINE", 22, METAL, 3, 0, False, (.35, .37, .38), 1, {}),
    "dog_house": ("DOGHOUSE", 24, WOOD, 0, 2600, True, (.19, .03, .015), .9, {"pieces": 12, "floats": 1.5}),
    "patio_set": ("PATIO SET", 60, WOOD, 0, 0, True, (.25, .11, .04), .4, {}),
    "patio_set__plastic": ("PATIO SET", 22, CLOTH, 0, 0, True, (.75, .74, .7), .4, {"floats": 1.4}),
    "fuel_tank": ("FUEL TANK", 420, METAL, 0, 0, True, (.45, .03, .02), .85, {}),
    "ground_cover": ("MANHOLE", 60, METAL, 0, 0, False, (.05, .045, .04), 1, {}),
    "ground_cover__drain": ("DRAIN", 40, METAL, 0, 0, False, (.05, .045, .04), 1, {}),
    "ground_cover__tree": ("TREE GRATE", 80, METAL, 0, 0, False, (.05, .045, .04), 1, {}),
    "road_barrier": ("BARRICADE", 14, WOOD, 0, 700, True, (.75, .3, .1), .9, {"pieces": 8, "floats": 1.4}),
    "road_barrier__crowd": ("BARRIER", 18, METAL, 0, 0, True, (.35, .37, .38), .9, {}),
    "road_barrier__water": ("BARRIER", 320, CLOTH, 0, 0, True, (.75, .12, .01), .8, {}),
    "road_barrier__drum": ("ROAD DRUM", 14, CLOTH, 0, 0, True, (.75, .12, .01), .8, {"floats": 1.6}),
    "wall_box": ("GAS METER", 16, METAL, 9, 0, False, (.25, .29, .3), .9, {}),
    "wall_box__electric": ("METER", 22, METAL, 9, 0, False, (.25, .29, .3), .9, {}),
    "wall_box__alarm": ("FIRE BELL", 6, METAL, 5, 0, False, (.5, .03, .02), .9, {}),
    "wall_box__hose": ("FIRE HOSE", 34, METAL, 9, 0, False, (.5, .03, .02), .95, {}),
    "fire_escape": ("FIRE ESCAPE", 420, METAL, 0, 0, False, (.03, .04, .04), 1, {}),
    "wall_ladder": ("LADDER", 70, METAL, 0, 0, False, (.25, .29, .3), 1, {}),
    "string_lights": ("LIGHTS", 3, METAL, 1, 0, False, (.02, .02, .02), 1, {}),
    "string_lights__neon": ("NEON SIGN", 4, METAL, 2, 0, False, (.02, .02, .02), 1, {}),
    "newsstand": ("NEWSSTAND", 380, WOOD, 0, 0, True, (.015, .07, .035), .95, {}),
    "fence": ("CHAIN LINK FENCE", 55, METAL, 30, 0, True, (.35, .37, .38), 0.95, {}),
    "fence__barbed": ("CHAIN LINK FENCE", 55, METAL, 30, 0, True, (.35, .37, .38), 0.95, {}),
    "fence__torn": ("CHAIN LINK FENCE", 55, METAL, 30, 0, True, (.35, .37, .38), 0.95, {}),
    "fence__gate": ("GATE", 60, METAL, 30, 0, True, (.35, .37, .38), 0.95, {}),
    "fence__cedar": ("FENCE", 70, WOOD, 12, 4000, True, (.3, .14, .06), 0.95, {"pieces": 14, "floats": 1.7}),
    "fence__picket": ("PICKET FENCE", 24, WOOD, 4, 1500, True, (.75, .73, .68), 0.95, {"pieces": 14, "floats": 1.7}),
    "fence__iron": ("IRON FENCE", 85, METAL, 40, 0, True, (.02, .035, .03), 0.95, {}),
    "fence__corrugated": ("SHEET FENCE", 65, METAL, 18, 0, True, (.35, .37, .38), 0.95, {}),
    "awning": ("AWNING", 28, CLOTH, 6, 0, False, (.2, .02, .015), 0.95, {}),
    "awning__torn": ("AWNING", 28, CLOTH, 6, 0, False, (.03, .07, .15), 0.95, {}),
    "awning__metal": ("AWNING", 60, METAL, 18, 0, False, (.05, .1, .065), 0.95, {}),
    "scaffold": ("SCAFFOLD", 310, METAL, 0, 0, True, (.35, .37, .38), 0.95, {}),
    "scaffold__net": ("SCAFFOLD", 310, METAL, 0, 0, True, (.35, .37, .38), 0.95, {}),
    "scaffold__stair": ("SCAFFOLD", 310, METAL, 0, 0, True, (.35, .37, .38), 0.95, {}),
    "skylight": ("SKYLIGHT", 45, METAL, 25, 0, True, (.35, .37, .38), 0.95, {}),
    "skylight__sawtooth": ("SKYLIGHT", 420, METAL, 120, 0, True, (.35, .37, .38), 0.95, {}),
    "stairs": ("STEPS", 1900, STONE, 0, 0, True, (.38, .37, .34), 0.95, {}),
    "stairs__wood": ("STEPS", 95, WOOD, 30, 0, True, (.24, .22, .19), 0.95, {}),
    "stairs__steel": ("STEPS", 140, METAL, 40, 0, True, (.35, .37, .38), 0.95, {}),
    "handrail": ("HANDRAIL", 32, METAL, 28, 0, True, (.35, .37, .38), 0.95, {}),
    "handrail__iron": ("HANDRAIL", 60, METAL, 30, 0, True, (.02, .035, .03), 0.95, {}),
    "transformer_pad": ("TRANSFORMER", 900, METAL, 0, 0, True, (.05, .1, .065), 0.95, {}),
    "air_machine": ("AIR MACHINE", 95, METAL, 20, 0, True, (.48, .03, .02), 0.95, {}),
    "ice_chest": ("ICE CHEST", 160, METAL, 0, 0, True, (.75, .73, .68), 0.95, {}),
    "wayfinding": ("SIGNPOST", 70, METAL, 18, 0, True, (.02, .035, .03), 0.95, {}),
    "wayfinding__map": ("MAP", 95, METAL, 22, 0, True, (.02, .035, .03), 0.95, {}),
    "wayfinding__trail": ("TRAIL BOARD", 130, WOOD, 20, 0, True, (.24, .22, .19), 0.95, {}),
    "dock_piece": ("DOCK", 620, WOOD, 0, 0, True, (.24, .22, .19), 1.0, {"floats": 2.2}),
    "dock_piece__gangway": ("GANGWAY", 210, METAL, 60, 0, True, (.35, .37, .38), 0.95, {}),
    "dock_piece__piling": ("PILING", 420, WOOD, 400, 0, True, (.24, .22, .19), 0.95, {}),
    "dock_piece__ladder": ("LADDER", 18, METAL, 8, 0, False, (.35, .37, .38), 0.95, {}),
    "dock_piece__fender": ("FENDER", 3, CLOTH, 0, 0, False, (.75, .73, .68), 0.95, {"floats": 4.0, "carry": True}),
    "chemical_drum": ("DRUM", 190, METAL, 0, 0, True, (.01, .08, .25), 0.95, {}),
    "chemical_drum__leaking": ("DRUM", 60, METAL, 0, 0, True, (.04, .1, .07), 0.5, {}),
    "hammock": ("HAMMOCK", 19, CLOTH, 0, 0, True, (.38, .05, .025), 0.95, {}),
    "crosswalk_button": ("CROSSWALK BUTTON", 28, METAL, 14, 0, True, (.35, .37, .38), .95, {}),
    "tree_guard": ("TREE GUARD", 22, METAL, 9, 0, True, (.02, .035, .03), .95, {}),
    "tree_guard__stakes": ("TREE STAKES", 9, WOOD, 3, 900, True, (.24, .22, .19), .95, {"pieces": 10, "floats": 1.7}),
    "camera_pole": ("CAMERA POLE", 140, METAL, 70, 0, True, (.35, .37, .38), .95, {}),
    "siren_pole": ("SIREN", 520, WOOD, 400, 0, True, (.24, .22, .19), .95, {}),
    "roof_hatch": ("ROOF HATCH", 60, METAL, 60, 0, True, (.35, .37, .38), 1.0, {}),
    "roof_hatch__open": ("ROOF HATCH", 60, METAL, 60, 0, True, (.35, .37, .38), 1.0, {}),
    "pigeon_spikes": ("PIGEON SPIKES", 1, METAL, 0, 0, False, (.35, .37, .38), .95, {}),
    "birdhouse": ("BIRDHOUSE", 7, WOOD, 2, 700, True, (.32, .04, .025), .95, {"pieces": 10, "floats": 1.7}),
    "birdhouse__feeder": ("BIRD FEEDER", 7, WOOD, 2, 700, True, (.3, .14, .06), .95, {"pieces": 10, "floats": 1.7}),
    "birdhouse__osprey": ("OSPREY NEST", 460, WOOD, 400, 0, True, (.24, .22, .19), .95, {}),
    "billboard": ("BILLBOARD", 2600, METAL, 0, 0, True, (.03, .09, .06), 1.0, {}),
    "billboard__peeled": ("BILLBOARD", 2600, METAL, 0, 0, True, (.03, .09, .06), 1.0, {}),
    "billboard__small": ("SIGN BOARD", 75, WOOD, 12, 4000, True, (.3, .14, .06), 1.0, {"pieces": 10, "floats": 1.7}),
    "roof_sign": ("ROOF SIGN", 900, METAL, 0, 0, True, (.48, .03, .02), 1.0, {}),
    "roof_sign__dark": ("ROOF SIGN", 900, METAL, 0, 0, True, (.3, .1, .05), 1.0, {}),
    "barber_pole": ("BARBER POLE", 9, METAL, 3, 0, False, (.75, .73, .68), .95, {}),
    "banner": ("BANNER", 8, CLOTH, 0, 0, False, (.014, .08, .19), .95, {}),
    "banner__pole": ("BANNER", 4, CLOTH, 0, 0, False, (.014, .1, .11), .95, {}),
    "cart_corral": ("CART RETURN", 90, METAL, 30, 0, True, (.35, .37, .38), 1.0, {}),
}
# What one bumps into, where lines, puddles or flowers make the model bigger than the thing.
BOX = {
    "crosswalk_button": [[0.12, 1.4, 0.14], [0, 0.7, 0.03]],
    "tree_guard__stakes": [[0.9, 1.7, 0.08], [0, 0.85, 0]],
    "camera_pole": [[0.2, 5.2, 0.24], [0, 2.6, 0.05]],
    "siren_pole": [[0.3, 7.0, 0.3], [0, 3.5, 0]],
    "birdhouse": [[0.12, 1.9, 0.12], [0, 0.95, 0]],
    "birdhouse__feeder": [[0.12, 1.9, 0.12], [0, 0.95, 0]],
    "birdhouse__osprey": [[0.28, 6.4, 0.28], [0, 3.2, 0]],
    "billboard": [[6.1, 3.3, 0.4], [0, 4.85, -0.15]],
    "billboard__peeled": [[6.1, 3.3, 0.4], [0, 4.85, -0.15]],
    "billboard__small": [[2.5, 2.6, 0.16], [0, 1.3, -0.04]],
    "roof_sign": [[5.4, 2.3, 0.3], [0, 1.15, -0.05]],
    "roof_sign__dark": [[6.6, 2.3, 0.3], [0, 1.15, -0.05]],
    "banner": [[7.0, 0.95, 0.24], [0, 5.6, 0]],
    "cart_corral": [[1.65, 0.95, 0.1], [0, 0.48, -1.5]],
    "wayfinding": [[0.24, 2.8, 0.24], [0, 1.4, 0]],
    "awning": [[3.0, 0.75, 1.15], [0, 2.72, 0.58]],
    "awning__torn": [[3.0, 0.75, 1.15], [0, 2.72, 0.58]],
    "awning__metal": [[3.0, 0.75, 1.15], [0, 2.8, 0.58]],
    "stairs__wood": [[1.2, 0.9, 1.7], [0, 0.45, 0.87]],
    "stairs__steel": [[1.15, 0.9, 1.7], [0, 0.45, 0.87]],
    "stairs": [[1.4, 0.9, 1.75], [0, 0.45, 0.87]],
    "dock_piece": [[3.0, 0.5, 2.3], [0, 0.25, 0]],
    "chemical_drum__leaking": [[0.9, 0.58, 0.58], [0, 0.29, 0]],
    "hammock": [[2.4, 0.7, 0.9], [0, 0.4, 0]],
    "tent": [[2.0, 1.0, 1.7], [0, 0.5, 0]],
    "tent__lean": [[2.3, 1.3, 0.12], [0, 0.65, -0.05]],
    "tires__burnt": [[1.0, 0.3, 0.8], [-0.2, 0.15, -0.1]],
    "memorial": [[0.62, 0.78, 0.08], [0, 0.39, 0.26]],
    "memorial__bike": [[1.66, 0.95, 0.2], [0, 0.475, 0]],
    "portable_toilet__tipped": [[1.12, 1.12, 2.28], [0, 0.56, 0.2]],
    "basketball_hoop": [[0.14, 3.0, 0.14], [0, 1.5, 1.0]],
    "playground__slide": [[0.72, 2.3, 0.9], [0, 1.15, 1.15]],
    "playground__swing": [[3.3, 0.12, 0.12], [0, 2.3, 0]],
    "drinking_fountain": [[0.36, 0.9, 0.36], [0, 0.45, 0]],
    "road_sign": [[0.1, 2.6, 0.08], [0, 1.3, 0.02]],
    "guardrail": [[4.0, 0.72, 0.16], [0, 0.36, -0.02]],
    "utility_pole": [[0.3, 10.2, 0.3], [0, 5.1, 0]],
    "flagpole": [[0.16, 7.6, 0.16], [0, 3.8, 0]],
    "statue": [[1.3, 1.1, 1.3], [0, 0.55, 0]],
    "cleat": [[0.42, 0.62, 0.42], [0, 0.31, 0]],
    "rope_coil": [[0.6, 0.11, 0.6], [0, 0.055, 0]],
    "utility_box": [[1.0, 1.34, 0.52], [0, 0.67, 0]],
}


def main():
    path = os.path.join(ROOT, "data", "props.json")
    with open(path, encoding="utf-8", newline="") as f:
        text = f.read()
    have = json.loads(text)
    with open(os.path.join(ROOT, "data", "models.json"), encoding="utf-8") as f:
        models = json.load(f)["props"]
    rows = []
    for key, (name, kg, of, hold, brk, stops, color, solid, more) in NEW.items():
        if key in have:
            continue
        lo, hi = models[key][0][1], models[key][0][2]
        size = [round((hi[i] - lo[i]) * (solid if i != 1 else 1), 3) for i in range(3)]
        size[1] = round(max(hi[1], .04), 3)
        mid = [round((hi[0] + lo[0]) / 2, 3), round(size[1] / 2, 3), round((hi[2] + lo[2]) / 2, 3)]
        row = {"name": name, "mass": kg, "of": of, "hold": hold, "break": brk, "stops": stops, "reach": min(int(90 + 60 * max(size)), 260), **more}
        if "pieces" in more or brk:
            row["bits"] = list(color)
        row["parts"] = [["paint", size, mid, list(color)]]
        row["box"] = [size, mid]
        if key in BOX:
            row["box"] = BOX[key]
        rows.append('\t"%s": %s' % (key, json.dumps(row)))
    if not rows:
        return
    end = text.rstrip().rstrip("}").rstrip()
    nl = "\r\n" if "\r\n" in text else "\n"
    with open(path, "w", encoding="utf-8", newline="") as f:
        f.write(end + "," + nl + ("," + nl).join(rows) + nl + "}" + nl)
    json.load(open(path, encoding="utf-8"))
    print(len(rows), "rows")


if __name__ == "__main__":
    main()
