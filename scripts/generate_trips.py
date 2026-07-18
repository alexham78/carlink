#!/usr/bin/env python3
"""
CarLink synthetic trip generator (v2 — real street routing via OSRM).

Every trip's polyline follows actual roads: geometries are fetched once per
origin->destination pair from the public OSRM server (OpenStreetMap data),
then reused across trips with per-trip GPS jitter. Distances and baseline
durations are OSRM's real driving values, so mileage, speeds, and route
economics are internally consistent.

PLANTED STORIES (what the Gemma demo questions surface):
  STORY 1: Fuel economy degrades ~8% over the 60 days (clogged air filter
           narrative): MPG down, LTFT 2%->8.5%, warm-up 90s->160s, idle up.
  STORY 2: Two real routes to work; the freeway corridor is faster but
           thirstier than the surface route. User takes the freeway ~70%.
  STORY 3: Hard-braking cluster on the freeway corridor in the 7:40-8:15
           window (the civic-export showpiece).
  STORY 4: Saturday Costco run, ~85% to the same warehouse (place intel).
  STORY 5: Late departures (>=7:50) -> more hard brakes + worse MPG.

Needs internet at GENERATION time only (OSRM + optional Nominatim geocoding);
the app itself stays fully offline.

Usage:  python generate_trips.py          # writes ../assets/trips.json
"""

import json
import math
import random
import sys
import time
import urllib.parse
import urllib.request
from datetime import datetime, timedelta

random.seed(42)

DAYS = 60
END = datetime(2026, 7, 17, 23, 59)   # yesterday, relative to demo day
START = END - timedelta(days=DAYS)
FUEL_PRICE = 4.65  # $/gal baseline, SoCal

# ---- Named places ----------------------------------------------------------
# Either give an address (geocoded via Nominatim at run time) or lat/lng.
# NOTE: "Home" should be a plausible address, NOT anyone's real home — the
# repo and screenshots are public.
PLACES = {
    "Home":          {"address": "4790 Irvine Blvd, Irvine, CA 92620"},
    "Office":        {"address": "9738 Garden Grove Blvd, Garden Grove, CA"},
    "Costco Tustin": {"address": "2655 El Camino Real, Tustin, CA 92782"},
    "Target Irvine": {"address": "13200 Jamboree Rd, Irvine, CA"},
    "Kura Sushi":    {"address": "2700 Alton Pkwy, Irvine, CA"},
    "Gym":           {"address": "6400 Irvine Blvd, Irvine, CA 92620"},
    "Trader Joe's":  {"address": "6222 Irvine Blvd, Irvine, CA 92620"},
    # STORY 6: the lapsed routine — regular Sunday visits that quietly stop
    # partway through the window ("maybe call them?").
    "Mom & Dad's":   {"address": "2043 E Chapman Ave, Orange, CA"},
}

UA = {"User-Agent": "carlink-hackathon-generator/1.0"}


def http_json(url):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def geocode(name, address):
    """Nominatim address -> (lat, lng). Free, 1 req/s etiquette."""
    q = urllib.parse.quote(address)
    url = f"https://nominatim.openstreetmap.org/search?q={q}&format=json&limit=1"
    hits = http_json(url)
    if not hits:
        sys.exit(f"geocode failed for {name}: {address!r}")
    time.sleep(1.1)
    return float(hits[0]["lat"]), float(hits[0]["lon"])


def resolve_places():
    for name, p in PLACES.items():
        if p.get("address"):
            p["lat"], p["lng"] = geocode(name, p["address"])
            print(f"  {name}: {p['address']} -> {p['lat']:.5f},{p['lng']:.5f}")
        elif p.get("lat") is None:
            sys.exit(f"{name}: needs an address or lat/lng")


def osrm_routes(a, b, want_alternatives=False):
    """Real driving route(s) a->b: list of (polyline, miles, minutes, name)."""
    coords = f"{a['lng']},{a['lat']};{b['lng']},{b['lat']}"
    alt = "true" if want_alternatives else "false"
    url = (f"https://router.project-osrm.org/route/v1/driving/{coords}"
           f"?overview=full&geometries=geojson&alternatives={alt}&steps=true")
    data = http_json(url)
    if data.get("code") != "Ok":
        sys.exit(f"OSRM error for {coords}: {data.get('code')}")
    out = []
    for route in data["routes"]:
        pts = [[round(lat, 6), round(lng, 6)]
               for lng, lat in route["geometry"]["coordinates"]]
        # Name the route by its longest step (the dominant road).
        best, best_len = "local streets", 0
        for leg in route["legs"]:
            for step in leg["steps"]:
                nm = step.get("name") or step.get("ref") or ""
                if nm and step["distance"] > best_len:
                    best, best_len = nm, step["distance"]
        out.append({
            "polyline": pts,
            "miles": route["distance"] / 1609.34,
            "minutes": route["duration"] / 60.0,
            "road": best,
        })
    time.sleep(0.5)  # be polite to the demo server
    return out


