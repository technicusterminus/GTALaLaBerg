#!/usr/bin/env python3
"""Gelände und Belagkarte für die Viertel hinter der Kartengrenze.

    python Tools/baue_randgelaende.py

Das Stadtgelände endet als Rechteck, die amtlichen Hausmodelle (LoD2) reichen im Norden,
Osten und Süden weiter. Jedes Hausmodell steckt genau 2,05 m im Gelände. Daraus folgt die
Geländehöhe draußen: Hausfüße und Stadtrand sind Stützstellen, dazwischen spannt sich eine
glatte Fläche, weitab der Häuser geht sie in die Hügel von landschaftssaum.gd über. Westlich der Stadt gelten stattdessen die
echten Höhen (nordwest_quellen/umland.bin aus Tools/baue_nordwest.py).

Schreibt nach Godot/strecke/
  randgelaende.bin  Kopf <4i (x0, z0, breite, tiefe), dann Höhen in cm als <i2, Raster 10 m
  randkarte.bin     PNG, 3 m je Pixel. Rot Abstand zur Fahrbahn, Grün Abstand zu Weg und Hof,
                    Blau Siedlung (128..255) und Hausgrund (255)
"""
import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

WURZEL = Path(__file__).resolve().parent.parent
DATEN = WURZEL / "Godot/daten"
ZIEL = WURZEL / "Godot/strecke"
X0, Z0, X1, Z1 = -4300, -2500, 2100, 4900
STADT = (-2165.0, -1160.0, 965.0, 2180.0)
RASTER, PIXEL = 10, 3
SENKUNG = 2.05
FERNE = 58.0
# Wege nach OpenStreetMap (Tools/uebernimm_randstrassen.py). Zufahrten und Feldwege bekommen
# keinen Gehweg und stehen deshalb im grünen Kanal.
STRASSEN = WURZEL / "Content/SourceData/Karte/strassen_rand.json"
NEBENWEGE = ("service", "track", "raceway")
UMLAND = WURZEL / "Tools/nordwest_quellen"     # umland.bin: 20-m-Raster ab X -4300, Z -2500
SPANNE = 12.0   # Abstände in der Karte: 0 = 12 m innen, 255 = 12 m außen


# Lechbrücke der A 96: Mitte der Platte an beiden Enden, x, z und Höhe der Fahrbahn.
A96 = np.array([[-130.0, 8.1, -1638.0], [117.0, 17.8, -1465.0]])


def linie(x, z, punkte):
    """Abstand zur Punktfolge der Autobahn (Punkte alle 8 m)."""
    nah = np.full(np.shape(x), 1e9)
    for px, pz in punkte:
        nah = np.minimum(nah, np.hypot(x - px, z - pz))
    return nah


def ausserhalb(x, z):
    return (x < STADT[0]) | (x > STADT[2]) | (z < STADT[1]) | (z > STADT[3])


def abschnitte():
    for e in json.loads((DATEN / "sektoren.json").read_text(encoding="utf-8"))["sektoren"]:
        roh = (DATEN / "sektoren" / (e["id"] + ".msh")).read_bytes()
        o = 0
        for a in e["abschnitte"]:
            v = np.frombuffer(roh, "<f4", a["v"] * 3, o).reshape(-1, 3)
            o += a["v"] * 12
            i = np.frombuffer(roh, "<i4", a["i"], o)
            o += a["i"] * 4 + (a["v"] * 8 if a.get("uv") else 0)
            if len(i):
                yield a, v[i].reshape(-1, 3, 3).astype(float)


def relief(x, z):
    """Hügel um die mittlere Höhe FERNE, wie in landschaftssaum.gd."""
    return (25 * np.sin(x * 0.005 + np.cos(z * 0.005)) + 19 * np.cos(z * 0.008 - x * 0.002)
            + 1.8 * np.sin(x * 0.034 + z * 0.017) + 1.4 * np.cos(z * 0.043 - x * 0.032))


def umland(x, z):
    """Echte Spielhöhe westlich der Stadt und ihr Anteil an der Mischung."""
    h = np.fromfile(UMLAND / "umland.bin", "<i2").reshape(-1, 126) / 100.
    u, v = np.clip((x + 4300) / 20, 0, 124.999), np.clip((z + 2500) / 20, 0, h.shape[0] - 1.001)
    i, j = u.astype(int), v.astype(int)
    u, v = u - i, v - j
    hoch = (h[j, i] * (1 - u) + h[j, i + 1] * u) * (1 - v) + (h[j + 1, i] * (1 - u) + h[j + 1, i + 1] * u) * v
    a = np.clip((-1850 - x) / 300, 0, 1) * np.clip((2300 - z) / 300, 0, 1)
    return hoch, a * a * (3 - 2 * a)


