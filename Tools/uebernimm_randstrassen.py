#!/usr/bin/env python3
"""Rechnet einen Overpass-Auszug (out tags geom) in Spielmeter um.

    python -I Tools/uebernimm_randstrassen.py <auszug.json>

Schreibt Content/SourceData/Karte/strassen_rand.json: je Weg Art, Breite in Metern und die
Punkte x, z in Dezimetern. Daten © OpenStreetMap-Mitwirkende, ODbL. Umrechnung wie lod2_stadt.py.
"""
import json
import math
import sys
from pathlib import Path

ZIEL = Path(__file__).resolve().parent.parent / "Content/SourceData/Karte/strassen_rand.json"
BREITE = {"motorway": 11.0, "motorway_link": 5.5, "trunk": 8.0, "secondary": 7.5, "secondary_link": 5.5,
          "tertiary": 7.0, "unclassified": 6.0, "residential": 5.5, "living_street": 5.0, "raceway": 6.0,
          "pedestrian": 5.0, "service": 4.5, "track": 3.5}


def main():
    wege = []
    for e in json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))["elements"]:
        t = e.get("tags", {})
        art = t.get("highway")
        # Tunnel liegen unter dem Gelände, schmale Fußwege wären in der Ferne nicht zu sehen.
        if art not in BREITE or t.get("tunnel") in ("yes", "building_passage"):
            continue
        breite = BREITE[art]
        try:
            breite = min(14.0, max(3.0, float(t["width"])))
        except (KeyError, ValueError):
            pass
        p = []
        for g in e["geometry"]:
            x = (float(g["lon"]) - 10.86890) * 74560.7 - 605
            z = -(float(g["lat"]) - 48.04870) * 111191.2 + 100
            if math.isfinite(x + z):
                p += [round(x * 10), round(z * 10)]
        if len(p) > 3:
            wege.append([art, breite, p])
    ZIEL.write_text(json.dumps({"quelle": "© OpenStreetMap-Mitwirkende, ODbL 1.0, Stand 30.12.2026",
                                "wege": wege}, ensure_ascii=False, separators=(",", ":")) + "\n",
                    encoding="utf-8", newline="\n")
    print(len(wege), "Wege", ZIEL.stat().st_size // 1024, "kB")


if __name__ == "__main__":
    main()
