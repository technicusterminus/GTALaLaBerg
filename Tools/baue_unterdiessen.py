"""Häuser von Unterdießen: aus den amtlichen Baukörpern (strecke/fuchstal/*.geo) werden Häuser mit
Dachüberstand, Pfetten, Schalung, Fenstern, Läden, Balkonen und Toren.

Aufruf: python Tools/baue_unterdiessen.py      Ergebnis: Godot/strecke/unterdiessen.bin
Hausnummern und Wege: Tools/unterdiessen_quelle.json (© OpenStreetMap-Mitwirkende, ODbL 1.0).
Aussehen je Hausnummer: STIL. Es ist vor Ort in Straßenansichten abgelesen und selbst modelliert,
Aufnahmen sind nicht enthalten. Nicht einsehbare Häuser bekommen eine ortsübliche Mischung.
"""
import gzip
import json
import math
import struct
import sys
from collections import defaultdict
from pathlib import Path

import numpy as np

import unterdiessen_boden as boden
import unterdiessen_garten as garten
import unterdiessen_leben as leben

WURZEL = Path(__file__).resolve().parents[1]
STRECKE = WURZEL / "Godot/strecke"
ZELLE = 100.0
KACHELN = [(x, z) for x in (-4155, -3755, -3355, -2955) for z in (6980, 7380, 7780, 8180)]

# Oberflächen, siehe shader/dorfhaus.gdshader
PUTZ, SCHALUNG, ZIEGEL, FENSTER, HOLZ, BLECH, LADEN, TOR, BLUMEN, BRETTER, SOLAR, FLACH, STEIN, GARAGE, SCHINDEL, KIRCHE, SCHEIBE = range(17)

WEISS, CREME, GELB, OCKER, GRAU = (238, 235, 226), (233, 222, 196), (231, 203, 138), (214, 176, 112), (206, 206, 200)
ROSA, ROT = (226, 196, 180), (150, 52, 42)
D_ROT, D_BRAUN, D_ORANGE, D_DUNKEL, D_ANTHRAZIT = (152, 82, 62), (122, 78, 62), (190, 98, 66), (96, 70, 60), (76, 78, 82)
H_DUNKEL, H_BRAUN, H_WARM, H_GRAU, H_HELL = (94, 67, 49), (120, 80, 53), (164, 108, 66), (160, 150, 136), (214, 170, 116)
L_GRUEN, L_BRAUN, L_BLAU, L_GRAU, L_ROT = (48, 82, 58), (104, 66, 42), (74, 96, 132), (92, 98, 100), (122, 54, 40)
F_WEISS, F_BRAUN, F_OCKER, F_GRAU = (236, 236, 232), (98, 62, 38), (184, 124, 62), (78, 82, 86)

# putz, dach, holz (Farbe), schalung: "" | giebel | og | alles, laeden, rahmen, balkon, stall (Anteil am Firstende), pv
STIL = {
    "Bahnhofstraße 2": dict(putz=WEISS, schalung="og", holz=H_GRAU, rahmen=F_WEISS, blumen=1, dach=D_BRAUN, balkon=0),
    "Bahnhofstraße 4": dict(putz=GELB, dach=D_BRAUN, rahmen=F_WEISS, schalung=""),
    "Bahnhofstraße 5": dict(putz=WEISS, schindel=1, laeden=L_BRAUN, dach=D_BRAUN, schalung=""),
    "Bahnhofstraße 6": dict(putz=WEISS, schalung="og", holz=H_GRAU, dach=D_BRAUN),
    "Bahnhofstraße 8": dict(putz=WEISS, laeden=L_GRUEN, dach=D_BRAUN, stall=.5, holz=H_DUNKEL, schalung="", balkon=0),
    "Bahnhofstraße 9": dict(putz=WEISS, laeden=L_GRUEN, dach=D_ORANGE, schalung="", holz=H_DUNKEL, balkon=0),
    "Bahnhofstraße 10": dict(putz=WEISS, dach=D_BRAUN, schalung="", balkon=0),
    "Bahnhofstraße 12": dict(putz=WEISS, laeden=L_GRUEN, dach=D_ROT, schalung="", balkon=0),
    "Bahnhofstraße 23": dict(putz=WEISS, laeden=L_GRUEN, dach=D_ROT, schalung="", holz=H_BRAUN, balkon=0),
    "Bahnhofstraße 21": dict(putz=CREME, laeden=L_BRAUN, dach=D_BRAUN, schalung="og", holz=H_BRAUN),
    "Am Wiesbach 1": dict(putz=WEISS, laeden=L_GRAU, dach=D_ORANGE, schalung="", balkon=0),
    "@-3611,7735": dict(art="stadel", putz=WEISS, schalung="og", holz=H_HELL, dach=D_ORANGE),
    "@-3600,7737": dict(art="stadel", putz=WEISS, schalung="og", holz=H_HELL, dach=D_ORANGE),
    "@-3784,7824": dict(art="stadel", putz=(224, 218, 204), schalung="", holz=H_DUNKEL, dach=D_BRAUN),
    "@-3609,7597": dict(art="stadel", putz=WEISS, schalung="", holz=H_DUNKEL, dach=D_ROT, tor=(2.9, 2.7), luke=1),
    "Am Wiesbach 3": dict(putz=WEISS, dach=D_BRAUN, balkon=1, holz=H_BRAUN, rahmen=F_BRAUN, schalung=""),
    "Am Wiesbach 11": dict(putz=CREME, dach=D_BRAUN, schalung="", rahmen=F_BRAUN),
    "Am Wiesbach 13": dict(putz=CREME, dach=D_BRAUN, schalung="", rahmen=F_BRAUN, balkon=0),
    "Am Wiesbach 16": dict(putz=WEISS, dach=D_BRAUN, stall=.5, holz=H_DUNKEL, schalung=""),
    "Am Wiesbach 17": dict(putz=WEISS, dach=D_ORANGE, rahmen=F_OCKER, schalung="", gaube=1, balkon=0),
    "Am Wiesbach 19": dict(putz=WEISS, dach=D_ORANGE, rahmen=F_WEISS, schalung=""),
    "Am Wiesbach 21": dict(putz=WEISS, dach=D_ORANGE, rahmen=F_WEISS, schalung="", laeden=L_ROT),
    "Am Wiesbach 23": dict(putz=WEISS, dach=D_BRAUN, rahmen=F_OCKER, schalung="", holz=H_BRAUN, balkon=0),
    "Am Wiesbach 22": dict(putz=WEISS, dach=D_ROT, schalung="og", holz=H_BRAUN, rahmen=F_BRAUN, balkon=1),
    "Am Wiesbach 24": dict(putz=WEISS, dach=D_BRAUN, schalung="og", holz=H_DUNKEL, rahmen=F_BRAUN, balkon=1),
    "Schloßberg 1": dict(putz=WEISS, dach=D_ORANGE, rahmen=F_WEISS, schalung="", tuer=L_BLAU, balkon=0),
    "Schloßberg 2": dict(putz=WEISS, dach=D_ORANGE, rahmen=F_WEISS, schalung="", tuer=L_BLAU, balkon=0, laeden=None),
    "Schloßberg 4": dict(putz=WEISS, dach=D_ORANGE, rahmen=F_WEISS, schalung="", tuer=L_BLAU, balkon=0, laeden=None),
    "Schloßberg 8": dict(putz=WEISS, dach=D_ROT, schalung="giebel", holz=H_DUNKEL, balkon=1),
    "Raiffeisenstraße 3": dict(putz=CREME, dach=D_ORANGE, laeden=L_BLAU, rahmen=F_BRAUN, schalung=""),
    "Raiffeisenstraße 5": dict(putz=WEISS, dach=D_BRAUN, laeden=L_BLAU, rahmen=F_WEISS, schalung=""),
    "Raiffeisenstraße 2": dict(putz=WEISS, dach=D_BRAUN, schalung="", rahmen=F_BRAUN),
    "Ellighofer Straße 7": dict(putz=GELB, dach=D_ROT, laeden=L_GRAU, schalung="", balkon=0),
    "Ellighofer Straße 9": dict(putz=WEISS, dach=D_ROT, pv=1, schalung="", balkon=0),
    "Ellighofer Straße 12": dict(schalung="alles", holz=H_GRAU, dach=D_BRAUN),
    "Ellighofer Straße 19": dict(putz=WEISS, dach=D_BRAUN, laeden=L_ROT, schalung="giebel", holz=H_WARM),
    "Ellighofer Straße 23": dict(schalung="alles", holz=H_DUNKEL, dach=D_BRAUN),
    "Ellighofer Straße 24": dict(schalung="alles", holz=H_WARM, dach=D_ROT, rahmen=F_BRAUN, balkon=0),
    "Ellighofer Straße 27": dict(schalung="alles", holz=H_DUNKEL, dach=D_DUNKEL, rahmen=F_BRAUN),
    "Ellighofer Straße 29": dict(putz=WEISS, dach=D_ORANGE, schalung="", balkon=0),
    "Ellighofer Straße 33": dict(putz=WEISS, dach=D_BRAUN, laeden=L_BLAU, schalung="", balkon=0),
    "Ellighofer Straße 35": dict(putz=GELB, dach=D_BRAUN, rahmen=F_WEISS, schalung="", schuessel=1),
    "Schäferweg 4": dict(putz=WEISS, dach=D_BRAUN, schalung="og", holz=H_DUNKEL),
    "Schäferweg 2": dict(putz=WEISS, dach=D_ANTHRAZIT, schalung=""),
}
NEUBAU = {"Wiesenweg", "Dorfäcker", "Am Öschle", "Hofänger", "Angerfeld", "Sonnenweg"}


