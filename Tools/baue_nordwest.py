#!/usr/bin/env python3
"""Nordwesten vor der Stadt: Buchloer Straße (St 2054), Autobahnkreisel, A 96, LL 9 und die B 17
vom Kreisel bis an den Stadtrand, dazu Gelände, Felder, Wald und Häuser.

    python Tools/baue_nordwest.py [--quellen ORDNER]

Mit Ordner (terrarium-Kacheln und strassen.json) entstehen zuerst die Auszüge in nordwest_quellen/ neu.
Das Gebiet reicht von X -3355 bis -2165 und von Z -220 bis 1780, drei mal fünf Kacheln im Format des
Fuchstals. Im Osten gilt die Kante der Stadt, im Süden die erste Reihe der Flurkacheln.

Höhen: AWS Terrain Tiles (EU-DEM, Copernicus), Spielhöhe = Höhe - 579,5 m.
Straßen, Nutzung, Häuser: OpenStreetMap-Mitwirkende (ODbL). Die Aufteilung der Felder ist erfunden.

Schreibt nach Godot/strecke/nordwest/
  X_Z.bin/.rgb/.geo   Höhen und Bäume, Flurkarte, Häuser je Kachel
  weite.bin ferne.bin schlaege.bin licht.bin   Fernnetz, Übersicht, Feldkarte, Baumschatten
  plan.json           Straßenzüge wie b17.json, dazu Brücken und Schutzplanken
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import baue_b17 as b17
import baue_bahnflur as flur
import erzeuge_flurweite as weite
from baue_b17 import dreieck, glaette, laenge, naechste, quer, weich

WURZEL = Path(__file__).resolve().parents[1]
STRECKE = WURZEL / "Godot/strecke"
ZIEL = STRECKE / "nordwest"
QUELLEN = WURZEL / "Tools/nordwest_quellen"
NULL = 579.5
X0, X1, Z0, Z1 = -3355, -2155, -220, 1780
STADT = -2165.0
SP, RE = 151, 251
TIEFER = .17
UEBER = 6.3                    # Fahrbahn über Fahrbahn: 4,7 m Durchfahrt, 1,2 m Überbau, Rest Reserve
KREIS, EINBAHN, ZWEI, AUTOBAHN, FELDWEG = "Kreisel", 8, 16, 32, 64

# Name: OSM-Wege in Fahrtrichtung (negativ = umgedreht), halbe Breite, Glättung von Lage und Höhe, Art
ZUEGE = [
    (KREIS, [285515253, 285515247, 285515251, 285515248, 285515254, 285515255, 285515252, 285515249, 151332842, 285515250], 5.25, 6, 60, EINBAHN | ZWEI),
    ("B 17 Süd", [24894494, 305162886, 305162885, 305163390, 256356758], 4.25, 14, 45, 0),
    ("Einfahrt B 17", [39905379], 2.75, 3, 18, EINBAHN),
    ("Ausfahrt B 17", [151332854], 2.75, 3, 18, EINBAHN),
    ("St 2054", [-307610632, -151334282, 151334281, 285515257], 3.5, 6, 30, 0),
    ("Einfahrt St 2054", [151334274], 2.9, 2, 14, EINBAHN),
    ("Ausfahrt St 2054", [151334277], 2.9, 3, 14, EINBAHN),
    ("B 17 nach Augsburg", [151332873, 151332850, 193808430], 4.6, 5, 30, EINBAHN | ZWEI),
    ("B 17 von Augsburg", [1086588898, 80684093, 193808429, 151334285], 4.6, 5, 30, EINBAHN | ZWEI),
    ("LL 9", [-307568664, -907037395, -307610631, -178573974, -178573978, -307610633, -1495962959], 3.25, 8, 50, 0),
    ("A 96 Lindau", [61943746, 285515243, 24893542, 178573949, 178573959, 178573940, 178573968, 178573947, 24893546, 285515242], 5.75, 14, 60, EINBAHN | AUTOBAHN),
    ("A 96 München", [285515241, 285515240, 178573950, 178573965, 178573956, 178573958, 178573939, 178573969, 285515244, 285515239], 5.75, 14, 60, EINBAHN | AUTOBAHN),
    ("Ausfahrt Kreisel West", [650973228, 28726785, 135173941], 2.75, 4, 26, EINBAHN),
    ("Auffahrt Lindau", [39905378, 285515245, 285515246], 2.75, 4, 26, EINBAHN),
    ("Auffahrt München", [151332875, 151332870, 151332869], 2.75, 5, 26, EINBAHN),
    ("Ausfahrt Kreisel Ost", [151332864, 151332871, 151332862, 285515260], 2.75, 5, 26, EINBAHN),
    ("Augsburg nach Lindau", [424501495, 25000228], 2.75, 5, 26, EINBAHN),
    ("München nach Augsburg", [151332863], 2.75, 5, 26, EINBAHN),
    ("Feldwegbrücke", [544210322, 40306564, 40306565], 1.9, 3, 16, FELDWEG),
]
LAENGE = {"Feldwegbrücke": 190}
# OSM knickt diese Einfahrten am Knoten ab. Sie zweigen schon 24 m vorher im Bogen aus der Straße ab.
ABZWEIG = {"Einfahrt B 17": "B 17 Süd", "Einfahrt St 2054": "St 2054"}
# Wer über wem liegt. Alle anderen Berührungen sind Einmündungen auf gleicher Höhe.
OBEN = {("A 96 Lindau", KREIS), ("A 96 München", KREIS), ("A 96 Lindau", "LL 9"), ("A 96 München", "LL 9"),
        ("Auffahrt München", "LL 9"), ("Ausfahrt Kreisel Ost", "LL 9"),
        ("LL 9", "B 17 nach Augsburg"), ("LL 9", "B 17 von Augsburg"), ("Feldwegbrücke", "B 17 Süd")}
# Unter der Feldwegbrücke liegt die B 17 im Einschnitt: Ort und Tiefe unter dem gewachsenen Boden
EINSCHNITT = {"B 17 Süd": ((-2629.5, 804.0), 5.9)}


# --- Quellen --------------------------------------------------------------------------------------

def ziehe_quellen(ordner):
    """Höhenraster und OSM-Auszug des Gebiets. Die Downloads selbst bleiben außerhalb des Projekts."""
    flur.NULL = NULL
    dem = flur.Hoehe(Path(ordner) / "kacheln")
    h = np.array([[dem(X0 + 8 * i, Z0 + 8 * j) for i in range(-6, SP + 6)] for j in range(-6, RE + 6)])
    kern = np.exp(-.5 * (np.arange(-6, 7) * 8 / 15.) ** 2)
    kern /= kern.sum()
    h = np.apply_along_axis(np.convolve, 0, h, kern, "valid")
    h = np.apply_along_axis(np.convolve, 1, h, kern, "valid")
    QUELLEN.mkdir(exist_ok=True)
    np.rint(h * 100).astype("<i2").tofile(QUELLEN / "natur.bin")
    welt = lambda p: (round((p["lon"] - 10.8689) * 74560.7 - 605, 1), round(-(p["lat"] - 48.0487) * 111191.2 + 100, 1))
    gebaut = {abs(k) for z in ZUEGE for k in z[1]}
    strassen, flaechen = {}, []
    for e in json.loads((Path(ordner) / "strassen.json").read_text("utf8"))["elements"]:
        t, g = e.get("tags", {}), [welt(p) for p in e.get("geometry", []) if p]
        if e["id"] in gebaut:
            strassen[str(e["id"])] = g
            continue
        if len(g) < 2 or not any(X0 - 60 < x < X1 + 60 and Z0 - 60 < z < Z1 + 60 for x, z in g):
            continue
        for k in ("landuse", "natural", "building", "highway", "waterway"):
            if k in t:
                flaechen.append([f"{k}={t[k]}", [["outer", g]]])
                break
    # Für die Kulisse rundum (baue_randgelaende.py): grobe Höhen und die Straßen, die dort noch fehlen.
    grob = np.array([[dem(-4300 + 20 * i, -2500 + 20 * j) for i in range(-3, 129)] for j in range(-3, 248)])
    kern = np.exp(-.5 * (np.arange(-3, 4) / 1.3) ** 2)
    kern /= kern.sum()
    grob = np.apply_along_axis(np.convolve, 1, np.apply_along_axis(np.convolve, 0, grob, kern, "valid"), kern, "valid")
    np.rint(grob * 100).astype("<i2").tofile(QUELLEN / "umland.bin")
    from uebernimm_randstrassen import BREITE, ZIEL as RAND
    da = {(w[2][0], w[2][1], w[2][-2], w[2][-1]) for w in json.loads(RAND.read_text("utf8"))["wege"]}
    neu = []
    for e in json.loads((Path(ordner) / "strassen.json").read_text("utf8"))["elements"]:
        art = e.get("tags", {}).get("highway")
        if art not in BREITE or art in ("track", "service") or e["tags"].get("tunnel"):
            continue
        q = [round(v * 10) for p in e["geometry"] if p for v in welt(p)]
        if min(q[::2]) < -43500 or max(q[::2]) > -20000 or (q[0], q[1], q[-2], q[-1]) in da or len(q) < 4:
            continue
        neu.append([art, BREITE[art], q])
    (QUELLEN / "umland_strassen.json").write_text(json.dumps({"quelle": "© OpenStreetMap-Mitwirkende, ODbL 1.0", "wege": neu},
                                                             separators=(",", ":"), ensure_ascii=False), encoding="utf8", newline="\n")
    print("Umland: Höhen %.0f bis %.0f m, %d weitere Wege" % (grob.min(), grob.max(), len(neu)))
    fehlt = gebaut - {int(k) for k in strassen}
    assert not fehlt, fehlt
    (QUELLEN / "osm.json").write_text(json.dumps({
        "quelle": "OpenStreetMap-Mitwirkende, ODbL 1.0. Meter im Spielraster (x Ost, z Süd).",
        "hoehen": "natur.bin: AWS Terrain Tiles (terrarium), EU-DEM mit Mitteln der Europäischen Union (Copernicus); 151 x 251 Punkte, 8 m, Zentimeter",
        "strassen": strassen, "flaechen": flaechen}, ensure_ascii=False, separators=(",", ":")), encoding="utf8", newline="\n")
    print("Quellen:", len(strassen), "Straßenwege,", len(flaechen), "Flächen, Häuser und Wege")


def stadtkante():
    """Boden und Fahrbahn der Stadt an X -2165 und der Boden zehn Meter dahinter."""
    from baue_bahneinschnitt import lese_netz
    d = WURZEL / "Godot/daten"
    boden, strasse, innen = {}, {}, []
    for s in json.loads((d / "sektoren.json").read_text("utf8"))["sektoren"]:
        for a, t in lese_netz(d / "sektoren", s):
            if a["a"] not in ("Ground", "Road") or not len(t):
                continue
            p = t.reshape(-1, 3)
            for _, y, z in p[p[:, 0] == STADT]:
                (boden if a["a"] == "Ground" else strasse)[round(float(z), 2)] = float(y)
            if a["a"] == "Ground":
                innen.append(t[(t[:, :, 0].min(1) < -2154) & (t[:, :, 2].max(1) > Z0 - 20)])
    z = np.array(sorted(boden))
    reihe = Z0 + 8. * np.arange(RE)
    hier = np.interp(reihe, z, [boden[k] for k in z])
    innen = np.concatenate(innen)
    dort = hier.copy()
    for j, w in enumerate(reihe):
        for a, b, c in innen:
            if min(a[2], b[2], c[2]) <= w <= max(a[2], b[2], c[2]):
                u, v, q = b - a, c - a, (X1 - a[0], w - a[2])
                det = u[0] * v[2] - u[2] * v[0]
                if abs(det) > 1e-6:
                    s, r = (q[0] * v[2] - q[1] * v[0]) / det, (q[1] * u[0] - q[0] * u[2]) / det
                    if min(s, r) >= -1e-3 and s + r <= 1.001:
                        dort[j] = min(dort[j], a[1] + s * u[1] + r * v[1])
    return hier, dort, strasse


# --- Straßen --------------------------------------------------------------------------------------

def kette(strassen, ids):
    """Wege in Fahrtrichtung aneinanderhängen."""
    p = []
    for k in ids:
        q = strassen[str(abs(k))][::1 if k > 0 else -1]
        if p:
            assert np.hypot(p[-1][0] - q[0][0], p[-1][1] - q[0][1]) < 1.5, (k, p[-1], q[0])
            q = q[1:]
        p += q
    return np.array(p, float)


def zuschneiden(p):
    """Auf das Gebiet kürzen, Schnittpunkte mit dem Rand genau auf die Kante legen."""
    lo, hi = np.array([X0, Z0], float), np.array([STADT, Z1], float)
    drin = ((p >= lo) & (p <= hi)).all(1)
    i = np.flatnonzero(drin)
    a, b = i[0], i[-1]
    assert drin[a:b + 1].all()

    def schnitt(innen, aussen):
        d = aussen - innen
        t = [((hi if d[k] > 0 else lo)[k] - innen[k]) / d[k] for k in (0, 1) if abs(d[k]) > 1e-9]
        return innen + d * min(v for v in t if v >= 0)
    teil = p[a:b + 1]
    if a > 0:
        teil = np.r_[[schnitt(p[a], p[a - 1])], teil]
    if b < len(p) - 1:
        teil = np.r_[teil, [schnitt(p[b], p[b + 1])]]
    return teil


def baue_zuege(strassen, natur, strasse_stadt):
    zuege = []
    for name, ids, halb, sigma, lang, art in ZUEGE:
        p = kette(strassen, ids)
        kreis = name == KREIS
        if kreis:
            n = len(p)
            assert np.hypot(*(p[0] - p[-1])) < 1
            r = glaette(np.r_[p[-12:-1], p, p[1:12]], sigma)       # rundum glätten, dann eine Runde ausschneiden
            m = p[:-1].mean(0)
            w = np.unwrap(np.arctan2(r[:, 1] - m[1], r[:, 0] - m[0]))
            s0 = np.arctan2(p[0][1] - m[1], p[0][0] - m[0])
            s0 += 2 * np.pi * np.round((w[np.hypot(*(r - p[0]).T).argmin()] - s0) / 2 / np.pi)
            richtung = np.sign(w[-1] - w[0])
            kandidat = (w - s0) * richtung
            k0 = int(np.argmin(abs(kandidat)))
            k1 = int(np.argmin(abs(kandidat - 2 * np.pi)))
            r = r[k0:k1 + 1].copy()
            r[-1] = r[0]
            p = b17.teile(r)
            p[-1] = p[0]
            assert n > 20 and richtung < 0          # gegen den Uhrzeiger bei z nach Süden
        else:
            if art & AUTOBAHN:                     # OSM zeichnet die Mitte der beiden Fahrstreifen, der Standstreifen liegt rechts davon.
                p = p + quer(p) * 1.5
            p = zuschneiden(p)
            if name in LAENGE:
                s, e = laenge(p), LAENGE[name]
                p = np.r_[p[s < e], [[np.interp(e, s, p[:, k]) for k in (0, 1)]]]
            if name in ABZWEIG:
                strasse = next(z["p"] for z in zuege if z["name"] == ABZWEIG[name])
                p, sigma = np.r_[strasse[6:0:-1], p], 7
            p = glaette(p, sigma)
        s = laenge(p)
        breit = np.full(len(p), halb)
        if name == "St 2054":                      # Die Stadt zeichnet die Straße schmaler weiter.
            breit = 3.0 + (halb - 3.0) * weich((s[-1] - s) / 90)
        if name == "B 17 Süd":                     # Der Trichter am Kreisel ist schmaler als die freie Strecke.
            breit = np.minimum(breit, 3.5 + .75 * weich(s / 60))
        if name == "B 17 nach Augsburg":
            breit = 2.75 + (halb - 2.75) * weich((s - 60) / 40)
        if name == "B 17 von Augsburg":
            breit = 2.75 + (halb - 2.75) * weich((s[-1] - s - 50) / 40)
        zuege.append(dict(name=name, p=p, halb=breit, lang=lang, art=art, kreis=kreis, quer=quer(p)))
        if kreis:
            t = np.roll(p[:-1], -1, 0) - np.roll(p[:-1], 1, 0)
            t /= np.hypot(*t.T)[:, None]
            q = np.stack([-t[:, 1], t[:, 0]], 1)
            zuege[-1]["quer"] = np.r_[q, q[:1]]

    for nr, z in enumerate(zuege):
        p, n = z["p"], len(z["p"])
        boden = grund(natur, p)
        ziel, gewicht = boden + .25, np.ones(n)
        for frueher in zuege[:nr]:
            d, s = naechste(p, frueher["p"])
            k = np.arange(len(frueher["p"]))
            h, b = np.interp(s, k, frueher["y"]), np.interp(s, k, frueher["halb"])
            if (z["name"], frueher["name"]) in OBEN:
                gewicht[(d < 170) & (gewicht < 10)] = .03
                nah = d < 13
                ziel[nah] = np.maximum(np.where(gewicht[nah] > 100, ziel[nah], -99), h[nah] + UEBER)
                gewicht[nah] = 2e3
            elif (frueher["name"], z["name"]) not in OBEN:
                drin = d < b + z["halb"] + 1.2
                # An der Autobahn liegt die zweite Fahrbahn auf gleicher Höhe.
                if z["name"] == "A 96 München" and frueher["name"] == "A 96 Lindau":
                    drin = d < 40
                    h = h + .02
                ziel[drin], gewicht[drin] = h[drin] - .02, 3e4
        s = laenge(p)
        if z["name"] in ("B 17 Süd", "St 2054"):    # Die Höhenkacheln enthalten am Kreisel Baumkronen.
            gewicht[s < 150] = .02
            d, k = naechste(p[:1], zuege[0]["p"])
            ziel[0], gewicht[0] = np.interp(k[0], np.arange(len(zuege[0]["p"])), zuege[0]["y"]) + .15, 3e3
        if z["name"] in EINSCHNITT:
            ort, tief = EINSCHNITT[z["name"]]
            d = np.hypot(*(p - ort).T)
            gewicht[(d < 260) & (gewicht < 10)] = .02
            ziel[d < 8], gewicht[d < 8] = grund(natur, np.array([ort]))[0] - tief, 300
        if z["art"] & FELDWEG:
            ziel[[0, -1]], gewicht[[0, -1]] = boden[[0, -1]] + .03, 1e3
        stadt = [v for v in strasse_stadt if abs(v - p[-1, 1]) < 6] if p[-1, 0] > STADT - .5 else []
        if stadt:
            # Die B 17 läuft auf eigener Fahrbahn über dem alten Belag weiter (baue_b17stadt.py).
            ziel[-1], gewicht[-1] = np.mean([strasse_stadt[v] for v in stadt]) + (.05 if z["name"] == "B 17 Süd" else 0), 1e6
        if z["kreis"]:
            m = n - 1
            D = np.eye(m, k=-1) - 2 * np.eye(m) + np.eye(m, k=1)
            D[0, -1] = D[-1, 0] = 1
            y = np.linalg.solve(np.diag(gewicht[:-1]) + (z["lang"] / b17.JE) ** 4 * D.T @ D, gewicht[:-1] * ziel[:-1])
            z["y"] = np.r_[y, y[:1]]
        else:
            D = np.diff(np.eye(n), 2, axis=0)
            z["y"] = np.linalg.solve(np.diag(gewicht) + (z["lang"] / b17.JE) ** 4 * D.T @ D, gewicht * ziel)
        z["yr"] = np.repeat(z["y"][:, None], 2, 1)
        if stadt:                       # Quergefälle der Stadt läuft auf 40 m aus.
            stadt.sort()
            rand = np.array([strasse_stadt[stadt[0]], strasse_stadt[stadt[-1]]])
            if z["quer"][-1, 1] < 0:
                rand = rand[::-1]
            z["yr"] += (rand - rand.mean()) * (1 - weich((laenge(p)[-1] - laenge(p)) / 40))[:, None]
    return zuege


def grund(h, p):
    return dreieck(h, (p[:, 0] - X0) / 8, (p[:, 1] - Z0) / 8)


def erdbau(natur, zuege, hier, dort):
    """Dämme und Einschnitte: Böschungen 1 : 1,8 von jeder Fahrbahn. Die untere Straße hat Vorrang."""
    x, z = np.meshgrid(X0 + 8. * np.arange(SP), Z0 + 8. * np.arange(RE))
    alle = np.stack([x.ravel(), z.ravel()], 1)
    unten, oben = np.full(len(alle), -1e9), np.full(len(alle), 1e9)
    for zug in zuege:
        lo, hi = zug["p"].min(0) - 60, zug["p"].max(0) + 60
        k = np.flatnonzero(((alle > lo) & (alle < hi)).all(1))
        d, s = naechste(alle[k], zug["p"])
        k, d, s = k[d < 60], d[d < 60], s[d < 60]
        i = np.arange(len(zug["p"]))
        hoch, halb = np.interp(s, i, zug["y"]) - TIEFER, np.interp(s, i, zug["halb"])
        unten[k] = np.maximum(unten[k], hoch - np.clip(d - halb - 2.6, 0, None) / 1.8)
        oben[k] = np.minimum(oben[k], hoch + np.clip(d - halb - 2.2, 0, None) / 1.8)
    h = np.minimum(np.maximum(natur.ravel(), unten), oben).reshape(natur.shape)

    def fest(h):
        h[-1] = natur[-1]
        h[:, 149], h[:, 150] = hier, dort - .4       # Die letzte Spalte taucht unter den Stadtboden.
    fest(h)
    probe, soll = [], []
    for zug in zuege:
        for v in np.linspace(-1, 1, 7):
            probe.append(zug["p"] + zug["quer"] * (v * (zug["halb"] + .6))[:, None])
            soll.append(zug["yr"][:, 0] * (1 - v) / 2 + zug["yr"][:, 1] * (1 + v) / 2 - .1)
    probe, soll = np.concatenate(probe), np.concatenate(soll)
    drin = (probe[:, 0] > X0) & (probe[:, 0] < STADT - 8) & (probe[:, 1] > Z0) & (probe[:, 1] < Z1)
    probe, soll = probe[drin], soll[drin]
    for runde in range(80):
        zuviel = grund(h, probe) - soll
        k = np.flatnonzero(zuviel > .001)
        if not len(k):
            break
        i, j = np.floor((probe[k, 0] - X0) / 8).astype(int), np.floor((probe[k, 1] - Z0) / 8).astype(int)
        minus = np.zeros(h.shape)
        for a in (0, 1):
            for b in (0, 1):
                np.maximum.at(minus, (np.minimum(j + a, RE - 1), np.minimum(i + b, SP - 1)), zuviel[k])
        h -= minus
        fest(h)
    print("Gelände über der Fahrbahn nach %d Runden: höchstens %.3f m" % (runde, (grund(h, probe) - soll).max() - .1))
    return h


def zubehoer(zuege, h):
    """Offene Randlinien an Einmündungen, Brückenfelder und Schutzplanken."""
    namen = [z["name"] for z in zuege]
    bruecken, planken = [], []
    for nr, z in enumerate(zuege):
        z["offen"] = np.zeros((len(z["p"]), 2), bool)
        kreuzt = np.zeros(len(z["p"]), bool)
        for andere in zuege:
            if andere is z:
                continue
            paar = (z["name"], andere["name"])
            k = np.arange(len(andere["p"]))
            if paar in OBEN:
                d, _ = naechste(z["p"], andere["p"])
                kreuzt |= d < 24
            if paar in OBEN or paar[::-1] in OBEN:
                continue
            for v, seite in ((-1, 0), (1, 1)):
                rand = z["p"] + z["quer"] * (v * (z["halb"] - .3))[:, None]
                d, s = naechste(rand, andere["p"])
                z["offen"][:, seite] |= d < np.interp(s, k, andere["halb"]) + .4
        # Brücke ist, wo neben der Kreuzung das Gelände mehr als 1,9 m unter der Fahrbahn liegt.
        frei = kreuzt & (z["y"] - grund(h, z["p"]) > 1.9)
        i = 0
        while i < len(frei):
            if frei[i]:
                j = i
                while j + 1 < len(frei) and frei[j + 1]:
                    j += 1
                bruecken.append([nr, max(i - 1, 0), min(j + 1, len(frei) - 1)])
                i = j
            i += 1
        # Schutzplanken an der Autobahn und auf hohen Dämmen, nicht über Einmündungen hinweg.
        if z["name"] in (KREIS,):
            continue
        if z["art"] & AUTOBAHN:                    # Mittelleitplanke, dicht an der linken Kante
            planken.append([nr, 0, 0, len(z["p"]) - 1, 35])
        for seite in (0, 1):
            aussen = z["p"] + z["quer"] * ((seite * 2 - 1) * (z["halb"] + 7))[:, None]
            hoch = z["y"] - grund(h, aussen) > 2.0
            will = np.ones(len(hoch), bool) if z["art"] & AUTOBAHN else hoch
            rand = z["p"] + z["quer"] * ((seite * 2 - 1) * (z["halb"] + 1.0))[:, None]
            for andere in zuege:
                if andere is not z and (z["name"], andere["name"]) not in OBEN and (andere["name"], z["name"]) not in OBEN:
                    d, s = naechste(rand, andere["p"])
                    will &= d > np.interp(s, np.arange(len(andere["p"])), andere["halb"]) + .5
            i = 0
            while i < len(will):
                if will[i]:
                    j = i
                    while j + 1 < len(will) and will[j + 1]:
                        j += 1
                    if j - i >= 5:
                        planken.append([nr, seite, i, j])
                    i = j
                i += 1
    # Liegt neben einer Brücke gleich die nächste Fahrbahn, hat sie auf dieser Seite weder Kappe noch Geländer.
    ohne = []
    for nr, von, bis in bruecken:
        z = zuege[nr]
        for seite in (0, 1):
            an = np.full(len(z["p"]), bool(z["art"] & AUTOBAHN) and seite == 0)      # Mittelstreifen
            for andere in zuege:
                if andere is z:
                    continue
                for weit in (.2, .9, 1.6):
                    rand = z["p"] + z["quer"] * ((seite * 2 - 1) * (z["halb"] + weit))[:, None]
                    d, s = naechste(rand, andere["p"])
                    k = np.arange(len(andere["p"]))
                    an |= (d < np.interp(s, k, andere["halb"])) & (np.abs(np.interp(s, k, andere["y"]) - z["y"]) < 1.2)
            i = von
            while i < bis:
                if an[i] or an[i + 1]:
                    j = i
                    while j < bis and (an[j] or an[j + 1]):
                        j += 1
                    ohne.append([nr, seite, i, j])
                    i = j
                i += 1
    print("Ohne Kappe:", [(namen[n], s, a, b) for n, s, a, b in ohne])
    print("Brückenfelder:", [(namen[n], b - a) for n, a, b in bruecken], "Schutzplanken %.1f km" % (sum(q[3] - q[2] for q in planken) * .004))
    return bruecken, planken, ohne


# --- Ausgabe --------------------------------------------------------------------------------------

def main():
    if "--quellen" in sys.argv:
        ziehe_quellen(sys.argv[sys.argv.index("--quellen") + 1])
    ziel = Path(sys.argv[sys.argv.index("--ziel") + 1]) if "--ziel" in sys.argv else ZIEL
    ziel.mkdir(exist_ok=True)
    osm = json.loads((QUELLEN / "osm.json").read_text("utf8"))
    natur = np.fromfile(QUELLEN / "natur.bin", "<i2").reshape(RE, SP) / 100.
    x, z = X0 + 8. * np.arange(SP), Z0 + 8. * np.arange(RE)
    hier, dort, strasse_stadt = stadtkante()
    sued = np.concatenate([np.fromfile(STRECKE / f"fuchstal/{a}_1780.bin", "<f4")[:2601].reshape(51, 51)[0, :50 if a < -2555 else 51]
                           for a in (-3355, -2955, -2555)]).astype(float)
    ds, do = sued - natur[-1], hier - natur[:, 149]
    print("Randkorrektur Süd höchstens %.1f m, Stadt höchstens %.1f m" % (abs(ds).max(), abs(do).max()))
    natur += ds[None] * (1 - weich((Z1 - z) / 160))[:, None]
    do = hier - natur[:, 149]
    natur += do[:, None] * (1 - weich((STADT - x) / 220))[None]
    natur[-1] = sued
    zuege = baue_zuege(osm["strassen"], natur, strasse_stadt)
    h = erdbau(natur, zuege, hier, dort)
    bruecken, planken, ohne = zubehoer(zuege, h)

    aus, cm = [], lambda a: np.rint(np.asarray(a) * 100).astype(int).tolist()
    for zug in zuege:
        s = laenge(zug["p"])
        nah = zug["offen"].any(1)
        voll = np.array([nah[max(0, i - 20):i + 21].any() for i in range(len(nah))])
        art = zug["offen"][:, 0] * 1 + zug["offen"][:, 1] * 2 + (voll & (zug["art"] == 0)) * 4 + np.where(
            (zug["art"] & ZWEI > 0) & (zug["halb"] < 4), zug["art"] & ~ZWEI, zug["art"])
        aus.append({"name": zug["name"], "p": cm(zug["p"].ravel()), "y": cm(zug["yr"].ravel()), "h": cm(zug["halb"]), "m": art.astype(int).tolist()})
        print("%-24s %6.0f m, Höhe %5.1f bis %5.1f, Steigung bis %4.1f %%" % (
            zug["name"], s[-1], zug["y"].min(), zug["y"].max(), 100 * np.abs(np.gradient(zug["y"], s)).max()))
    (ziel / "plan.json").write_text(json.dumps({
        "quelle": "Tools/baue_nordwest.py, Lage: OpenStreetMap-Mitwirkende (ODbL)", "zuege": aus,
        "bruecken": bruecken, "planken": planken, "ohnekappe": ohne}, ensure_ascii=False, separators=(",", ":")), encoding="utf8", newline="\n")

    flur.X0, flur.X1, flur.Z0, flur.Z1 = X0, X1, Z0, Z1
    bild = flur.karte(osm["flaechen"], np.array([[-1e5, -1e5], [-1e5 - 1, -1e5]]), [(zug["p"], zug["halb"]) for zug in zuege])
    Image.fromarray(flur.felder(bild, False)).save(ziel / "schlaege.bin", format="PNG", optimize=True)
    wald = flur.baeume(bild, np.array([[1e6, 1e6]]), [np.array([1e6, 1e6])])
    frei = (wald[:, 0] > X0 + 3) & (wald[:, 0] < STADT - 4)
    for zug in zuege:
        d, s = naechste(wald[:, :2].astype(float), zug["p"])
        frei &= d > np.interp(s, np.arange(len(zug["p"])), zug["halb"]) + 5.0
    wald = wald[frei]
    haus = flur.haeuser(osm["flaechen"], lambda a, b: float(grund(h, np.array([[a, b]], float))[0]))
    licht = Image.new("L", ((X1 - X0) // 2, (Z1 - Z0) // 2))
    d = ImageDraw.Draw(licht)
    for u, v, _ in wald:
        i, j = (u - X0) / 2, (v - Z0) / 2
        d.ellipse((i - 1.6, j - 1.6, i + 1.6, j + 1.6), fill=175)
    licht.filter(ImageFilter.GaussianBlur(1.3)).save(ziel / "licht.bin", format="PNG", optimize=True)
    bild.crop((0, 0, (X1 - X0) * 3, (Z1 - Z0) * 3)).resize(((X1 - X0) // 4, (Z1 - Z0) // 4), Image.BOX).save(ziel / "ferne.bin", format="PNG", optimize=True)
    index, ind = weite.topologie()
    i8, j8 = index.T
    with (ziel / "weite.bin").open("wb") as f:
        f.write(struct.pack("<i", 15))
        for a in range(X0, X1, 400):
            for b in range(Z0, Z1, 400):
                i, j = (a - X0) // 8, (b - Z0) // 8
                t = h[j:j + 51, i:i + 51]
                w = wald[(wald[:, 0] >= a) & (wald[:, 0] < a + 400) & (wald[:, 1] >= b) & (wald[:, 1] < b + 400)]
                (ziel / f"{a}_{b}.bin").write_bytes(t.astype("<f4").tobytes() + w.astype("<f4").tobytes())
                links, oben = (a - X0) * 3, (b - Z0) * 3
                bild.crop((links, oben, links + 1201, oben + 1201)).quantize(64, dither=0).convert("RGB").save(
                    ziel / f"{a}_{b}.rgb", format="PNG", optimize=True)
                g = [v for zz, l in haus for v in l if b <= zz < b + 400 and a <= l[0] < a + 400]
                geo = ziel / f"{a}_{b}.geo"
                geo.unlink(missing_ok=True)
                if g:
                    np.array(g, "<f4").tofile(geo)
                f.write(struct.pack("<ii", a, b))
                weite.netz(f, np.column_stack([a + i8 * 8, t[j8, i8], b + j8 * 8]), ind)
                y = grund(h, w[:, :2].astype(float)) if len(w) else np.zeros(0)
                f.write(struct.pack("<i", len(w)))
                f.write(np.column_stack([w[:, 0], y, w[:, 1]]).astype("<f4").tobytes())
    h.astype("<f4").tofile(ziel / "hoehen.bin") if "--ziel" in sys.argv else None
    print("Bäume", len(wald), "Häuser", len(haus), "Höhen %.1f bis %.1f m" % (h.min(), h.max()))


if __name__ == "__main__":
    main()