def jitter_polyline(pts, sigma=0.00004):
    """Per-trip GPS noise (~4 m) so repeated trips aren't pixel-identical."""
    return [[round(la + random.gauss(0, sigma), 6),
             round(ln + random.gauss(0, sigma), 6)] for la, ln in pts]


def day_frac(d):
    return (d - START).total_seconds() / (END - START).total_seconds()


# ---- fetch real geometries once per OD pair --------------------------------
print("resolving places...")
resolve_places()
P = PLACES

print("fetching OSRM routes...")
commute = osrm_routes(P["Home"], P["Office"], want_alternatives=True)
if len(commute) < 2:
    # No alternative offered: synthesize the surface-street option by routing
    # via a midpoint nudge is overkill — just reuse and warn.
    print("  WARNING: OSRM returned no alternative commute; both route "
          "stories will share geometry")
    commute.append(dict(commute[0]))
fast, slow = commute[0], commute[1]
# The story needs fast+thirsty vs slow+efficient; order by duration.
if fast["minutes"] > slow["minutes"]:
    fast, slow = slow, fast
FAST_NAME = f"{fast['road']} (fast)"
SLOW_NAME = f"{slow['road']} (chill)"
print(f"  commute fast: {FAST_NAME}: {fast['miles']:.1f} mi {fast['minutes']:.0f} min")
print(f"  commute slow: {SLOW_NAME}: {slow['miles']:.1f} mi {slow['minutes']:.0f} min")

ROUTES = {
    ("Home", "Office", "fast"): fast,
    ("Home", "Office", "slow"): slow,
    ("Office", "Home", "fast"): osrm_routes(P["Office"], P["Home"])[0],
    ("Home", "Costco Tustin"): osrm_routes(P["Home"], P["Costco Tustin"])[0],
    ("Costco Tustin", "Home"): osrm_routes(P["Costco Tustin"], P["Home"])[0],
    ("Home", "Target Irvine"): osrm_routes(P["Home"], P["Target Irvine"])[0],
    ("Target Irvine", "Home"): osrm_routes(P["Target Irvine"], P["Home"])[0],
    ("Home", "Kura Sushi"): osrm_routes(P["Home"], P["Kura Sushi"])[0],
    ("Kura Sushi", "Home"): osrm_routes(P["Kura Sushi"], P["Home"])[0],
    ("Home", "Gym"): osrm_routes(P["Home"], P["Gym"])[0],
    ("Gym", "Home"): osrm_routes(P["Gym"], P["Home"])[0],
    ("Home", "Trader Joe's"): osrm_routes(P["Home"], P["Trader Joe's"])[0],
    ("Trader Joe's", "Home"): osrm_routes(P["Trader Joe's"], P["Home"])[0],
    ("Home", "Mom & Dad's"): osrm_routes(P["Home"], P["Mom & Dad's"])[0],
    ("Mom & Dad's", "Home"): osrm_routes(P["Mom & Dad's"], P["Home"])[0],
}
for key, r in ROUTES.items():
    print(f"  {key}: {r['miles']:.1f} mi, {r['minutes']:.0f} min via {r['road']}")

TRIPS = []
_tid = 0


