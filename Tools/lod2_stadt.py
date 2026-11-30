#!/usr/bin/env python3
"""Liest die amtlichen LoD2-Kacheln (CityGML, Bayerische Vermessungsverwaltung, CC BY 4.0)
fuer ganz Landsberg und schreibt sie im Format lalaberg-lod2-surfaces-v1 nach
Content/SourceData/Geodaten/Stadt/lod2-stadt-game.json - dasselbe Format wie der
Hauptplatz-Ausschnitt (Tools/lod2_gebaeude.py liest beide).

    python Tools/lod2_stadt.py <ordner mit *.gml> [<weitere ordner> ...]

Koordinaten wie in GTA LaLaBerg/tools/phase9-geodata.py: Spiel-x Ost, z Sued in Metern um
48.0487 N / 10.8689 E, y absolute Hoehe (DHHN2016). Behalten wird jedes Gebaeude, das die
Spielstadt beruehrt (Godot -3500..2000 / -2000..4500 m).
"""
import json
import math
import sys
import xml.etree.ElementTree as ET
from collections import Counter
from pathlib import Path

WURZEL = Path(__file__).resolve().parent.parent
ZIEL = WURZEL / "Content" / "SourceData" / "Geodaten" / "Stadt" / "lod2-stadt-game.json"

LAT0, LON0 = 48.04870, 10.86890
M_PER_DEG_LAT, M_PER_DEG_LON = 111191.2, 74560.7
# Godot-Stadtgrenzen (Sektoren) in Spielkoordinaten: x + 605, z - 100.
GRENZEN = {"xMin": -3500.0 + 605, "xMax": 2000.0 + 605, "zMin": -2000.0 - 100, "zMax": 4500.0 - 100}

A, F, K0 = 6378137.0, 1.0 / 298.257223563, 0.9996
E2 = F * (2.0 - F)
EP2 = E2 / (1.0 - E2)
LON_CM = math.radians(9.0)


def utm32_to_wgs84(easting, northing):
    x = easting - 500000.0
    m = northing / K0
    mu = m / (A * (1 - E2 / 4 - 3 * E2**2 / 64 - 5 * E2**3 / 256))
    e1 = (1 - math.sqrt(1 - E2)) / (1 + math.sqrt(1 - E2))
    phi1 = (mu + (3 * e1 / 2 - 27 * e1**3 / 32) * math.sin(2 * mu)
            + (21 * e1**2 / 16 - 55 * e1**4 / 32) * math.sin(4 * mu)
            + (151 * e1**3 / 96) * math.sin(6 * mu) + (1097 * e1**4 / 512) * math.sin(8 * mu))
    s1, c1_, t_ = math.sin(phi1), math.cos(phi1), math.tan(phi1)
    n1 = A / math.sqrt(1 - E2 * s1 * s1)
    r1 = A * (1 - E2) / (1 - E2 * s1 * s1) ** 1.5
    t1, c1 = t_ * t_, EP2 * c1_ * c1_
    d = x / (n1 * K0)
    lat = phi1 - (n1 * t_ / r1) * (d * d / 2 - (5 + 3 * t1 + 10 * c1 - 4 * c1 * c1 - 9 * EP2) * d**4 / 24
                                   + (61 + 90 * t1 + 298 * c1 + 45 * t1 * t1 - 252 * EP2 - 3 * c1 * c1) * d**6 / 720)
    lon = LON_CM + (d - (1 + 2 * t1 + c1) * d**3 / 6
                    + (5 - 2 * c1 + 28 * t1 - 3 * c1 * c1 + 8 * EP2 + 24 * t1 * t1) * d**5 / 120) / c1_
    return math.degrees(lat), math.degrees(lon)


def utm32_to_game(e, n):
    lat, lon = utm32_to_wgs84(e, n)
    return (lon - LON0) * M_PER_DEG_LON, -(lat - LAT0) * M_PER_DEG_LAT


def name(tag):
    return tag.rsplit("}", 1)[-1]


def text(el, feld):
    for c in el.iter():
        if name(c.tag) == feld and c.text:
            return c.text.strip()
    return None


def poslist(t):
    v = [float(x) for x in t.split()]
    if len(v) >= 9 and len(v) % 3 == 0:
        return [(v[i], v[i + 1], v[i + 2]) for i in range(0, len(v), 3)]
    return []


def main():
    quellen = sorted({p for ordner in sys.argv[1:] for p in Path(ordner).glob("*.gml")}, key=lambda p: p.name)
    gesehen = set()
    gebaeude, flaechen = [], Counter()
    for q in quellen:
        if q.name in gesehen:
            continue
        gesehen.add(q.name)
        n0 = len(gebaeude)
        for _ev, m in ET.iterparse(q, events=("end",)):
            if name(m.tag) != "cityObjectMember":
                continue
            # Teile (BuildingPart) einzeln: jedes mit eigenem Dach.
            teile = [n for n in m.iter() if name(n.tag) == "BuildingPart"]
            if not teile:
                teile = [n for n in m.iter() if name(n.tag) == "Building"][:1]
            for b in teile:
                fl, xs, zs = [], [], []
                for s in b.iter():
                    typ = name(s.tag)
                    if typ not in ("GroundSurface", "WallSurface", "RoofSurface"):
                        continue
                    ringe = []
                    for p in s.iter():
                        if name(p.tag) != "posList" or not p.text:
                            continue
                        roh = poslist(p.text)
                        if len(roh) < 3:
                            continue
                        r = []
                        for e, nn, h in roh:
                            x, z = utm32_to_game(e, nn)
                            r.append([round(x, 3), round(h, 3), round(z, 3)])
                            xs.append(x)
                            zs.append(z)
                        ringe.append(r)
                    if ringe:
                        fl.append({"type": typ, "rings": ringe})
                        flaechen[typ] += len(ringe)
                if not xs:
                    continue
                gr = [min(xs), min(zs), max(xs), max(zs)]
                if gr[2] < GRENZEN["xMin"] or gr[0] > GRENZEN["xMax"] or gr[3] < GRENZEN["zMin"] or gr[1] > GRENZEN["zMax"]:
                    continue
                if not any(f["type"] == "GroundSurface" for f in fl):
                    continue
                props = {k: v for k in ("function", "roofType", "measuredHeight") if (v := text(b, k)) is not None}
                gebaeude.append({"id": b.attrib.get("{http://www.opengis.net/gml}id"), "sourceTile": q.name,
                                 "bounds": [round(v, 3) for v in gr], "properties": props, "surfaces": fl})
            m.clear()
        print(f"{q.name}: {len(gebaeude) - n0} Gebaeude")
    ZIEL.parent.mkdir(parents=True, exist_ok=True)
    ZIEL.write_text(json.dumps({
        "format": "lalaberg-lod2-surfaces-v1",
        "coordinateSystem": {"x": "east in game meters", "y": "absolute DHHN2016 height in meters",
                             "z": "south in game meters", "originWgs84": {"lat": LAT0, "lon": LON0}},
        "selection": {"gameBounds": GRENZEN, "keepWholeIntersectingBuildings": True},
        "stats": {"buildingCount": len(gebaeude), "surfaceTypes": dict(flaechen)},
        "buildings": gebaeude}, separators=(",", ":")), encoding="utf-8")
    print(f"{len(gebaeude)} Gebaeude -> {ZIEL} ({ZIEL.stat().st_size / 1e6:.1f} MB)")


if __name__ == "__main__":
    main()
