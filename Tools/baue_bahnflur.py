"""Echtes Gelände östlich der Fuchstalbahn: Höhen, Flurkarte, Felder, Bäume und Häuser.

Aufruf: python Tools/baue_bahnflur.py [ORDNER_MIT_TERRARIUM_KACHELN]
Mit Ordner entsteht zuerst bahnflur_quellen/natur.bin neu. Danach Tools/fuchstalgleis.py und
dieses Werkzeug ohne Ordner starten, weil das Gleis dem Gelände folgt und das Gelände dem Gleis.
Braucht NumPy und Pillow. Der Streifen reicht von X -1355 bis -495 und von Z 2180 bis 7812.
Höhen aus den Terrain Tiles des Fuchstals (Spielhöhe = Höhe - 579,05 m), an der Stadt- und
Flurkante auf die vorhandenen Randpunkte gezogen. Wege, Wald, Wasser und Häuser nach
OpenStreetMap (bahnflur_quellen/osm.json), die Aufteilung der Felder ist erfunden.
Mehrfaches Ausführen ergibt dieselben Dateien.
"""
import json
import math
import re
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import baue_b17
import erzeuge_flurkarte as flurkarte

WURZEL = Path(__file__).resolve().parents[1]
STRECKE = WURZEL / "Godot/strecke"
ZIEL = STRECKE / "bahnflur"
NULL = 579.05
X0, X1, Z0, Z1 = -1355, -495, 2180, 7812
SPALTEN, REIHEN, LANG = 87, 705, 256
FEIN = 3                       # Bildpunkte je Meter der Flurkarte wie in den Kacheln
WIESE, WALD, ACKER = (128, 148, 82), (67, 88, 52), (150, 165, 98)
STRASSE, WEG, HOF, GLEIS, WASSER = (149, 142, 128), (181, 157, 118), (181, 170, 145), (134, 121, 99), (91, 130, 132)
FLAECHEN = {"landuse=forest": WALD, "natural=wood": WALD, "natural=scrub": WALD, "landuse=farmland": ACKER,
            "landuse=farmyard": HOF, "landuse=industrial": HOF, "landuse=quarry": HOF, "natural=water": WASSER}
BREITE = {"motorway": 10, "trunk": 9, "trunk_link": 5.5, "primary": 7.5, "secondary": 7, "tertiary": 6.2,
          "unclassified": 5, "residential": 5.5, "living_street": 5, "service": 3.6, "track": 2.8, "path": 1.3,
          "footway": 1.6, "cycleway": 2.2}
ASPHALT = (99, 97, 101)        # wie die Ortsstraßen der Flurkacheln
HAUPTSTRASSE = {"motorway", "trunk", "trunk_link", "primary", "secondary", "tertiary"}
UNBEFESTIGT = {"track", "path", "footway"}
NATUR = WURZEL / "Tools/bahnflur_quellen/natur.bin"
# Wege, die in den alten Flurkacheln am Gleis fehlen: Kachel, Punkte, Breite, Farbe.
ANSCHLUSS = [
    ((-2555, 7380), [(-2278, 7625), (-2247, 7614), (-2240, 7612), (-2177, 7589)], 6.2, ASPHALT),
    ((-2155, 6180), [(-2147.2, 6438.4), (-2120.7, 6456.7), (-2091.3, 6468.4), (-2059.9, 6487), (-2034.4, 6510),
                     (-2018.3, 6517.3), (-2008.2, 6518.2), (-1996.4, 6519), (-1982.6, 6516.2), (-1979.3, 6515.2),
                     (-1966.9, 6510.1), (-1936.2, 6497.1), (-1918, 6494.5), (-1896.6, 6495.7), (-1868.9, 6503.7)], 2.8, WEG),
]


