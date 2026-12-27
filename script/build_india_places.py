#!/usr/bin/env python3
"""Builds config/india_places.tsv: every Indian city and town we can name, for the town boxes.

Sources (both free to use with credit, shown on the Ride services page and in the README):
  * GeoNames cities1000 via the npm package all-the-cities (CC BY 4.0): population and map points
  * countries-states-cities-database by dr5hn (ODbL 1.0): towns with their state
Our own riding stops (config/indian_places.yml: Keylong, Jispa, Sarchu...) are added by the app at load time.

Usage: python3 script/build_india_places.py geonames_in.json csc_in.json > config/india_places.tsv
  geonames_in.json: [{name, alt, admin, pop, lat, lng}] for country IN
  csc_in.json:      [{name, state, lat, lng}] for India
"""
import json, math, sys, unicodedata
from collections import Counter, defaultdict

# Old or other names → the name riders see. The other name stays searchable.
RENAMES = {
    "Cuddapah": "Kadapa", "Trichur": "Thrissur", "Bangalore": "Bengaluru", "Bombay": "Mumbai",
    "Madras": "Chennai", "Calcutta": "Kolkata", "Mysore": "Mysuru", "Mangalore": "Mangaluru",
    "Trivandrum": "Thiruvananthapuram", "Cochin": "Kochi", "Pondicherry": "Puducherry",
    "Gurgaon": "Gurugram", "Allahabad": "Prayagraj", "Baroda": "Vadodara", "Calicut": "Kozhikode",
    "Benares": "Varanasi", "Belgaum": "Belagavi", "Hubli": "Hubballi", "Gulbarga": "Kalaburagi",
    "Bijapur": "Vijayapura", "Shimoga": "Shivamogga", "Tumkur": "Tumakuru", "Bellary": "Ballari",
    "Tiruchchirappalli": "Tiruchirappalli", "Tuticorin": "Thoothukudi", "Poona": "Pune", "Simla": "Shimla",
    "Kyelang": "Keylong", "Alleppey": "Alappuzha", "Quilon": "Kollam", "Palghat": "Palakkad",
    "Cannanore": "Kannur", "Tellicherry": "Thalassery", "Ootacamund": "Ooty", "Udhagamandalam": "Ooty",
    "Conjeeveram": "Kanchipuram", "Tanjore": "Thanjavur", "Gauhati": "Guwahati", "Jubbulpore": "Jabalpur",
    "Waltair": "Visakhapatnam", "Vizagapatam": "Visakhapatnam", "Rajahmundry": "Rajamahendravaram",
    "Nasik": "Nashik", "Ahmadabad": "Ahmedabad", "Ahmadnagar": "Ahmednagar", "Panjim": "Panaji",
    "Dharamsala": "Dharamshala", "Mercara": "Madikeri", "Chikmagalur": "Chikkamagaluru",
    "Gurgaon City": "Gurugram", "New Delhi": "New Delhi",
}
EXTRA_ALIASES = {"Visakhapatnam": ["Vizag"], "Tiruchirappalli": ["Trichy"], "Varanasi": ["Banaras", "Kashi"],
                 "Rajamahendravaram": ["Rajahmundry"], "Puducherry": ["Pondy"], "Thiruvananthapuram": ["TVM"]}


def plain(text):
    text = unicodedata.normalize("NFKD", text)
    return "".join(ch for ch in text if not unicodedata.combining(ch)).replace("`", "'").strip()


def km(a, b):
    lat1, lng1, lat2, lng2 = map(math.radians, (a[0], a[1], b[0], b[1]))
    h = math.sin((lat2 - lat1) / 2) ** 2 + math.cos(lat1) * math.cos(lat2) * math.sin((lng2 - lng1) / 2) ** 2
    return 6371 * 2 * math.asin(math.sqrt(h))


geonames = json.load(open(sys.argv[1]))
csc = json.load(open(sys.argv[2]))

# Grid of the state-named towns to find the nearest one quickly.
grid = defaultdict(list)
for town in csc:
    grid[(round(town["lat"]), round(town["lng"]))].append(town)

def nearest(lat, lng):
    best = None
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            for town in grid[(round(lat) + dy, round(lng) + dx)]:
                d = km((lat, lng), (town["lat"], town["lng"]))
                if best is None or d < best[0]:
                    best = (d, town)
    return best

# GeoNames only has state codes: learn which state each code is from the nearest named towns.
votes = defaultdict(Counter)
for town in geonames:
    hit = nearest(town["lat"], town["lng"])
    if hit and hit[0] < 40:
        votes[town["admin"]][hit[1]["state"]] += 1
state_of_code = {code: counter.most_common(1)[0][0] for code, counter in votes.items()}

places = {}  # (name lower, state) → record

def add(name, state, lat, lng, pop, aliases):
    name = plain(name)
    if not name or not state:
        return
    if name in RENAMES and RENAMES[name] != name:
        aliases = aliases | {name}
        name = RENAMES[name]
    aliases = {plain(a) for a in aliases if a and plain(a).lower() != name.lower()}
    aliases |= set(EXTRA_ALIASES.get(name, []))
    aliases |= {old for old, new in RENAMES.items() if new == name and old != name}
    key = (name.lower(), state)
    if key in places:
        place = places[key]
        place["aliases"] |= aliases
        if pop and pop > place["pop"]:  # GeoNames has the better point and the population
            place.update(lat=lat, lng=lng, pop=pop)
    else:
        places[key] = dict(name=name, state=state, lat=lat, lng=lng, pop=pop or 0, aliases=aliases)

for town in geonames:
    state = state_of_code.get(town["admin"])
    if not state:
        hit = nearest(town["lat"], town["lng"])
        state = hit[1]["state"] if hit else None
    add(town["name"], state, town["lat"], town["lng"], town["pop"], {town["alt"]} if town["alt"] else set())
for town in csc:
    add(town["name"], town["state"], town["lat"], town["lng"], 0, set())

print("# name\tstate\tlat\tlng\tpopulation\tother names (|). Built by script/build_india_places.py — GeoNames (CC BY 4.0), countries-states-cities-database (ODbL 1.0)")
for place in sorted(places.values(), key=lambda p: (-p["pop"], p["name"])):
    print("\t".join([place["name"], place["state"], f'{place["lat"]:.5f}', f'{place["lng"]:.5f}', str(place["pop"]),
                     "|".join(sorted(place["aliases"]))]))