def zufall(*w):
    """Immer gleiche Zahl zwischen 0 und 1."""
    h = 2166136261
    for c in repr(w).encode():
        h = (h ^ c) * 16777619 & 0xffffffff
    h ^= h >> 15
    h = h * 2246822519 & 0xffffffff
    h ^= h >> 13
    return (h & 0xffffff) / 0x1000000


def waehle(z, liste):
    for teil, wert in liste:
        if z < teil:
            return wert
        z -= teil
    return liste[-1][1]


def plus(a, b, t=1.0):
    return (a[0] + b[0] * t, a[1] + b[1] * t, a[2] + b[2] * t)


def skalar(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def kreuz(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def minus(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def einheit(a):
    l = math.sqrt(skalar(a, a)) or 1.0
    return (a[0] / l, a[1] / l, a[2] / l)


class Netz:
    def __init__(self):
        self.p, self.n, self.uv, self.uv2, self.c, self.i = [], [], [], [], [], []

    def flaeche(self, ecken, n, uv, art, farbe, uv2=(0.0, 0.0)):
        """Konvexes Vieleck. Der Umlauf richtet sich nach der Normalen."""
        k = len(self.p)
        self.p += ecken
        self.n += [n] * len(ecken)
        self.uv += uv
        self.uv2 += [uv2] * len(ecken)
        self.c += [(*farbe, art * 8 + 4)] * len(ecken)
        vor = skalar(kreuz(minus(ecken[1], ecken[0]), minus(ecken[2], ecken[0])), n) < 0
        for j in range(1, len(ecken) - 1):
            self.i += [k, k + j, k + j + 1] if vor else [k, k + j + 1, k + j]

    def kasten(self, mitte, a, b, c, art, farbe, uv2=(0.0, 0.0), ohne=""):
        """Quader aus drei Halbachsen. ohne: Seiten weglassen (a A b B c C, groß = negative Seite)."""
        for name, v, u, w in (("a", a, b, c), ("b", b, a, c), ("c", c, a, b)):
            lu, lw = math.sqrt(skalar(u, u)), math.sqrt(skalar(w, w))
            # Maserung läuft längs der langen Kante.
            for vz, nn in ((1, name), (-1, name.upper())):
                if nn in ohne:
                    continue
                m = plus(mitte, v, vz)
                e = [plus(plus(m, u, s), w, t) for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
                q = [(s * lu, t * lw) for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
                if lu > lw:
                    q = [(y, x) for x, y in q]
                self.flaeche(e, einheit(plus((0, 0, 0), v, vz)), q, art, farbe, uv2)


class Gelaende:
    def __init__(self):
        self.k = {}
        for f in (STRECKE / "fuchstal").glob("*.bin"):
            e = tuple(map(int, f.stem.split("_")))
            self.k[e] = np.fromfile(f, "<f4", 2601).reshape(51, 51)

    def __call__(self, x, z):
        e = (int((x + 5355) // 400 * 400 - 5355), int((z - 1780) // 400 * 400 + 1780))
        a = self.k.get(e)
        if a is None:
            return 0.0
        u, v = (x - e[0]) / 8, (z - e[1]) / 8
        i, j = min(int(u), 49), min(int(v), 49)
        u, v = u - i, v - j
        if u + v <= 1:
            return float(a[j, i] * (1 - u - v) + a[j, i + 1] * u + a[j + 1, i] * v)
        return float(a[j + 1, i + 1] * (u + v - 1) + a[j + 1, i] * (1 - u) + a[j, i + 1] * (1 - v))


class Haus:
    pass


def im_vieleck(p, v):
    drin = False
    for (x1, z1), (x2, z2) in zip(v, v[1:] + v[:1]):
        if (z1 > p[1]) != (z2 > p[1]) and p[0] < (x2 - x1) * (p[1] - z1) / (z2 - z1) + x1:
            drin = not drin
    return drin


def strecke_abstand(p, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    l2 = dx * dx + dz * dz or 1e-9
    t = max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dz) / l2))
    q = (a[0] + dx * t, a[1] + dz * t)
    return math.dist(p, q), q


class Wege:
    """Nächster Punkt auf einem Weg, in Zellen von 40 m vorsortiert."""
    def __init__(self, wege):
        self.z = defaultdict(list)
        for w in wege:
            for a, b in zip(w["p"], w["p"][1:]):
                n = max(1, int(math.dist(a, b) / 20))
                merk = set()
                for i in range(n + 1):
                    x, z = a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n
                    for di in (-1, 0, 1):
                        for dj in (-1, 0, 1):
                            merk.add((int(x // 40) + di, int(z // 40) + dj))
                for m in merk:
                    self.z[m].append((a, b, w))

    def __call__(self, p):
        best = (1e9, None, None)
        for a, b, w in self.z.get((int(p[0] // 40), int(p[1] // 40)), ()):
            d, q = strecke_abstand(p, a, b)
            if d < best[0]:
                best = (d, q, w)
        return best


class Dachlage:
    """Höchstes Dach über einem Punkt, für Nachbarn und verdeckte Wände."""
    def __init__(self, haeuser):
        self.z = defaultdict(list)
        for h in haeuser:
            for t in h.dach:
                x, z = t[:, 0], t[:, 2]
                d = (z[1] - z[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (z[0] - z[2])
                if abs(d) < 1e-6:
                    continue
                e = (x[2], z[2], (z[1] - z[2]) / d, (x[2] - x[1]) / d, (z[2] - z[0]) / d, (x[0] - x[2]) / d, *map(float, t[:, 1]), h)
                for i in range(int(x.min() // 8), int(x.max() // 8) + 1):
                    for j in range(int(z.min() // 8), int(z.max() // 8) + 1):
                        self.z[i, j].append(e)

    def __call__(self, x, z, ohne=None):
        best = -1e9
        for x2, z2, a, b, c, d, y0, y1, y2, h in self.z.get((int(x // 8), int(z // 8)), ()):
            if h is ohne:
                continue
            u = a * (x - x2) + b * (z - z2)
            v = c * (x - x2) + d * (z - z2)
            if u >= -1e-4 and v >= -1e-4 and u + v <= 1.0001:
                best = max(best, u * y0 + v * y1 + (1 - u - v) * y2)
        return best


def lade_haeuser(q):
    haeuser = []
    for e in KACHELN:
        f = STRECKE / f"fuchstal/{e[0]}_{e[1]}.geo"
        if not f.exists():
            continue
        v = np.fromfile(f, "<f4").reshape(-1, 3, 6).astype(float)
        teile = defaultdict(list)
        for k in range(len(v)):
            teile[round(v[k, 0, 3], 5), round(v[k, 0, 5], 2)].append(k)
        # Zwei Häuser können dieselbe Kennzahl tragen: nach Abstand trennen.
        for (zahl, sockel), ks in teile.items():
            t = v[ks]
            m = t[:, :, [0, 2]].mean(1)
            gruppe = -np.ones(len(ks), int)
            n = 0
            for i in range(len(ks)):
                if gruppe[i] >= 0:
                    continue
                gruppe[i] = n
                offen = [i]
                while offen:
                    a = offen.pop()
                    nah = (gruppe < 0) & (np.abs(t[:, :, [0, 2]][:, :, None] - t[a][:, [0, 2]][None, None]).max(-1).min((1, 2)) < .05)
                    gruppe[nah] = n
                    offen += list(np.nonzero(nah)[0])
                n += 1
            for g in range(n):
                s = t[gruppe == g]
                h = Haus()
                h.dach, h.wand = s[s[:, 0, 4] > .5][:, :, :3], s[s[:, 0, 4] <= .5][:, :, :3]
                if not len(h.dach):
                    continue
                h.zahl, h.y0, h.kachel = zahl, sockel, e
                d = h.dach
                fl = np.abs((d[:, 1, 0] - d[:, 0, 0]) * (d[:, 2, 2] - d[:, 0, 2]) - (d[:, 2, 0] - d[:, 0, 0]) * (d[:, 1, 2] - d[:, 0, 2])) / 2
                h.flaeche = float(fl.sum())
                c = (d.mean(1)[:, [0, 2]] * fl[:, None]).sum(0) / max(fl.sum(), 1e-6)
                h.ort = (float(c[0]), float(c[1]))
                h.first = float(d[:, :, 1].max())
                h.traufe = float(d[:, :, 1].min())
                haeuser.append(h)
    # Hausnummer und Nutzung
    for o in q["haeuser"]:
        o["v"] = [tuple(p) for p in o["p"][:-1]]
        xs, zs = [p[0] for p in o["v"]], [p[1] for p in o["v"]]
        o["r"] = (min(xs) - 2, min(zs) - 2, max(xs) + 2, max(zs) + 2)
        o["teile"] = []
    for h in haeuser:
        h.osm = None
        for o in q["haeuser"]:
            r = o["r"]
            if r[0] < h.ort[0] < r[2] and r[1] < h.ort[1] < r[3] and im_vieleck(h.ort, o["v"]):
                h.osm = o
                o["teile"].append(h)
                break
    for h in haeuser:
        o = h.osm
        h.haupt = o is not None and max(o["teile"], key=lambda t: t.flaeche) is h
        h.name = (o["str"] + " " + o["nr"]).strip() if o else ""
        hoch = h.first - h.y0
        art = o["art"] if o else ""
        if art == "church":
            h.art = "kirche"
        elif art == "garage" or (not h.name and h.flaeche < 75 and hoch < 4.6 and h.flaeche > 15):
            h.art = "garage"
        elif h.name and h.haupt and hoch > 4.0:
            h.art = "haus"
        elif h.flaeche < 30 or hoch < 3.0:
            h.art = "schuppen"
        elif art in ("barn", "farm_auxiliary", "shed") or (not h.name and h.flaeche > 95):
            h.art = "stadel"
        elif h.name:
            h.art = "anbau"
        else:
            h.art = "haus" if zufall("unbenannt", h.zahl) < .45 and h.flaeche < 220 else "stadel"
        h.eigen = {}
    # Gebäude ohne eigene Hausnummer sind über ihren Ort benannt.
    for name, eigen in STIL.items():
        if name[0] == "@":
            o = tuple(map(float, name[1:].split(",")))
            h = min(haeuser, key=lambda h: math.dist(h.ort, o))
            assert math.dist(h.ort, o) < 3, name
            h.eigen = {k: v for k, v in eigen.items() if k != "art"}
            h.art = eigen["art"]
    return haeuser


def stil(h):
    z = lambda *a: zufall(h.zahl, round(h.ort[0]), *a)
    strasse = h.osm["str"] if h.osm else ""
    neu = strasse in NEUBAU
    s = dict(
        putz=waehle(z("putz"), [(.70, WEISS), (.12, CREME), (.07, GELB), (.03, OCKER), (.05, GRAU), (.03, ROSA)]),
        dach=waehle(z("dach"), [(.34, D_ROT), (.34, D_BRAUN), (.14, D_ORANGE), (.10, D_DUNKEL), (.08, D_ANTHRAZIT)] if not neu else
                    [(.36, D_ROT), (.16, D_BRAUN), (.20, D_ORANGE), (.10, D_DUNKEL), (.18, D_ANTHRAZIT)]),
        holz=waehle(z("holz"), [(.34, H_DUNKEL), (.34, H_BRAUN), (.16, H_WARM), (.10, H_GRAU), (.06, H_HELL)]),
        schalung=waehle(z("schal"), [(.50, ""), (.30, "giebel"), (.14, "og"), (.06, "alles")] if not neu else [(.72, ""), (.20, "giebel"), (.08, "og")]),
        laeden=waehle(z("laden"), [(.50, None), (.16, L_GRUEN), (.18, L_BRAUN), (.05, L_BLAU), (.05, L_GRAU), (.06, L_ROT)] if not neu else
                      [(.78, None), (.08, L_BRAUN), (.06, L_GRUEN), (.08, L_GRAU)]),
        rahmen=waehle(z("rahmen"), [(.56, F_WEISS), (.30, F_BRAUN), (.14, F_OCKER)] if not neu else [(.66, F_WEISS), (.20, F_BRAUN), (.14, F_GRAU)]),
        balkon=int(z("balkon") < (.44 if not neu else .36)), stall=0.0, pv=int(z("pv") < (.18 if not neu else .30)),
        blumen=int(z("blumen") < .34), schuessel=int(z("sat") < .26), schindel=0, tuer=None, gaube=0,
        sprossen=int(z("sprossen") < (.34 if not neu else .12)), kamin=1, neu=neu)
    if h.art in ("haus", "anbau") and not neu and h.flaeche > 210 and h.art == "haus":
        s["stall"] = .42 if z("stall") < .7 else 0.0
        s["balkon"] = 0
    if h.art == "stadel":
        s.update(schalung=waehle(z("st"), [(.55, "alles"), (.25, "og"), (.20, "")]), laeden=None, balkon=0, blumen=0, schuessel=0, kamin=0,
                 holz=waehle(z("sth"), [(.36, H_DUNKEL), (.34, H_GRAU), (.20, H_BRAUN), (.10, H_HELL)]), putz=WEISS)
        s["pv"] = int(z("pv") < .3)
    if h.art in ("garage", "schuppen"):
        s.update(balkon=0, blumen=0, schuessel=0, kamin=0, pv=0, laeden=None, schalung="alles" if z("gs") < (.24 if h.art == "garage" else .7) else "")
    if h.name in STIL:
        eigen = STIL[h.name]
        s["stall"] = 0.0
        s.update({k: v for k, v in eigen.items() if h.art in ("haus",) or k in ("putz", "dach", "holz", "rahmen", "laeden")})
    s.update(h.eigen)
    return s


def ton(f, z, um=.07):
    k = 1 + (z - .5) * 2 * um
    return tuple(max(0, min(255, int(round(c * k)))) for c in f)


class Wand:
    """Ebene Wandfläche: u läuft waagrecht, y senkrecht, n zeigt nach außen."""
    def __init__(self, tri, n, u):
        self.n, self.u = n, u
        self.o = float(np.dot(tri[0, 0], n))
        t = [[(float(p @ np.array(u)), float(p[1])) for p in d] for d in tri]
        self.t = t
        alle = [p for d in t for p in d]
        self.u0, self.u1 = min(p[0] for p in alle), max(p[0] for p in alle)
        self.y0, self.y1 = min(p[1] for p in alle), max(p[1] for p in alle)
        self.l = self.u1 - self.u0

    def welt(self, u, y, vor=0.0):
        n, a = self.n, self.u
        d = self.o + vor
        return (n[0] * d + a[0] * u, y, n[2] * d + a[2] * u)

    def drin(self, u, y):
        for (ax, ay), (bx, by), (cx, cy) in self.t:
            d = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
            if abs(d) < 1e-9:
                continue
            a = ((by - cy) * (u - cx) + (cx - bx) * (y - cy)) / d
            b = ((cy - ay) * (u - cx) + (ax - cx) * (y - cy)) / d
            if a >= -1e-3 and b >= -1e-3 and a + b <= 1.001:
                return True
        return False

    def oben(self, u):
        y = self.y0
        for d in self.t:
            for (ax, ay), (bx, by) in ((d[0], d[1]), (d[1], d[2]), (d[2], d[0])):
                if min(ax, bx) - 1e-6 <= u <= max(ax, bx) + 1e-6:
                    y = max(y, ay if abs(bx - ax) < 1e-6 else ay + (by - ay) * (u - ax) / (bx - ax), by if abs(bx - ax) < 1e-6 else -1e9)
        return y

    def passt(self, u, y, b, h, rand=.3):
        return all(self.drin(u + s * (b / 2 + rand), yy) for s in (-1, 1) for yy in (y - .05, y + h + rand)) and self.drin(u, y + h + rand)


def waende(h, lage):
    gruppen = defaultdict(list)
    for t in h.wand:
        n = np.cross(t[1] - t[0], t[2] - t[0])
        l = np.hypot(n[0], n[2])
        if l < 1e-4:
            continue
        nx, nz = n[0] / l, n[2] / l
        if nx < -1e-3 or (abs(nx) <= 1e-3 and nz < 0):
            nx, nz = -nx, -nz
        w = round(math.degrees(math.atan2(nz, nx)) / 2.0)
        o = (t[0, 0] - h.ort[0]) * nx + (t[0, 2] - h.ort[1]) * nz
        gruppen[w, round(o / .12)].append((t, nx, nz))
    # Nachbarfächer zusammenlegen
    fertig = []
    for (w, o), liste in sorted(gruppen.items()):
        for g in fertig:
            if abs(g[0] - w) <= 1 and abs(g[1] - o) <= 1:
                g[2].extend(liste)
                break
        else:
            fertig.append([w, o, list(liste)])
    aus = []
    for _, _, liste in fertig:
        tri = np.array([t for t, _, _ in liste])
        nx, nz = np.mean([a for _, a, _ in liste]), np.mean([b for _, _, b in liste])
        l = math.hypot(nx, nz)
        nx, nz = float(nx / l), float(nz / l)
        # waagrecht getrennte Stücke einzeln behandeln
        u = (-nz, 0.0, nx)
        lo = (tri @ np.array(u)).min(1)
        hi = (tri @ np.array(u)).max(1)
        folge = np.argsort(lo)
        stueck, ende = [], -1e9
        for k in folge:
            if lo[k] > ende + .03 and stueck:
                aus.append(_richte(tri[stueck], nx, nz, h, lage))
                stueck = []
                ende = -1e9
            stueck.append(k)
            ende = max(ende, hi[k])
        aus.append(_richte(tri[stueck], nx, nz, h, lage))
    return [w for w in aus if w is not None and w.l > .25]


def _richte(tri, nx, nz, h, lage):
    m = tri.reshape(-1, 3)
    u = np.array((-nz, 0, nx))
    s = m @ u
    c = (s.min() + s.max()) / 2
    o = float(np.mean(m[:, 0] * nx + m[:, 2] * nz))
    innen = 0
    for a in (.25, .5, .75):
        q = s.min() + (s.max() - s.min()) * a
        for vz in (1, -1):
            x, z = nx * (o + vz * .3) + u[0] * q, nz * (o + vz * .3) + u[2] * q
            innen += vz * (_eigen(h, x, z))
    if innen > 0:
        nx, nz = -nx, -nz
    return Wand(tri, (nx, 0.0, nz), (-nz, 0.0, nx))


def _eigen(h, x, z):
    for t in h.dach:
        a, b, c = t[:, [0, 2]]
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-9:
            continue
        p = ((b[1] - c[1]) * (x - c[0]) + (c[0] - b[0]) * (z - c[1])) / d
        q = ((c[1] - a[1]) * (x - c[0]) + (a[0] - c[0]) * (z - c[1])) / d
        if p >= 0 and q >= 0 and p + q <= 1:
            return 1
    return 0


def schneide(t, achse, grenze, vz):
    """Dreieck oder Vieleck an einer achsparallelen Geraden kappen."""
    aus = []
    for p, q in zip(t, t[1:] + t[:1]):
        a, b = vz * (p[achse] - grenze), vz * (q[achse] - grenze)
        if a >= 0:
            aus.append(p)
        if (a > 0) != (b > 0) and abs(a - b) > 1e-9:
            k = a / (a - b)
            aus.append((p[0] + (q[0] - p[0]) * k, p[1] + (q[1] - p[1]) * k))
    return aus


def verkleide(netz, w, u0, u1, y0, y1, vor, art, farbe, uv2):
    """Zweite Haut vor der Wand, zugeschnitten auf deren Umriss."""
    for t in w.t:
        v = [tuple(p) for p in t]
        for a, g, s in ((0, u0, 1), (0, u1, -1), (1, y0, 1), (1, y1, -1)):
            v = schneide(v, a, g, s)
            if len(v) < 3:
                break
        if len(v) >= 3:
            netz.flaeche([w.welt(u, y, vor) for u, y in v], w.n, [(u, y) for u, y in v], art, farbe, uv2)


def dachflaechen(h):
    """Zusammenhängende ebene Dachflächen mit Umriss."""
    ecken, nr = {}, []
    punkte = []
    for t in h.dach:
        k = []
        for p in t:
            s = (round(p[0] * 40), round(p[1] * 40), round(p[2] * 40))
            if s not in ecken:
                ecken[s] = len(punkte)
                punkte.append(tuple(map(float, p)))
            k.append(ecken[s])
        nr.append(k)
    ebenen = []
    for k in nr:
        if len(set(k)) < 3:
            ebenen.append(None)
            continue
        a, b, c = (punkte[i] for i in k)
        n = einheit(kreuz(minus(b, a), minus(c, a)))
        if n[1] < 0:
            n = (-n[0], -n[1], -n[2])
            k[1], k[2] = k[2], k[1]
        ebenen.append((n, a))
    kanten = defaultdict(list)
    for i, k in enumerate(nr):
        if ebenen[i]:
            for a, b in ((k[0], k[1]), (k[1], k[2]), (k[2], k[0])):
                kanten[min(a, b), max(a, b)].append(i)
    frei = {i for i in range(len(nr)) if ebenen[i]}
    aus = []
    while frei:
        i = frei.pop()
        teil, offen = [i], [i]
        while offen:
            j = offen.pop()
            k = nr[j]
            for a, b in ((k[0], k[1]), (k[1], k[2]), (k[2], k[0])):
                for m in kanten[min(a, b), max(a, b)]:
                    if m in frei and skalar(ebenen[m][0], ebenen[i][0]) > .9985 and abs(skalar(ebenen[i][0], minus(ebenen[m][1], ebenen[i][1]))) < .12:
                        frei.discard(m)
                        teil.append(m)
                        offen.append(m)
        rand = {}
        for j in teil:
            k = nr[j]
            for a, b in ((k[0], k[1]), (k[1], k[2]), (k[2], k[0])):
                if (b, a) in rand:
                    del rand[b, a]
                else:
                    rand[a, b] = 1
        nach = defaultdict(list)
        for a, b in rand:
            nach[a].append(b)
        ringe = []
        while nach:
            a = next(iter(nach))
            ring = [a]
            while nach.get(ring[-1]):
                b = nach[ring[-1]].pop()
                if not nach[ring[-1]]:
                    del nach[ring[-1]]
                if b == ring[0]:
                    break
                ring.append(b)
            if len(ring) > 2:
                ringe.append([punkte[i] for i in ring])
        n, fuss = ebenen[i]
        aus.append(dict(n=n, d=skalar(n, fuss), tri=[[punkte[i] for i in nr[j]] for j in teil], ringe=ringe))
    return aus


def baue_dach(h, s, grob, fein, lage):
    """Dachhaut, Überstand mit Untersicht, Stirnbretter, Rinnen, Pfetten, Firstreihe."""
    gross = h.art in ("haus", "stadel", "anbau", "kirche")
    h.traufen, h.orte = [], []
    z = zufall(h.zahl, "dach")
    farbe = ton(s["dach"], z, .10)
    art = ZIEGEL
    if h.art in ("garage", "schuppen") and z < .12:
        art, farbe = BLECH, ton(D_ANTHRAZIT, z)
    for f in dachflaechen(h):
        n = f["n"]
        flach = n[1] > .986
        hang = einheit((n[0], 0, n[2])) if not flach else (1.0, 0, 0)
        quer = (-hang[2], 0.0, hang[0])
        kipp = 1 / max(n[1], .35)
        auf = lambda p, quer=quer, hang=hang, kipp=kipp: (skalar(p, quer), (p[0] * hang[0] + p[2] * hang[2]) * kipp)
        hoehe = lambda x, zz, d=f["d"], n=n: (d - n[0] * x - n[2] * zz) / n[1]
        a2, c2 = (FLACH, (118, 116, 110)) if flach else (art, farbe)
        uv2 = (h.zahl, zufall(h.zahl, "alter"))
        for t in f["tri"]:
            grob.flaeche([plus(p, (0, .02, 0)) for p in t], n, [auf(p) for p in t], a2, c2, uv2)
        f["flach"], f["hang"], f["quer"], f["auf"], f["hoehe"] = flach, hang, quer, auf, hoehe
        for ring in f["ringe"]:
            k = len(ring)
            umlauf = sum(a[0] * b[2] - b[0] * a[2] for a, b in zip(ring, ring[1:] + ring[:1]))
            vz = 1 if umlauf > 0 else -1
            kante = []
            for i in range(k):
                a, b = ring[i], ring[(i + 1) % k]
                dx, dz = b[0] - a[0], b[2] - a[2]
                l = math.hypot(dx, dz)
                if l < .05:
                    kante.append((0.0, (0, 0, 0), "", l))
                    continue
                aus = (dz / l * vz, 0.0, -dx / l * vz)
                typ = "traufe" if abs(b[1] - a[1]) < .07 * l else "ortgang"
                if flach:
                    typ = "flach"
                elif typ == "traufe" and aus[0] * hang[0] + aus[2] * hang[2] < 0:
                    typ = "first"
                mass = {"traufe": .75, "ortgang": .85, "first": .2, "flach": .18}[typ]
                if not gross:
                    mass *= .45
                if h.art == "kirche":
                    mass = min(mass, .35)
                if s.get("neu"):
                    mass *= .8
                # Kein Überstand, wo ein Dach gleicher Höhe oder eine höhere Wand anschließt.
                for t in (.12, .5, .88):
                    x, y, zz = a[0] + dx * t, a[1] + (b[1] - a[1]) * t, a[2] + dz * t
                    for weit in (.22, mass + .12):
                        if lage(x + aus[0] * weit, zz + aus[2] * weit) > y - .45:
                            mass = 0.0
                kante.append((mass, aus, typ, l))
            neu = []
            for i in range(k):
                (d1, n1, _, l1), (d2, n2, _, l2) = kante[i - 1], kante[i]
                p = ring[i]
                if l1 < .05 or l2 < .05:
                    d, m = (d2, n2) if l1 < .05 else (d1, n1)
                    q = (p[0] + m[0] * d, p[2] + m[2] * d)
                    neu.append((q, q))
                    continue
                det = n1[0] * n2[2] - n1[2] * n2[0]
                if abs(det) < .12:
                    neu.append(((p[0] + n1[0] * d1, p[2] + n1[2] * d1), (p[0] + n2[0] * d2, p[2] + n2[2] * d2)))
                    continue
                x = (d1 * n2[2] - d2 * n1[2]) / det
                zz = (n1[0] * d2 - n2[0] * d1) / det
                w = math.hypot(x, zz)
                if w > 2.2:
                    x, zz = x * 2.2 / w, zz * 2.2 / w
                neu.append(((p[0] + x, p[2] + zz),) * 2)
            unten = (0, -1.0, 0) if flach else (-n[0], -n[1], -n[2])
            dick = .17 if gross else .11
            brett = ton(s["holz"] if h.art != "garage" else H_BRAUN, .5)
            for i in range(k):
                mass, aus, typ, l = kante[i]
                if l < .05:
                    continue
                a, b = ring[i], ring[(i + 1) % k]
                (_, qa), (qb, _) = neu[i], neu[(i + 1) % k]
                qa3, qb3 = (qa[0], hoehe(*qa), qa[1]), (qb[0], hoehe(*qb), qb[1])
                v = [a, b, qb3, qa3]
                if max(math.dist(a, qa3), math.dist(b, qb3)) > .03:
                    grob.flaeche([plus(p, (0, .02, 0)) for p in v], n, [auf(p) for p in v], a2, c2, uv2)
                    grob.flaeche([plus(p, (0, -dick, 0)) for p in v], unten, [(q[1], q[0]) for q in map(auf, v)], HOLZ,
                                 ton(brett, .6) if gross else brett, uv2)
                if mass <= 0:
                    continue
                e = [plus(qa3, (0, .05, 0)), plus(qb3, (0, .05, 0)), plus(qb3, (0, -dick - .03, 0)), plus(qa3, (0, -dick - .03, 0))]
                grob.flaeche(e, aus, [(0, 0), (0, l), (.25, l), (.25, 0)], BLECH if flach else HOLZ, (96, 98, 100) if flach else brett, uv2)
                if typ == "traufe":
                    h.traufen.append((qa3, qb3, a, b, aus, mass, dick))
                elif typ == "ortgang":
                    h.orte.append((a, b, aus, mass, dick))
                elif typ == "first" and l > 1.2:
                    pass
            # Firstreihe: waagrechte Kante ohne Überstand, an der die Fläche am höchsten liegt.
            for i in range(k):
                mass, aus, typ, l = kante[i]
                if typ == "first" and mass == 0 and l > 1.2 and not flach and art == ZIEGEL:
                    (_, qa), (qb, _) = neu[i], neu[(i + 1) % k]
                    a, b = (qa[0], hoehe(*qa), qa[1]), (qb[0], hoehe(*qb), qb[1])
                    r = einheit(minus(b, a))
                    ll = math.dist(a, b)
                    rand2 = plus(plus(b, hang, .16), (0, -.16 * math.hypot(n[0], n[2]) / n[1] + .055, 0))
                    rand1 = plus(plus(a, hang, .16), (0, -.16 * math.hypot(n[0], n[2]) / n[1] + .055, 0))
                    v = [plus(a, (0, .12, 0)), plus(b, (0, .12, 0)), rand2, rand1]
                    grob.flaeche(v, einheit((hang[0], 1.4, hang[2])), [(0, 0), (ll, 0), (ll, .2), (0, .2)], STEIN, ton(farbe, .5), uv2)
        h.flaechen.append(f)
    if not gross:
        return
    holz = ton(s["holz"], .55)
    for a, b, aus, mass, dick in h.orte:
        l = math.dist(a, b)
        if l < 1.2 or mass < .3:
            continue
        tief, hoch = (a, b) if a[1] < b[1] else (b, a)
        r = einheit(minus(hoch, tief))
        stellen = [.28, l - .14] + ([l * .5] if l > 4.4 else [])
        for t in stellen:
            p = plus(tief, r, t)
            p = plus(plus(p, aus, mass * .5 - .1), (0, -dick - .11, 0))
            fein.kasten(p, tuple(c * (mass * .5 + .05) for c in aus), (0, .11, 0), tuple(c * .08 for c in (-aus[2], 0, aus[0])), HOLZ, holz, (h.zahl, 0))
    rinne = (116, 74, 54) if zufall(h.zahl, "rinne") < .55 else (150, 154, 156)
    for qa, qb, a, b, aus, mass, dick in h.traufen:
        l = math.dist(qa, qb)
        if l < 1.5:
            continue
        r = einheit(minus(qb, qa))
        if mass > .3:
            zahl = int(l / .85)
            for i in range(zahl):
                p = plus(qa, r, (i + .5) * l / zahl)
                # Sparrenkopf liegt schräg unter der Untersicht.
                inn = plus(p, aus, -mass)
                innen = (inn[0], a[1] + (b[1] - a[1]) * (i + .5) / zahl, inn[2])
                v = minus(p, innen)
                m = plus(plus(innen, v, .5), (0, -dick - .06, 0))
                fein.kasten(m, tuple(c * .47 for c in v), (0, .06, 0), tuple(c * .045 for c in r), HOLZ, holz, (h.zahl, 0), "aAB")
        m = plus(plus(plus(qa, r, l / 2), aus, .075), (0, -.06, 0))
        seg = [(-.07, .05), (-.045, -.045), (.045, -.045), (.075, .06)]
        for (x1, y1), (x2, y2) in zip(seg, seg[1:]):
            e = [plus(plus(plus(m, aus, x), (0, y, 0)), r, vz * l / 2) for x, y, vz in ((x1, y1, -1), (x1, y1, 1), (x2, y2, 1), (x2, y2, -1))]
            nn = einheit((aus[0] * (y1 - y2), x2 - x1, aus[2] * (y1 - y2)))
            nn = nn if nn[1] < 0 or (x2 - x1) < .02 else tuple(-c for c in nn)
            fein.flaeche(e, nn, [(0, 0), (0, l), (.1, l), (.1, 0)], BLECH, rinne)
            fein.flaeche(e, tuple(-c for c in nn), [(0, 0), (0, l), (.1, l), (.1, 0)], BLECH, rinne)
        # Fallrohr an einem Ende: unter dem Überstand schräg zur Hausecke, dann senkrecht.
        ende = zufall(h.zahl, round(qa[0]), "rohr") < .5
        oben = plus(plus(qa if ende else qb, r, .25 if ende else -.25), (0, -.12, 0))
        fuss = plus(plus(oben, aus, -mass + .09), (0, -.55, 0))
        boden = GRUND(fuss[0], fuss[2])
        if lage(fuss[0] + aus[0] * .1, fuss[2] + aus[2] * .1) > fuss[1] - 1 or fuss[1] - boden < 1.5:
            continue
        v = minus(fuss, oben)
        fein.kasten(plus(oben, v, .5), tuple(c * .5 for c in v), tuple(c * .04 for c in r), einheit_mal(kreuz(r, v), .04), BLECH, rinne, ohne="aA")
        fein.kasten((fuss[0], (fuss[1] + boden) / 2, fuss[2]), (0, (fuss[1] - boden) / 2, 0), tuple(c * .04 for c in r), tuple(c * .04 for c in aus), BLECH, rinne, ohne="aA")


def einheit_mal(a, f):
    e = einheit(a)
    return (e[0] * f, e[1] * f, e[2] * f)


class Maler:
    """Öffnungen und Anbauteile auf einer Wand."""
    def __init__(self, h, s, grob, fein, lage):
        self.h, self.s, self.g, self.f, self.lage = h, s, grob, fein, lage
        self.fenster = 0

    def frei(self, w, u, y, weit=.35):
        p = w.welt(u, y, weit)
        return self.lage(p[0], p[2]) < y + .2 and GRUND(p[0], p[2]) < y + .1

    def tafel(self, w, u, y, b, h, art, farbe, vor=.05, uv2=None, netz=None):
        e = [w.welt(u - b / 2, y, vor), w.welt(u + b / 2, y, vor), w.welt(u + b / 2, y + h, vor), w.welt(u - b / 2, y + h, vor)]
        (netz or self.g).flaeche(e, w.n, [(0, 0), (b, 0), (b, h), (0, h)], art, farbe, uv2 or (b, h))

    def quader(self, w, u, y, vor, b, h, t, art, farbe, netz=None, ohne="", uv2=(0.0, 0.0)):
        """Mitte (u, y), Mitte des Teils liegt vor + t/2 vor der Wand."""
        (netz or self.f).kasten(w.welt(u, y, vor + t / 2), tuple(c * b / 2 for c in w.u), (0, h / 2, 0), tuple(c * t / 2 for c in w.n), art, farbe, uv2, ohne)

    def fenster_(self, w, u, y, b, h, vor=.03, laeden=True, blumen=False):
        s = self.s
        art = FENSTER if s["sprossen"] or b < 1.3 else SCHEIBE
        z = zufall(self.h.zahl, round(u * 10), round(y * 10))
        self.tafel(w, u, y, b + .12, h + .12, art, s["rahmen"], vor, (b + .12 + (100 if s["sprossen"] else 0), h + .12 + 100 * math.floor(z * 9)))
        self.fenster += 1
        self.quader(w, u, y - .03, vor, b + .22, .045, .13, STEIN if s["schalung"] != "alles" else HOLZ, (196, 192, 184) if s["schalung"] != "alles" else s["holz"], ohne="C")
        # Laibung: schmale Leisten geben dem Fenster Tiefe im Streiflicht.
        rahmen = ton(s["putz"], .62) if s["schalung"] != "alles" else s["holz"]
        self.quader(w, u, y + h + .13, vor - .01, b + .24, .07, .05, HOLZ if s["schalung"] == "alles" else PUTZ, rahmen, ohne="C")
        if laeden and s["laeden"] and b < 1.5:
            for vz in (-1, 1):
                uu = u + vz * (b / 2 + .1 + b * .26)
                if w.drin(uu + vz * b * .26, y + .1) and w.drin(uu + vz * b * .26, y + h):
                    self.quader(w, uu, y + h / 2 + .04, vor - .01, b * .5, h + .1, .05, LADEN, s["laeden"], ohne="C", uv2=(b * .5, h + .1))
        if blumen:
            self.quader(w, u, y - .02, vor + .1, b + .1, .17, .18, HOLZ, H_BRAUN)
            self.quader(w, u, y + .15, vor + .05, b + .16, .24, .30, BLUMEN, waehle(z, [(.5, (196, 34, 40)), (.3, (214, 60, 110)), (.2, (226, 120, 60))]))

    def tuer(self, w, u, y):
        s, h = self.s, self.h
        z = zufall(h.zahl, "tuer")
        farbe = s["tuer"] or waehle(z, [(.45, (112, 70, 42)), (.25, (70, 46, 32)), (.15, F_WEISS), (.15, (58, 74, 66))])
        boden = GRUND(*w.welt(u, 0, .6)[::2])
        y = max(y, boden + .08)
        self.tafel(w, u, y, 1.12, 2.14, TOR, farbe, .05, (1.12, 102.14))
        h.eingang = (w.welt(u, 0, .4)[::2], w.n)
        self.quader(w, u, (boden + y) / 2 - .1, 0, 1.7, max(.12, y - boden) + .2, 1.0, STEIN, (170, 166, 158), self.g)
        if z < .62:
            # Kleines Vordach auf zwei Stützen oder Konsolen
            oben = y + 2.42
            if self.frei(w, u, oben + .5, 1.3) and w.drin(u - 1.1, oben + .6) and w.drin(u + 1.1, oben + .6):
                k1, k2 = w.welt(u - 1.15, oben + .62, .02), w.welt(u + 1.15, oben + .62, .02)
                v1, v2 = w.welt(u - 1.15, oben + .05, 1.35), w.welt(u + 1.15, oben + .05, 1.35)
                n = einheit((w.n[0] * .57, 1.33, w.n[2] * .57))
                self.g.flaeche([k1, k2, v2, v1], n, [(0, 0), (2.3, 0), (2.3, 1.45), (0, 1.45)], ZIEGEL, ton(s["dach"], .5), (h.zahl, .3))
                self.g.flaeche([plus(p, (0, -.1, 0)) for p in (k1, k2, v2, v1)], tuple(-c for c in n), [(0, 0), (0, 2.3), (1.4, 2.3), (1.4, 0)], HOLZ, s["holz"])
                self.g.flaeche([plus(v1, (0, .03, 0)), plus(v2, (0, .03, 0)), plus(v2, (0, -.15, 0)), plus(v1, (0, -.15, 0))], w.n, [(0, 0), (0, 2.3), (.2, 2.3), (.2, 0)], HOLZ, s["holz"])
                for vz in (-1, 1):
                    self.quader(w, u + vz * 1.05, (oben + boden) / 2 - .05, 1.15, .11, oben - boden, .11, HOLZ, s["holz"])
        self.quader(w, u + .85, y + 1.9, .02, .13, .22, .12, BLECH, (60, 58, 56))

    def tor(self, w, u, y, b, hoch, farbe):
        boden = GRUND(*w.welt(u, 0, .5)[::2])
        y = max(y, boden - .02)
        self.tafel(w, u, y, b, hoch, TOR, farbe, .13, (b, hoch))
        self.quader(w, u, y + hoch + .08, .04, b + .5, .12, .10, BLECH, (54, 50, 46))

    def balkon(self, w, u, y, b):
        s, t = self.s, 1.25
        holz = ton(s["holz"] if s["holz"] not in (H_GRAU, H_HELL) else H_BRAUN, .5)
        for q in (u - b / 2, u, u + b / 2):
            if not self.frei(w, q, y, t + .2) or GRUND(*w.welt(q, 0, t)[::2]) > y - 1.9:
                return False
        self.quader(w, u, y - .09, .02, b, .14, t, HOLZ, holz, self.g)
        for vor, breit, tief, uu in ((t - .04, b, .045, u), (.05, .045, t - .06, u - b / 2 + .02), (.05, .045, t - .06, u + b / 2 - .02)):
            self.quader(w, uu, y + .49, vor, breit, .84, tief, BRETTER, holz, self.g, uv2=(h_zahl(self.h), 0))
            self.quader(w, uu, y + .95, vor - .02, breit + .04 if breit > 1 else .09, .07, tief + .04 if breit < 1 else .09, HOLZ, ton(holz, .2))
        for k in range(max(2, round(b / 2.2) + 1)):
            uu = u - b / 2 + .15 + (b - .3) * k / max(1, round(b / 2.2))
            self.quader(w, uu, y - .24, .02, .12, .17, t - .1, HOLZ, holz)
        if s["blumen"]:
            self.quader(w, u, y + .92, t + .0, b - .3, .2, .2, HOLZ, H_BRAUN)
            self.quader(w, u, y + 1.1, t - .03, b - .24, .3, .34, BLUMEN, (196, 34, 40))
        return True


def h_zahl(h):
    return h.zahl


def gestalte(h, s, grob, fein, lage, wege, zufahrten):
    m = Maler(h, s, grob, fein, lage)
    ws = waende(h, lage)
    h.waende = ws
    putz = ton(s["putz"], zufall(h.zahl, "pt"), .035)
    holz = ton(s["holz"], zufall(h.zahl, "ht"), .08)
    y0 = h.y0
    d_str, q_str, _ = wege(h.ort)
    zur = einheit((q_str[0] - h.ort[0], 0, q_str[1] - h.ort[1])) if q_str else (0, 0, 1)
    for w in ws:
        w.giebel = w.oben((w.u0 + w.u1) / 2) - min(w.oben(w.u0 + .05), w.oben(w.u1 - .05)) > .7
        w.traufe = min(w.oben(w.u0 + .05), w.oben(w.u1 - .05))
        mitte = w.welt((w.u0 + w.u1) / 2, y0 + 1.5, .5)
        w.mitte = mitte
        # Anteil freier Wand
        w.offen = sum(m.frei(w, w.u0 + w.l * (k + .5) / 6, y0 + 1.2) for k in range(6)) / 6
        dz, qz, _ = zufahrten(mitte[::2])
        w.zufahrt = dz
        w.zur = skalar(w.n, zur)
        art, farbe = PUTZ, putz
        if h.art == "kirche":
            art = KIRCHE
        elif s["schindel"] and not w.giebel:
            art = PUTZ
        elif s["schindel"]:
            art = SCHINDEL
        for t in w.t:
            grob.flaeche([w.welt(u, y) for u, y in t], w.n, [(u, y - y0) for u, y in t], art, farbe, (h.zahl, .0))
    # Firstachse und Stallteil
    achse = None
    gross = [f for f in h.flaechen if not f["flach"]]
    if gross:
        f = max(gross, key=lambda f: sum(abs(skalar(kreuz(minus(t[1], t[0]), minus(t[2], t[0])), (0, 1, 0))) for t in f["tri"]))
        achse = f["quer"]
    stall = None
    if s["stall"] and achse:
        werte = [skalar(p, achse) for t in h.dach.tolist() for p in t]
        a, b = min(werte), max(werte)
        if b - a > 14:
            hinten = zufall(h.zahl, "ende") < .5
            if h.name == "Bahnhofstraße 8":
                hinten = achse[0] < 0
            if h.name == "Am Wiesbach 1":
                hinten = achse[2] < 0
            g = a + (b - a) * (s["stall"] if not hinten else 1 - s["stall"])
            stall = (a - 1, g) if not hinten else (g, b + 1)
    im_stall = lambda p: stall is not None and stall[0] <= skalar(p, achse) <= stall[1]
    boden_holz = lambda w: {"alles": y0 + .45, "og": max(y0 + 2.75, w.traufe - 2.6 if h.art == "stadel" else y0 + 2.75), "giebel": w.traufe - .15}.get(s["schalung"])
    for w in ws:
        g = boden_holz(w)
        w.ab = None
        if g is not None and h.art != "kirche" and (s["schalung"] != "giebel" or w.giebel) and w.y1 - g > .5:
            w.ab = g
            verkleide(grob, w, w.u0 - .01, w.u1 + .01, g, 1e9, .035, SCHALUNG, holz, (h.zahl, .0))
            if g > y0 + 1:
                fein.kasten(w.welt((w.u0 + w.u1) / 2, g, .05), tuple(c * w.l / 2 for c in w.u), (0, .06, 0), tuple(c * .05 for c in w.n), HOLZ, ton(holz, .2), ohne="C")
        if stall and not w.ab:
            # Stallteil: oben Bretter, unten Mauer
            lo, hi = sorted(((stall[0] - skalar(w.welt(0, 0), achse)) / (skalar(w.u, achse) or 1e-9), (stall[1] - skalar(w.welt(0, 0), achse)) / (skalar(w.u, achse) or 1e-9)))
            if abs(skalar(w.u, achse)) < .5:
                lo, hi = (w.u0, w.u1) if im_stall(w.mitte) else (1, 0)
            lo, hi = max(lo, w.u0), min(hi, w.u1)
            if hi - lo > 1:
                verkleide(grob, w, lo - .01, hi + .01, y0 + 2.35, 1e9, .04, SCHALUNG, holz, (h.zahl, .0))
                fein.kasten(w.welt((lo + hi) / 2, y0 + 2.35, .05), tuple(c * (hi - lo) / 2 for c in w.u), (0, .06, 0), tuple(c * .05 for c in w.n), HOLZ, holz, ohne="C")
    if h.art == "kirche":
        return m
    wohn = [w for w in ws if w.offen > .3 and w.l > 1.6]
    if h.art == "garage":
        ziel = [w for w in wohn if w.l > 2.6]
        if ziel:
            w = min(ziel, key=lambda w: w.zufahrt * (1.0 if w.giebel or len(ziel) < 3 else 1.25) + (6 if w.l > 9 else 0) - 2.0 * w.zur)
            zahl = max(1, min(4, int((w.l - .3) / 2.85)))
            b = min(2.6 if zahl > 1 else 2.9, (w.l - .5) / zahl - .25)
            farbe = waehle(zufall(h.zahl, "gt"), [(.36, (236, 236, 232)), (.30, (104, 66, 42)), (.14, (74, 50, 36)), (.12, (118, 122, 124)), (.08, (58, 84, 62))])
            for k in range(zahl):
                u = w.u0 + w.l * (k + .5) / zahl
                hh = min(2.15, w.oben(u) - y0 - .3)
                if hh > 1.5 and m.frei(w, u, y0 + 1):
                    m.tafel(w, u, max(y0 - .05, GRUND(*w.welt(u, 0, .4)[::2]) - .03), b, hh, GARAGE, farbe, .04)
            h.vorplatz = (w, zahl * (b + .25) / 2 + .2)
        return m
    if h.art == "schuppen":
        ziel = [w for w in wohn if w.l > 1.7 and w.oben((w.u0 + w.u1) / 2) - y0 > 2.0]
        if ziel:
            w = max(ziel, key=lambda w: w.zur)
            m.tafel(w, (w.u0 + w.u1) / 2, max(y0, GRUND(*w.mitte[::2])), .95, min(1.9, w.oben((w.u0 + w.u1) / 2) - y0 - .15), TOR, ton(holz, .3), .06, (.95, 1.9))
        return m
    if h.art == "stadel":
        tore = sorted((w for w in wohn if w.l > 5 and w.oben((w.u0 + w.u1) / 2) - y0 > 3.3), key=lambda w: w.zufahrt - 5 * w.zur - 9 * w.giebel * bool(s.get("luke")))
        for nr, w in enumerate(tore[:2]):
            u = (w.u0 + w.u1) / 2 if w.giebel or w.l < 9 else w.u0 + w.l * (.3 if zufall(h.zahl, nr) < .5 else .68)
            b, hh = s.get("tor", (min(3.8, w.l * .45), min(3.6, w.oben(u) - y0 - .5)))
            if s.get("luke"):
                if nr:
                    break
                m.tafel(w, u, y0 + hh + 1.0, .9, .95, TOR, ton(holz, .2), .05, (.9, .95))
            m.tor(w, u, y0, b, hh, ton(holz, .25))
            w.torlage = (u, b)
        for w in wohn:
            n = int(w.l / 3.2)
            for k in range(n):
                u = w.u0 + w.l * (k + .5) / n
                if hasattr(w, "torlage") and abs(u - w.torlage[0]) < w.torlage[1] / 2 + .9:
                    continue
                if s["schalung"] != "alles" and w.passt(u, y0 + 1.5, .9, .6) and m.frei(w, u, y0 + 1.5) and zufall(h.zahl, k, round(w.u0)) < .7:
                    m.tafel(w, u, y0 + 1.5, .95, .62, SCHEIBE, (88, 70, 54), .05, (.95, .62))
                if s["schalung"] == "" and not s.get("luke"):
                    # Lüftungsschlitze in der Giebelmauer
                    for y in (y0 + 4.1, y0 + 6.4):
                        if w.passt(u, y, .45, 1.25) and m.frei(w, u, y):
                            m.tafel(w, u, y, .42, 1.25, LADEN, (54, 44, 36), .04)
        return m
    # Wohnhaus und Anbau
    eingang = None
    ziel = [w for w in wohn if w.l > 3.2 and w.oben((w.u0 + w.u1) / 2) - y0 > 2.5]
    if h.art == "haus" and ziel:
        eingang = max(ziel, key=lambda w: 2.2 * w.zur - min(w.zufahrt, 25) * .06 + (0.5 if not w.giebel else 0) + min(w.l, 12) * .05)
    balkon_w = None
    if s["balkon"] and ziel:
        kand = sorted((w for w in ziel if w.l > 6.5 and w.oben((w.u0 + w.u1) / 2) - y0 > 5.4), key=lambda w: -(w.giebel * 1.2 + w.n[2] * .8 + w.n[0] * .2))
        for w in kand[:3]:
            b = min(w.l - .5, w.l * (.62 if zufall(h.zahl, "bb") < .6 else .92))
            if m.balkon(w, (w.u0 + w.u1) / 2, y0 + 2.78, b):
                balkon_w = (w, b)
                break
    for w in wohn:
        weit = 2.75 if not s["neu"] else 3.1
        n = max(1, int((w.l - .7) / weit))
        mitten = [w.u0 + w.l * (k + .5) / n for k in range(n)]
        tuer_u = None
        if w is eingang:
            tuer_u = min(mitten, key=lambda u: abs(u - (w.u0 + w.l * (.38 if zufall(h.zahl, "tu") < .5 else .62))) + (50 if im_stall(w.welt(u, 0)) else 0))
            if not im_stall(w.welt(tuer_u, 0)):
                m.tuer(w, tuer_u, y0 + .1)
            else:
                tuer_u = None
        stallfenster = [u for u in mitten if im_stall(w.welt(u, 0))]
        if stallfenster and w.l > 7:
            # Tennentor in der Mitte des Stallteils
            u = stallfenster[len(stallfenster) // 2] if len(stallfenster) > 2 else None
            if u is not None and w.oben(u) - y0 > 3.8 and w.zur > -.3:
                m.tor(w, u, y0, 3.3, min(3.7, w.oben(u) - y0 - .6), ton(holz, .3))
                stallfenster = [v for v in stallfenster if abs(v - u) > 2.3]
        for stock in range(4):
            y = y0 + .98 + 2.72 * stock
            if y > w.y1 - 1.1:
                break
            oben_giebel = w.giebel and y + 1.2 > w.traufe - .1
            us = mitten
            if oben_giebel:
                breite = w.l * max(.0, (w.y1 - y - 1.5) / max(.5, w.y1 - w.traufe))
                us = [(w.u0 + w.u1) / 2 + d for d in ((0,) if breite < 3.0 else (-min(1.5, breite * .25), min(1.5, breite * .25)))]
                if breite < .9:
                    continue
            for u in us:
                if tuer_u is not None and stock == 0 and abs(u - tuer_u) < 1.2:
                    continue
                p = w.welt(u, 0)
                vor = .065 if (w.ab is not None and y > w.ab - .6) else .03
                if im_stall(p):
                    if stock == 0 and u in stallfenster and w.passt(u, y + .35, .7, .5) and m.frei(w, u, y + .5):
                        m.tafel(w, u, y + .35, .8, .55, SCHEIBE, (226, 222, 212), .05, (.8, .55))
                    continue
                z = zufall(h.zahl, stock, round(u * 4), round(w.o))
                if z < .07 and len(us) > 2:
                    continue
                b, hh, yy = (1.02, 1.28, y) if not s["neu"] else (1.25, 1.3, y)
                if .07 < z < .17:
                    b, hh, yy = .62, .72, y + .5
                if stock == 0 and w.n[2] > .5 and z > .86 and w.l > 7:
                    b, hh, yy = 1.9, 2.08, y0 + .1       # Terrassentür nach Süden
                if balkon_w and balkon_w[0] is w and stock == 1 and abs(u - (w.u0 + w.u1) / 2) < balkon_w[1] / 2 and z > .45:
                    yy, hh = y0 + 2.83, 2.02
                if oben_giebel:
                    b, hh = min(b, .95), min(hh, 1.12)
                if w.passt(u, yy, b, hh) and m.frei(w, u, yy + .4) and m.frei(w, u, yy + hh):
                    m.fenster_(w, u, yy, b, hh, vor, laeden=hh < 1.6, blumen=s["blumen"] and stock < 2 and hh < 1.6 and w.zur > -.2 and z > .3)
    return m


def dachaufbau(h, s, grob, fein):
    """Kamin, Dachfenster, Solarmodule, Schüssel."""
    gross = [f for f in h.flaechen if not f["flach"]]
    if not gross or h.art not in ("haus", "stadel", "anbau"):
        return
    def groesse(f):
        return sum(math.sqrt(sum(c * c for c in kreuz(minus(t[1], t[0]), minus(t[2], t[0])))) / 2 for t in f["tri"])
    def innen(f, a, b):
        for t in f["tri"]:
            (ax, ay), (bx, by), (cx, cy) = map(f["auf"], t)
            d = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
            if abs(d) < 1e-9:
                continue
            p, q = ((by - cy) * (a - cx) + (cx - bx) * (b - cy)) / d, ((cy - ay) * (a - cx) + (ax - cx) * (b - cy)) / d
            if p >= 0 and q >= 0 and p + q <= 1:
                return True
        return False
    def ort(f, a, b, hoch=0.0):
        k = b * max(f["n"][1], .35)
        x, z = f["quer"][0] * a + f["hang"][0] * k, f["quer"][2] * a + f["hang"][2] * k
        return plus((x, f["hoehe"](x, z), z), f["n"], hoch)
    f = max(gross, key=groesse)
    uv = [f["auf"](p) for t in f["tri"] for p in t]
    a0, a1, b0, b1 = min(p[0] for p in uv), max(p[0] for p in uv), min(p[1] for p in uv), max(p[1] for p in uv)
    if s["kamin"] and h.art == "haus" and a1 - a0 > 4:
        for k in range(1 + (a1 - a0 > 15)):
            a = a0 + (a1 - a0) * (.3 + .32 * k + .12 * zufall(h.zahl, "ka", k))
            if not innen(f, a, b0 + .5):
                continue
            p = ort(f, a, b0 + .45)
            y = h.first + .75
            unten = p[1] - .6
            farbe = waehle(zufall(h.zahl, "kf"), [(.45, (196, 190, 180)), (.35, (132, 70, 52)), (.2, (90, 92, 94))])
            grob.kasten((p[0], (y + unten) / 2, p[2]), tuple(c * .3 for c in f["quer"]), (0, (y - unten) / 2, 0), tuple(c * .3 for c in f["hang"]), STEIN, farbe, ohne="B")
            grob.kasten((p[0], y + .05, p[2]), tuple(c * .38 for c in f["quer"]), (0, .05, 0), tuple(c * .38 for c in f["hang"]), BLECH, (96, 92, 88))
    schuesselort = ort(f, a0 + (a1 - a0) * .72, b0 + (b1 - b0) * .3)
    if s["pv"]:
        g = max(gross, key=lambda f: groesse(f) * max(.05, .35 + f["hang"][2]))
        uv = [g["auf"](p) for t in g["tri"] for p in t]
        a0, a1, b0, b1 = min(p[0] for p in uv), max(p[0] for p in uv), min(p[1] for p in uv), max(p[1] for p in uv)
        zahl_a, zahl_b = int((a1 - a0 - 1.4) / 1.06), int((b1 - b0 - 1.2) / 1.72)
        if h.art == "haus":
            zahl_a, zahl_b = min(zahl_a, 9), min(zahl_b, 2)
        for i in range(zahl_a):
            for j in range(zahl_b):
                a, b = (a0 + a1) / 2 + (i - (zahl_a - 1) / 2) * 1.06, b0 + .9 + 1.72 * j + .86
                if all(innen(g, a + x, b + y) for x in (-.6, .6) for y in (-.95, .95)):
                    e = [ort(g, a + x, b + y, .12) for x, y in ((-.515, -.845), (.515, -.845), (.515, .845), (-.515, .845))]
                    grob.flaeche(e, g["n"], [(0, 0), (1.03, 0), (1.03, 1.69), (0, 1.69)], SOLAR, (24, 30, 48), (1.03, 1.69))
    elif h.art == "haus" and zufall(h.zahl, "df") < .42:
        for k in range(1 + int(zufall(h.zahl, "dn") * 2.6)):
            a, b = a0 + (a1 - a0) * (.22 + .25 * k), b0 + (b1 - b0) * .42
            if all(innen(f, a + x, b + y) for x in (-.6, .6) for y in (-.8, .8)):
                e = [ort(f, a + x, b + y, .09) for x, y in ((-.45, -.65), (.45, -.65), (.45, .65), (-.45, .65))]
                grob.flaeche(e, f["n"], [(0, 0), (.9, 0), (.9, 1.3), (0, 1.3)], SCHEIBE, (86, 84, 82), (.9, 1.3))
    if s["schuessel"]:
        p = schuesselort
        fein.kasten(plus(p, (0, .45, 0)), (.025, 0, 0), (0, .5, 0), (0, 0, .025), BLECH, (150, 152, 154))
        m = plus(p, (.0, .85, .14))
        ring = [plus(m, (math.cos(w) * .38, math.sin(w) * .38 * .94, -math.sin(w) * .38 * .34)) for w in np.linspace(0, 2 * math.pi, 11)[:-1]]
        for n in ((0, .34, .94), (0, -.34, -.94)):
            fein.flaeche(ring, n, [(0, 0)] * 10, BLECH, (206, 206, 202))


def sonderbauten(haeuser, zellen):
    """Maibaum, Schlauchturm und andere Wahrzeichen, die in den amtlichen Baukörpern fehlen."""
    def netze(x, z):
        return zellen[int(x // ZELLE), int(z // ZELLE)][:2]
    # Schlauchturm der alten Feuerwehr
    x, z = -3603.7, 7591.7
    g, f = netze(x, z)
    y = GRUND(x, z)
    g.kasten((x, y + 4.6, z), (.95, 0, 0), (0, 4.9, 0), (0, 0, .95), PUTZ, (232, 230, 222), (0, 0), "B")
    g.kasten((x, y + 9.56, z), (1.08, 0, 0), (0, .07, 0), (0, 0, 1.08), BLECH, (88, 86, 84))
    g.kasten((x, y + 9.95, z), (.2, 0, 0), (0, .34, 0), (0, 0, .2), BLECH, (70, 70, 70))
    g.flaeche([(x - .96, y + .2, z - .1), (x - .96, y + .2, z + .5), (x - .96, y + .95, z + .5), (x - .96, y + .95, z - .1)], (-1, 0, 0), [(0, 0), (.6, 0), (.6, .75), (0, .75)], TOR, (110, 44, 36), (.6, .75))
    # Maibaum auf dem Dorfplatz
    x, z = -3693.8, 7795.7
    g, f = netze(x, z)
    y = GRUND(x, z)
    for k in range(11):
        u, o = k * 2.1, (k + 1) * 2.1
        r = .17 - .009 * k
        g.kasten((x, y + (u + o) / 2, z), (r, 0, 0), (0, 1.05, 0), (0, 0, r), HOLZ if k else BLECH, (236, 236, 230) if k else (44, 88, 164), ohne="bB" if k < 10 else "B")
        # blau gewickeltes Band
        for j in range(4):
            yy = y + u + .26 + j * .52
            g.kasten((x, yy, z), (r + .012, 0, 0), (0, .09, 0), (0, 0, r + .012), BLECH, (52, 104, 184), ohne="bB")
    for vz in (-1, 1):
        g.kasten((x + vz * .34, y + .75, z), (.09, 0, 0), (0, .95, 0), (0, 0, .16), HOLZ, (38, 82, 156))
    for k in range(9):
        yy = y + 5.2 + k * 1.55
        breit = 1.15 - .05 * k
        f.kasten((x, yy - .3, z), (.03, 0, 0), (0, .03, 0), (0, 0, breit), HOLZ, (230, 228, 222))
        for vz in (-1, 1):
            farbe = [(206, 60, 48), (236, 200, 70), (60, 118, 74), (64, 96, 170)][(k * 2 + (vz > 0)) % 4]
            g.kasten((x, yy + .1, z + vz * (breit - .2)), (.025, 0, 0), (0, .34, 0), (0, 0, .30), BLECH, (238, 236, 228))
            g.kasten((x, yy + .1, z + vz * (breit - .2)), (.035, 0, 0), (0, .22, 0), (0, 0, .19), BLECH, farbe)
    g.kasten((x, y + 20.2, z), (.05, 0, 0), (0, .05, 0), (0, 0, .8), BLUMEN, (70, 110, 60))
    for w in np.linspace(0, 2 * math.pi, 15)[:-1]:
        g.kasten((x + math.cos(w) * .8, y + 19.3, z + math.sin(w) * .8), (.16, 0, 0), (0, .14, 0), (0, 0, .2), BLUMEN, (46, 84, 48))


def schreibe(zellen):
    roh, kopf = [], []
    pos = 0
    for (i, j), netze in sorted(zellen.items()):
        mitte = (i * ZELLE + ZELLE / 2, j * ZELLE + ZELLE / 2)
        eintrag = [*mitte]
        for n in netze:
            if not n.p:
                eintrag += [0, 0, 0, 0]
                continue
            p = np.array(n.p, float).reshape(-1, 3) - (mitte[0], 0, mitte[1])
            assert (np.abs(p[:, [0, 2]]).max() < 145 and 20 < p[:, 1].min() and p[:, 1].max() < 140), ("Bauteil ausserhalb", i, j, p.min(0), p.max(0))
            # Auf Bruchteile von Zweierpotenzen runden: packt sich viel kleiner.
            teile = [np.round(p * 256) / 256, np.round(np.array(n.n, float).reshape(-1, 3) * 64) / 64,
                     np.round(np.array(n.uv, float).reshape(-1, 2) * 64) / 64, np.round(np.array(n.uv2, float).reshape(-1, 2) * 128) / 128]
            b = b"".join(t.astype("<f4").tobytes() for t in teile)
            b += np.array(n.c, "u1").tobytes()
            b += np.array(n.i, "<i4").tobytes()
            z = gzip.compress(b, 9, mtime=0)
            eintrag += [len(p), len(n.i), len(z), len(b)]
            roh.append(z)
        kopf.append(eintrag)
    with open(STRECKE / "unterdiessen.bin", "wb") as f:
        f.write(struct.pack("<I", len(kopf)))
        for e in kopf:
            f.write(struct.pack("<2f20I", *e))
        for z in roh:
            f.write(z)
    return kopf


def zufahrten(haeuser, fahr, zu, lage):
    """Vorplätze der Garagen und Wege zur Haustür, jeweils bis zum nächsten Weg."""
    aus = []
    for h in haeuser:
        z = zufall(h.zahl, round(h.ort[0]), "belag")
        belag = waehle(z, [(.50, boden.BETON), (.18, boden.ROTPFLASTER), (.14, boden.ASPHALT), (.10, boden.RASENGITTER), (.08, boden.KIES)])
        if hasattr(h, "vorplatz"):
            w, halb = h.vorplatz
            u = (w.u0 + w.u1) / 2
            weit = 5.5
            for t in np.arange(1.0, 16.0, .5):
                p = w.welt(u, 0, t)[::2]
                if zu(p)[0] < 1.2:
                    weit = t
                    break
                if lage(*p) > -1e8:
                    weit = min(t - .5, 5.5)
                    break
            e = [w.welt(u + a * halb, 0, b)[::2] for a, b in ((-1, -.2), (1, -.2), (1, weit), (-1, weit))]
            aus.append((e, None, belag))
        if hasattr(h, "eingang"):
            p, n = h.eingang
            d, q, _ = zu(p)
            if q and d < 24:
                vor = (p[0] + n[0] * min(1.6, d), p[1] + n[2] * min(1.6, d))
                d, q, _ = zu(vor)
                frei = all(lage(vor[0] + (q[0] - vor[0]) * t, vor[1] + (q[1] - vor[1]) * t) < -1e8 for t in (.25, .5, .75, .95))
                if frei:
                    aus.append(([p, vor, q], .65, boden.BETON if z < .6 else boden.GRANIT))
    return aus


def main():
    global GRUND
    q = json.loads((WURZEL / "Tools/unterdiessen_quelle.json").read_text("utf8"))
    GRUND = Gelaende()
    haeuser = lade_haeuser(q)
    lage = Dachlage(haeuser)
    fahr = Wege([w for w in q["wege"] if w["art"] in ("tertiary", "residential", "unclassified")])
    zu = Wege([w for w in q["wege"] if w["art"] in ("service", "residential", "unclassified", "tertiary", "track")])
    # Grobteil, Feinteil, Zaunfelder, Hecken, Leitungen
    zellen = defaultdict(lambda: tuple(Netz() for _ in range(5)))
    zahl = defaultdict(int)
    fenster = 0
    for h in haeuser:
        h.flaechen = []
        grob, fein = zellen[int(h.ort[0] // ZELLE), int(h.ort[1] // ZELLE)][:2]
        s = stil(h)
        h.stil = s
        baue_dach(h, s, grob, fein, lage)
        m = gestalte(h, s, grob, fein, lage, fahr, zu)
        dachaufbau(h, s, grob, fein)
        zahl[h.art] += 1
        fenster += m.fenster
    sonderbauten(haeuser, zellen)
    zusatz = zufahrten(haeuser, fahr, zu, lage)
    karte = boden.baue(q, zusatz, STRECKE / "unterdiessen_boden.bin", zufall)
    garten.baue(sys.modules[__name__], q, haeuser, lage, karte, zellen, STRECKE)
    garten.ausstattung(sys.modules[__name__], q, zellen, karte, lage)
    leben.baue(sys.modules[__name__], q, haeuser, lage, karte, zusatz, STRECKE)
    kopf = schreibe(zellen)
    print(len(haeuser), "Baukörper", dict(zahl), fenster, "Fenster,", sum(h.name in STIL and h.art == "haus" for h in haeuser), "von", len(STIL), "Häuser mit eigenem Stil")
    print(len(kopf), "Zellen, Dreiecke grob", sum(e[3] for e in kopf) // 3, "fein", sum(e[7] for e in kopf) // 3, "größte", max(e[3] for e in kopf) // 3, max(e[7] for e in kopf) // 3,
          (STRECKE / "unterdiessen.bin").stat().st_size // 1024, "KB")
    fehlt = [n for n in STIL if n[0] != "@" and not any(h.name == n and h.art == "haus" for h in haeuser)]
    if fehlt:
        print("ohne Haus:", fehlt)


if __name__ == "__main__":
    main()