class Hoehe:
    def __init__(self, ordner):
        self.dem = {}
        for p in Path(ordner).glob("*_*.png"):
            a = np.asarray(Image.open(p).convert("RGB")).astype(float)
            self.dem[tuple(map(int, p.stem.split("_")))] = a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768

    def __call__(self, x, z):
        lon, lat = (x + 605) / 74560.7 + 10.8689, 48.0487 - (z - 100) / 111191.2
        n = 2 ** 14 * 256
        px = (lon + 180) / 360 * n - .5
        py = (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n - .5
        i, j = int(px), int(py)
        u, v = px - i, py - j
        g = lambda a, b: self.dem[a // 256, b // 256][b % 256, a % 256]
        return ((g(i, j) * (1 - u) + g(i + 1, j) * u) * (1 - v) + (g(i, j + 1) * (1 - u) + g(i + 1, j + 1) * u) * v) - NULL


def weich(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def gelaende(dem):
    x, z = X0 + 10. * np.arange(SPALTEN), Z0 + 8. * np.arange(REIHEN)
    h = np.array([[dem(a, b) for a in x] for b in z])
    text = (WURZEL / "Godot/scripts/bahndamm.gd").read_text("utf8")
    nord = np.array([float(w) for w in re.search(r"const NORD := \[(.*?)\]", text, re.S)[1].split(",")])
    assert len(nord) == SPALTEN
    west = []
    for b in z:
        k = Z0 + int(min(b - Z0, REIHEN * 8 - 9) // 400) * 400
        a = np.fromfile(STRECKE / f"fuchstal/-1755_{k}.bin", "<f4")[:2601].reshape(51, 51)
        west.append(a[round((b - k) / 8), 50])
    dn = nord - h[0]
    h += dn[None] * (1 - weich((z - Z0) / 200)[:, None])
    dw = np.array(west) - h[:, 0]
    dw[0] = 0                  # Die erste Flurreihe ist von Hand gesetzt, bahndamm.gd schließt sie.
    print("Randkorrektur Nord max %.1f m, West max %.1f m" % (abs(dn).max(), abs(dw).max()))
    weite = np.clip(z - Z0, 20, 160)[:, None]
    return h + dw[:, None] * (1 - weich((x - X0)[None] / weite))


def mit_bahn(natur, achse):
    """Bahndamm und Einschnitt: am Gleis liegt der Boden 46 cm unter dem Schienenkopf."""
    z = Z0 + 8. * np.arange(REIHEN)
    x = X0 + 10. * np.arange(SPALTEN)
    ax, ay = np.interp(z, achse[:, 2], achse[:, 0])[:, None], np.interp(z, achse[:, 2], achse[:, 1])[:, None]
    ab = abs(x[None] - ax)
    hang = np.clip(abs(natur - ay) * 5, 18, 70)
    f = 1 - weich((ab - 16.5) / hang)
    h = natur + (ay - .46 - natur) * f
    # Stadt- und Flurkante bleiben unverändert.
    h[0], h[:, 0] = natur[0], natur[:, 0]
    return h


def ringe_schliessen(teile):
    offen, fertig = [list(map(tuple, t)) for t in teile], []
    while offen:
        r = offen.pop()
        weiter = True
        while r[0] != r[-1] and weiter:
            weiter = False
            for i, t in enumerate(offen):
                if t[0] == r[-1] or t[-1] == r[-1]:
                    r += (t if t[0] == r[-1] else t[::-1])[1:]
                    offen.pop(i)
                    weiter = True
                    break
        fertig.append(r)
    return fertig


def karte(osm, achse, strassen, tief=None):
    """Flurkarte des ganzen Streifens und eine Maske für alles, was kein Feld ist."""
    groesse = (round((X1 - X0) * FEIN) + 1, round((Z1 - Z0) * FEIN) + 1)
    bild = Image.new("RGB", groesse, WIESE)
    d = ImageDraw.Draw(bild)
    P = lambda r: [((x - X0) * FEIN, (z - Z0) * FEIN) for x, z in r]
    ordnung = [ACKER, HOF, WALD, WASSER]
    for farbe in ordnung:
        for art, ringe in osm:
            if FLAECHEN.get(art) != farbe:
                continue
            for r in ringe_schliessen([r for rolle, r in ringe if rolle != "inner"]):
                if len(r) > 2:
                    d.polygon(P(r), fill=farbe)
            for r in ringe_schliessen([r for rolle, r in ringe if rolle == "inner"]):
                if len(r) > 2:
                    d.polygon(P(r), fill=WIESE)
    for art, ringe in osm:
        if art.startswith("waterway="):
            d.line(P(ringe[0][1]), fill=WASSER, width=6, joint="curve")
    wege = [(BREITE[a[8:]], a[8:], r[0][1]) for a, r in osm if a.startswith("highway=") and a[8:] in BREITE]
    # Die Züge der B 17 malt die ausgerundete Achse, unter der ausgebauten Fahrbahn.
    gebaut = {tuple(q) for _, r in baue_b17.quelle() for q in r}
    wege = [w for w in wege if not all((round(x, 1), round(z, 1)) in gebaut for x, z in w[2])]
    for b, art, r in sorted(wege, key=lambda w: (w[1] not in UNBEFESTIGT, w[0])):
        d.line(P(r), fill=WEG if art in UNBEFESTIGT else ASPHALT if art in HAUPTSTRASSE else STRASSE,
                width=max(2, round(b * FEIN)), joint="curve")
    if tief:
        # Die Böschungen der Unterführung sind Wiese, kein Acker.
        i, j = np.meshgrid(np.arange(-360, -60, 1.), np.arange(2420, 3010, 1.))
        q = np.stack([i - 995, j], -1)
        # Das Rückhaltebecken in der Schleife der Abfahrt läge sonst halb auf der Böschung.
        for x, z in q[(tief.tiefe(q) > .1) | ((q[..., 0] > -1122) & (q[..., 0] < -1096) & (q[..., 1] > 2694) & (q[..., 1] < 2768))]:
            d.rectangle([((x - X0 - 1.5) * FEIN, (z - Z0 - 1.5) * FEIN), ((x - X0 + 1.5) * FEIN, (z - Z0 + 1.5) * FEIN)], fill=WIESE)
    for p, halb in strassen[::-1]:
        d.line(P(p), fill=ASPHALT, width=round(2 * float(np.median(halb)) * FEIN), joint="curve")
    d.line(P(achse), fill=GLEIS, width=14, joint="curve")
    return bild


def felder(bild, nachbar=True, wiese=None):
    """Schläge im Format von flurschlaege.bin, 2 m je Punkt: Kultur, Richtung, Zufall, Randabstand."""
    b, h = (X1 - X0) // 2, (Z1 - Z0) // 2
    klein = np.asarray(bild)[np.round((np.arange(h) * 2 + 1) * FEIN).astype(int)][:, np.round((np.arange(b) * 2 + 1) * FEIN).astype(int)]
    frei = np.where((klein == WIESE).all(2), 1, 0) + np.where((klein == ACKER).all(2), 2, 0)
    # Jeder Punkt, den ein Weg auch nur berührt, ist kein Feld. Sonst malt der Shader Halme über
    # die Fahrbahn und der Wegrand folgt dem groben Raster statt der feinen Karte.
    voll = np.asarray(bild)[:h * 2 * FEIN, :b * 2 * FEIN]
    fest = (voll == STRASSE).all(2) | (voll == ASPHALT).all(2) | (voll == WEG).all(2) | (voll == GLEIS).all(2)
    frei[fest.reshape(h, 2 * FEIN, b, 2 * FEIN).any((1, 3))] = 0
    flurkarte.BREITE = b
    gruppen = flurkarte.schlaege(frei.astype(np.uint8))
    # Die Schläge der westlichen Nachbarn laufen über die Kante bis zum nächsten Weg weiter.
    alt = np.asarray(Image.open(STRECKE / "flurschlaege.bin"))[(Z0 - 1780) // 2:(Z1 - 1780) // 2, 1999] if nachbar else np.zeros((h, 4), np.uint8)
    daten = np.zeros((h, b, 4), np.uint8)
    nummer = np.zeros((h, b), np.int64)
    for j in range(h):
        if alt[j, 0]:
            tief = 25 + int(alt[j, 2]) * 60 // 255
            sperre = np.flatnonzero(frei[j, :tief] == 0)
            tief = int(sperre[0]) if len(sperre) else tief
            daten[j, :tief, :3] = alt[j, :3]
            nummer[j, :tief] = -1 - (int(alt[j, 0]) << 16 | int(alt[j, 1]) << 8 | int(alt[j, 2]))
    r = np.random.default_rng(5365)
    for g in np.unique(gruppen[gruppen > 0]):
        z, x = np.nonzero((gruppen == g) & (nummer == 0))
        if len(z) < 60:
            continue
        acker = frei[z[0], x[0]] == 2
        m = np.array([x - x.mean(), z - z.mean()])
        c = m @ m.T
        w = .5 * math.atan2(2 * c[0, 1], c[0, 0] - c[1, 1])
        laengs, quer = m[0] * math.cos(w) + m[1] * math.sin(w), m[1] * math.cos(w) - m[0] * math.sin(w)
        # Lange Flächen quer zur Hauptachse teilen, die Bearbeitung läuft in der kurzen Richtung.
        teil = np.zeros(len(z), int)
        lage, k = laengs.min(), 0
        while lage < laengs.max():
            lage += r.uniform(38, 95)
            halb = quer > r.uniform(-20, 20) if np.ptp(quer) > 150 else np.zeros(len(z), bool)
            m2 = (laengs >= lage - 95) & (teil == 0) & (laengs < lage)
            teil[m2] = k * 2 + 1 + halb[m2]
            k += 1
        for t in np.unique(teil):
            q = teil == t
            sorte = (3, 4, 5, 6, 7, 2, 10) if acker else (1, 1, 2, 2, 10, 4, 3, 6)
            daten[z[q], x[q], :3] = (sorte[r.integers(len(sorte))] * 20, round(((w + math.pi / 2) % math.pi) * 255 / math.pi), r.integers(256))
            nummer[z[q], x[q]] = int(g) * 1000 + t
    rand = np.zeros((h, b), np.uint8)
    rand[1:][nummer[1:] != nummer[:-1]] = 255
    rand[:-1][nummer[1:] != nummer[:-1]] = 255
    rand[:, 1:][nummer[:, 1:] != nummer[:, :-1]] = 255
    rand[:, :-1][nummer[:, 1:] != nummer[:, :-1]] = 255
    rand[nummer == 0] = 255
    daten[..., 3] = 255 - np.asarray(Image.fromarray(rand).filter(ImageFilter.GaussianBlur(2.1)))
    daten[nummer == 0] = 0
    if wiese is not None:                  # Böschungen: Gras, keine Kultur
        daten[wiese] = 0
    print("Schläge", len(np.unique(nummer)) - 1)
    return daten


def baeume(bild, achse, halte, tief=None):
    """Wald aus der gemalten Karte, dazu lose Gehölze an Wegen und Bächen."""
    a, f = np.asarray(bild)[::2, ::2], FEIN / 2
    wald, wasser = (a == WALD).all(2), (a == WASSER).all(2)
    fest = (a == STRASSE).all(2) | (a == ASPHALT).all(2) | (a == WEG).all(2) | (a == GLEIS).all(2) | (a == HOF).all(2) | wasser
    voll = lambda m, k: np.asarray(Image.fromarray(m.astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(k))) > 0
    gesperrt, ufer = voll(fest, 9), voll(wasser, 21)
    r = np.random.default_rng(1886)
    orte = []
    for z in np.arange(Z0 + 5, Z1 - 5, 11.):
        for x in np.arange(X0 + 5, X1 - 5, 11.):
            u, v = x + r.uniform(-4, 4), z + r.uniform(-4, 4)
            i, j, w = round((u - X0) * f), round((v - Z0) * f), r.random()
            art = int(r.integers(0, 4))
            if gesperrt[j, i] or not (wald[j, i] or (ufer[j, i] and w < .30)):
                continue
            if np.hypot(*(achse - (u, v)).T).min() < 9 or min(np.hypot(*(h - (u, v))) for h in halte) < 30:
                continue
            orte.append((u, v, art if wald[j, i] else art % 2))
    orte = np.array(orte)
    if not tief:
        return orte.astype("<f4")
    # Böschungen und Deckel der Unterführung sind gehölzfrei.
    return orte[(tief.tiefe(orte[:, :2]) < .3) & ~tief.deckel(orte[:, :2])].astype("<f4")


def haeuser(osm, hoehe):
    """Einfache Häuser aus den Grundrissen im Format der .geo-Kacheln: Viereck mit Satteldach, sonst flach."""
    alle = []
    for art, ringe in osm:
        if not art.startswith("building="):
            continue
        p = np.array(ringe[0][1][:-1], float)
        m = p.mean(0)
        if len(p) < 3 or not (X0 + 4 < m[0] < X1 - 4 and Z0 + 4 < m[1] < Z1 - 4):
            continue
        x, z = p.T
        if (np.dot(x, np.roll(z, -1)) - np.dot(z, np.roll(x, -1))) < 0:
            p = p[::-1]
        boden = [hoehe(*q) for q in p]
        fuss, unten = max(boden), min(boden) - .6
        wort = art.split("=")[1]
        h = 2.7 if wort in ("garage", "garages", "shed", "roof") else 7.5 if wort == "industrial" else 5.6
        ton = .15 + .84 * ((m[0] * .137 + m[1] * .071) % 1)
        liste = []

        def dreieck(a, b, c, dach):
            for q in (a, b, c):
                liste.extend((*q, ton, dach, fuss))

        n = len(p)
        oben = [(a[0], fuss + h, a[1]) for a in p]
        for i in range(n):
            a, b = p[i], p[(i + 1) % n]
            A, B = (a[0], unten, a[1]), (b[0], unten, b[1])
            dreieck(A, B, oben[(i + 1) % n], 0)
            dreieck(A, oben[(i + 1) % n], oben[i], 0)
        if n == 4:
            i = 0 if np.hypot(*(p[1] - p[0])) < np.hypot(*(p[2] - p[1])) else 1
            q = [oben[(i + k) % 4] for k in range(4)]
            first = min(4.5, .42 * np.hypot(q[0][0] - q[1][0], q[0][2] - q[1][2]))
            f1 = ((q[0][0] + q[1][0]) / 2, q[0][1] + first, (q[0][2] + q[1][2]) / 2)
            f2 = ((q[2][0] + q[3][0]) / 2, q[0][1] + first, (q[2][2] + q[3][2]) / 2)
            dreieck(q[0], q[1], f1, 0)
            dreieck(q[2], q[3], f2, 0)
            for t in ((q[1], q[2], f2), (q[1], f2, f1), (q[3], q[0], f1), (q[3], f1, f2)):
                dreieck(*t, 1)
        else:
            # Ohren abschneiden, ein Fächer würde bei Winkelbauten über den Hof reichen.
            rest = list(range(n))
            kreuz = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
            while len(rest) > 2:
                for k in range(len(rest)):
                    a, b, c = rest[k - 1], rest[k], rest[(k + 1) % len(rest)]
                    if kreuz(p[a], p[b], p[c]) > 0 and not any(
                            min(kreuz(p[a], p[b], p[o]), kreuz(p[b], p[c], p[o]), kreuz(p[c], p[a], p[o])) >= 0
                            for o in rest if o not in (a, b, c)):
                        break
                dreieck(oben[a], oben[b], oben[c], 1)
                rest.pop(k)
        alle.append((m[1], liste))
    return alle


def anschluesse():
    """Wege in die Flurkacheln malen, aus der Feldkarte nehmen und die Bäume darauf entfernen."""
    pfad = STRECKE / "flurschlaege.bin"
    felder_alt = np.array(Image.open(pfad))
    neu = Image.new("L", (felder_alt.shape[1], felder_alt.shape[0]))
    for _, punkte, breite, _ in ANSCHLUSS:
        ImageDraw.Draw(neu).line([((x + 5355) / 2, (z - 1780) / 2) for x, z in punkte], fill=255,
                                 width=round(breite / 2) + 2, joint="curve")
    neu = np.asarray(neu) > 0
    if felder_alt[neu].any():
        felder_alt[neu] = 0
        Image.fromarray(felder_alt).save(pfad, format="PNG")
    for ecke, punkte, breite, farbe in ANSCHLUSS:
        pfad = STRECKE / ("fuchstal/%d_%d.rgb" % ecke)
        bild = Image.open(pfad).convert("RGB")
        vorher = bild.tobytes()
        ImageDraw.Draw(bild).line([((x - ecke[0]) * 3, (z - ecke[1]) * 3) for x, z in punkte], fill=farbe,
                                  width=round(breite * 3), joint="curve")
        if bild.tobytes() != vorher:
            bild.save(pfad, format="PNG", optimize=True)
            print("Weg ergänzt in", pfad.name)
        pfad = pfad.with_suffix(".bin")
        daten = np.fromfile(pfad, "<f4")
        baum = daten[2601:].reshape(-1, 3)
        p = np.array(punkte, float)
        linie = np.concatenate([np.linspace(a, b, 60) for a, b in zip(p, p[1:])])
        frei = np.array([np.hypot(*(linie - q[:2]).T).min() >= breite / 2 + 1.6 for q in baum], bool)
        if not frei.all():
            np.r_[daten[:2601], baum[frei].ravel()].astype("<f4").tofile(pfad)
            print(int((~frei).sum()), "Bäume auf dem Weg entfernt in", pfad.name)


def main():
    osm = json.loads((WURZEL / "Tools/bahnflur_quellen/osm.json").read_text("utf8"))["flaechen"]
    plan = json.loads((STRECKE / "fuchstalbahn.json").read_text("utf8"))
    gleis = np.array([p[:3] for p in plan["achse"]], float)
    achse = gleis[:, [0, 2]]
    halte = [achse[h["index"]] for h in plan["halte"]]
    ZIEL.mkdir(exist_ok=True)
    if len(sys.argv) > 1:
        gelaende(Hoehe(sys.argv[1])).astype("<f4").tofile(NATUR)
    h = mit_bahn(np.fromfile(NATUR, "<f4").reshape(REIHEN, SPALTEN).astype(float), gleis)
    h, strassen, tief = baue_b17.strasse(h, gleis)
    h.astype("<f4").tofile(ZIEL / "hoehen.bin")

    def hoehe(x, z):
        u, v = np.clip((x - X0) / 10, 0, SPALTEN - 1.001), np.clip((z - Z0) / 8, 0, REIHEN - 1.001)
        i, j = int(u), int(v)
        u, v = u - i, v - j
        return (h[j, i] * (1 - u) + h[j, i + 1] * u) * (1 - v) + (h[j + 1, i] * (1 - u) + h[j + 1, i + 1] * u) * v

    bild = karte(osm, achse, strassen, tief)
    mitte = np.stack(np.meshgrid(X0 + 1 + 2. * np.arange((X1 - X0) // 2), Z0 + 1 + 2. * np.arange((Z1 - Z0) // 2)), -1)
    Image.fromarray(felder(bild, wiese=tief.tiefe(mitte) > .05)).save(ZIEL / "schlaege.bin", format="PNG", optimize=True)
    wald, haus = baeume(bild, achse, halte, tief), haeuser(osm, hoehe)
    for k in range((Z1 - Z0) // LANG):
        a, b = Z0 + k * LANG, Z0 + (k + 1) * LANG
        oben = round((a - Z0) * FEIN)
        bild.crop((0, oben, bild.width, oben + round(LANG * FEIN) + 1)).quantize(64, dither=0).convert("RGB").save(
            ZIEL / f"{k:02d}.rgb", format="PNG", optimize=True)
        w = wald[(wald[:, 1] >= a) & (wald[:, 1] < b)]
        g = np.array([v for z, l in haus if a <= z < b for v in l], "<f4")
        (ZIEL / f"{k:02d}.bin").write_bytes(struct.pack("<I", len(w)) + w.tobytes() + g.tobytes())
    # Weicher Schatten am Stammfuß, wie flurlicht.bin zwei Meter je Bildpunkt.
    licht = Image.new("L", ((X1 - X0) // 2, (Z1 - Z0) // 2))
    d = ImageDraw.Draw(licht)
    for u, v, _ in wald:
        i, j = (u - X0) / 2, (v - Z0) / 2
        d.ellipse((i - 1.6, j - 1.6, i + 1.6, j + 1.6), fill=175)
    licht.filter(ImageFilter.GaussianBlur(1.3)).save(ZIEL / "licht.bin", format="PNG", optimize=True)
    print("Bäume", len(wald), "Häuser", len(haus), "Höhen %.1f bis %.1f m" % (h.min(), h.max()))
    anschluesse()


if __name__ == "__main__":
    main()
