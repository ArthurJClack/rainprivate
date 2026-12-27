"""Draws everything with words on it that a model can wear: book covers, records, labels, papers, posters, road signs, screens.
Every title, name and brand is made up. Layers of the `prints` set (2048 px each): assets/materials/p_<sheet>_c.png, and
tools/blender/prints.json says where each print lies: name -> [layer, u0, v0, u1, v1, px per side].

    python tools/textures/prints.py               all sheets
    python tools/textures/prints.py books goods   just these

Moving a print means building the models that wear it again (tools/blender/build.py), so add at the end of a sheet.
Windows' own fonts are drawn into the pictures; the fonts themselves are not in the repository.
"""
import json
import os
import random
import sys

import numpy as np
from PIL import Image

from art import MOTIFS, Art, light, mix, on

SIZE = 2048
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "materials")
TABLE = os.path.join(ROOT, "tools", "blender", "prints.json")
SHEETS = ["books", "books2", "goods", "papers", "signs", "screens", "letters", "art", "rugs"]      # layer numbers: only append; the last two come out of paintings.py and rugs.py

# back, main, second, accent
PAL = {
    "dusk": ["2b2f4a", "15182b", "6d5a7d", "f2b46b"], "fog": ["c9d0cd", "4e6266", "8fa3a3", "e9e4d0"], "moss": ["dfd8bc", "2f4a36", "7d9163", "d98d3a"],
    "red": ["b3261e", "1c1413", "e8d8bd", "f0b429"], "ink": ["f1ead9", "1b1d22", "8e2f2a", "c9a04a"], "sea": ["b8d2d2", "123b50", "3f7a88", "f3e6bd"],
    "night": ["0f1626", "05070d", "24405e", "f4d777"], "peach": ["f3c9a5", "a63c3a", "2a4858", "fbf0dc"], "acid": ["f3e600", "161616", "e6398b", "ffffff"],
    "forest": ["14261d", "0a130e", "3d5a40", "d8c27a"], "sand": ["e6d3ad", "7b4a2a", "b9824f", "2f5d62"], "ice": ["e9f1f4", "2d5873", "9ec3d6", "d6453d"],
    "plum": ["3a1f3d", "190c1b", "8d4f7e", "f1c1d0"], "teal": ["0e5a5a", "062b2d", "4fb0a5", "f7e3b1"], "rust": ["d9572b", "2a1712", "f2c38a", "fff3dc"],
    "paper": ["f5f1e6", "2b2b2b", "a8a294", "c23b22"], "blue": ["1f4e9a", "0c1f42", "79a7e0", "f8d448"], "pink": ["f6a5b8", "7a2348", "fde4e4", "2c6e72"]}

# title, author, picture, palette, layout, title font, author font
BOOKS = [
    ("The Tide Clerk", "Marit Osgood", "sea", "sea", "band", "bookb", "book"), ("Salt Ledger", "D. W. Pruitt", "boat", "dusk", "low", "serifb", "serif"),
    ("Nine Days of Fog", "Ellery Voss", "mountains", "fog", "top", "thin", "thin"), ("A Quiet Harbor for Bad Men", "Ray Dutchin", "face", "red", "big", "impact", "narrow"),
    ("The Ferry Always Knows", "Inez Calloway", "lighthouse", "peach", "band", "fancy", "book"), ("Dead Reckoning at Kelp Street", "Ray Dutchin", "rainy", "night", "big", "impact", "narrow"),
    ("Cold Water, Warm Money", "Ray Dutchin", "skyline", "rust", "big", "impact", "narrow"), ("Moss", "Tamsin Yarrow", "leaves", "moss", "center", "thin", "thin"),
    ("How to Leave an Island", "Pia Lindqvist", "waves", "teal", "low", "sans", "sans"), ("The Lamp Room", "Odell Marsh", "lighthouse", "night", "band", "romanb", "roman"),
    ("Forty Kinds of Rain", "Pia Lindqvist", "rainy", "ice", "top", "sans", "sans"), ("My Brother the Heron", "June Tollefson", "crow", "sand", "band", "serifb", "serifi"),
    ("Widow's Tow", "Carla Benz-Ochoa", "road", "dusk", "big", "ultra", "semi"), ("The Second Key", "H. H. Farrow", "key", "plum", "band", "bookb", "book"),
    ("Every Door on Alder Hill", "H. H. Farrow", "key", "ink", "low", "bookb", "book"), ("The Man Who Sold Fog", "H. H. Farrow", "face", "fog", "band", "bookb", "book"),
    ("Orchard of Teeth", "Bram Ketterly", "eye", "red", "center", "type", "type"), ("It Came Up the Drain", "Bram Ketterly", "waves", "acid", "big", "impact", "type"),
    ("The Thing in Boathouse Six", "Bram Ketterly", "boat", "night", "big", "impact", "type"), ("Under the Under-Dock", "Bram Ketterly", "eye", "forest", "big", "impact", "type"),
    ("Starlings of Vell", "Ansa Roake", "star", "blue", "band", "romanb", "roman"), ("The Copper Moon Treaty", "Ansa Roake", "mountains", "rust", "band", "romanb", "roman"),
    ("Engines of the Ninth Sea", "Ansa Roake", "waves", "teal", "band", "romanb", "roman"), ("Low Orbit Laundromat", "Teo Brandvold", "star", "acid", "big", "ultra", "semi"),
    ("Robots Who Miss the Rain", "Teo Brandvold", "rainy", "pink", "center", "round", "round"), ("Kiss Me at Mile Marker 9", "Delphine Hart", "road", "pink", "low", "script", "serif"),
    ("The Lumberjack's Secret Spreadsheet", "Delphine Hart", "mountains", "peach", "low", "script", "serif"), ("Snowed In with the Sheriff", "Delphine Hart", "mountains", "ice", "low", "script", "serif"),
    ("Her Captain, His Crab Boat", "Delphine Hart", "boat", "peach", "low", "script", "serif"), ("Letters to a Stolen Car", "Omar Nakata", "road", "sand", "top", "type", "type"),
    ("Small Engine Prayers", "Omar Nakata", "shapes", "paper", "center", "type", "type"), ("What the Gulls Took", "June Tollefson", "crow", "ice", "band", "serifb", "serifi"),
    ("Cascara: A Drowned History", "Dr. Lena Abernathy", "sea", "ink", "scholar", "romanb", "roman"), ("The Great Halloway Fire", "Dr. Lena Abernathy", "skyline", "rust", "scholar", "romanb", "roman"),
    ("Timber Kings and Paper Queens", "Dr. Lena Abernathy", "mountains", "moss", "scholar", "romanb", "roman"), ("Rum Row: Smugglers of the Strait", "Walt Greylag", "boat", "forest", "scholar", "slab", "slab"),
    ("Bridges That Fell", "Walt Greylag", "grid", "paper", "scholar", "slab", "slab"), ("Atlas of Lost Ferries", "Walt Greylag", "anchor", "sea", "scholar", "slab", "slab"),
    ("Knots You Will Regret", "Cap. Sully Moran", "anchor", "sand", "manual", "black", "bold"), ("Outboard Repair for the Angry", "Cap. Sully Moran", "boat", "blue", "manual", "black", "bold"),
    ("Tides & Tables 1986", "State of Cascara", "waves", "blue", "manual", "bold", "bold"), ("Fix It Yourself: Plumbing", "Handy Press", "grid", "ice", "manual", "black", "bold"),
    ("Fix It Yourself: Wiring", "Handy Press", "grid", "acid", "manual", "black", "bold"), ("Fix It Yourself: Marriage", "Handy Press", "grid", "pink", "manual", "black", "bold"),
    ("Marquess 1979-89 Shop Manual", "Greasemark", "road", "red", "manual", "black", "bold"), ("Timberline 4x4 Shop Manual", "Greasemark", "mountains", "rust", "manual", "black", "bold"),
    ("The Cast Iron Cook", "Nell Brinehouse", "mug", "red", "band", "slab", "slab"), ("Chowder Is a Feeling", "Nell Brinehouse", "mug", "sea", "band", "slab", "slab"),
    # second sheet
    ("Bread for the End of the World", "Otis Fenn", "leaves", "sand", "band", "slab", "slab"), ("101 Things to Do with Geoduck", "Nell Brinehouse", "fish", "peach", "big", "round", "round"),
    ("Fungi of the Wet Coast", "R. & P. Salal", "leaves", "moss", "scholar", "serifb", "serif"), ("Birds You Can Hear from Bed", "R. & P. Salal", "crow", "fog", "scholar", "serifb", "serif"),
    ("Field Guide to Lichens", "R. & P. Salal", "leaves", "forest", "scholar", "serifb", "serif"), ("Trails Nobody Fixed", "Gus Hollow", "mountains", "moss", "band", "sans", "sans"),
    ("Climb Mount Skerrow Safely", "Gus Hollow", "mountains", "ice", "band", "sans", "sans"), ("Buy Low, Cry High", "Chet Marlowe", "star", "blue", "big", "ultra", "semi"),
    ("The Five Minute Millionaire", "Chet Marlowe", "star", "acid", "big", "ultra", "semi"), ("Stop Apologizing to Furniture", "Dr. Bev Quill", "shapes", "peach", "big", "round", "round"),
    ("You Are Not a Boat", "Dr. Bev Quill", "boat", "ice", "big", "round", "round"), ("Breathe, Then Yell", "Dr. Bev Quill", "waves", "pink", "big", "round", "round"),
    ("The Law of Small Harbors", "J. Pilkington, Esq.", "anchor", "ink", "plain", "romanb", "roman"), ("Torts and Tides", "J. Pilkington, Esq.", "anchor", "red", "plain", "romanb", "roman"),
    ("Cascara Penal Code Vol. IV", "State of Cascara", "star", "plum", "plain", "romanb", "roman"), ("Cascara Penal Code Vol. V", "State of Cascara", "star", "plum", "plain", "romanb", "roman"),
    ("Encyclopedia Boreal A-C", "Boreal", "star", "forest", "plain", "romanb", "roman"), ("Encyclopedia Boreal D-F", "Boreal", "star", "forest", "plain", "romanb", "roman"),
    ("Encyclopedia Boreal G-K", "Boreal", "star", "forest", "plain", "romanb", "roman"), ("Encyclopedia Boreal L-O", "Boreal", "star", "forest", "plain", "romanb", "roman"),
    ("Encyclopedia Boreal P-S", "Boreal", "star", "forest", "plain", "romanb", "roman"), ("Encyclopedia Boreal T-Z", "Boreal", "star", "forest", "plain", "romanb", "roman"),
    ("Halloway City Directory", "Pages & Sons", "skyline", "acid", "manual", "black", "bold"), ("Pocket Tide Dictionary", "Boreal", "waves", "blue", "plain", "romanb", "roman"),
    ("Pickles the Tugboat", "Wren Appleby", "boat", "ice", "kids", "comic", "comic"), ("Pickles Gets a Parking Ticket", "Wren Appleby", "road", "pink", "kids", "comic", "comic"),
    ("Goodnight, Raccoon", "Wren Appleby", "crow", "blue", "kids", "comic", "comic"), ("The Otter Who Ate Tuesday", "Wren Appleby", "fish", "teal", "kids", "comic", "comic"),
    ("Counting Crabs", "Wren Appleby", "waves", "peach", "kids", "comic", "comic"), ("Is That a Moose?", "Wren Appleby", "mountains", "acid", "kids", "comic", "comic"),
    ("Collected Poems 1961-1994", "Idris Fell", "leaves", "paper", "plain", "fancy", "book"), ("Weather, Mostly", "Idris Fell", "rainy", "fog", "center", "fancy", "book"),
    ("The Orlov Gambit", "V. K. Sorensen", "grid", "night", "big", "sans", "sans"), ("Submarine Winter", "V. K. Sorensen", "sea", "ice", "big", "sans", "sans"),
    ("A Pistol for the Ambassador", "V. K. Sorensen", "eye", "red", "big", "sans", "sans"), ("The Man from Pier 42", "V. K. Sorensen", "face", "teal", "big", "sans", "sans"),
    ("Gravel Hymnal", "Loretta Pike", "road", "forest", "low", "serifb", "serif"), ("The Year the Mill Closed", "Loretta Pike", "skyline", "fog", "low", "serifb", "serif"),
    ("Daughters of the Cannery", "Loretta Pike", "fish", "peach", "low", "serifb", "serif"), ("Wake for a Deckhand", "Loretta Pike", "boat", "plum", "low", "serifb", "serif"),
    ("Holy Bible", "", "star", "ink", "plain", "romanb", "roman"), ("Chess for Two Losers", "Milo Okafor", "grid", "ink", "center", "slab", "slab"),
    ("Poker Faces of 1974", "Milo Okafor", "face", "moss", "center", "slab", "slab"), ("The Bigfoot Depositions", "Gus Hollow", "eye", "forest", "band", "type", "type"),
    ("I Was a Teenage Forklift", "Teo Brandvold", "shapes", "acid", "big", "ultra", "semi"), ("Guitar in 900 Easy Days", "Handy Press", "shapes", "rust", "manual", "black", "bold"),
    ("The Lighthouse Keeper's Wifi", "Teo Brandvold", "lighthouse", "pink", "low", "round", "round"), ("Notes from a Wet Basement", "Omar Nakata", "rainy", "forest", "center", "type", "type")]

