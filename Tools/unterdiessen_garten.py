"""Zäune, Hecken, Geländer, Laternen, Freileitung und Bäume von Unterdießen.

Kein eigenes Aufrufziel, baue_unterdiessen.py ruft baue() auf. Vorbild Street View: dunkle Staketen
überwiegen, dazu helle Lattenzäune, Hecken und wenige Sockelmauern mit Gitter. Welches Haus welchen
Zaun hat, steht für beschriebene Häuser in ZAUN, sonst entscheidet die Hausnummer.
"""
import json
import math
import struct

import numpy as np

import unterdiessen_boden as boden

STAKETEN, LATTEN, GITTER, GELAENDER, HECKE, OHNE = range(6)
ZAUN = {"Bahnhofstraße 4": LATTEN, "Bahnhofstraße 5": STAKETEN, "Bahnhofstraße 8": OHNE, "Bahnhofstraße 9": STAKETEN, "Bahnhofstraße 2": OHNE,
        "Am Wiesbach 1": LATTEN, "Am Wiesbach 13": STAKETEN, "Ellighofer Straße 6": STAKETEN, "Ellighofer Straße 9": STAKETEN,
        "Ellighofer Straße 25": HECKE, "Ellighofer Straße 29": STAKETEN, "Ellighofer Straße 35": GITTER, "Schloßberg 12": OHNE, "Schloßberg 2": OHNE,
        "Schloßberg 4": OHNE}
HOLZ_DUNKEL, HOLZ_BRAUN, HOLZ_HELL, HOLZ_GRAU, ZINK = (70, 50, 38), (104, 72, 50), (176, 138, 94), (128, 120, 108), (150, 156, 158)


