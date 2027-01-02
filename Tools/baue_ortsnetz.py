"""Straßennetz von Unterdießen für Navi und Streifen, dazu die B 17 auf der Übersichtskarte.

Aufruf nach baue_bahnflur.py und baue_b17.py:  python Tools/baue_ortsnetz.py
Lage nach OpenStreetMap (bahnflur_quellen/unterdiessen.json, ODbL), Höhen aus den Flurkacheln.
Die Straßen selbst liegen dort schon als Belag auf dem Boden, hier entstehen nur Knoten und Kanten.
Schreibt strecke/ortsnetz.json: p = x, z, y in cm, e = von, nach (gerichtet), b17 = Knoten am Ende der LL 18.
"""
import json

import numpy as np
from PIL import Image, ImageDraw

import baue_b17 as b

JE = 24.0
KARTE = b.STRECKE / "fuchstal/navi.rgb"
ECKE = (-5355, -1160)          # karte.gd, _lade_atlas()
BELAG = (203, 190, 162)


def netz():
    wege = json.loads((b.WURZEL / "Tools/bahnflur_quellen/unterdiessen.json").read_text("utf8"))["wege"]
    plan = json.loads((b.STRECKE / "b17.json").read_text("utf8"))
    k = b.Kacheln()
    # Das Bett der B 17 ändert einzelne Flurpunkte (b17.gd, anschliessen).
    for name, punkte in plan["flur"].items():
        x, z = map(int, name.split("_"))
        for nr, h in zip(punkte[::2], punkte[1::2]):
            k.h[(z - 1780) // 8 + int(nr) // 51, (x + 5355) // 8 + int(nr) % 51] = h * .001
    p, e, nummer = [], [], {}

    def knoten(x, z, kennung=None):
        if kennung is not None and kennung in nummer:
            return nummer[kennung]
        p.append((x, z))
        if kennung is not None:
            nummer[kennung] = len(p) - 1
        return len(p) - 1

    for w in wege:
        alt = None
        for kennung, x, z in w["p"]:
            neu = knoten(x, z, kennung)
            if alt is not None:
                a, c = np.array(p[alt]), np.array((x, z))
                n = max(1, int(np.ceil(np.hypot(*(c - a)) / JE)))
                kette = [alt] + [knoten(*(a + (c - a) * i / n)) for i in range(1, n)] + [neu]
                for u, v in zip(kette, kette[1:]):
                    e.append((u, v))
                    if not w["einbahn"]:
                        e.append((v, u))
            alt = neu
    p = np.array(p)
    y = b.dreieck(k.h, (p[:, 0] + 5355) / 8, (p[:, 1] - 1780) / 8)
    # Nur was von der LL 18 aus erreichbar ist und wieder zurückführt.
    ll = next(z for z in plan["zuege"] if z["name"] == "LL 18")
    ende = np.array(ll["p"][:2]) / 100
    start = int(np.hypot(*(p - ende).T).argmin())
    assert np.hypot(*(p[start] - ende)) < 3, "LL 18 endet nicht am Ortsnetz"

    def erreicht(kanten):
        nach = {}
        for u, v in kanten:
            nach.setdefault(u, []).append(v)
        da, offen = {start}, [start]
        while offen:
            for v in nach.get(offen.pop(), []):
                if v not in da:
                    da.add(v)
                    offen.append(v)
        return da

    gut = sorted((erreicht(e) & erreicht([(v, u) for u, v in e])) - set(np.flatnonzero(np.isnan(y)).tolist()))
    neu = {g: i for i, g in enumerate(gut)}
    kanten = [(neu[u], neu[v]) for u, v in e if u in neu and v in neu]
    cm = np.rint(np.c_[p[gut], y[gut]] * 100).astype(int)
    aus = {"p": cm.ravel().tolist(), "e": [i for q in kanten for i in q], "b17": neu[start]}
    (b.STRECKE / "ortsnetz.json").write_text(json.dumps(aus, separators=(",", ":")), "utf8", newline="\n")
    print("Ortsnetz:", len(gut), "von", len(p), "Knoten,", len(kanten), "Kanten, Höhe", cm[:, 2].min() / 100, "bis", cm[:, 2].max() / 100)
    return plan, wege


def karte(plan):
    """Die Karte zeigt östlich von X -2280 nur Wiese. Mehrfaches Zeichnen ändert nichts mehr."""
    bild = Image.open(KARTE).convert("RGB")
    d = ImageDraw.Draw(bild)
    for z in plan["zuege"]:
        q = np.array(z["p"]).reshape(-1, 2) / 100
        d.line([tuple((r - ECKE) / 3) for r in q], fill=BELAG, width=3 if max(z["h"]) > 300 else 2)
    # Bahnübergang zwischen LL 18 und Bahnhofstraße
    d.line([tuple((np.array(r) - ECKE) / 3) for r in [(-2177.5, 7588.6), (-2240, 7612), (-2290, 7628)]], fill=BELAG, width=3)
    with open(KARTE, "wb") as f:
        bild.save(f, "PNG", optimize=True)
    print("Karte", bild.size, KARTE.stat().st_size)


if __name__ == "__main__":
    plan, _ = netz()
    karte(plan)