RECORDS = [
    ("KELP CHOIR", "Songs for Low Visibility", "waves", "teal", "sans"), ("THE DAMP", "Basement Sun", "shapes", "acid", "impact"), ("Lorna Vale", "Slow Ferry Home", "sea", "peach", "script"),
    ("RUSTBUCKET", "Loud Until Tuesday", "road", "rust", "black"), ("Otis & the Gulls", "Live at the Bilge", "crow", "red", "slab"), ("NORTH EXIT", "Overpass", "skyline", "dusk", "sans"),
    ("Sister Static", "Eye Contact", "eye", "plum", "type"), ("The Alder Hill Trio", "After Close", "mug", "night", "fancy"), ("BIG WET", "Self Titled", "rainy", "blue", "ultra"),
    ("Marlowe Pine", "Evergreen Heart", "mountains", "moss", "serifb"), ("DJ LONGSHORE", "Container Funk", "grid", "acid", "ultra"), ("Halogen Hymns", "Night Shift", "star", "night", "thin"),
    ("Tillicum Six", "Six Shots, One Take", "star", "red", "impact"), ("Pearl & Orca", "Duets", "fish", "sea", "fancy"), ("MOLD", "Drywall", "shapes", "forest", "type"),
    ("Cassidy Drift", "Tow Truck Blues", "face", "sand", "slab"), ("THE SECOND CUPS", "Refill", "mug", "peach", "round"), ("Vesper Lane", "Porchlight", "lighthouse", "dusk", "serifi"),
    ("GEODUCK!", "Dig Dig Dig", "waves", "pink", "impact"), ("Harbor Brass Band", "Parade in the Rain", "anchor", "ink", "romanb")]

POSTERS = [
    ("KELP CHOIR", "SAT 9 PM / THE BILGE / $5", "waves", "teal", "ultra"), ("RUSTBUCKET", "WITH MOLD AND THE DAMP / LOW TIDE / ALL AGES", "road", "acid", "impact"),
    ("SKERROW ISLAND", "TAKE THE FERRY. STAY A WHILE.", "mountains", "moss", "sans"), ("THE STRAIT", "CASCARA STATE FERRIES", "boat", "peach", "sans"),
    ("VISIT PIER 42", "SEAFOOD / RIDES / GULLS", "fish", "sea", "slab"), ("NIGHT OF THE UNDERTOW", "IT PULLS BACK. IN THEATERS NOW", "eye", "red", "impact"),
    ("TWO COPS, ONE KAYAK", "THIS SUMMER THEY PADDLE", "boat", "rust", "ultra"), ("HARBOR DAYS", "FREE CHOWDER / JULY 4", "anchor", "blue", "slab"),
    ("NO MORE CONDOS", "CITY HALL / TUESDAY 6 PM", "skyline", "red", "black"), ("SAVE THE MADRONAS", "THEY WERE HERE FIRST", "leaves", "forest", "round"),
    ("OTTER POWER", "REGISTER TO VOTE", "star", "blue", "ultra"), ("LIGHTS OUT", "A PLAY IN THREE BLACKOUTS", "lighthouse", "night", "type")]

MAGS = [("WETSUIT", "waves", "teal"), ("GRIT & GEAR", "road", "rust"), ("HALLOWAY", "skyline", "dusk"), ("Hush", "face", "pink"), ("TIDE LIFE", "boat", "peach"), ("LIFTED", "mountains", "acid"),
        ("Home & Moss", "leaves", "moss"), ("RACK & SCOPE", "eye", "forest"), ("CRUMB", "mug", "sand"), ("AMP", "star", "red"), ("Small Boats", "sea", "ice"), ("GOSSIP GULL", "crow", "pink")]

# name, brand, what it is, picture, palette, font
BOXES = [
    ("cereal_loops", "TUGBOAT LOOPS", "fruity oat rings", "boat", "acid", "comic"), ("cereal_bran", "MORNING GRAVEL", "bran you can hear", "mountains", "sand", "slab"),
    ("cereal_moon", "MOON PUFFS", "marshmallow rice", "star", "blue", "round"), ("crackers", "DOCKSIDE", "saltine crackers", "anchor", "red", "slab"),
    ("mac", "SHELLS & GLOW", "macaroni dinner", "waves", "rust", "round"), ("pasta", "Nonna Orlov", "spaghetti no. 5", "leaves", "blue", "serifb"),
    ("tea", "FOGBANK", "black tea, 40 bags", "mountains", "fog", "fancy"), ("detergent", "RINSE!", "heavy duty powder", "waves", "blue", "ultra"),
    ("bandages", "MendWell", "adhesive strips, 60", "star", "ice", "semi"), ("cold_meds", "DRY-UP", "daytime cold relief", "star", "rust", "semi"),
    ("painkiller", "HALCYPRIN", "extra strength, 100", "shapes", "red", "semi"), ("condoms", "RAINCOAT", "12 pack, ribbed", "rainy", "plum", "sans"),
    ("bulbs", "LUMARK 60W", "soft white, 4 pack", "star", "peach", "bold"), ("cake", "Aunt Fern's", "yellow cake mix", "mug", "pink", "script"),
    ("dogtreats", "GOOD DOG", "salmon biscuits", "fish", "moss", "comic"), ("fishsticks", "CAP'N NELL", "fish sticks, 24", "fish", "sea", "comic"),
    ("pizza_frozen", "BASEMENT PIZZA", "pepperoni", "shapes", "red", "impact"), ("trashbags", "HEFTLER", "33 gal, 40 bags", "grid", "forest", "black"),
    ("ammo_9", "TILLICUM ARMS", "9 MM 115 GR FMJ / 50", "star", "ink", "bold"), ("ammo_12", "BREAKWATER", "12 GA 00 BUCK / 25", "crow", "red", "bold"),
    ("ammo_556", "FOUNDRY", "5.56 55 GR / 20", "mountains", "forest", "bold"), ("ammo_308", "TIMBERLINE MATCH", ".308 168 GR / 20", "mountains", "sand", "bold"),
    ("smokes_carton", "KELP STREET", "filter kings, 10 packs", "anchor", "teal", "slab"), ("spark", "IGNEX", "spark plugs, 4", "star", "acid", "black"),
    ("oilfilter", "GREASEMARK", "oil filter GM-31", "road", "rust", "black"), ("screws", "TIMBER & TWINE", "deck screws 3 in, 1 lb", "grid", "sand", "black")]
BAGS = [
    ("chips_salt", "SEA LEVEL", "sea salt chips", "sea", "sea", "ultra"), ("chips_bbq", "SMOKESTACK", "bbq chips", "skyline", "rust", "impact"), ("chips_hot", "VOLT", "scorching corn curls", "star", "acid", "impact"),
    ("chips_onion", "WALLA WAVES", "sweet onion rings", "waves", "moss", "round"), ("pretzels", "BOWLINE", "twisted pretzels", "anchor", "ink", "slab"), ("candy_fish", "GUMMY SMELT", "sour gummy fish", "fish", "pink", "comic"),
    ("coffee_drizzle", "DRIZZLE", "whole bean, dark", "rainy", "dusk", "sans"), ("coffee_gray", "GRAYDAY", "ground, medium", "mountains", "fog", "thin"), ("flour", "PALE HORSE", "all purpose flour, 5 lb", "crow", "paper", "slab"),
    ("sugar", "SNOWLINE", "pure cane sugar, 4 lb", "mountains", "ice", "slab"), ("rice", "Three Cranes", "jasmine rice, 10 lb", "crow", "red", "serifb"), ("dogfood", "KENNEL NO. 9", "beef & barley, 30 lb", "mountains", "rust", "black"),
    ("cement", "CASCARA PORTLAND", "type I/II, 94 lb", "mountains", "fog", "black"), ("ice", "GLACIER", "ice, 7 lb", "mountains", "ice", "ultra")]
CANS = [
    ("soda_cola", "FIZZLER", "cola", "waves", "red", "script"), ("soda_lime", "KLIK", "lemon lime", "shapes", "moss", "ultra"), ("soda_orange", "SUNBREAK", "orange soda", "rays", "rust", "round"),
    ("soda_root", "OLD PILING", "root beer", "anchor", "sand", "slab"), ("energy", "JOLTA", "ultra energy", "star", "acid", "impact"), ("beer_lager", "TIMBER RAIL", "lager beer", "mountains", "red", "romanb"),
    ("beer_ipa", "WET DOG", "hazy ipa", "rainy", "teal", "ultra"), ("beer_light", "LOW TIDE LITE", "light beer", "sea", "ice", "sans"), ("soup_tomato", "HEARTHLY", "tomato soup", "leaves", "red", "script"),
    ("soup_chowder", "NELL'S", "clam chowder", "boat", "sea", "slab"), ("beans", "CAMPFIRE", "baked beans", "mountains", "rust", "slab"), ("tuna", "ALBA", "albacore tuna", "fish", "blue", "round"),
    ("spray_red", "DRIPPR", "gloss red", "shapes", "red", "ultra"), ("spray_black", "DRIPPR", "flat black", "shapes", "ink", "ultra"), ("spray_blue", "DRIPPR", "sky blue", "shapes", "blue", "ultra"),
    ("paint_can", "HULL & HOME", "exterior latex, 1 gal", "lighthouse", "paper", "slab"), ("oil_can", "GREASEMARK", "10W-30 motor oil", "road", "forest", "black"), ("dog_can", "KENNEL NO. 9", "chunks in gravy", "crow", "moss", "black"),
    ("corn", "HEARTHLY", "sweet corn", "leaves", "moss", "script"), ("peaches", "HEARTHLY", "sliced peaches", "leaves", "peach", "script")]
LABELS = [
    ("whiskey_oak", "OLD VIADUCT", "straight bourbon whiskey", "skyline", "sand", "romanb"), ("whiskey_rye", "GRAVEL ROAD", "rye whiskey", "road", "ink", "slab"), ("vodka", "SNOWLINE", "vodka", "mountains", "ice", "sans"),
    ("gin", "JUNIPER POINT", "dry gin", "leaves", "moss", "fancy"), ("rum", "BLACK GEODUCK", "spiced rum", "boat", "night", "slab"), ("tequila", "Dos Garzas", "tequila blanco", "crow", "teal", "serifb"),
    ("wine_red", "Alder Hill", "pinot noir 2019", "mountains", "plum", "fancy"), ("wine_white", "Pale Strait", "riesling 2021", "sea", "fog", "fancy"), ("wine_cheap", "TWO GULLS", "red blend", "crow", "peach", "ink"),
    ("champagne", "Belle Marée", "brut", "star", "ink", "script"), ("beer_brown", "SALT & IRON", "amber ale", "anchor", "rust", "slab"), ("beer_green", "NORDHAVN", "pilsner", "star", "forest", "romanb"),
    ("forty", "BIG ANCHOR 40", "malt liquor", "anchor", "red", "black"), ("water", "MELT", "spring water", "mountains", "blue", "sans"), ("hot_sauce", "MOUTH ARSON", "ghost pepper sauce", "star", "rust", "impact"),
    ("ketchup", "HEARTHLY", "ketchup", "leaves", "red", "script"), ("bleach", "WHITEOUT", "bleach", "waves", "blue", "ultra"), ("milk", "TILLER DAIRY", "whole milk", "mountains", "ice", "slab"),
    ("rx", "KELP ST. PHARMACY", "take 1 every 6 hours", "shapes", "rust", "semi"), ("vitamins", "MendWell", "vitamin D, you need it", "star", "peach", "semi"), ("wiper", "CLEARVIEW", "washer fluid -20 F", "rainy", "blue", "black"),
    ("coolant", "GREASEMARK", "coolant 50/50", "waves", "moss", "black"), ("glue", "STUK", "wood glue", "shapes", "acid", "ultra"), ("propane", "GANNET", "propane, 20 lb", "star", "paper", "black")]