def baue(t, q, haeuser, lage, k, zellen, ziel):
    """t: Modul baue_unterdiessen, k: Karte aus unterdiessen_boden."""
    grund, zufall = t.GRUND, t.zufall
    zahl = dict(zaun=0.0, hecke=0.0, gelaender=0.0, pfeiler=0, laternen=0, masten=0)

    def teile(x, z):
        return zellen[int(x // t.ZELLE), int(z // t.ZELLE)]

    def frei(x, z, weit=.9):
        return all(lage(x + a * weit, z + b * weit) < -1e8 for a, b in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)))

    wohnen = [h for h in haeuser if h.art == "haus"]
    raster = {}
    for h in wohnen:
        for i in range(-1, 2):
            for j in range(-1, 2):
                raster.setdefault((int(h.ort[0] // 30) + i, int(h.ort[1] // 30) + j), []).append(h)

    def anlieger(x, z, nx, nz):
        """Haus hinter der Zaunlinie: (nx,nz) zeigt von der Straße weg."""
        best, wert = None, 1e9
        for h in raster.get((int(x // 30), int(z // 30)), ()):
            dx, dz = h.ort[0] - x, h.ort[1] - z
            tief, seit = dx * nx + dz * nz, abs(dx * nz - dz * nx)
            if 0 < tief < 27 and seit < 21 and tief * .6 + seit < wert:
                best, wert = h, tief * .6 + seit
        return best

    def art(h):
        if h.name in ZAUN:
            return ZAUN[h.name]
        z = zufall(h.zahl, round(h.ort[0]), "zaun")
        if h.stil.get("neu"):
            return STAKETEN if z < .12 else LATTEN if z < .24 else GITTER if z < .42 else HECKE if z < .62 else OHNE
        return STAKETEN if z < .46 else LATTEN if z < .60 else HECKE if z < .80 else GITTER if z < .87 else OHNE

    def felder(punkte, laenge):
        """Linie in gleich lange Felder teilen."""
        weg = [0.0]
        for a, b in zip(punkte, punkte[1:]):
            weg.append(weg[-1] + math.dist(a, b))
        n = max(1, round(weg[-1] / laenge))
        xs, zs = np.interp(np.linspace(0, weg[-1], n + 1), weg, [p[0] for p in punkte]), np.interp(np.linspace(0, weg[-1], n + 1), weg, [p[1] for p in punkte])
        return list(zip(map(float, xs), map(float, zs))), weg[-1]

    koerper = []

    def merke_koerper(punkte, hoch, dick):
        """Kollision je gerades Stück: Enden in Zentimetern, Höhe und Dicke."""
        for a, b in zip(punkte, punkte[1:]):
            if math.dist(a, b) > .3:
                koerper.append([round(c * 100) for c in (a[0], grund(*a), a[1], b[0], grund(*b), b[1], hoch, dick)])

    def zaun(punkte, typ, h):
        z = zufall(h.zahl, round(h.ort[1]), "zt")
        p, lang = felder(punkte, 2.4 if typ != GITTER else 2.5)
        zahl["zaun" if typ != GELAENDER else "gelaender"] += lang
        hoch = {STAKETEN: 1.05, LATTEN: .98, GITTER: .72, GELAENDER: 1.0}[typ] * (.94 + .16 * z)
        farbe = {STAKETEN: HOLZ_DUNKEL if z < .55 else HOLZ_BRAUN if z < .8 else HOLZ_GRAU, LATTEN: HOLZ_HELL if z < .7 else (206, 200, 188),
                 GITTER: (92, 98, 100) if z < .5 else (52, 72, 58), GELAENDER: HOLZ_DUNKEL}[typ]
        farbe = t.ton(farbe, z, .12)
        mauer = .42 if typ == GITTER else 0.0
        merke_koerper(punkte, hoch + mauer, .1 if not mauer else .22)
        u = 0.0
        for i, (a, b) in enumerate(zip(p, p[1:])):
            grob, fein, latten = teile(*a)[:3]
            ya, yb = grund(*a), grund(*b)
            l = math.dist(a, b)
            dx, dz = (b[0] - a[0]) / l, (b[1] - a[1]) / l
            n = (dz, 0.0, -dx)
            laengs = (dx * l / 2, (yb - ya) / 2, dz * l / 2)
            mitte = lambda y, vor=0.0: ((a[0] + b[0]) / 2 + n[0] * vor, (ya + yb) / 2 + y, (a[1] + b[1]) / 2 + n[2] * vor)
            if mauer:
                grob.kasten(mitte(mauer / 2 - .12), laengs, (0, mauer / 2 + .12, 0), (n[0] * .11, 0, n[2] * .11), t.STEIN, (178, 174, 164), ohne="BaA")
            if typ == GELAENDER:
                for y in (.52, hoch - .06):
                    fein.kasten(mitte(y), laengs, (0, .05, 0), (n[0] * .03, 0, n[2] * .03), t.HOLZ, farbe)
            else:
                s = 1 if h.stil.get("innen") else -1
                if typ != GITTER:
                    for y in (.27, hoch - .24):
                        fein.kasten(mitte(y, .035), laengs, (0, .035, 0), (n[0] * .022, 0, n[2] * .022), t.HOLZ, farbe, ohne="aA")
                for vor, nn in ((-.012, (-n[0], 0, -n[2])), (.010, n)):
                    e = [(a[0] + n[0] * vor, ya + mauer + .05, a[1] + n[2] * vor), (b[0] + n[0] * vor, yb + mauer + .05, b[1] + n[2] * vor),
                         (b[0] + n[0] * vor, yb + mauer + hoch, b[1] + n[2] * vor), (a[0] + n[0] * vor, ya + mauer + hoch, a[1] + n[2] * vor)]
                    latten.flaeche(e, nn, [(u, 0), (u + l, 0), (u + l, hoch - .05), (u, hoch - .05)], typ, farbe, (hoch - .05, z))
            u += l
            for j, (x, zz, y) in enumerate(((*a, ya), (*b, yb))):
                if j == 0 or i == len(p) - 2:
                    hp = mauer + hoch + (.03 if typ != GELAENDER else .1)
                    d = .028 if typ == GITTER else .05 if typ != GELAENDER else .07
                    fein.kasten((x + n[0] * .07 * (typ < GITTER), y + hp / 2 - .1, zz + n[2] * .07 * (typ < GITTER)), (dx * d, 0, dz * d), (0, hp / 2 + .1, 0), (n[0] * d, 0, n[2] * d),
                                t.HOLZ if typ != GITTER else t.BLECH, farbe, ohne="B")

    def pfeiler(x, z, h, richtung):
        """Torpfeiler: gemauert mit Ziegelhaube."""
        zahl["pfeiler"] += 1
        grob, fein = teile(x, z)[:2]
        y = grund(x, z)
        dx, dz = richtung
        a, c = (dx * .19, 0, dz * .19), (-dz * .19, 0, dx * .19)
        grob.kasten((x, y + .58, z), a, (0, .72, 0), c, t.PUTZ, h.stil["putz"], (0, 0), ohne="Bb")
        e = [(x + dx * i * .27 - dz * j * .27, y + 1.28, z + dz * i * .27 + dx * j * .27) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        s = (x, y + 1.52, z)
        for i in range(4):
            g, w = e[i], e[(i + 1) % 4]
            m = ((g[0] + w[0]) / 2 - x, .0, (g[2] + w[2]) / 2 - z)
            fein.flaeche([g, w, s], t.einheit((m[0], .27, m[2])), [(0, 0), (.54, 0), (.27, .36)], t.ZIEGEL, h.stil["dach"], (h.zahl, .5))
        fein.flaeche(e, (0, -1, 0), [(0, 0)] * 4, t.STEIN, (150, 140, 130))

    def hecke(punkte, h, hoch=None):
        z = zufall(h.zahl, round(h.ort[0]), "hecke")
        hoch = hoch or 1.15 + 1.0 * z
        breit = .62 + .3 * zufall(h.zahl, "hb")
        p, lang = felder(punkte, .55)
        zahl["hecke"] += lang
        merke_koerper(punkte, hoch, breit * .85)
        sorte = 0.0 if z < .5 else 1.0 if z < .82 else 2.0           # Thuja, Liguster, Hainbuche
        farbe = [(58, 84, 40), (74, 102, 42), (92, 112, 48)][int(sorte)]
        farbe = t.ton(farbe, zufall(h.zahl, "hf"), .15)
        vor = None
        profil = [(-.44, -.1), (-.5, .35), (-.47, .8), (-.33, 1.0), (.33, 1.0), (.47, .8), (.5, .35), (.44, -.1)]
        for i, (x, zz) in enumerate(p):
            a, b = p[max(i - 1, 0)], p[min(i + 1, len(p) - 1)]
            l = math.dist(a, b) or 1
            dx, dz = (b[0] - a[0]) / l, (b[1] - a[1]) / l
            y = grund(x, zz)
            r = lambda *w: zufall(round(x * 10), round(zz * 10), *w) - .5
            ring = [(x - dz * (s * breit + .07 * r("s", j)), y + o * hoch + .09 * r("o", j), zz + dx * (s * breit + .07 * r("s", j))) for j, (s, o) in enumerate(profil)]
            netz = teile(x, zz)[3]
            if vor:
                for j in range(len(ring) - 1):
                    s0, o0 = profil[j]; s1, o1 = profil[j + 1]
                    nq, no = o1 - o0, -(s1 - s0) * breit / hoch
                    n = t.einheit((dz * nq, max(no * -1, 0) + .05, -dx * nq) if abs(nq) > .05 else (0, 1, 0))
                    # Querseite zeigt nach außen
                    if (s0 + s1) * (n[0] * -dz + n[2] * dx) < 0:
                        n = (-n[0], n[1], -n[2])
                    dunkel = .62 if j in (0, 6) else 1.0
                    netz.flaeche([vor[j], ring[j], ring[j + 1], vor[j + 1]], n, [(sorte, 0)] * 4, 0, tuple(int(c * dunkel) for c in farbe))
            if i in (0, len(p) - 1):
                n = (-dx, 0, -dz) if i == 0 else (dx, 0, dz)
                netz.flaeche(ring, n, [(sorte, 0)] * len(ring), 0, farbe)
            vor = ring

    def setze(punkte, typ, h):
        if len(punkte) < 2 or sum(math.dist(a, b) for a, b in zip(punkte, punkte[1:])) < 2.2:
            return False
        if typ == HECKE:
            hecke(punkte, h)
        else:
            zaun(punkte, typ, h)
        return True

    def glatt(p):
        """Zwischenpunkte auf gerader Strecke weglassen."""
        aus = [p[0]]
        for i in range(1, len(p) - 1):
            a, b, c = aus[-1], p[i], p[i + 1]
            l = math.dist(a, c) or 1
            if abs((c[0] - a[0]) * (b[1] - a[1]) - (c[1] - a[1]) * (b[0] - a[0])) / l > .06 or math.dist(a, b) > 9:
                aus.append(b)
        return aus + [p[-1]]

    strassen = [w for w in q["wege"] if w["art"] in ("tertiary", "residential", "unclassified")]
    seitlich = []
    for w in strassen:
        geh = boden.gehwegseite(w)
        halb = boden.halbe_breite(w)
        for seite in (1, -1):
            ab = halb + (2.25 if geh == seite else .45)
            linie, _ = felder(boden.versetzt(w["p"], seite * ab), .5)
            lauf, besitzer = [], None

            def ende(tor):
                nonlocal lauf, besitzer
                if lauf and besitzer:
                    typ = art(besitzer)
                    if typ != OHNE and setze(glatt(lauf), typ, besitzer) and typ != HECKE and tor and zufall(besitzer.zahl, "pfeiler") < .42:
                        a, b = lauf[-2:]
                        l = math.dist(a, b)
                        pfeiler(b[0] + (b[0] - a[0]) / l * .24, b[1] + (b[1] - a[1]) / l * .24, besitzer, ((b[0] - a[0]) / l, (b[1] - a[1]) / l))
                lauf, besitzer = [], None

            for i, (x, z) in enumerate(linie):
                a, b = linie[max(i - 1, 0)], linie[min(i + 1, len(linie) - 1)]
                l = math.dist(a, b) or 1
                nx, nz = -(b[1] - a[1]) / l * seite, (b[0] - a[0]) / l * seite
                r, g, bach = k.wert(k.r, x, z), k.wert(k.g, x, z), k.wert(k.b, x, z)
                auffahrt = g > -.2
                gut = abs(r + ab - halb) < .4 and not auffahrt and bach < -1.1 and frei(x, z)
                h = anlieger(x, z, nx, nz) if gut else None
                if h is None:
                    ende(auffahrt)
                    continue
                if besitzer is not None and h is not besitzer:
                    grenze = lauf[-1]
                    ende(False)
                    seitlich.append((grenze, (nx, nz), h))
                    lauf = [grenze]
                besitzer = h
                lauf.append((x, z))
            ende(False)
    # Grundstücksgrenzen zwischen Nachbarn, von der Straße weg bis zum ersten Hindernis.
    for (x, z), (nx, nz), h in seitlich:
        typ = art(h)
        if typ in (OHNE, GITTER):
            typ = HECKE if zufall(h.zahl, "grenze") < .5 else LATTEN
        lauf = []
        for i in range(1, 40):
            p = (x + nx * i * .5, z + nz * i * .5)
            if k.wert(k.r, *p) > -.4 or k.wert(k.g, *p) > -.3 or k.wert(k.b, *p) > -1.3 or not frei(*p, 1.0):
                break
            lauf.append(p)
        if len(lauf) > 8:
            setze([lauf[0], lauf[-1]], typ, h)

    # Holzgeländer am Bach, wo eine Straße nahe daneben läuft
    wache = min(wohnen, key=lambda h: math.dist(h.ort, (-3709, 7879)))
    for w in q["wege"]:
        if w["art"] != "stream":
            continue
        for seite in (1, -1):
            linie, _ = felder(boden.versetzt(w["p"], seite * 2.05), .5)
            lauf = []
            for x, z in linie + [(0.0, 0.0)]:
                r, g = k.wert(k.r, x, z), k.wert(k.g, x, z)
                if x and max(r, g) > -2.6 and max(r, g) < -.12 and -1.2 < k.wert(k.b, x, z) < -.6 and frei(x, z, .5):
                    lauf.append((x, z))
                    continue
                if len(lauf) > 5:
                    zaun(glatt(lauf), GELAENDER, wache)
                lauf = []

    # Laternen: verzinkte Peitschenmaste, auf der Seite ohne Gehweg
    lampen = []
    for w in strassen:
        geh = boden.gehwegseite(w) or 1
        linie, lang = felder(boden.versetzt(w["p"], -geh * (boden.halbe_breite(w) + .55)), 2.0)
        abstand = 36 if w["art"] == "tertiary" else 42
        for i, (x, z) in enumerate(linie):
            if any(math.dist((x, z), p[:2]) < abstand for p in lampen) or k.wert(k.g, x, z) > -.5 or k.wert(k.r, x, z) > -.3 or k.wert(k.b, x, z) > -1 or not frei(x, z, .8):
                continue
            if min(math.dist((x, z), h.ort) for h in wohnen) > 45:
                continue
            a, b = linie[max(i - 1, 0)], linie[min(i + 1, len(linie) - 1)]
            l = math.dist(a, b) or 1
            n = (-(b[1] - a[1]) / l * geh, (b[0] - a[0]) / l * geh)
            lampen.append((x, z, *n))
    for x, z, nx, nz in lampen:
        grob, fein = teile(x, z)[:2]
        y = grund(x, z)
        mast(t, grob, [(x, y - .1, z), (x, y + 1.1, z)], .072, ZINK, t.BLECH)
        mast(t, grob, [(x, y + 1.1, z), (x, y + 6.0, z), (x + nx * .25, y + 6.55, z + nz * .25), (x + nx * .8, y + 6.85, z + nz * .8), (x + nx * 1.25, y + 6.9, z + nz * 1.25)], .045, ZINK, t.BLECH)
        kopf = (x + nx * 1.6, y + 6.9, z + nz * 1.6)
        grob.kasten(kopf, (nx * .38, .02, nz * .38), (0, .055, 0), (-nz * .13, 0, nx * .13), t.BLECH, (176, 180, 182), ohne="B")
        e = [(kopf[0] + nx * i * .36 - nz * j * .12, kopf[1] - .056, kopf[2] + nz * i * .36 + nx * j * .12) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        grob.flaeche(e, (0, -1, 0), [(0, 0), (.7, 0), (.7, .24), (0, .24)], LEUCHTE, (235, 228, 208))
    zahl["laternen"] = len(lampen)

    # Holzmasten der Freileitung aus OSM
    pfosten = {(round(p[1], 1), round(p[2], 1)) for p in q["punkte"] if p[0] == "pole"}
    spitzen = {}
    for w in q["wege"]:
        if w["art"] != "minor_line":
            continue
        kette = [min(pfosten, key=lambda m: math.dist(m, p), default=None) if pfosten and min(math.dist(m, p) for m in pfosten) < 1 else None for p in w["p"]]
        for p in w["p"]:
            if p[0] < boden.X0 + 5 or p[1] < boden.Z0 + 5 or p[0] > boden.X0 + boden.BREIT * boden.JE - 5 or p[1] > boden.Z0 + boden.HOCH * boden.JE - 5:
                continue
            spitzen.setdefault((round(p[0], 1), round(p[1], 1)), None)
        for a, b in zip(w["p"], w["p"][1:]):
            ka, kb = (round(a[0], 1), round(a[1], 1)), (round(b[0], 1), round(b[1], 1))
            if ka in spitzen and kb in spitzen and math.dist(a, b) < 90:
                l = math.dist(a, b)
                n = (-(b[1] - a[1]) / l, (b[0] - a[0]) / l)
                for s, yy in ((-.62, 8.55), (0.0, 8.85), (.62, 8.55)):
                    leitung(teile(*a)[4], (a[0] + n[0] * s, grund(*a) + yy, a[1] + n[1] * s), (b[0] + n[0] * s, grund(*b) + yy, b[1] + n[1] * s))
                spitzen[ka] = spitzen[ka] or n
                spitzen[kb] = spitzen[kb] or n
    for (x, z), n in spitzen.items():
        if n is None:
            continue
        zahl["masten"] += 1
        grob, fein = teile(x, z)[:2]
        y = grund(x, z)
        mast(t, grob, [(x, y - .2, z), (x, y + 8.9, z)], .13, (112, 96, 78), t.HOLZ)
        grob.kasten((x, y + 8.38, z), (n[0] * .78, 0, n[1] * .78), (0, .05, 0), (-n[1] * .05, 0, n[0] * .05), t.HOLZ, (96, 84, 70))
        for s, yy in ((-.62, 8.48), (0.0, 8.86), (.62, 8.48)):
            fein.kasten((x + n[0] * s, y + yy, z + n[1] * s), (.035, 0, 0), (0, .07, 0), (0, 0, .035), t.STEIN, (120, 74, 52))

    # Bäume: die groben Flurgehölze im Ort durch die Modelle der Stadt ersetzen
    baeume, rodung = gehoelz(t, haeuser, lage, k, wohnen)
    (ziel / "unterdiessen_garten.json").write_text(json.dumps(dict(
        baeume=baeume, rodung=sorted(rodung), koerper=koerper, lampen=[[round(x + nx * 1.6, 1), round(grund(x, z) + 6.8, 1), round(z + nz * 1.6, 1)] for x, z, nx, nz in lampen]),
        separators=(",", ":")), "utf8")
    zahl["baeume"] = {n: len(v) // 4 for n, v in baeume.items()}
    print("Garten", {n: round(v) if isinstance(v, float) else v for n, v in zahl.items()})


LEUCHTE = 17


def mast(t, netz, punkte, r, farbe, art):
    """Rundes Rohr mit sechs Seiten entlang einer Linie."""
    vor = None
    for i, p in enumerate(punkte):
        a, b = punkte[max(i - 1, 0)], punkte[min(i + 1, len(punkte) - 1)]
        d = t.einheit(t.minus(b, a))
        u = t.einheit(t.kreuz(d, (1, 0, 0) if abs(d[0]) < .8 else (0, 0, 1)))
        v = t.kreuz(d, u)
        ring = [(tuple(u[c] * math.cos(w) + v[c] * math.sin(w) for c in range(3))) for w in [j * math.pi / 3 for j in range(6)]]
        jetzt = [(t.plus(p, n, r), n) for n in ring]
        if vor:
            l = math.dist(punkte[i - 1], p)
            for j in range(6):
                (p0, n0), (p1, n1) = vor[j], vor[(j + 1) % 6]
                (p2, _), (p3, _) = jetzt[(j + 1) % 6], jetzt[j]
                netz.flaeche([p0, p1, p2, p3], t.einheit(t.plus(n0, n1)), [(j * r, 0), ((j + 1) * r, 0), ((j + 1) * r, l), (j * r, l)], art, farbe)
        vor = jetzt


def leitung(netz, a, b):
    """Durchhängender Draht als Band für leitung.gdshader: uv.x Seite, uv.y Durchhang, Normale Richtung."""
    n = 10
    l = math.dist(a, b)
    d = tuple((b[i] - a[i]) / l for i in range(3))
    for i in range(n + 1):
        s = i / n
        h = 4 * s * (1 - s)
        p = (a[0] + (b[0] - a[0]) * s, a[1] + (b[1] - a[1]) * s - h * l * .018, a[2] + (b[2] - a[2]) * s)
        k = len(netz.p)
        netz.p += [p, p]; netz.n += [d, d]; netz.uv += [(-1, h), (1, h)]; netz.uv2 += [(0, 0)] * 2; netz.c += [(20, 20, 22, 0)] * 2
        if i:
            netz.i += [k - 2, k - 1, k, k - 1, k + 1, k]


def gehoelz(t, haeuser, lage, k, wohnen):
    orte = np.array([h.ort for h in haeuser])
    rodung, baeume = set(), {}
    for (x, z, _), name, m in zip(boden.INSELN, ("Baum_Ahorn", "Baum_Birke", "Baum_Linde"), (1.0, 1.05, .95)):
        baeume.setdefault(name, []).extend([x, z, m, x % 6.28])
    with open(t.STRECKE / "flurholz.bin", "rb") as f:
        for _ in range(struct.unpack("<I", f.read(4))[0]):
            x0, z0, ende = struct.unpack("<iiI", f.read(12))
            if not (-4400 < x0 < -2900 and 6800 < z0 < 8300):
                f.seek(ende)
                continue
            for sorte in range(3):
                n, = struct.unpack("<I", f.read(4))
                for r in np.frombuffer(f.read(n * 64), "<f4").reshape(-1, 16):
                    x, z = float(r[3]), float(r[11])
                    if not (boden.X0 < x < boden.X0 + 1080 and boden.Z0 < z < boden.Z0 + 1040):
                        continue
                    if np.hypot(orte[:, 0] - x, orte[:, 1] - z).min() > 45:
                        continue
                    rodung.add((int(x // 10), int(z // 10)))
                    if sorte == 2:
                        continue
                    weit = 2.7 if sorte == 0 else 1.1
                    if k.wert(k.r, x, z) > -1.5 or k.wert(k.g, x, z) > -.9 or k.wert(k.b, x, z) > -1.2:
                        continue
                    if any(lage(x + math.cos(w) * weit, z + math.sin(w) * weit) > -1e8 for w in np.linspace(0, 5.5, 8)) or lage(x, z) > -1e8:
                        continue
                    zz = t.zufall(round(x), round(z), "baum")
                    if sorte == 0:
                        name, m = ("Baum_Birke", .62 + .3 * zz) if zz < .16 else ("Baum_Linde", .5 + .4 * zz) if zz < .5 else ("Baum_Ahorn", .42 + .3 * zz)
                    else:
                        if zz > .62:
                            continue
                        name, m = "Strauch", .55 + .9 * zz
                    alle = baeume.setdefault(name, [])
                    if any(math.dist((x, z), alle[i:i + 2]) < weit for i in range(0, len(alle), 4)):
                        continue
                    alle += [round(x, 1), round(z, 1), round(m, 2), round(zz * 77 % 6.28, 2)]
            f.seek(ende)
    # Zellen nur roden, wenn sie überwiegend im Ort liegen; der Rest der Flur bleibt.
    return baeume, [list(r) for r in rodung]


def ausstattung(t, q, zellen, k, lage):
    """Bushäuschen, Bänke, Wegkreuze, Infotafeln, Bücherschrank und Glascontainer an ihren echten Orten."""
    strassen = t.Wege([w for w in q["wege"] if w["art"] in ("tertiary", "residential", "unclassified", "service", "track", "path", "footway")])
    zahl = {}

    def rahmen(x, z):
        """Achsen: v zeigt zur nächsten Straße, r quer dazu."""
        d, p, _ = strassen((x, z))
        v = ((p[0] - x) / d, (p[1] - z) / d) if p and d > .3 else (0.0, 1.0)
        return v, (-v[1], v[0])

    def quader(netz, x, z, y, v, r, a, b, tief, hoch, quer, art, farbe, yy=0.0, ohne="", kipp=0.0):
        """Mitte a quer, b nach vorn, yy Höhe der Mitte über Grund; halbe Maße quer, hoch, tief."""
        m = (x + r[0] * a + v[0] * b, y + yy, z + r[1] * a + v[1] * b)
        s, c = math.sin(kipp), math.cos(kipp)
        netz.kasten(m, (r[0] * quer, 0, r[1] * quer), (v[0] * hoch * s, hoch * c, v[1] * hoch * s), (v[0] * tief * c, -tief * s, v[1] * tief * c), art, farbe, ohne=ohne)

    def zeltdach(netz, x, z, y, v, r, quer, tief, traufe, first, farbe):
        e = [(x + r[0] * a * quer + v[0] * b * tief, y + traufe, z + r[1] * a * quer + v[1] * b * tief) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        s = (x, y + first, z)
        for i in range(4):
            g, w = e[i], e[(i + 1) % 4]
            n = t.einheit(t.kreuz(t.minus(w, g), t.minus(s, g)))
            n = n if n[1] > 0 else (-n[0], -n[1], -n[2])
            l = math.dist(g, w)
            netz.flaeche([g, w, s], n, [(0, 0), (l, 0), (l / 2, math.dist(s, t.plus(g, t.minus(w, g), .5)))], t.ZIEGEL, farbe, (3.0, .4))
        netz.flaeche(e, (0, -1, 0), [(0, 0), (2 * quer, 0), (2 * quer, 2 * tief), (0, 2 * tief)], t.BRETTER, (122, 92, 66))

    haltestelle = False
    for name, x, z in q["punkte"]:
        if not (boden.X0 < x < boden.X0 + 1080 and boden.Z0 < z < boden.Z0 + 1040) or lage(x, z) > -1e8:
            continue
        v, r = rahmen(x, z)
        # Von der Fahrbahn und aus dem Bach an den Rand rücken
        for _ in range(16):
            if max(k.wert(k.r, x, z), k.wert(k.g, x, z) if name not in ("bus_stop", "information") else -9, k.wert(k.b, x, z) + .3) < -.35:
                break
            x, z = x - v[0] * .4, z - v[1] * .4
        else:
            continue
        v, r = rahmen(x, z)
        if lage(x, z) > -1e8:
            continue
        y = t.GRUND(x, z)
        grob, fein = zellen[int(x // t.ZELLE), int(z // t.ZELLE)][:2]
        if name == "bench":
            for i in range(3):
                quader(fein, x, z, y, v, r, 0, -.12 + i * .14, .055, .02, .85, t.BRETTER, (128, 88, 56), .46)
            for i in range(2):
                quader(fein, x, z, y, v, r, 0, -.27 - .03 * i, .018, .055, .85, t.BRETTER, (128, 88, 56), .66 + .17 * i, kipp=-.16)
            for a in (-.62, .62):
                quader(fein, x, z, y, v, r, a, 0, .22, .26, .05, t.STEIN, (150, 148, 142), .18)
        elif name == "wayside_cross":
            quader(grob, x, z, y, v, r, 0, 0, .24, .32, .3, t.STEIN, (168, 162, 150), .22)
            quader(grob, x, z, y, v, r, 0, 0, .055, 1.25, .075, t.HOLZ, (88, 62, 44), 1.75)
            quader(grob, x, z, y, v, r, 0, 0, .05, .07, .52, t.HOLZ, (88, 62, 44), 2.35)
            quader(fein, x, z, y, v, r, 0, .075, .03, .27, .05, t.BLECH, (188, 158, 84), 2.15)
            quader(fein, x, z, y, v, r, 0, .075, .025, .035, .30, t.BLECH, (188, 158, 84), 2.36)
            for s in (-1, 1):
                m = (x + r[0] * s * .30, y + 2.98, z + r[1] * s * .30)
                fein.kasten(m, (r[0] * .36, -.19 * s, r[1] * .36), (r[0] * .012 * s, .02, r[1] * .012 * s), (v[0] * .2, 0, v[1] * .2), t.BRETTER, (96, 70, 50))
        elif name == "information":
            for a in (-.75, .75):
                quader(fein, x, z, y, v, r, a, 0, .05, 1.1, .05, t.HOLZ, (104, 74, 50), 1.05)
            quader(fein, x, z, y, v, r, 0, 0, .025, .48, .7, t.STEIN, (214, 210, 196), 1.45)
            quader(fein, x, z, y, v, r, -.3, .03, .006, .34, .3, t.STEIN, (128, 158, 112), 1.48)
            quader(fein, x, z, y, v, r, .34, .03, .006, .34, .26, t.STEIN, (176, 190, 204), 1.48)
            quader(fein, x, z, y, v, r, 0, .04, .2, .02, .95, t.BRETTER, (104, 74, 50), 2.16)
        elif name == "public_bookcase":
            quader(grob, x, z, y, v, r, 0, 0, .42, 1.12, .45, t.BLECH, (150, 34, 30), 1.1, ohne="B")
            quader(fein, x, z, y, v, r, 0, .425, .006, .8, .36, t.SCHEIBE, (60, 62, 62), 1.2)
            quader(fein, x, z, y, v, r, 0, 0, .48, .05, .5, t.BLECH, (132, 28, 26), 2.26)
        elif name == "recycling":
            for i, farbe in enumerate(((58, 92, 60), (206, 206, 200), (96, 66, 46), (58, 92, 60))):
                quader(grob, x, z, y, v, r, (i - 1.5) * 1.5, 0, .58, .68, .66, t.BLECH, farbe, .72, ohne="B")
                quader(fein, x, z, y, v, r, (i - 1.5) * 1.5, 0, .5, .09, .58, t.BLECH, tuple(int(c * .9) for c in farbe), 1.48)
                quader(fein, x, z, y, v, r, (i - 1.5) * 1.5, .59, .01, .11, .13, t.BLECH, (24, 24, 24), 1.12)
        elif name == "memorial":
            quader(grob, x, z, y, v, r, 0, 0, .7, .14, 1.1, t.STEIN, (158, 154, 146), .1)
            quader(grob, x, z, y, v, r, 0, 0, .2, .95, .55, t.STEIN, (182, 176, 164), 1.15)
            quader(fein, x, z, y, v, r, 0, .205, .006, .42, .38, t.STEIN, (92, 90, 86), 1.3)
        elif name == "bus_stop":
            # Haltestellenmast mit gelbem Schild
            mast(t, fein, [(x, y - .1, z), (x, y + 2.75, z)], .03, ZINK, t.BLECH)
            quader(fein, x, z, y, v, r, .22, 0, .012, .21, .21, t.BLECH, (232, 190, 30), 2.5)
            quader(fein, x, z, y, v, r, .2, 0, .012, .2, .16, t.BLECH, (222, 222, 218), 1.55)
            if not haltestelle:
                hx, hz = x - v[0] * 1.9 + r[0] * 2.4, z - v[1] * 1.9 + r[1] * 2.4
                if k.wert(k.r, hx, hz) < -1.0 and k.wert(k.b, hx, hz) < -1.6 and all(lage(hx + a, hz + b) < -1e8 for a, b in ((2, 0), (-2, 0), (0, 2), (0, -2))):
                    haltestelle = True
                    hy = t.GRUND(hx, hz)
                    hg, hf = zellen[int(hx // t.ZELLE), int(hz // t.ZELLE)][:2]
                    holz = (134, 92, 60)
                    quader(hg, hx, hz, hy, v, r, 0, 0, 1.0, .12, 1.75, t.STEIN, (160, 156, 148), .02)
                    quader(hg, hx, hz, hy, v, r, 0, -.85, .05, 1.1, 1.6, t.BRETTER, holz, 1.15)
                    for s in (-1, 1):
                        quader(hg, hx, hz, hy, v, r, s * 1.57, -.1, .78, 1.1, .05, t.BRETTER, holz, 1.15)
                        quader(hf, hx, hz, hy, v, r, s * 1.55, .78, .07, 1.1, .07, t.HOLZ, (110, 74, 48), 1.15)
                    quader(hf, hx, hz, hy, v, r, 0, -.55, .19, .03, 1.45, t.BRETTER, (150, 112, 76), .55)
                    zeltdach(hg, hx, hz, hy, v, r, 2.05, 1.3, 2.22, 3.35, (168, 70, 48))
        else:
            continue
        zahl[name] = zahl.get(name, 0) + 1
    print("Ausstattung", zahl, "Bushaus", haltestelle)