def make_trip(depart, origin, dest, route, route_name, base_mpg,
              hard_brakes=0, idle_min=None, tag="", congestion=(0.95, 1.15)):
    """`congestion` scales OSRM's free-flow duration: rush-hour commutes pass
    per-route ranges (STORY 2: the corridors congest differently, which is
    why the fast route is worth its extra fuel)."""
    global _tid
    _tid += 1
    f = day_frac(depart)

    # STORY 1: efficiency degradation ~8% across the window
    mpg = base_mpg * (1.0 - 0.08 * f) * random.uniform(0.96, 1.04)

    dist = route["miles"] * random.uniform(0.99, 1.01)
    duration_min = route["minutes"] * random.uniform(*congestion)
    fuel_gal = dist / mpg
    avg_speed = dist / (duration_min / 60)

    if idle_min is None:
        idle_min = random.uniform(0.5, 1.5) + 1.2 * f  # STORY 1b

    TRIPS.append({
        "id": _tid,
        "start_time": depart.isoformat(),
        "end_time": (depart + timedelta(minutes=duration_min)).isoformat(),
        "origin": origin,
        "destination": dest,
        "route_name": route_name,
        "tag": tag,
        "distance_mi": round(dist, 2),
        "duration_min": round(duration_min, 1),
        "avg_speed_mph": round(avg_speed, 1),
        "max_speed_mph": round(avg_speed * random.uniform(1.4, 1.7), 1),
        "mpg": round(mpg, 1),
        "fuel_gal": round(fuel_gal, 3),
        "fuel_cost_usd": round(fuel_gal * FUEL_PRICE, 2),
        "idle_min": round(idle_min, 1),
        "hard_braking_events": hard_brakes,
        "obd": {
            "avg_rpm": int(random.uniform(1600, 2100) + 250 * (avg_speed > 45)),
            "coolant_warmup_s": int(90 + 70 * f + random.uniform(-10, 10)),
            "battery_v": round(random.uniform(13.9, 14.4) - 0.15 * f, 2),
            "long_term_fuel_trim_pct": round(2.0 + 6.5 * f + random.uniform(-0.8, 0.8), 1),
            "avg_throttle_pct": round(random.uniform(14, 26), 1),
        },
        "polyline": jitter_polyline(route["polyline"]),
    })


d = START
while d <= END:
    weekday = d.weekday()  # 0=Mon
    if weekday < 5:
        # ---- AM commute: STORY 2 route choice, STORY 3 braking, STORY 5 late
        depart = d.replace(hour=7, minute=random.randint(40, 58))
        late = depart.minute >= 50
        if random.random() < 0.7:
            # Fast corridor: light congestion, but braking cluster — worse
            # when running late
            brakes = random.choice([3, 4, 5]) if late else random.choice([2, 3])
            make_trip(depart, "Home", "Office",
                      ROUTES[("Home", "Office", "fast")], FAST_NAME,
                      base_mpg=27.5 * (0.94 if late else 1.0),
                      hard_brakes=brakes, tag="commute_am",
                      congestion=(1.02, 1.22))
        else:
            # Chill corridor: heavier AM congestion (~4-6 min slower) but
            # smooth driving and better economy
            make_trip(depart, "Home", "Office",
                      ROUTES[("Home", "Office", "slow")], SLOW_NAME,
                      base_mpg=31.5,
                      hard_brakes=random.choice([0, 0, 1]), tag="commute_am",
                      congestion=(1.28, 1.5))

        # ---- PM commute home
        depart = d.replace(hour=17, minute=random.randint(15, 50))
        make_trip(depart, "Office", "Home",
                  ROUTES[("Office", "Home", "fast")], FAST_NAME,
                  base_mpg=28.5,
                  hard_brakes=random.choice([0, 1, 1, 2]), tag="commute_pm",
                  congestion=(1.1, 1.35))

        # gym some evenings
        if random.random() < 0.35:
            depart = d.replace(hour=19, minute=random.randint(0, 30))
            make_trip(depart, "Home", "Gym", ROUTES[("Home", "Gym")],
                      "surface streets", 24.0, tag="errand")
            make_trip(depart + timedelta(minutes=75), "Gym", "Home",
                      ROUTES[("Gym", "Home")], "surface streets", 24.5,
                      tag="errand")
        # Kura Sushi dinner most Friday nights (lifestyle pattern)
        if weekday == 4 and random.random() < 0.7:
            depart = d.replace(hour=18, minute=random.randint(30, 55))
            make_trip(depart, "Home", "Kura Sushi",
                      ROUTES[("Home", "Kura Sushi")], "surface streets",
                      23.0, tag="errand")
            make_trip(depart + timedelta(minutes=80), "Kura Sushi", "Home",
                      ROUTES[("Kura Sushi", "Home")], "surface streets",
                      23.5, tag="errand")
    else:
        # ---- Weekend: STORY 4 Saturday Costco ritual, Target + groceries
        if weekday == 5:  # Saturday
            depart = d.replace(hour=10, minute=random.randint(0, 45))
            make_trip(depart, "Home", "Costco Tustin",
                      ROUTES[("Home", "Costco Tustin")], "surface streets",
                      25.0, tag="costco")
            make_trip(depart + timedelta(minutes=55), "Costco Tustin", "Home",
                      ROUTES[("Costco Tustin", "Home")], "surface streets",
                      25.5, tag="costco")
        if random.random() < 0.45:
            depart = d.replace(hour=13, minute=random.randint(0, 30))
            make_trip(depart, "Home", "Target Irvine",
                      ROUTES[("Home", "Target Irvine")], "surface streets",
                      24.0, tag="errand")
            make_trip(depart + timedelta(minutes=45), "Target Irvine", "Home",
                      ROUTES[("Target Irvine", "Home")], "surface streets",
                      24.5, tag="errand")
        if random.random() < 0.6:
            depart = d.replace(hour=14, minute=random.randint(31, 59))
            make_trip(depart, "Home", "Trader Joe's",
                      ROUTES[("Home", "Trader Joe's")], "surface streets",
                      22.0, tag="errand")
            make_trip(depart + timedelta(minutes=40), "Trader Joe's", "Home",
                      ROUTES[("Trader Joe's", "Home")], "surface streets",
                      22.5, tag="errand")
        # STORY 6: Sunday visits to Mom & Dad's for the first ~55% of the
        # window (roughly weekly), then they quietly stop.
        if weekday == 6 and day_frac(d) < 0.55 and random.random() < 0.85:
            depart = d.replace(hour=16, minute=random.randint(0, 30))
            make_trip(depart, "Home", "Mom & Dad's",
                      ROUTES[("Home", "Mom & Dad's")], "surface streets",
                      26.0, tag="errand")
            make_trip(depart + timedelta(minutes=95), "Mom & Dad's", "Home",
                      ROUTES[("Mom & Dad's", "Home")], "surface streets",
                      26.5, tag="errand")
    d += timedelta(days=1)