PACKS = [("smokes_kelp", "KELP STREET", "teal"), ("smokes_red", "FOREMAN", "red"), ("smokes_gold", "ORLOV GOLD", "sand"), ("smokes_menthol", "NORTH WIND", "ice"), ("smokes_black", "NIGHTSHIFT", "night")]


# ------------------------------------------------------------------------------------------------------------- layouts
def clear(pal, k):
    """The color of pal that shows best on k."""
    return max(pal, key=lambda c: abs(light(c) - light(k)))


def cover(book, n):
    title, who, what, pal, lay, tf, af = book
    a, c = Art(196, 300, n), PAL[pal]
    pic = MOTIFS[what]
    if lay == "band":
        pic(a, (0, 0, 1, 1), c)
        a.box(0, 0.08, 1, 0.40, c[1])
        a.box(0, 0.095, 1, 0.10, c[3])
        a.box(0, 0.38, 1, 0.385, c[3])
        a.text(title, 0.06, 0.11, 0.94, 0.375, tf, on(c[1]))
        a.box(0, 0.88, 1, 1, c[1])
        a.text(who, 0.08, 0.895, 0.92, 0.985, af, c[3])
    elif lay == "low":
        pic(a, (0, 0, 1, 0.66), c)
        a.box(0, 0.62, 1, 1, c[1])
        a.box(0.06, 0.84, 0.94, 0.844, c[3])
        a.text(title, 0.06, 0.635, 0.94, 0.835, tf, clear(c, c[1]))
        a.text(who, 0.1, 0.86, 0.9, 0.95, af, on(c[1]))
    elif lay == "top":
        a.box(0, 0, 1, 1, c[0])
        a.text(title.lower() if n % 2 else title, 0.08, 0.05, 0.92, 0.33, tf, clear(c, c[0]), "l")
        a.text(who, 0.08, 0.34, 0.92, 0.395, af, clear(c, c[0]), "l")
        pic(a, (0.08, 0.42, 0.92, 0.95), c)
    elif lay == "big":
        pic(a, (0, 0, 1, 1), c)
        a.text(who.upper(), 0.06, 0.03, 0.94, 0.12, af, "ffffff", shadow="000000")
        a.text(title.upper(), 0.05, 0.55, 0.95, 0.93, tf, c[3] if light(c[3]) > 0.45 else "ffffff", shadow="000000")
        a.box(0.3, 0.945, 0.7, 0.975, c[3])
        a.text("NATIONAL BESTSELLER", 0.31, 0.946, 0.69, 0.974, "bold", on(c[3]))
    elif lay == "center":
        pic(a, (0, 0, 1, 1), c)
        a.box(0.14, 0.26, 0.86, 0.68, "f4efe2")
        a.box(0.16, 0.275, 0.84, 0.665, None, "2a2622", 0.006)
        a.text(title, 0.2, 0.3, 0.8, 0.54, tf, "1c1a17")
        a.text(who, 0.2, 0.57, 0.8, 0.64, af, "6b2a22")
    elif lay == "scholar":
        a.box(0, 0, 1, 1, c[1])
        pic(a, (0.1, 0.36, 0.9, 0.84), c)
        a.box(0.1, 0.36, 0.9, 0.84, None, c[3], 0.01)
        a.text(title, 0.08, 0.05, 0.92, 0.32, tf, on(c[1]))
        a.text(who, 0.1, 0.87, 0.9, 0.95, af, c[3])
    elif lay == "manual":
        a.box(0, 0, 1, 1, c[0])
        a.box(0, 0, 1, 0.4, c[1])
        a.text(title.upper(), 0.07, 0.06, 0.93, 0.36, tf, "ffffff", "l")
        pic(a, (0.12, 0.45, 0.88, 0.86), c)
        a.text(who.upper(), 0.07, 0.89, 0.93, 0.965, af, clear(c, c[0]), "l")
    elif lay == "kids":
        pic(a, (0, 0, 1, 1), [c[0], c[1], c[2], c[3]])
        a.box(0.05, 0.04, 0.95, 0.34, "fffdf4", r=0.12)
        a.text(title, 0.09, 0.055, 0.91, 0.325, tf, "d6453d" if n % 2 else "1f4e9a")
        a.text("by " + who, 0.2, 0.9, 0.8, 0.97, af, "ffffff", shadow="000000")
    else:                  # plain: cloth with gold on it
        a.box(0, 0, 1, 1, c[1])
        a.box(0.07, 0.05, 0.93, 0.95, None, "c8a04c", 0.01)
        a.box(0.1, 0.07, 0.9, 0.93, None, "c8a04c", 0.004)
        a.text(title, 0.15, 0.2, 0.85, 0.5, tf, "d9b35c")
        a.text(who, 0.2, 0.76, 0.8, 0.85, af, "d9b35c")
    a.box(0, 0, 0.022, 1, mix(c[1], "000000", 0.3))         # the hinge
    return a.done(0.15 + 0.5 * a.r.random() ** 2)


def spine(book, n):
    title, who, _what, pal, lay, tf, af = book
    a, c = Art(44, 300, n + 500), PAL[pal]
    back = c[1] if lay in ("band", "low", "scholar", "plain", "big") else c[0]
    a.box(0, 0, 1, 1, back)
    ink = "d9b35c" if lay == "plain" else clear(c, back)
    if lay in ("plain", "scholar"):
        for y in (0.05, 0.065, 0.80, 0.93):
            a.box(0, y, 1, y + 0.006, ink)
    elif lay in ("manual", "kids"):
        a.box(0, 0, 1, 0.1, c[3])
        a.box(0, 0.9, 1, 1, c[2])
    else:
        a.box(0, 0.93, 1, 1, c[2])
        a.dot(0.5, 0.965, 0.22, c[3])
    a.text(title if lay != "big" else title.upper(), 0.12, 0.085, 0.88, 0.70 if who else 0.78, tf, ink, turn=270)
    if who:
        a.text(who.split(" ")[-1] if len(who) > 16 else who, 0.24, 0.72, 0.76, 0.915, af, on(back), turn=270)
    return a.done(0.2 + 0.6 * a.r.random() ** 2)


def sleeve(rec, n):
    who, what, pic, pal, f = rec
    a, c = Art(220, 220, n + 900), PAL[pal]
    k = n % 4
    MOTIFS[pic](a, (0, 0, 1, 1) if k != 1 else (0.12, 0.2, 0.88, 0.96), c)
    if k == 1:
        for b in ((0, 0, 1, 0.2), (0, 0.96, 1, 1), (0, 0.2, 0.12, 1), (0.88, 0.2, 1, 1)):
            a.box(*b, c[0])
        a.text(who, 0.12, 0.02, 0.88, 0.13, f, clear(c, c[0]), "l")
        a.text(what, 0.12, 0.13, 0.88, 0.19, "sans", clear(c, c[0]), "l")
    elif k == 2:
        a.box(0, 0.36, 1, 0.66, c[1])
        a.text(who, 0.05, 0.37, 0.95, 0.56, f, clear(c, c[1]))
        a.text(what, 0.1, 0.56, 0.9, 0.65, "sans", on(c[1]))
    else:
        y = 0.04 if k == 0 else 0.68
        a.text(who, 0.05, y, 0.95, y + 0.2, f, "ffffff", shadow="000000")
        a.text(what, 0.08, y + 0.2, 0.92, y + 0.28, "sans", "ffffff", shadow="000000")
    a.dot(0.5, 0.5, 0.46, None, mix(c[0], "ffffff", 0.2), 0.004)       # the ring the record wears into it
    return a.done(0.5 * a.r.random())


def poster(p, n):
    big, small, pic, pal, f = p
    a, c = Art(220, 320, n + 1300), PAL[pal]
    MOTIFS[pic](a, (0, 0, 1, 1), c)
    top = n % 2 == 0
    y = 0.03 if top else 0.60
    a.text(big, 0.05, y, 0.95, y + 0.27, f, "ffffff" if light(c[0]) < 0.6 else c[1], shadow="000000" if light(c[0]) < 0.6 else None)
    a.box(0, 0.88, 1, 1, c[1])
    a.text(small, 0.05, 0.89, 0.95, 0.99, "narrow", on(c[1]))
    return a.done(0.35)


def magazine(m, n):
    name, pic, pal = m
    a, c = Art(165, 220, n + 1700), PAL[pal]
    MOTIFS[pic](a, (0, 0, 1, 1), c)
    a.text(name, 0.03, 0.015, 0.97, 0.21, ["ultra", "impact", "serifb", "fancy"][n % 4], "ffffff" if light(c[0]) < 0.7 else c[1], shadow="000000" if light(c[0]) < 0.7 else None)
    lines = ["WHY YOUR ROOF LEAKS", "50 KNIVES RANKED", "HE LIVED IN A BUOY", "THE LAST GOOD DINER", "10 LIES ABOUT KALE", "FERRY FIGHTS", "WE ATE THE CRAB", "TIRES: A LOVE STORY", "SPRING JACKETS", "IS IT MOLD?"]
    a.r.shuffle(lines)
    for i in range(3):
        a.text(lines[i], 0.05, 0.42 + i * 0.13, 0.5, 0.53 + i * 0.13, "bold", ["ffffff", c[3], "ffffff"][i], "l", shadow="000000")
    a.text(lines[4], 0.05, 0.83, 0.75, 0.96, "impact", c[3], "l", shadow="000000")
    a.code(0.78, 0.88, 0.96, 0.975)
    return a.done(0.2)


def carton(b, n, w=150, h=210):
    _k, brand, kind, pic, pal, f = b
    a, c = Art(w, h, n + 2100), PAL[pal]
    a.box(0, 0, 1, 1, c[0])
    MOTIFS[pic](a, (0, 0.40, 1, 0.86), c)
    a.poly([(0, 0), (1, 0), (1, 0.38), (0, 0.46)], c[1])
    a.text(brand, 0.06, 0.04, 0.94, 0.30, f, c[3] if abs(light(c[3]) - light(c[1])) > 0.35 else "ffffff", shadow="000000")
    a.text(kind, 0.06, 0.29, 0.94, 0.385, "semi", on(c[1]))
    a.box(0, 0.86, 1, 1, c[1])
    a.text("NET WT %d OZ" % a.r.randrange(6, 34), 0.05, 0.90, 0.5, 0.97, "bold", on(c[1]), "l")
    a.dot(0.84, 0.80, 0.11, c[3])
    a.text(a.r.choice(["NEW!", "20% MORE", "NOW DRY", "SAME TASTE", "VALUE"]), 0.75, 0.755, 0.93, 0.845, "bold", on(c[3]))
    return a.done(0.12)


def wrap(b, n, w=340, h=150):
    """Goes round a can or a bottle: the front in the middle, small print and a bar code behind."""
    _k, brand, kind, pic, pal, f = b
    a, c = Art(w, h, n + 2600), PAL[pal]
    a.box(0, 0, 1, 1, c[1] if n % 2 else c[0])
    back = c[1] if n % 2 else c[0]
    MOTIFS[pic](a, (0.27, 0.0, 0.73, 1.0), c)
    a.box(0.27, 0.30, 0.73, 0.66, c[1])
    a.box(0.27, 0.285, 0.73, 0.30, c[3])
    a.box(0.27, 0.66, 0.73, 0.675, c[3])
    a.text(brand, 0.285, 0.31, 0.715, 0.55, f, c[3] if abs(light(c[3]) - light(c[1])) > 0.35 else "ffffff")
    a.text(kind, 0.30, 0.55, 0.70, 0.65, "semi", on(c[1]))
    a.lines(0.03, 0.12, 0.22, 0.88, 11, on(back))
    a.code(0.79, 0.30, 0.97, 0.80)
    return a.done(0.1)