def abstand(maske, weit=60):
    """Abstand in Pixeln zum nächsten gesetzten Pixel, genau bis zur Weite."""
    n, m = maske.shape
    d = np.where(maske, np.float32(0), np.float32(1e6))
    for v in range(1, m):
        d[:, v] = np.minimum(d[:, v], d[:, v - 1] + 1)
    for v in range(m - 2, -1, -1):
        d[:, v] = np.minimum(d[:, v], d[:, v + 1] + 1)
    q = d ** 2
    aus = q.copy()
    for s in range(1, weit):
        aus[s:] = np.minimum(aus[s:], q[:-s] + s * s)
        aus[:-s] = np.minimum(aus[:-s], q[s:] + s * s)
    return np.sqrt(np.minimum(aus, weit * weit))


def glaette(stuetze, wert, ziel, zug):
    """Membran mit festen Stützstellen, vom groben zum feinen Raster."""
    n, m = stuetze.shape
    if min(n, m) > 12:
        def halb(a, f):
            p = np.zeros(((n + 1) // 2 * 2, (m + 1) // 2 * 2))
            p[:n, :m] = a
            p = p.reshape(p.shape[0] // 2, 2, p.shape[1] // 2, 2)
            return p.sum((1, 3)) if f else p.mean((1, 3))
        zahl = halb(stuetze.astype(float), True)
        grob = glaette(zahl > 0, halb(wert * stuetze, True) / np.maximum(zahl, 1),
                       ziel[::2, ::2], np.minimum(zug[::2, ::2] * 4, 4.0))
        h = np.repeat(np.repeat(grob, 2, 0), 2, 1)[:n, :m]
    else:
        h = ziel.copy()
    h = np.where(stuetze, wert, h)
    for _ in range(120):
        p = np.pad(h, 1, mode="edge")
        nachbar = p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]
        h = np.where(stuetze, wert, (nachbar + zug * ziel) / (4 + zug))
    return h


def hoefe(dreiecke, tiefe=11.0, mindestens=450.0):
    """Je zusammenhängendem Hallendach das engste Rechteck, rundum um die Hoftiefe größer."""
    punkte = {}
    eltern = []

    def wurzel(k):
        while eltern[k] != k:
            eltern[k] = eltern[eltern[k]]
            k = eltern[k]
        return k
    for d in dreiecke:
        nummern = []
        for p in d:
            k = (round(p[0], 1), round(p[2], 1))
            if k not in punkte:
                punkte[k] = len(eltern)
                eltern.append(len(eltern))
            nummern.append(wurzel(punkte[k]))
        for k in nummern[1:]:
            eltern[wurzel(k)] = wurzel(nummern[0])
    gruppen = {}
    for p, k in punkte.items():
        gruppen.setdefault(wurzel(k), []).append(p)
    flaeche = {}
    for d in dreiecke:
        k = wurzel(punkte[(round(d[0][0], 1), round(d[0][2], 1))])
        u, v = d[1] - d[0], d[2] - d[0]
        flaeche[k] = flaeche.get(k, 0.0) + abs(u[0] * v[2] - u[2] * v[0]) / 2
    for k, liste in gruppen.items():
        if flaeche[k] < mindestens:
            continue
        p = np.array(liste)
        beste = None
        for w in np.radians(np.arange(0, 90, 1.5)):
            achsen = np.array([[np.cos(w), np.sin(w)], [-np.sin(w), np.cos(w)]])
            q = p @ achsen.T
            a, b = q.min(0) - tiefe, q.max(0) + tiefe
            if beste is None or np.prod(b - a) < beste[0]:
                beste = (np.prod(b - a), np.array([a, [b[0], a[1]], b, [a[0], b[1]]]) @ achsen)
        yield beste[1]


def main():
    strassen = json.loads(STRASSEN.read_text(encoding="utf-8"))["wege"]
    strassen += json.loads((UMLAND / "umland_strassen.json").read_text(encoding="utf-8"))["wege"]
    autobahn = []
    for art, _, p in strassen:
        if art == "motorway":
            q = np.array(p).reshape(-1, 2) / 10
            for u, v in zip(q, q[1:]):
                n = max(1, int(np.hypot(*(v - u)) / 8))
                autobahn += [u + (v - u) * k / n for k in range(n)]
    fuesse, wege, rand, dach, flach = [], [], [], [], []
    for a, d in abschnitte():
        art = a["a"]
        if art in ("Ground", "Road"):
            p = d.reshape(-1, 3)
            m = (p[:, 0] == STADT[0]) | (p[:, 0] == STADT[2]) | (p[:, 2] == STADT[1]) | (p[:, 2] == STADT[3])
            if art == "Ground":
                rand.append(p[m])
            continue
        q = d.mean(1)
        d = d[ausserhalb(q[:, 0], q[:, 2])]
        if not len(d):
            continue
        if art in ("Sockel", "WandSchuppen", "WandHalle") and a["n"].startswith("LoD2"):
            fuesse.append(d.reshape(-1, 3))
        elif art in ("Gehweg", "Sidewalk"):
            wege.append(d)
        elif art in ("Echtdach", "Roof", "Flachdach"):
            # Brücken stecken als Gebäude in den Daten, sie sind kein Hausgrund.
            m = d.mean(1)
            d = d[linie(m[:, 0], m[:, 2], autobahn) > 18]
            if not len(d):
                continue
            dach.append(d)
            if art == "Flachdach":
                flach.append(d)
    fuesse, rand = np.concatenate(fuesse), np.concatenate(rand)

    # --- Höhen ---------------------------------------------------------------
    # Tiefster Punkt je 6-m-Kästchen, sonst zählen Oberkanten mit.
    k = np.floor(fuesse[:, [0, 2]] / 6).astype(int)
    o = np.lexsort((fuesse[:, 1], k[:, 1], k[:, 0]))
    k, fuesse = k[o], fuesse[o]
    fuesse = fuesse[np.r_[True, (k[1:] != k[:-1]).any(1)]] + [0, SENKUNG, 0]
    # Sockel auf Terrassen und Hallendächern liegen weit über den Nachbarn. Sie zählen nicht.
    gut = np.ones(len(fuesse), bool)
    for n, q in enumerate(fuesse):
        nah = np.hypot(fuesse[:, 0] - q[0], fuesse[:, 2] - q[2]) < 45
        gut[n] = q[1] < np.percentile(fuesse[nah, 1], 30) + 2.5
    fuesse = fuesse[gut]
    b, t = (X1 - X0) // RASTER + 1, (Z1 - Z0) // RASTER + 1
    summe, zahl = np.zeros((b, t)), np.zeros((b, t))
    for p in (fuesse, rand):
        i = np.rint((p[:, 0] - X0) / RASTER).astype(int)
        j = np.rint((p[:, 2] - Z0) / RASTER).astype(int)
        ok = (i >= 0) & (j >= 0) & (i < b) & (j < t)
        np.add.at(summe, (i[ok], j[ok]), p[ok, 1])
        np.add.at(zahl, (i[ok], j[ok]), 1)
    stuetze = zahl > 0
    wert = summe / np.maximum(zahl, 1)
    x, z = np.meshgrid(X0 + np.arange(b) * RASTER, Z0 + np.arange(t) * RASTER, indexing="ij")
    fern = np.minimum(abstand(stuetze | ~ausserhalb(x, z)) * RASTER, 590.0)
    s = np.clip((fern - 60) / 530, 0, 1)
    s = s * s * (3 - 2 * s)
    echt, anteil = umland(x, z)
    ziel = np.full((b, t), FERNE) * (1 - anteil) + echt * anteil
    # Wo echte Höhen vorliegen, ziehen sie schon dicht hinter der Kante.
    zug = 0.004 * s + 0.35 * anteil * np.clip((fern - 20) / 120, 0, 1)
    hoch = glaette(stuetze, wert, ziel, zug) + relief(x, z) * s * (1 - anteil)
    # Einzelne Ausreißer verschleifen, danach die Stützstellen noch einmal sanft anziehen.
    for _ in range(2):
        p = np.pad(hoch, 1, mode="edge")
        hoch = (4 * hoch + p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]) / 8
    # Dämme und Einschnitt der Autobahn, damit sie eben auf die Lechbrücke führt.
    bahn = linie(x, z, [p for p in autobahn if abs(p[0]) < 700])
    achse = A96[1] - A96[0]
    for ende, hinaus in ((A96[0], -achse), (A96[1], achse)):
        vor = ((x - ende[0]) * hinaus[0] + (z - ende[2]) * hinaus[2]) / np.hypot(hinaus[0], hinaus[2])
        weit = np.hypot(x - ende[0], z - ende[2])
        s = np.clip(1 - weit / 330, 0, 1)
        q = np.clip((46 - bahn) / 26, 0, 1)
        w = s * s * (3 - 2 * s) * q * q * (3 - 2 * q) * np.clip(vor / 12 + 1, 0, 1)
        hoch = hoch * (1 - w) + (ende[1] - 0.2) * w
    # Zum Kartenrand hin auf die reine Formel, dort übernimmt landschaftssaum.gd.
    saum = np.clip(np.minimum(np.minimum(x - X0, X1 - x), np.minimum(z - Z0, Z1 - z)) / 260, 0, 1)
    saum = saum * saum * (3 - 2 * saum)
    hoch = hoch * saum + (FERNE + relief(x, z)) * (1 - saum)
    with (ZIEL / "randgelaende.bin").open("wb") as f:
        f.write(struct.pack("<4i", X0, Z0, b, t))
        f.write(np.rint(hoch.T * 100).clip(-32768, 32767).astype("<i2").tobytes())

    # --- Belag ---------------------------------------------------------------
    fein = 2   # doppelt so fein zeichnen, dann Abstände ablesen
    m = PIXEL / fein
    bb, tt = (X1 - X0) // PIXEL * fein, (Z1 - Z0) // PIXEL * fein
    px = lambda p: [((u - X0) / m, (v - Z0) / m) for u, v in p]
    strasse, weg, haus = (Image.new("L", (bb, tt)) for _ in range(3))
    linien = []
    for art, breite, p in strassen:
        q = np.array(p).reshape(-1, 2) / 10
        linien += [(u, v, breite, art in NEBENWEGE) for u, v in zip(q, q[1:])]
    lang = 0.0
    stifte = ImageDraw.Draw(strasse), ImageDraw.Draw(weg)
    for u, v, breite, neben in linien:
        z_ = stifte[neben]
        if not (ausserhalb(*u) or ausserhalb(*v)):
            continue
        # Nur im Kartenfeld zeichnen und zählen.
        if max(u[0], v[0]) < X0 or min(u[0], v[0]) > X1 or max(u[1], v[1]) < Z0 or min(u[1], v[1]) > Z1:
            continue
        lang += np.hypot(*(v - u))
        (ax, az), (bx, bz) = px([u, v])
        r = breite / 2 / m
        z_.line([ax, az, bx, bz], fill=255, width=max(1, round(2 * r)))
        for cx, cz in ((ax, az), (bx, bz)):
            z_.ellipse([cx - r, cz - r, cx + r, cz + r], fill=255)
    zeichne = ImageDraw.Draw(weg)
    for d in wege:
        for drei in d:
            zeichne.polygon(px(drei[:, [0, 2]]), fill=255)
    zeichne = ImageDraw.Draw(haus)
    for d in dach:
        for drei in d:
            zeichne.polygon(px(drei[:, [0, 2]]), fill=255)
    # Um große Flachdachhallen ist der Hof befestigt, parallel zu den Hallenwänden.
    hof = Image.new("L", (bb, tt))
    zeichne = ImageDraw.Draw(hof)
    for ecken in hoefe(np.concatenate(flach)):
        zeichne.polygon(px(ecken), fill=255)

    def feld(bild):
        an = np.asarray(bild) > 127
        bis = int(SPANNE / m) + 3
        weit = (abstand(~an, bis) - abstand(an, bis)) * -m
        weit = weit.reshape(tt // fein, fein, bb // fein, fein).mean((1, 3))
        return np.rint((np.clip(weit / SPANNE, -1, 1) * 0.5 + 0.5) * 255).astype(np.uint8)
    belag = Image.fromarray(np.maximum(np.asarray(weg), np.asarray(hof)))
    hausgrund = np.asarray(haus) > 127
    siedlung = abstand(hausgrund, int(50 / m)) * m
    blau = np.clip(1 - (siedlung - 14) / 34, 0, 1) * 200
    blau[siedlung < 2.5] = 255
    blau = blau.reshape(tt // fein, fein, bb // fein, fein).max((1, 3)).astype(np.uint8)
    karte = Image.fromarray(np.dstack([feld(strasse), feld(belag), blau]))
    puffer = io.BytesIO()
    karte.save(puffer, "PNG", optimize=True)
    (ZIEL / "randkarte.bin").write_bytes(puffer.getvalue())
    print("Hausfüße %d, Randpunkte %d, Raster %dx%d, Höhe %.1f bis %.1f m" % (
        len(fuesse), len(rand), b, t, hoch.min(), hoch.max()))
    print("Straßen draußen %.1f km, Karte %dx%d, %d kB" % (lang / 1000, *karte.size, len(puffer.getvalue()) // 1024))
    i = np.rint((fuesse[:, 0] - X0) / RASTER).astype(int)
    j = np.rint((fuesse[:, 2] - Z0) / RASTER).astype(int)
    ok = (i >= 0) & (j >= 0) & (i < b) & (j < t)
    print("Hausfuß gegen Gelände 5/50/95 %%: %s m" % np.percentile(
        fuesse[ok, 1] - hoch[i[ok], j[ok]], [5, 50, 95]).round(2))


if __name__ == "__main__":
    main()