TRIPS.sort(key=lambda t: t["start_time"])

out = {
    "generated_at": datetime.now().isoformat(),
    "attribution": "route geometry (c) OpenStreetMap contributors, via OSRM",
    "fuel_price_usd_per_gal": FUEL_PRICE,
    "places": [{"name": n, "lat": p["lat"], "lng": p["lng"]}
               for n, p in PLACES.items()],
    "trips": TRIPS,
}

with open("../assets/trips.json", "w") as f:
    json.dump(out, f)

# ---- sanity report ---------------------------------------------------------
fast_am = [t for t in TRIPS if t["tag"] == "commute_am" and t["route_name"] == FAST_NAME]
slow_am = [t for t in TRIPS if t["tag"] == "commute_am" and t["route_name"] == SLOW_NAME]
late_am = [t for t in TRIPS if t["tag"] == "commute_am"
           and (datetime.fromisoformat(t["start_time"]).minute >= 50
                or datetime.fromisoformat(t["start_time"]).hour >= 8)]
early_am = [t for t in TRIPS if t["tag"] == "commute_am" and t not in late_am]


def avg(xs):
    return sum(xs) / len(xs) if xs else 0


print(f"\ntrips: {len(TRIPS)}")
print(f"{FAST_NAME} AM: n={len(fast_am)}  {avg([t['duration_min'] for t in fast_am]):.1f} min  "
      f"{avg([t['mpg'] for t in fast_am]):.1f} mpg  "
      f"{avg([t['hard_braking_events'] for t in fast_am]):.1f} brakes/trip  "
      f"${avg([t['fuel_cost_usd'] for t in fast_am]):.2f}/trip")
print(f"{SLOW_NAME} AM: n={len(slow_am)}  {avg([t['duration_min'] for t in slow_am]):.1f} min  "
      f"{avg([t['mpg'] for t in slow_am]):.1f} mpg  "
      f"${avg([t['fuel_cost_usd'] for t in slow_am]):.2f}/trip")
print(f"late (>=7:50) brakes {avg([t['hard_braking_events'] for t in late_am]):.1f} "
      f"vs on-time {avg([t['hard_braking_events'] for t in early_am]):.1f}")
mpg_first = avg([t["mpg"] for t in TRIPS[:40]])
mpg_last = avg([t["mpg"] for t in TRIPS[-40:]])
print(f"MPG first/last window: {mpg_first:.1f} -> {mpg_last:.1f} "
      f"({(mpg_last - mpg_first) / mpg_first * 100:+.1f}%)")
mom = [t for t in TRIPS if t["destination"] == "Mom & Dad's"]
if mom:
    last_mom = datetime.fromisoformat(mom[-1]["start_time"])
    print(f"Mom & Dad's: {len(mom)} visits, last {last_mom.date()} "
          f"({(END - last_mom).days} days before demo day)")