def pack(p, n):
    _k, brand, pal = p
    a, c = Art(90, 140, n + 3000), PAL[pal]
    a.box(0, 0, 1, 1, "f2eee2")
    a.box(0, 0, 1, 0.52, c[0])
    a.poly([(0, 0.52), (1, 0.52), (0.5, 0.70)], c[0])
    a.dot(0.5, 0.36, 0.2, c[3])
    MOTIFS[["anchor", "star", "crow", "mountains", "eye"][n % 5]](a, (0.36, 0.27, 0.64, 0.45), [c[3], c[1], c[2], c[1]])
    a.text(brand, 0.05, 0.05, 0.95, 0.2, "romanb", clear(c, c[0]))
    a.text("FILTER KINGS", 0.15, 0.72, 0.85, 0.79, "roman", "2a2622")
    a.box(0, 0.83, 1, 1, "ffffff")
    a.text("WARNING: THESE KILL YOU SLOWLY", 0.04, 0.84, 0.96, 0.99, "bold", "101010")
    return a.done(0.1)


# -------------------------------------------------------------------------------------------------------------- papers
def paper_front(kind, n):
    if kind.startswith("news"):
        heads = [("PIER 42 LOAD VANISHES", "CUSTOMS SAYS CRATES HELD 'ONLY GEODUCK'"), ("MAYOR DENIES YACHT", "YACHT NAMED 'THE MAYOR' FOUND AT DOCK 9"), ("RAIN CONTINUES", "DAY 212. EXPERTS: 'YEP'"), ("VIADUCT TO CLOSE AGAIN", "COMMUTERS ADVISED TO MOVE")]
        a = Art(260, 340, n + 3300, "e9e4d6")
        big, small = heads[n % 4]
        a.text("THE HARBOR LEDGER" if n % 2 == 0 else "Cascara Free Weekly", 0.04, 0.015, 0.96, 0.12, "romanb" if n % 2 == 0 else "fancy", "161616")
        a.box(0.04, 0.125, 0.96, 0.128, "161616")
        a.text(big, 0.04, 0.14, 0.96, 0.29, "bold", "161616")
        a.text(small, 0.06, 0.29, 0.94, 0.33, "roman", "161616")
        MOTIFS[["boat", "face", "rainy", "road"][n % 4]](a, (0.04, 0.35, 0.62, 0.66), ["b8b4aa", "3c3b38", "85827a", "dedacf"])
        a.lines(0.66, 0.35, 0.96, 0.66, 18, "55524c", ragged=False)
        for i in range(3):
            a.lines(0.04 + i * 0.315, 0.69, 0.33 + i * 0.315, 0.98, 16, "55524c", ragged=False)
        return a.done(0.1)
    if kind.startswith("bill"):
        v = {"bill_1": "1", "bill_20": "20", "bill_100": "100"}[kind]
        a = Art(300, 128, n + 3400, "cfd3b8")
        MOTIFS["rays"](a, (0.02, 0.05, 0.98, 0.95), ["cfd3b8", "c3c9ab", "a", "a"][:2] + ["b0b89a", "8a9a78"])
        a.box(0.02, 0.05, 0.98, 0.95, None, "3e5340", 0.012)
        a.dot(0.5, 0.5, 0.15, "b9c2a2", "3e5340", 0.006)
        MOTIFS["face"](a, (0.43, 0.28, 0.57, 0.74), ["b9c2a2", "3e5340", "8a9a78", "dfe3cc"])
        for x, y in ((0.04, 0.08), (0.82, 0.08), (0.04, 0.68), (0.82, 0.68)):
            a.text(v, x, y, x + 0.14, y + 0.24, "romanb", "2f4433")
        a.text("REPUBLIC RESERVE NOTE", 0.24, 0.07, 0.76, 0.19, "romanb", "2f4433")
        a.text("PLAY MONEY - NOT LEGAL TENDER", 0.24, 0.82, 0.76, 0.92, "roman", "2f4433")
        return a.done(0.1)
    if kind.startswith("card"):
        name, pal = {"card_cedar": ("CEDAR FEDERAL", "forest"), "card_north": ("NORTHLIGHT", "blue"), "card_tern": ("TERN & VALE", "ink"), "card_key": ("HOTEL MARINER", "red")}[kind]
        c = PAL[pal]
        a = Art(170, 108, n + 3500, c[1])
        MOTIFS["waves"](a, (0, 0.55, 1, 1), [c[1], c[2], mix(c[1], c[2], 0.5), c[1]])
        a.text(name, 0.06, 0.06, 0.8, 0.24, "semi", "ffffff", "l")
        if kind != "card_key":
            a.box(0.08, 0.36, 0.22, 0.54, "d8b45a", r=0.04)
            a.text("0000 1234 5678 0000", 0.07, 0.60, 0.93, 0.76, "mono", "f0ede2", "l")
        return a.done()
    if kind.startswith("id"):
        t, pal = {"id_license": ("CASCARA DRIVER LICENSE", "sea"), "id_police": ("PORT HALLOWAY POLICE", "blue"), "id_press": ("PRESS", "red")}[kind]
        c = PAL[pal]
        a = Art(170, 108, n + 3600, "eef0ea")
        MOTIFS["mountains"](a, (0, 0.2, 1, 1), ["e6ece8", "b9c9c9", "a", "f3ecd0"][:2] + ["c8d6d6", "f3ecd0"])
        a.box(0, 0, 1, 0.2, c[1])
        a.text(t, 0.04, 0.02, 0.96, 0.18, "bold", "ffffff")
        MOTIFS["face"](a, (0.05, 0.28, 0.34, 0.9), ["c4d0d4", "39434a", "a8b6bc", "5a666c"])
        a.lines(0.4, 0.28, 0.95, 0.72, 6, "2b2b2b")
        a.text("Sample", 0.4, 0.74, 0.8, 0.96, "ink", "1b2a6b", "l")
        return a.done()
    if kind.startswith("mail"):
        a = Art(220, 110, n + 3700, "f3f0e8")
        if n % 2:
            a.box(0, 0.86, 1, 1, "b3261e")
            a.text("FINAL NOTICE", 0.05, 0.6, 0.45, 0.84, "black", "b3261e", "l")
        a.lines(0.05, 0.08, 0.3, 0.34, 3, "333333")
        a.lines(0.42, 0.42, 0.8, 0.8, 3, "222222")
        a.box(0.86, 0.08, 0.96, 0.36, "2f6b7a")
        a.text("55", 0.865, 0.1, 0.955, 0.33, "bold", "ffffff")
        return a.done()
    if kind == "map":
        a = Art(300, 300, 3801, "e8e2cc")
        a.poly([(0, 0), (0.36, 0), (0.30, 0.3), (0.42, 0.55), (0.33, 1), (0, 1)], "a9c8cf")
        for i in range(12):
            x, y = 0.45 + 0.05 * i, 0.07 * i + 0.06
            a.line([(min(x, 0.99), 0), (min(x, 0.99), 1)], "c9c0a2", 0.004)
            a.line([(0.42, y), (1, y + 0.03)], "c9c0a2", 0.004)
        a.line([(0.5, 0), (0.46, 0.4), (0.62, 0.7), (0.58, 1)], "d98d3a", 0.018)
        a.line([(0.1, 0.4), (0.44, 0.5)], "c23b22", 0.005)
        a.box(0.62, 0.12, 0.8, 0.26, "b9cf9d")
        a.text("PORT HALLOWAY & THE STRAIT", 0.04, 0.88, 0.96, 0.98, "bold", "2b2b2b")
        return a.done()
    if kind == "flyer_cat":
        a = Art(150, 200, 3802, "f4f1e8")
        a.text("LOST CAT", 0.05, 0.03, 0.95, 0.2, "black", "161616")
        MOTIFS["eye"](a, (0.15, 0.24, 0.85, 0.62), ["8a8378", "4a4640", "c9c2b2", "8fae3a"])
        a.text("ANSWERS TO 'GARY'", 0.08, 0.65, 0.92, 0.76, "marker", "161616")
        a.text("BITES. REWARD $40", 0.08, 0.76, 0.92, 0.87, "marker", "161616")
        for i in range(8):
            a.line([(i / 8, 0.9), (i / 8, 1)], "888888", 0.005)
        return a.done(0.2)
    if kind == "flyer_room":
        a = Art(150, 200, 3803, "f6e97a")
        a.text("ROOM 4 RENT", 0.05, 0.04, 0.95, 0.28, "marker", "161616")
        a.text("NO DRUMMERS. NO SNAKES. ONE PREVIOUS SNAKE", 0.08, 0.32, 0.92, 0.7, "hand", "161616")
        a.text("$900 + UTILITIES", 0.08, 0.74, 0.92, 0.9, "marker", "b3261e")
        return a.done(0.2)
    if kind == "warrant":
        a = Art(170, 220, 3804, "f1ecdc")
        a.text("SUPERIOR COURT OF CASCARA", 0.08, 0.04, 0.92, 0.12, "romanb", "161616")
        a.text("WARRANT", 0.2, 0.13, 0.8, 0.24, "romanb", "161616")
        a.lines(0.1, 0.28, 0.9, 0.74, 14, "3b3833")
        a.dot(0.76, 0.86, 0.1, "8e2f2a")
        a.text("J. Pilkington", 0.1, 0.8, 0.6, 0.92, "ink", "1b2a6b", "l")
        return a.done()
    if kind == "notes":
        a = Art(120, 120, 3805, "f7e46b")
        a.text("BUY MILK. HIDE BAG. CALL WREN", 0.08, 0.1, 0.92, 0.9, "hand", "222222")
        return a.done()
    if kind == "receipt":
        a = Art(90, 240, 3806, "f8f7f2")
        a.text("CORNER STOP", 0.05, 0.02, 0.95, 0.09, "type", "222222")
        for i in range(12):
            y = 0.13 + i * 0.05
            a.lines(0.06, y, 0.6, y + 0.035, 1, "333333", ragged=False)
            a.text("%d.%02d" % (a.r.randrange(1, 19), a.r.randrange(100)), 0.68, y, 0.95, y + 0.04, "type", "222222", "r")
        a.text("THANKS. NO REFUNDS", 0.05, 0.78, 0.95, 0.85, "type", "222222")
        a.code(0.1, 0.87, 0.9, 0.98)
        return a.done()
    if kind == "menu":
        a = Art(200, 260, 3807, "20302a")
        a.text("Nell's Chowder", 0.05, 0.03, 0.95, 0.18, "script", "f0e6c8")
        for i, (w, p) in enumerate((("CLAM CHOWDER", "9"), ("CRAB ROLL", "18"), ("FISH & CHIPS", "15"), ("OYSTERS x6", "21"), ("HALIBUT TACOS", "14"), ("COLD BEER", "6"), ("PIE OF THE DAY", "7"))):
            y = 0.24 + i * 0.1
            a.text(w, 0.08, y, 0.7, y + 0.07, "slab", "f0e6c8", "l")
            a.text(p, 0.78, y, 0.92, y + 0.07, "slab", "e9b44c", "r")
        return a.done(0.1)
    if kind == "calendar":
        a = Art(180, 240, 3808, "f7f5ee")
        MOTIFS["lighthouse"](a, (0, 0, 1, 0.5), PAL["peach"])
        a.text("DECEMBER", 0.05, 0.51, 0.95, 0.6, "slab", "222222")
        for i in range(31):
            x, y = 0.06 + (i % 7) * 0.127, 0.62 + (i // 7) * 0.075
            a.text(str(i + 1), x, y, x + 0.11, y + 0.06, "sans", "b3261e" if i % 7 == 0 else "222222")
        return a.done()
    if kind == "photo":
        a = Art(130, 100, 3809, "f7f5ee")
        MOTIFS["boat"](a, (0.05, 0.06, 0.95, 0.94), PAL["sand"])
        return a.done()
    if kind == "wanted":
        a = Art(170, 220, 3810, "e8dcc0")
        a.text("WANTED", 0.05, 0.03, 0.95, 0.2, "impact", "2a1712")
        MOTIFS["face"](a, (0.18, 0.23, 0.82, 0.68), ["c9bb98", "2a2622", "a89a78", "5a4a38"])
        a.text("FOR SMUGGLING AND LITTERING", 0.06, 0.70, 0.94, 0.82, "slab", "2a1712")
        a.text("$5,000", 0.2, 0.83, 0.8, 0.96, "impact", "8e2f2a")
        return a.done(0.3)
    if kind == "pizza_lid":
        a = Art(260, 260, 3811, "ece4d2")
        a.dot(0.5, 0.5, 0.44, None, "b3261e", 0.02)
        a.text("BASEMENT PIZZA", 0.14, 0.3, 0.86, 0.6, "impact", "b3261e")
        a.text("HOT. PROBABLY.", 0.25, 0.62, 0.75, 0.72, "slab", "2f4a36")
        return a.done(0.1)
    if kind == "stamp_fish":
        a = Art(260, 120, 3812, "ffffff")
        a.text("COLDWATER PACKING CO", 0.03, 0.1, 0.97, 0.55, "black", "7a4a2a")
        a.text("FRESH FISH / KEEP COLD / THIS SIDE UP", 0.05, 0.6, 0.95, 0.85, "bold", "7a4a2a")
        return a.done(0.6)
    if kind == "stamp_freight":
        a = Art(260, 120, 3813, "ffffff")
        a.text("HALBERD FREIGHT", 0.03, 0.08, 0.97, 0.52, "black", "2a2a2a")
        a.text("LOT 0417 / FRAGILE / DO NOT ASK", 0.05, 0.6, 0.95, 0.85, "bold", "b3261e")
        return a.done(0.5)
    if kind == "stamp_box":
        a = Art(200, 130, 3814, "ffffff")
        a.text("FRAGILE", 0.05, 0.08, 0.95, 0.5, "black", "b3261e")
        a.code(0.08, 0.6, 0.5, 0.92)
        a.lines(0.56, 0.6, 0.95, 0.92, 4, "222222")
        return a.done(0.3)
    if kind.startswith("sticker"):
        k = int(kind[-1])
        t = ["EAT THE RICH (SLOWLY)", "GULL PATROL", "KEEP HALLOWAY DAMP", "MOLD", "MY OTHER CAR IS A BOAT", "HONK IF YOU'RE LOST"][k]
        c = PAL[["acid", "sea", "forest", "plum", "blue", "red"][k]]
        a = Art(170, 90, 3820 + k, c[0])
        a.box(0.02, 0.04, 0.98, 0.96, None, c[1], 0.02)
        a.text(t, 0.06, 0.1, 0.94, 0.9, ["black", "ultra", "round", "impact", "slab", "comic"][k], clear(c, c[0]))
        return a.done(0.4)
    if kind.startswith("tag"):             # spray paint on nothing: white where there is none
        k = int(kind[-1])
        a = Art(300, 150, 3840 + k, "ffffff")
        t, col = [("GHOUL", "d6398b"), ("damp1", "1f4e9a"), ("KLAM", "2f8a4a"), ("NO FERRY", "161616")][k]
        for o, cc in ((0.02, "111111"), (0.0, col)):
            a.text(t, 0.02 + o, 0.05 + o, 0.96 + o, 0.86 + o, ["marker", "ink", "comic", "marker"][k], cc)
        for i in range(12):
            x = a.r.uniform(0.1, 0.9)
            a.line([(x, 0.5), (x, 0.5 + a.r.uniform(0.2, 0.45))], col, 0.004)
        return a.done()
    raise KeyError(kind)


PAPERS = ["news_0", "news_1", "news_2", "news_3", "bill_1", "bill_20", "bill_100", "card_cedar", "card_north", "card_tern", "card_key", "id_license", "id_police", "id_press", "mail_0", "mail_1",
          "map", "flyer_cat", "flyer_room", "warrant", "notes", "receipt", "menu", "calendar", "photo", "wanted", "pizza_lid", "stamp_fish", "stamp_freight", "stamp_box",
          "sticker_0", "sticker_1", "sticker_2", "sticker_3", "sticker_4", "sticker_5", "tag_0", "tag_1", "tag_2", "tag_3"]


# --------------------------------------------------------------------------------------------------------------- signs
RED, GREEN, BLUE, YEL, WHITE, INK, BROWN, ORANGE = "a5161b", "0d5c3a", "174a8c", "f2b80f", "f1f0ea", "141414", "5a3a20", "e8771c"
SIGNS = {
    "stop": (200, 200, RED, WHITE, "STOP", "bold"), "yield": (200, 176, WHITE, RED, "YIELD", "bold"), "dne": (180, 180, WHITE, RED, "", "bold"), "oneway": (260, 90, INK, WHITE, "ONE WAY", "bold"),
    "speed25": (130, 160, WHITE, INK, "SPEED LIMIT\n25", "bold"), "speed35": (130, 160, WHITE, INK, "SPEED LIMIT\n35", "bold"), "noparking": (120, 180, WHITE, RED, "NO\nPARKING\nANY\nTIME", "bold"),
    "towaway": (120, 180, WHITE, RED, "TOW\nAWAY\nZONE", "bold"), "loading": (120, 180, WHITE, RED, "LOAD\nZONE\n7AM-6PM", "bold"), "nrtor": (120, 150, WHITE, INK, "NO TURN\nON RED", "bold"),
    "bus": (110, 200, BLUE, WHITE, "BUS\n7 14\n43", "bold"), "deadend": (180, 180, YEL, INK, "DEAD\nEND", "bold"), "slip": (180, 180, YEL, INK, "SLIPPERY\nWHEN\nWET", "bold"), "tsunami": (180, 180, BLUE, WHITE, "TSUNAMI\nROUTE", "bold"),
    "ferry": (260, 110, GREEN, WHITE, "FERRY TERMINAL", "bold"), "work": (180, 180, ORANGE, INK, "ROAD\nWORK\nAHEAD", "bold"), "detour": (240, 90, ORANGE, INK, "DETOUR", "bold"), "school": (180, 180, "d6e01f", INK, "SCHOOL\nXING", "bold"),
    "street_kelp": (300, 66, GREEN, WHITE, "KELP ST", "sans"), "street_alder": (300, 66, GREEN, WHITE, "ALDER AVE", "sans"), "street_pier": (300, 66, GREEN, WHITE, "HARBOR WAY", "sans"), "street_viaduct": (300, 66, GREEN, WHITE, "VIADUCT ST", "sans"),
    "historic": (240, 80, BROWN, WHITE, "OLD CANNERY DISTRICT", "slab"), "trail": (180, 220, BROWN, "f0d890", "SKERROW TRAIL 4.2 MI", "slab"), "private": (200, 140, WHITE, INK, "PRIVATE\nPROPERTY", "bold"), "loiter": (200, 140, WHITE, RED, "NO\nLOITERING", "bold"),
    "camera": (170, 170, YEL, INK, "SMILE! YOU ARE ON CAMERA", "bold"), "beware": (200, 140, YEL, INK, "BEWARE OF DOG", "black"), "forlease": (260, 170, WHITE, RED, "FOR LEASE", "black"), "help": (220, 130, WHITE, RED, "HELP WANTED", "black"),
    "closed": (220, 120, RED, WHITE, "CLOSED", "black"), "openboard": (220, 120, BLUE, WHITE, "OPEN", "black"), "hours": (150, 200, INK, WHITE, "HOURS\nMON-FRI 9-7\nSAT 10-6\nSUN MAYBE", "sans"), "exit": (200, 100, "0a0a0a", "ff3a22", "EXIT", "bold"),
    "gold": (260, 120, YEL, RED, "WE BUY GOLD", "black"), "sale": (200, 200, RED, YEL, "SALE", "impact"), "outoforder": (190, 110, WHITE, INK, "OUT OF ORDER", "marker"), "free": (190, 110, "c9a06a", INK, "FREE!! WORKS (mostly)", "marker"),
    "danger": (200, 150, RED, WHITE, "DANGER\nHIGH VOLTAGE", "black"), "flammable": (170, 170, RED, WHITE, "FLAMMABLE\n3", "bold"), "corrosive": (170, 170, WHITE, INK, "CORROSIVE\n8", "bold"), "restroom": (150, 150, BLUE, WHITE, "RESTROOM", "bold"),
    "plate_cascara": (240, 120, "e9f0ee", "123b50", "", "bold"), "plate_dealer": (240, 120, "f1f0ea", RED, "", "bold"), "plate_gov": (240, 120, "f1f0ea", INK, "", "bold"),
    "dvd": (230, 330, RED, WHITE, "", "bold"), "vend_soda": (230, 420, BLUE, WHITE, "", "bold"), "vend_ice": (300, 200, "dff0f6", BLUE, "", "bold"), "newsbox": (180, 130, YEL, INK, "HARBOR LEDGER\n$2 TODAY", "romanb"), "weekly": (180, 130, RED, WHITE, "FREE WEEKLY\nTAKE ONE", "black"),
    "atm": (220, 90, GREEN, WHITE, "ATM  CEDAR FEDERAL", "bold"), "phone": (220, 80, BLUE, WHITE, "PHONE", "bold"), "mail": (220, 110, "123b50", WHITE, "CASCARA POST", "slab"), "chalk_soup": (200, 300, "20241f", "f0ede0", "SOUP OF THE DAY:\nBEER", "hand"),
    "chalk_coffee": (200, 300, "20241f", "f0ede0", "COFFEE\nBECAUSE\nMURDER\nIS WRONG", "hand"), "parking": (200, 300, BLUE, WHITE, "P\nALL DAY\n$12", "black"), "waste": (260, 120, GREEN, WHITE, "HALLOWAY SANITATION", "black"), "propane": (260, 90, WHITE, BLUE, "GANNET PROPANE EXCHANGE", "black"),
    "evcharge": (120, 180, "0e2a22", "4dffa0", "OHMWAY\nEV", "ultra"), "gas_dial": (200, 200, "f4f1e8", INK, "", "bold"), "relief": (150, 90, YEL, INK, "PRESS FOR WALK", "bold"), "manhole": (200, 200, "4a4a48", "7a7a76", "", "bold")}


def sign(name, n):
    w, h, back, ink, text, f = SIGNS[name]
    a = Art(w, h, n + 5000, back)
    m = 8 / w
    if name == "stop":
        a.dot(0.5, 0.5, 0.72, RED)
        a.text("STOP", 0.08, 0.22, 0.92, 0.78, "bold", WHITE)
    elif name == "yield":
        a.poly([(0, 0), (1, 0), (0.5, 1)], RED)
        a.poly([(0.17, 0.10), (0.83, 0.10), (0.5, 0.76)], WHITE)
        a.text("YIELD", 0.3, 0.14, 0.7, 0.36, "bold", RED)
    elif name == "dne":
        a.dot(0.5, 0.5, 0.47, RED)
        a.box(0.16, 0.42, 0.84, 0.58, WHITE)
        a.text("DO NOT", 0.25, 0.18, 0.75, 0.4, "bold", WHITE)
        a.text("ENTER", 0.25, 0.6, 0.75, 0.82, "bold", WHITE)
    elif name == "oneway":
        a.poly([(0.05, 0.3), (0.72, 0.3), (0.72, 0.1), (0.96, 0.5), (0.72, 0.9), (0.72, 0.7), (0.05, 0.7)], WHITE)
        a.text("ONE WAY", 0.1, 0.32, 0.74, 0.68, "bold", INK)
    elif name in ("deadend", "slip", "work", "school", "tsunami", "flammable", "corrosive"):       # diamonds
        a.poly([(0.5, 0.0), (1, 0.5), (0.5, 1), (0, 0.5)], back)
        a.line([(0.5, 0.04), (0.96, 0.5), (0.5, 0.96), (0.04, 0.5), (0.5, 0.04)], ink, 0.018)
        a.text(text, 0.2, 0.26, 0.8, 0.74, f, ink)
    elif name.startswith("plate"):
        c = PAL["sea"]
        if name == "plate_cascara":
            MOTIFS["mountains"](a, (0, 0.2, 1, 1), ["e9f0ee", "b8ccd0", "a", "f6e9c8"][:2] + ["c9d9da", "f6e9c8"])
        a.box(0.01, 0.02, 0.99, 0.98, None, ink, 0.012, r=0.08)
        a.text({"plate_cascara": "CASCARA", "plate_dealer": "DEALER", "plate_gov": "STATE GOVT"}[name], 0.2, 0.04, 0.8, 0.22, "bold", ink)
        a.text({"plate_cascara": "THE DRIZZLE STATE", "plate_dealer": "CASCARA", "plate_gov": "EXEMPT"}[name], 0.2, 0.82, 0.8, 0.96, "bold", ink)
    elif name == "dvd":
        a.text("RENT-A-REEL", 0.05, 0.02, 0.95, 0.14, "ultra", WHITE)
        for i in range(12):
            p = POSTERS[i]
            x, y = 0.06 + (i % 4) * 0.225, 0.17 + (i // 4) * 0.27
            MOTIFS[p[2]](a, (x, y, x + 0.2, y + 0.24), PAL[p[3]])
            a.text(p[0], x + 0.01, y + 0.01, x + 0.19, y + 0.1, "impact", "ffffff", shadow="000000")
    elif name == "vend_soda":
        MOTIFS["waves"](a, (0, 0, 1, 1), PAL["red"][:1] + ["8e1c16", "c93a2c", "e8d8bd"])
        a.text("FIZZLER", 0.06, 0.04, 0.94, 0.3, "script", "ffffff", shadow="3a0a08")
        a.text("COLD", 0.1, 0.8, 0.9, 0.97, "ultra", "ffffff", shadow="3a0a08")
    elif name == "vend_ice":
        MOTIFS["mountains"](a, (0, 0, 1, 1), ["dff0f6", "2d6c9a", "9ec3d6", "ffffff"])
        a.text("ICE", 0.1, 0.08, 0.9, 0.86, "ultra", "ffffff", shadow="123b50")
    elif name == "gas_dial":
        a.dot(0.5, 0.5, 0.49, "f4f1e8", "2a2a2a", 0.02)
        import math
        for i in range(41):
            t = math.radians(-225 + i * 270 / 40)
            r0 = 0.36 if i % 5 == 0 else 0.4
            a.line([(0.5 + r0 * math.cos(t), 0.5 + r0 * math.sin(t)), (0.5 + 0.44 * math.cos(t), 0.5 + 0.44 * math.sin(t))], INK, 0.012 if i % 5 == 0 else 0.006)
        for i in range(9):
            t = math.radians(-225 + i * 270 / 8)
            x, y = 0.5 + 0.28 * math.cos(t), 0.5 + 0.28 * math.sin(t)
            a.text(str(i * 20), x - 0.06, y - 0.045, x + 0.06, y + 0.045, "bold", INK)
        a.line([(0.44, 0.56), (0.72, 0.3)], RED, 0.016)
        a.dot(0.5, 0.5, 0.03, RED)
    elif name == "manhole":
        a.dot(0.5, 0.5, 0.5, "56554f")
        import math
        for r in range(1, 6):
            for i in range(r * 9):
                t = i / (r * 9) * 2 * math.pi
                a.dot(0.5 + r * 0.082 * math.cos(t), 0.5 + r * 0.082 * math.sin(t), 0.018, "85837b")
        a.box(0.22, 0.42, 0.78, 0.58, "56554f")
        a.text("HALLOWAY SEWER", 0.23, 0.43, 0.77, 0.57, "bold", "9a988f")
    elif name.startswith("chalk"):
        a.im = Image.effect_noise((a.w // 8, a.h // 8), 22).resize((a.w, a.h)).convert("RGB").point(lambda v: v // 5 + 8)
        from PIL import ImageDraw
        a.d = ImageDraw.Draw(a.im)
        a.text(text, 0.08, 0.08, 0.92, 0.72, f, ink)
        MOTIFS["mug"](a, (0.36, 0.74, 0.64, 0.96), ["20241f", "e9b44c", "f0ede0", "f0ede0"])
    else:
        a.box(m, m * w / h, 1 - m, 1 - m * w / h, None, ink, 0.012, r=0.06)
        if name == "parking":
            a.text("P", 0.1, 0.04, 0.9, 0.62, "black", WHITE)
            a.text("ALL DAY $12", 0.08, 0.64, 0.92, 0.94, "black", YEL)
        else:
            a.text(text, 0.09, 0.09, 0.91, 0.91, f, ink)
    im = a.done()
    if not name.startswith("chalk") and name not in ("exit", "gas_dial"):          # weather
        g = np.asarray(im, float)
        noise_ = np.asarray(Image.effect_noise((w // 3 + 1, h // 3 + 1), 60).resize(im.size, Image.BICUBIC), float) / 255
        run = np.asarray(Image.effect_noise((w, 3), 80).resize(im.size, Image.BICUBIC), float) / 255
        im = Image.fromarray((g * (0.84 + 0.2 * noise_ + 0.08 * run)[..., None]).clip(0, 255).astype(np.uint8))
    return im


# ------------------------------------------------------------------------------------------------------------- screens
SCREENS = {"register": (200, 120), "register_touch": (240, 160), "atm_screen": (200, 150), "tv_news": (320, 180), "tv_game": (320, 180), "tv_ad": (320, 180), "tv_static": (320, 180), "laptop": (300, 190),
           "laptop_code": (300, 190), "monitor_cctv": (240, 180), "phone_home": (110, 230), "phone_map": (110, 230), "phone_lock": (110, 230), "arcade_ship": (200, 240), "arcade_race": (200, 240), "arcade_crab": (200, 240), "arcade_side": (150, 330),
           "arcade_marquee": (260, 80), "pinball_field": (190, 380), "pinball_back": (230, 230), "slots": (240, 160), "juke_list": (240, 200), "clock_red": (180, 70), "clock_green": (180, 70), "clock_face": (200, 200), "keypad": (120, 160), "keyboard": (360, 130),
           "calc": (110, 150), "dartboard": (240, 240), "radio_dial": (260, 70), "stereo_front": (300, 100), "pump": (150, 200), "meter_lcd": (110, 60), "scale_lcd": (130, 60), "washer_panel": (240, 60), "stove_panel": (260, 50), "breaker": (120, 220), "menu_lit": (420, 180),
           "exam_chart": (160, 220), "heart_monitor": (220, 160), "felt_table": (320, 180), "rug_persian": (300, 200), "rug_stripe": (300, 200), "rug_round": (240, 240), "quilt": (240, 240), "paint_land": (260, 180), "paint_orca": (260, 180), "paint_abstract": (200, 240), "diploma": (220, 160),
           "food_pizza": (200, 200), "target": (200, 280), "police_mdt": (300, 190), "gps_screen": (240, 140), "radio_cd": (240, 80), "slot_glass": (240, 130), "scanner": (120, 60), "vend_snacks": (300, 420)}


def screen(name, n):
    w, h = SCREENS[name]
    a = Art(w, h, n + 7000, "0a0d10")
    r = a.r
    if name == "register":
        a.box(0, 0, 1, 1, "0c1a12")
        a.text("$14.87", 0.08, 0.3, 0.92, 0.95, "mono", "5cff9a", "r")
        a.text("TOTAL", 0.08, 0.06, 0.6, 0.28, "mono", "5cff9a", "l")
    elif name == "register_touch":
        a.box(0, 0, 1, 1, "e6e9ec")
        a.box(0.64, 0, 1, 1, "ffffff")
        for i in range(12):
            x, y = 0.02 + (i % 4) * 0.153, 0.04 + (i // 4) * 0.32
            a.box(x, y, x + 0.14, y + 0.28, r.choice(["4d8bd6", "e0a030", "5aa45a", "c4544c"]), r=0.03)
            a.lines(x + 0.02, y + 0.1, x + 0.12, y + 0.2, 2, "ffffff")
        a.lines(0.66, 0.05, 0.98, 0.6, 7, "333333")
        a.box(0.66, 0.8, 0.98, 0.96, "2f8a4a")
        a.text("PAY 14.87", 0.68, 0.82, 0.96, 0.94, "bold", "ffffff")
    elif name == "atm_screen":
        a.box(0, 0, 1, 1, "0f4a34")
        a.text("CEDAR FEDERAL", 0.08, 0.06, 0.92, 0.26, "bold", "ffffff")
        for i, t in enumerate(("WITHDRAW", "BALANCE", "DEPOSIT", "CANCEL")):
            a.box(0.05 if i % 2 == 0 else 0.54, 0.4 + (i // 2) * 0.28, 0.46 if i % 2 == 0 else 0.95, 0.6 + (i // 2) * 0.28, "e9f0e4", r=0.03)
            a.text(t, 0.08 if i % 2 == 0 else 0.57, 0.42 + (i // 2) * 0.28, 0.43 if i % 2 == 0 else 0.92, 0.58 + (i // 2) * 0.28, "bold", "0f4a34")
    elif name == "tv_news":
        MOTIFS["skyline"](a, (0, 0, 1, 1), PAL["dusk"])
        a.box(0.62, 0.3, 0.86, 0.8, "23262e")
        a.dot(0.74, 0.3, 0.06, "c49a78")
        a.box(0, 0.76, 1, 0.92, "a5161b")
        a.text("POLICE SEEK 'EXTREMELY AVERAGE' SUSPECT", 0.02, 0.78, 0.98, 0.9, "bold", "ffffff")
        a.box(0, 0.92, 1, 1, "f2b80f")
        a.text("RAIN 48F   RAIN 47F   RAIN 47F   RAIN 48F", 0.02, 0.925, 0.98, 0.995, "bold", "141414")
        a.box(0.03, 0.05, 0.2, 0.17, "174a8c")
        a.text("KHAL 6", 0.04, 0.06, 0.19, 0.16, "black", "ffffff")
    elif name == "tv_game":
        a.box(0, 0, 1, 1, "2f7a3a")
        for i in range(10):
            a.box(i / 10, 0, i / 10 + 0.05, 1, "348545")
            a.box(i / 10, 0, i / 10 + 0.003, 1, "e8efe4")
        for i in range(16):
            a.dot(r.uniform(0.3, 0.7), r.uniform(0.25, 0.85), 0.014, r.choice(["174a8c", "e8771c"]))
        a.box(0.03, 0.04, 0.4, 0.17, "101418")
        a.text("GEODUCKS 3   LOGGERS 41", 0.04, 0.05, 0.39, 0.16, "bold", "ffffff")
    elif name == "tv_ad":
        MOTIFS["star"](a, (0, 0, 1, 1), ["f2b80f", "e8771c", "a5161b", "a5161b"])
        a.text("CRAZY CHET'S MATTRESSES", 0.05, 0.08, 0.95, 0.6, "impact", "ffffff", shadow="000000")
        a.text("CHET IS NOT WELL", 0.1, 0.7, 0.9, 0.92, "ultra", "141414")
    elif name == "tv_static":
        a.im = Image.effect_noise((w, h), 120).resize((a.w, a.h), Image.NEAREST).convert("RGB")
    elif name == "laptop":
        MOTIFS["mountains"](a, (0, 0, 1, 1), PAL["sea"])
        a.box(0.12, 0.1, 0.8, 0.8, "f6f7f8", r=0.02)
        a.box(0.12, 0.1, 0.8, 0.18, "d7dbe0")
        a.lines(0.16, 0.24, 0.76, 0.76, 9, "555c66")
        a.box(0, 0.93, 1, 1, "1a2028")
    elif name == "laptop_code":
        a.box(0, 0, 1, 1, "10141b")
        for i in range(20):
            x = 0.05 + 0.04 * r.randrange(4)
            for _k in range(r.randrange(1, 5)):
                l = r.uniform(0.04, 0.16)
                a.box(x, 0.04 + i * 0.047, x + l, 0.066 + i * 0.047, r.choice(["7fd1c0", "e0a86c", "8aa7e0", "c9cfd6", "d07a9a"]))
                x += l + 0.015
    elif name == "monitor_cctv":
        for i in range(4):
            x, y = (i % 2) * 0.5, (i // 2) * 0.5
            MOTIFS[["road", "skyline", "rainy", "grid"][i]](a, (x + 0.005, y + 0.005, x + 0.495, y + 0.495), ["3a4a42", "141c18", "26332c", "9ab8a4"])
            a.text("CAM %d 02:14" % (i + 1), x + 0.02, y + 0.02, x + 0.25, y + 0.09, "mono", "d8f0e0", "l")
    elif name.startswith("phone"):
        MOTIFS["sea" if name == "phone_lock" else "waves"](a, (0, 0, 1, 1), PAL["plum" if name == "phone_lock" else "teal"])
        if name == "phone_map":
            a.box(0, 0, 1, 1, "e6e2d6")
            for i in range(9):
                a.line([(0, i * 0.12), (1, i * 0.12 + 0.05)], "ffffff", 0.05)
                a.line([(i * 0.17, 0), (i * 0.17 - 0.0, 1)], "ffffff", 0.035)
            a.line([(0.5, 0.95), (0.5, 0.6), (0.17, 0.58), (0.17, 0.2)], "2d7fe0", 0.06)
            a.dot(0.17, 0.2, 0.07, "d6453d")
        elif name == "phone_lock":
            a.text("2:14", 0.1, 0.12, 0.9, 0.3, "thin", "ffffff")
            a.box(0.06, 0.4, 0.94, 0.52, "f4f4f4", r=0.12)
            a.lines(0.12, 0.42, 0.88, 0.5, 2, "444444")
        else:
            for i in range(20):
                x, y = 0.08 + (i % 4) * 0.22, 0.1 + (i // 4) * 0.13
                a.box(x, y, x + 0.18, y + 0.085, r.choice(["4d8bd6", "e0a030", "5aa45a", "c4544c", "f0f0f0", "8a5ac4"]), r=0.05)
    elif name == "arcade_ship":
        for i in range(60):
            a.dot(r.random(), r.random(), 0.004, "ffffff")
        for i in range(24):
            x, y = 0.12 + (i % 6) * 0.15, 0.16 + (i // 6) * 0.1
            a.box(x, y, x + 0.08, y + 0.05, ["ff5a4a", "ffd84a", "5ad1ff", "7affc4"][i // 6])
            a.box(x + 0.02, y + 0.05, x + 0.06, y + 0.065, "ffffff")
        a.poly([(0.5, 0.84), (0.44, 0.93), (0.56, 0.93)], "7affc4")
        a.text("HI 88140", 0.3, 0.02, 0.7, 0.09, "mono", "ff5a4a")
    elif name == "arcade_race":
        MOTIFS["road"](a, (0, 0, 1, 1), ["ff7ac0", "2a1a4a", "4a2a7a", "ffd84a"])
        a.box(0.38, 0.8, 0.62, 0.92, "ff3a2a")
        a.text("INSERT COIN", 0.2, 0.05, 0.8, 0.14, "impact", "ffd84a")
    elif name == "arcade_crab":
        a.box(0, 0.8, 1, 1, "c9a060")
        for i in range(9):
            a.dot(r.uniform(0.1, 0.9), r.uniform(0.3, 0.86), 0.05, "e8432c")
        a.text("CRAB ATTACK II", 0.05, 0.04, 0.95, 0.2, "impact", "5ad1ff")
    elif name == "arcade_side":
        MOTIFS["star"](a, (0, 0, 1, 1), ["2a1a4a", "4a2a7a", "ff7ac0", "ffd84a"])
        MOTIFS["waves"](a, (0, 0.7, 1, 1), ["2a1a4a", "ff7ac0", "5ad1ff", "ffd84a"])
    elif name == "arcade_marquee":
        MOTIFS["rays"](a, (0, 0, 1, 1), ["2a1a4a", "ff7ac0", "5ad1ff", "ffd84a"])
        a.text("CRAB ATTACK II", 0.04, 0.08, 0.96, 0.92, "impact", "ffd84a", shadow="000000")
    elif name == "pinball_field":
        MOTIFS["shapes"](a, (0, 0, 1, 1), ["123b50", "1f6a7a", "c93a2c", "f2b80f"])
        for i in range(7):
            x, y = r.uniform(0.2, 0.8), r.uniform(0.15, 0.6)
            a.dot(x, y, 0.09, "f1f0ea", "c93a2c", 0.02)
        a.text("KRAKEN", 0.2, 0.62, 0.8, 0.72, "impact", "ffffff", shadow="000000")
    elif name == "pinball_back":
        MOTIFS["boat"](a, (0, 0, 1, 1), PAL["night"])
        a.text("KRAKEN!", 0.05, 0.05, 0.95, 0.4, "impact", "f2b80f", shadow="000000")
        a.text("0 0 4 2 1 0", 0.2, 0.8, 0.8, 0.95, "mono", "ff5a2a")
    elif name in ("slots", "slot_glass"):
        if name == "slots":
            a.box(0, 0, 1, 1, "f4f1e8")
            for i in range(3):
                a.box(i / 3 + 0.01, 0, (i + 1) / 3 - 0.01, 1, "ffffff")
                MOTIFS[["anchor", "star", "fish"][i]](a, (i / 3 + 0.03, 0.26, (i + 1) / 3 - 0.03, 0.74), ["ffffff", "174a8c", "c93a2c", "f2b80f"])
                a.text("7", i / 3 + 0.08, -0.02 + 0.02, (i + 1) / 3 - 0.08, 0.2, "impact", "c93a2c")
                a.text("7", i / 3 + 0.08, 0.8, (i + 1) / 3 - 0.08, 0.99, "impact", "c93a2c")
        else:
            MOTIFS["rays"](a, (0, 0, 1, 1), ["8e1c16", "c93a2c", "f2b80f", "f2b80f"])
            a.text("LUCKY GULL", 0.05, 0.1, 0.95, 0.9, "impact", "f2b80f", shadow="000000")
    elif name == "juke_list":
        a.box(0, 0, 1, 1, "f7e3b1")
        for i in range(12):
            x, y = 0.03 + (i % 2) * 0.49, 0.03 + (i // 2) * 0.162
            a.box(x, y, x + 0.46, y + 0.14, "fffdf4", "c93a2c", 0.006)
            p = RECORDS[i]
            a.text(p[0].upper(), x + 0.02, y + 0.01, x + 0.44, y + 0.075, "narrow", "161616")
            a.text(p[1], x + 0.02, y + 0.075, x + 0.44, y + 0.135, "sans", "444444")
    elif name.startswith("clock_") and name != "clock_face":
        a.text("2:14" if name == "clock_red" else "12:00", 0.1, 0.05, 0.9, 0.98, "mono", "ff2a1a" if name == "clock_red" else "3cff8a")
    elif name == "clock_face":
        import math
        a.box(0, 0, 1, 1, "f4f1e8")
        for i in range(12):
            t = math.radians(i * 30 - 60)
            a.text(str(i + 1), 0.5 + 0.38 * math.cos(t) - 0.07, 0.5 + 0.38 * math.sin(t) - 0.06, 0.5 + 0.38 * math.cos(t) + 0.07, 0.5 + 0.38 * math.sin(t) + 0.06, "serifb", "161616")
        a.line([(0.5, 0.5), (0.62, 0.3)], "161616", 0.03)
        a.line([(0.5, 0.5), (0.82, 0.6)], "161616", 0.02)
        a.dot(0.5, 0.5, 0.03, "a5161b")
    elif name in ("keypad", "calc"):
        a.box(0, 0, 1, 1, "2a2d31")
        a.box(0.08, 0.04, 0.92, 0.22, "8aa07a")
        a.text("0417" if name == "calc" else "ARMED", 0.12, 0.05, 0.88, 0.21, "mono", "1a2216", "r")
        for i in range(12):
            x, y = 0.08 + (i % 3) * 0.29, 0.28 + (i // 3) * 0.175
            a.box(x, y, x + 0.25, y + 0.14, "d8d8d2", r=0.05)
            a.text("123456789*0#"[i], x + 0.04, y + 0.01, x + 0.21, y + 0.13, "bold", "222222")
    elif name == "keyboard":
        a.box(0, 0, 1, 1, "1a1c1f")
        rows = ["`1234567890-=<", "QWERTYUIOP[]\\", "ASDFGHJKL;'", "ZXCVBNM,./"]
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                x = 0.02 + i * 0.066 + j * 0.018
                a.box(x, 0.04 + j * 0.19, x + 0.058, 0.2 + j * 0.19, "33373c", r=0.04)
                a.text(ch, x + 0.012, 0.055 + j * 0.19, x + 0.046, 0.185 + j * 0.19, "sans", "d8dadd")
        a.box(0.28, 0.81, 0.68, 0.96, "33373c", r=0.04)
    elif name == "dartboard":
        import math
        a.box(0, 0, 1, 1, "0c0c0c")
        for ring, (r0, ca, cb) in enumerate(((0.42, "a5161b", "0d5c3a"), (0.39, "161616", "e8dcc0"), (0.27, "a5161b", "0d5c3a"), (0.245, "161616", "e8dcc0"))):
            for i in range(20):
                a.d.pieslice([(0.5 - r0) * a.w, (0.5 - r0) * a.h, (0.5 + r0) * a.w, (0.5 + r0) * a.h], i * 18 - 9, i * 18 + 9, fill=tuple(int((ca if i % 2 else cb)[k:k + 2], 16) for k in (0, 2, 4)))
        a.dot(0.5, 0.5, 0.04, "0d5c3a")
        a.dot(0.5, 0.5, 0.018, "a5161b")
        for i, v in enumerate((6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5, 20, 1, 18, 4, 13)):
            t = math.radians(i * 18)
            x, y = 0.5 + 0.455 * math.cos(t), 0.5 + 0.455 * math.sin(t)
            a.text(str(v), x - 0.035, y - 0.03, x + 0.035, y + 0.03, "bold", "ffffff")
    elif name == "radio_dial":
        a.box(0, 0, 1, 1, "1a140a")
        for i in range(41):
            a.box(0.04 + i * 0.023, 0.5, 0.043 + i * 0.023, 0.68 if i % 5 else 0.8, "f2b46b")
        for i, v in enumerate(("88", "92", "96", "100", "104", "108")):
            a.text(v, 0.03 + i * 0.17, 0.1, 0.12 + i * 0.17, 0.45, "bold", "f2b46b")
        a.box(0.58, 0.05, 0.59, 0.95, "ff3a22")
    elif name == "stereo_front":
        a.box(0, 0, 1, 1, "b8b9b6")
        a.box(0.3, 0.15, 0.7, 0.55, "0c1a12")
        a.text("FM 98.6", 0.32, 0.18, 0.68, 0.52, "mono", "5cff9a")
        for i in range(10):
            a.box(0.31 + i * 0.038, 0.68, 0.335 + i * 0.038, 0.8, "3a3a3a")
        a.text("SORANO", 0.03, 0.1, 0.25, 0.3, "bold", "2a2a2a")
    elif name in ("pump", "meter_lcd", "scale_lcd", "scanner"):
        a.box(0, 0, 1, 1, "20242a" if name == "pump" else "9aae8a")
        if name == "pump":
            for y, t in ((0.06, "32.40"), (0.32, "7.541")):
                a.box(0.08, y, 0.92, y + 0.2, "9aae8a")
                a.text(t, 0.12, y + 0.01, 0.88, y + 0.19, "mono", "1a2216", "r")
            for i, v in enumerate(("87", "89", "92")):
                a.box(0.08 + i * 0.29, 0.66, 0.33 + i * 0.29, 0.9, ["f1f0ea", "174a8c", "a5161b"][i], r=0.05)
                a.text(v, 0.1 + i * 0.29, 0.68, 0.31 + i * 0.29, 0.88, "black", "141414" if i == 0 else "ffffff")
        else:
            a.text({"meter_lcd": "1:26", "scale_lcd": "28.35 g", "scanner": "154.71"}[name], 0.06, 0.1, 0.94, 0.95, "mono", "1a2216")
    elif name in ("washer_panel", "stove_panel"):
        a.box(0, 0, 1, 1, "d8d9d6" if name == "washer_panel" else "1a1a1a")
        ink = "222222" if name == "washer_panel" else "e8e8e4"
        for i in range(5):
            a.dot(0.1 + i * 0.13, 0.5, 0.035, "8a8c8a", ink, 0.004)
            a.text(["HOT", "WARM", "COLD", "SPIN", "LO"][i], 0.06 + i * 0.13, 0.02, 0.14 + i * 0.13, 0.22, "bold", ink)
        a.text("$2.75" if name == "washer_panel" else "12:00", 0.74, 0.15, 0.96, 0.85, "mono", "c93a2c" if name == "washer_panel" else "3cff8a")
    elif name == "breaker":
        a.box(0, 0, 1, 1, "6a6e70")
        for i in range(20):
            x, y = 0.08 if i % 2 == 0 else 0.52, 0.05 + (i // 2) * 0.092
            a.box(x, y, x + 0.4, y + 0.075, "161616")
            a.box(x + (0.24 if i % 2 == 0 else 0.06), y + 0.015, x + (0.34 if i % 2 == 0 else 0.16), y + 0.06, "d8d8d2")
    elif name == "menu_lit":
        a.box(0, 0, 1, 1, "fbf3df")
        for i in range(3):
            x = i / 3
            a.box(x + 0.01, 0.03, x + 0.32, 0.2, ["a5161b", "0d5c3a", "174a8c"][i])
            a.text(["BURGERS", "COMBOS", "DRINKS"][i], x + 0.03, 0.05, x + 0.3, 0.18, "black", "ffffff")
            for k in range(5):
                t = [["PLAIN", "CHEESE", "BACON", "THE FERRY", "REGRET"], ["NO. 1", "NO. 2", "NO. 3", "NO. 4", "KIDS"], ["SODA", "SHAKE", "COFFEE", "TEA", "WATER"]][i][k]
                a.text(t, x + 0.02, 0.26 + k * 0.145, x + 0.21, 0.36 + k * 0.145, "bold", "222222", "l")
                a.text("%d.%d9" % (r.randrange(2, 12), r.randrange(4, 10)), x + 0.22, 0.26 + k * 0.145, x + 0.32, 0.36 + k * 0.145, "bold", "a5161b", "r")
    elif name == "exam_chart":
        a.box(0, 0, 1, 1, "f7f7f2")
        for i, t in enumerate(("E", "F P", "T O Z", "L P E D", "P E C F D", "R A I N Y D A Y")):
            hh = 0.26 * 0.72 ** i
            y = 0.03 + sum(0.26 * 0.72 ** k + 0.025 for k in range(i))
            a.text(t, 0.1, y, 0.9, y + hh, "slab", "161616")
    elif name == "heart_monitor":
        for k, col in ((0.25, "3cff8a"), (0.55, "5ad1ff"), (0.8, "ffd84a")):
            pts = []
            for i in range(120):
                t = (i % 30) / 30
                y = -0.14 if 0.42 < t < 0.47 else 0.07 if 0.47 <= t < 0.52 else 0
                pts.append((i / 150, k + y * (1 if k < 0.3 else 0.4)))
            a.line(pts, col, 0.008)
        a.text("72", 0.82, 0.12, 0.98, 0.38, "mono", "3cff8a")
        a.text("98", 0.82, 0.44, 0.98, 0.66, "mono", "5ad1ff")
    elif name == "felt_table":
        a.box(0, 0, 1, 1, "0d5c3a")
        a.box(0.04, 0.07, 0.96, 0.93, None, "e8dcc0", 0.006, r=0.3)
        a.text("LUCKY GULL HOLD'EM", 0.25, 0.12, 0.75, 0.26, "slab", "e8dcc0")
        for i in range(5):
            a.box(0.24 + i * 0.108, 0.36, 0.33 + i * 0.108, 0.64, None, "e8dcc0", 0.004, r=0.03)
    elif name.startswith("rug"):
        c = {"rug_persian": ["6b1d1a", "1f2a44", "c9a878", "e0cfa8"], "rug_stripe": ["2f5d62", "e6d3ad", "b9572b", "1c2a30"], "rug_round": ["e0d2b4", "7b4a2a", "b9824f", "2f4a36"]}[name]
        a.box(0, 0, 1, 1, c[0])
        if name == "rug_persian":
            for i, col in enumerate((c[1], c[2], c[0], c[3], c[1], c[0])):
                m = 0.02 + i * 0.022
                a.box(m, m * 1.5, 1 - m, 1 - m * 1.5, col)
            for i in range(9):
                for k in range(5):
                    x, y = 0.2 + i * 0.075, 0.27 + k * 0.115
                    a.poly([(x, y - 0.045), (x + 0.03, y), (x, y + 0.045), (x - 0.03, y)], c[1] if (i + k) % 2 else c[2])
                    a.dot(x, y, 0.009, c[3])
            a.poly([(0.5, 0.2), (0.72, 0.5), (0.5, 0.8), (0.28, 0.5)], c[1])
            a.poly([(0.5, 0.28), (0.66, 0.5), (0.5, 0.72), (0.34, 0.5)], c[2])
            a.poly([(0.5, 0.36), (0.6, 0.5), (0.5, 0.64), (0.4, 0.5)], c[0])
        elif name == "rug_stripe":
            x = 0
            while x < 1:
                l = r.uniform(0.02, 0.09)
                a.box(x, 0, min(x + l, 1), 1, r.choice(c))
                x += l
        else:
            for i in range(12):
                a.dot(0.5, 0.5, 0.5 - i * 0.04, c[i % 4])
    elif name == "quilt":
        for i in range(8):
            for k in range(8):
                x, y = i / 8, k / 8
                c = [r.choice(["b9572b", "2f5d62", "e6d3ad", "7b2f35", "4a5a3a", "d9a441"]) for _ in range(2)]
                a.poly([(x, y), (x + 0.125, y), (x, y + 0.125)], c[0])
                a.poly([(x + 0.125, y), (x + 0.125, y + 0.125), (x, y + 0.125)], c[1])
    elif name == "paint_land":
        MOTIFS["mountains"](a, (0, 0, 1, 1), PAL["peach"])
    elif name == "paint_orca":
        MOTIFS["sea"](a, (0, 0, 1, 1), PAL["sea"])
        MOTIFS["fish"](a, (0.2, 0.3, 0.8, 0.8), ["", "0c1218", "f1f0ea", "f1f0ea"], False)
    elif name == "paint_abstract":
        MOTIFS["shapes"](a, (0, 0, 1, 1), PAL["sand"])
    elif name == "diploma":
        a.box(0, 0, 1, 1, "f3ecd8")
        a.box(0.03, 0.04, 0.97, 0.96, None, "8e6a2a", 0.012)
        a.text("Cascara Maritime College", 0.1, 0.1, 0.9, 0.3, "fancy", "161616")
        a.lines(0.2, 0.36, 0.8, 0.62, 4, "555555")
        a.dot(0.5, 0.8, 0.06, "c8a04c")
    elif name == "food_pizza":
        import math
        a.box(0, 0, 1, 1, "c98a48")
        a.dot(0.5, 0.5, 0.49, "c98a48")
        a.dot(0.5, 0.5, 0.44, "b8421c")
        for i in range(260):
            t, q = r.uniform(0, 6.283), 0.42 * math.sqrt(r.random())
            a.dot(0.5 + q * math.cos(t), 0.5 + q * math.sin(t), r.uniform(0.012, 0.035), r.choice(["f0cf7a", "e8bd5c", "f4dc98"]))
        for i in range(13):
            t, q = i * 2.4, 0.36 * math.sqrt((i + 0.5) / 13)
            a.dot(0.5 + q * math.cos(t), 0.5 + q * math.sin(t), 0.055, "9a2a18", "7a1c10", 0.008)
    elif name == "target":
        a.box(0, 0, 1, 1, "f1f0ea")
        a.dot(0.5, 0.2, 0.15, "1a1a1a")
        a.poly([(0.1, 1), (0.14, 0.45), (0.4, 0.33), (0.6, 0.33), (0.86, 0.45), (0.9, 1)], "1a1a1a")
        for i in range(5):
            a.dot(0.5, 0.62, 0.3 - i * 0.06, None, "f1f0ea", 0.006)
        a.text("X", 0.46, 0.6, 0.54, 0.65, "bold", "f1f0ea")
    elif name == "police_mdt":
        a.box(0, 0, 1, 1, "0b1420")
        a.box(0, 0, 1, 0.1, "174a8c")
        a.text("PHPB MOBILE DATA", 0.02, 0.01, 0.6, 0.09, "bold", "ffffff", "l")
        a.lines(0.04, 0.16, 0.6, 0.9, 12, "7ab0e8")
        a.box(0.66, 0.16, 0.96, 0.5, "33424f")
        a.box(0.66, 0.6, 0.96, 0.74, "a5161b")
        a.text("WANTED", 0.68, 0.61, 0.94, 0.73, "bold", "ffffff")
    elif name == "gps_screen":
        a.box(0, 0, 1, 1, "20303a")
        a.poly([(0.44, 0), (0.56, 0), (0.8, 1), (0.2, 1)], "46565f")
        a.poly([(0.48, 0.2), (0.52, 0.2), (0.6, 1), (0.4, 1)], "e0398b")
        a.box(0, 0, 0.36, 0.3, "0d5c3a")
        a.text("0.4 MI", 0.03, 0.04, 0.33, 0.26, "bold", "ffffff")
    elif name == "radio_cd":
        a.box(0, 0, 1, 1, "0c1118")
        a.text("98.6 KDMP", 0.2, 0.15, 0.85, 0.6, "mono", "5ad1ff")
        a.text("NOW: RUSTBUCKET", 0.2, 0.62, 0.85, 0.9, "mono", "5ad1ff")
    elif name == "vend_snacks":
        for j in range(6):
            y = 0.03 + j * 0.16
            a.box(0.02, y + 0.13, 0.98, y + 0.145, "8a8f92")
            for i in range(6):
                b = r.choice(BAGS[:6] + BOXES[:3])
                c = PAL[b[4]]
                x = 0.04 + i * 0.157
                a.box(x, y, x + 0.12, y + 0.125, c[0], r=0.02)
                a.text(b[1], x + 0.008, y + 0.02, x + 0.112, y + 0.07, b[5], clear(c, c[0]))
                a.box(x + 0.02, y + 0.08, x + 0.1, y + 0.115, c[3])
                a.text("%s%d" % ("ABCDEF"[j], i + 1), x + 0.03, y + 0.128, x + 0.09, y + 0.148, "bold", "ffffff")
    return a.done()


# -------------------------------------------------------------------------------------------------------------- sheets
def prints_of(sheet):
    if sheet in ("books", "books2"):
        off = 0 if sheet == "books" else 48
        out = []
        for i, b in enumerate(BOOKS[off:off + 48]):
            out.append(("book_%d" % (i + off), cover(b, i + off)))
            out.append(("spine_%d" % (i + off), spine(b, i + off)))
        return out
    if sheet == "goods":
        out = [(b[0], carton(b, i)) for i, b in enumerate(BOXES)]
        out += [(b[0], carton(b, i + 40, 150, 200)) for i, b in enumerate(BAGS)]
        out += [(b[0], wrap(b, i, 300, 130)) for i, b in enumerate(CANS)]
        out += [(b[0], wrap(b, i + 40, 280, 120)) for i, b in enumerate(LABELS)]
        out += [(p[0], pack(p, i)) for i, p in enumerate(PACKS)]
        return out
    if sheet == "papers":
        out = [("record_%d" % i, sleeve(r, i)) for i, r in enumerate(RECORDS)]
        out += [("poster_%d" % i, poster(p, i)) for i, p in enumerate(POSTERS)]
        out += [("mag_%d" % i, magazine(m, i)) for i, m in enumerate(MAGS)]
        return out
    if sheet == "letters":
        return [(k, paper_front(k, i)) for i, k in enumerate(PAPERS)]
    if sheet == "signs":
        return [(k, sign(k, i)) for i, k in enumerate(SIGNS)]
    if sheet == "screens":
        return [(k, screen(k, i)) for i, k in enumerate(SCREENS)]
    raise KeyError(sheet)


def shelve(prints, layer, table):
    """Shelves of falling height with 4 px of bleed around each."""
    im = Image.new("RGB", (SIZE, SIZE), (128, 128, 128))
    shelves, y, pad = [], 0, 4                 # [x reached, y, height]
    for name, p in sorted(prints, key=lambda q: -q[1].height):
        w, h = p.size
        on_ = next((k for k in shelves if k[0] + w + pad * 2 <= SIZE and k[2] >= h + pad * 2), None)
        if on_ is None:
            on_ = [0, y, h + pad * 2]
            shelves.append(on_)
            y += on_[2]
            if y > SIZE:
                raise SystemExit("sheet %s is full at %s" % (SHEETS[layer], name))
        x, top = on_[0], on_[1]
        im.paste(p.resize((w + pad * 2, h + pad * 2)), (x, top))
        im.paste(p, (x + pad, top + pad))
        table[name] = [layer, *(round(v / SIZE, 6) for v in (x + pad, top + pad, x + pad + w, top + pad + h)), w, h]
        on_[0] += w + pad * 2
    print("%-8s %3d prints, %d%% of the sheet" % (SHEETS[layer], len(prints), 100 * y / SIZE), flush=True)
    return im


if __name__ == "__main__":
    random.seed(4)
    table = {}
    if os.path.exists(TABLE):
        with open(TABLE, encoding="utf-8") as f:
            table = json.load(f)
    for s in sys.argv[1:] or SHEETS[:7]:
        layer = SHEETS.index(s)
        table = {k: v for k, v in table.items() if v[0] != layer}
        im = shelve(prints_of(s), layer, table)
        rgba = im.convert("RGBA")
        rgba.save(os.path.join(OUT, "p_%s_c.png" % s), optimize=True)
        n = Image.new("RGBA", (64, 64), (128, 128, 128, 255))          # flat, half rough: the model says how glossy it is
        n.save(os.path.join(OUT, "p_%s_n.png" % s))
    with open(TABLE, "w", encoding="utf-8", newline="\n") as f:
        json.dump(dict(sorted(table.items())), f, separators=(",", ":"))
