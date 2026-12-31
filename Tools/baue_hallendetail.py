"""Plant Sockel, Dachkanten, Stützen, Tore, Türen und Lichtbänder für die Hallen der Stadt
und die Ziegelkrone der Stadtmauer.

Eingang: Wände der Art WandHalle, Dächer und Böden aus Godot/daten/sektoren.
Nach konvertiere_sektoren.py erneut ausführen.
Ausgang: Godot/strecke/hallendetail.json, je Sektor und Bauteil eine flache Liste aus
x, y, z (Mitte unten auf der Wand), Winkel, Breite, Höhe. Der Winkel dreht die Bauteilfront (+z) nach außen.

Die Gebäude, ihre Lage und ihre Höhe sind echt. Wo Tore und Fensterbänder sitzen, ist nicht belegt.
"""
import collections
import json
import math
from pathlib import Path

import numpy as np

WURZEL = Path(__file__).resolve().parent.parent
DAECHER = {"Roof", "Flachdach", "Echtdach"}
FEST = {"Road", "Plaza", "Gehweg", "Sidewalk"}
BODEN = FEST | {"Ground"}
SPIELFELD = (-2165.0, -1160.0, 965.0, 2180.0)
ZELLE = 8.0
SCHRITT = 0.5
FELD = 6.0            # Stützenabstand
# Eigens gestaltete Orte: hier baut schon ein anderes Skript.
# Die Stadtmauer steht im Gebäudemodell als Halle: einheitliche Unterkante, kein Dach.
MAUER = ("S_P0_N1", 3.8)
FREI = [(-1500.0, -150.0, -1430.0, -100.0)]


class Raster:
    """Dreiecke nach Grundriss-Zellen, um Höhen unter einem Punkt zu lesen."""

    def __init__(self):
        self.zellen = collections.defaultdict(list)

    def dazu(self, d, art):
        x, z = d[:, :, 0], d[:, :, 2]
        drin = (x.max(1) > SPIELFELD[0]) & (x.min(1) < SPIELFELD[2]) & (z.max(1) > SPIELFELD[1]) & (z.min(1) < SPIELFELD[3])
        for t in d[drin]:
            a, b, c = t.tolist()   # reine Zahlen rechnen in der Schleife schneller als numpy-Werte
            nenner = (b[2] - c[2]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[2] - c[2])
            if abs(nenner) < 1e-5:
                continue
            for i in range(int(t[:, 0].min() // ZELLE), int(t[:, 0].max() // ZELLE) + 1):
                for j in range(int(t[:, 2].min() // ZELLE), int(t[:, 2].max() // ZELLE) + 1):
                    self.zellen[i, j].append((a, b, c, nenner, art))

    def hoehen(self, x, z):
        aus = []
        for a, b, c, nenner, art in self.zellen.get((int(x // ZELLE), int(z // ZELLE)), ()):
            u = ((b[2] - c[2]) * (x - c[0]) + (c[0] - b[0]) * (z - c[2])) / nenner
            v = ((c[2] - a[2]) * (x - c[0]) + (a[0] - c[0]) * (z - c[2])) / nenner
            if u > -1e-4 and v > -1e-4 and u + v < 1.0001:
                aus.append((u * a[1] + v * b[1] + (1 - u - v) * c[1], art))
        return aus


def lies():
    stadt = json.loads((WURZEL / "Godot/daten/sektoren.json").read_text(encoding="utf-8"))["sektoren"]
    dach, boden, waende = Raster(), Raster(), []
    for e in stadt:
        roh = (WURZEL / f"Godot/daten/sektoren/{e['id']}.msh").read_bytes()
        ort = 0
        for a in e["abschnitte"]:
            n, m = int(a["v"]), int(a["i"])
            nach = ort + n * (20 if a.get("uv") else 12)
            if a["a"] in DAECHER or a["a"] in BODEN or a["a"] == "WandHalle":
                p = np.frombuffer(roh, np.float32, n * 3, ort).reshape(-1, 3).astype(float)
                d = p[np.frombuffer(roh, np.uint32, m, nach)].reshape(-1, 3, 3)
                if a["a"] == "WandHalle":
                    waende.append((e["id"], tuple(a["c"]), d))
                else:
                    (dach if a["a"] in DAECHER else boden).dazu(d, a["a"])
            ort = nach + m * 4
    return dach, boden, waende


def ebenen(d):
    """Dreiecke einer Wandebene zusammenfassen: {(Winkel, Abstand): [[(u, y), ...]]}."""
    aus = collections.defaultdict(list)
    for t in d:
        n = np.cross(t[1] - t[0], t[2] - t[0])
        l = np.linalg.norm(n)
        if l < 1e-4 or abs(n[1]) / l > 0.1:
            continue
        w = math.atan2(n[0], -n[2]) % math.pi
        w = round(w / 0.0087266) * 0.0087266
        nn = (math.sin(w), -math.cos(w))
        ebene = t[0][0] * nn[0] + t[0][2] * nn[1]
        k = (round(w / 0.0087266), round(ebene / 0.1))
        for v in (0, -1, 1):
            if (k[0], k[1] + v) in aus:
                k = (k[0], k[1] + v)
                break
        aus[k].append((ebene, w, [(q[0] * math.cos(w) + q[2] * math.sin(w), q[1]) for q in t]))
    return aus


def spalte(tris, u):
    """Unter- und Oberkante der Wand bei u, oder None."""
    lo, hi = math.inf, -math.inf
    for t in tris:
        for (a, b), (c, e) in zip(t, t[1:] + t[:1]):
            if (a <= u < c) or (c <= u < a):
                y = b + (e - b) * (u - a) / (c - a)
                lo, hi = min(lo, y), max(hi, y)
    return (lo, hi) if hi - lo > 1.0 else None


def misch(*w):
    """Wiederholbare Zufallszahl 0..1 aus dem Ort."""
    v = math.sin(sum(a * b for a, b in zip(w, (12.9898, 78.233, 37.719)))) * 43758.5453
    return v - math.floor(v)


def main(ziel=None):
    dach, boden, waende = lies()
    plan = collections.defaultdict(lambda: collections.defaultdict(list))
    zahl = collections.Counter()
    # Punkte aller Mauerflächen, um zu jeder Seite die Gegenseite zu finden.
    MAUERPUNKTE.clear()
    for sektor, _, d in waende:
        if sektor != MAUER[0]:
            continue
        for gruppe in ebenen(d).values():
            if abs(min(q[1] for g in gruppe for q in g[2]) - MAUER[1]) > 0.06:
                continue
            w, ebene = gruppe[0][1], sum(g[0] for g in gruppe) / len(gruppe)
            for g in gruppe:
                u0, u1 = min(q[0] for q in g[2]), max(q[0] for q in g[2])
                for i in range(int((u1 - u0) / 0.3) + 1):
                    u = u0 + i * 0.3
                    MAUERPUNKTE.append((math.cos(w) * u + math.sin(w) * ebene, math.sin(w) * u - math.cos(w) * ebene))
    for sektor, farbe, d in waende:
        for gruppe in ebenen(d).values():
            w = gruppe[0][1]
            ebene = sum(g[0] for g in gruppe) / len(gruppe)
            tris = [g[2] for g in gruppe]
            t, nn = (math.cos(w), math.sin(w)), (math.sin(w), -math.cos(w))
            u0 = min(q[0] for g in tris for q in g)
            u1 = max(q[0] for g in tris for q in g)
            mauer = sektor == MAUER[0] and abs(min(q[1] for g in tris for q in g) - MAUER[1]) < 0.06
            zug = []
            for i in range(int((u1 - u0) / SCHRITT) + 2):
                u = u0 + (i + 0.5) * SCHRITT
                s = spalte(tris, u) if u < u1 else None
                # Neuer Abschnitt bei Lücken und Sprüngen der Oberkante.
                if zug and (s is None or abs(s[1] - zug[-1][2]) > 0.4):
                    if mauer:
                        kroene(plan[sektor], zahl, zug, t, nn, ebene, tris)
                    else:
                        setze(plan[sektor], zahl, zug, t, nn, ebene, dach, boden)
                    zug = []
                if s:
                    zug.append((u, *s))
    aus = {k: {a: v for a, v in sorted(teile.items())} for k, teile in sorted(plan.items())}
    text = json.dumps(aus, separators=(",", ":"))
    Path(ziel or WURZEL / "Godot/strecke/hallendetail.json").write_text(text + "\n", encoding="utf-8", newline="\n")
    print("Hallendetail:", dict(zahl), "%d kB" % (len(text) // 1000))
    return aus


def kroene(plan, zahl, zug, t, nn, ebene, tris):
    """Halbes Satteldach je Mauerseite, in Stücken mit fast gleicher Oberkante."""
    if len(zug) < 3:
        return
    # Die Dreiecke geben die Außenseite nicht verlässlich her: Die Gegenwand liegt 50 cm dahinter.
    mitte = zug[len(zug) // 2][0]
    x, z = t[0] * mitte + nn[0] * ebene, t[1] * mitte + nn[1] * ebene
    seiten = [min((math.hypot(x + nn[0] * r - p[0], z + nn[1] * r - p[1]) for p in MAUERPUNKTE), default=9) for r in (0.5, -0.5)]
    if min(seiten) > 0.4 or abs(seiten[0] - seiten[1]) < 0.2:
        zahl["mauer_unklar"] += 1
        return
    seite = -1 if seiten[0] < seiten[1] else 1
    winkel = math.atan2(nn[0] * seite, nn[1] * seite)
    stueck = [zug[0]]
    for s in zug[1:] + [None]:
        if s is None or abs(s[2] - stueck[0][2]) > 0.12 or len(stueck) > 11:
            u = (stueck[0][0] + stueck[-1][0]) / 2
            plan["Krone"] += [round(t[0] * u + nn[0] * ebene, 2), round(sum(q[2] for q in stueck) / len(stueck), 2),
                              round(t[1] * u + nn[1] * ebene, 2), round(winkel, 4), round(len(stueck) * SCHRITT + 0.02, 2), 1.0]
            zahl["Krone"] += 1
            stueck = []
        if s:
            stueck.append(s)


MAUERPUNKTE = []


def setze(plan, zahl, zug, t, nn, ebene, dach, boden):
    lang = len(zug) * SCHRITT
    if lang < 4.0:
        zahl["kurz"] += 1
        return
    a, e = zug[0][0] - SCHRITT / 2, zug[-1][0] + SCHRITT / 2
    ort = lambda u, raus: (t[0] * u + nn[0] * (ebene + raus), t[1] * u + nn[1] * (ebene + raus))
    mitte = ort((a + e) / 2, 0)
    if not (SPIELFELD[0] < mitte[0] < SPIELFELD[2] and SPIELFELD[1] < mitte[1] < SPIELFELD[3]):
        zahl["draussen"] += 1
        return
    if any(f[0] < mitte[0] < f[2] and f[1] < mitte[1] < f[3] for f in FREI):
        zahl["gestaltet"] += 1
        return
    # Außen ist die Seite ohne Dach. Drei Stellen stimmen ab.
    stimmen = 0
    for f in (0.2, 0.5, 0.8):
        s = zug[int(f * len(zug))]
        ueber = [any(h > s[1] + 1.0 for h, _ in dach.hoehen(*ort(s[0], r))) for r in (0.7, -0.7)]
        stimmen += (ueber[1] and not ueber[0]) - (ueber[0] and not ueber[1])
    if abs(stimmen) < 2:
        zahl["innen"] += 1
        return
    seite = 1 if stimmen > 0 else -1
    winkel = math.atan2(nn[0] * seite, nn[1] * seite)

    def grund(u, raus):
        """Boden vor der Wand, höchstens 2,5 m über ihrer Unterkante."""
        s = min(zug, key=lambda q: abs(q[0] - u))
        wahl = [(h, art) for h, art in boden.hoehen(*ort(u, raus * seite)) if s[1] - 3.0 < h < s[2] - 2.4]
        return max(wahl, default=None)

    def lege(art, u, y, breit, hoch):
        x, z = ort(u, 0)
        plan[art] += [round(x, 2), round(y, 2), round(z, 2), round(winkel, 4), round(breit, 2), round(hoch, 2)]
        zahl[art] += 1

    felder = max(1, round(lang / FELD))
    breit = lang / felder
    oben = min(q[2] for q in zug)
    eben = max(q[2] for q in zug) - oben < 0.12
    fuss = [grund(a + (i + 0.5) * breit, 0.6) for i in range(felder)]
    if sum(f is not None for f in fuss) < felder * 0.6:
        zahl["ohne_boden"] += 1
        return
    zahl["waende"] += 1
    if eben:
        lege("Attika", (a + e) / 2, oben, lang, 0.3)
    hash_ = misch(mitte[0], mitte[1], lang)
    tore = 0
    for i in range(felder):
        if fuss[i] is None:
            continue
        u = a + (i + 0.5) * breit
        rand = [grund(a + (i + r) * breit, 0.6) for r in (0.08, 0.92)]
        hoehen = [f[0] for f in rand + [fuss[i]] if f]
        y, streuung = min(hoehen), max(hoehen) - min(hoehen)
        hoch = oben - max(hoehen)
        if hoch < 2.4:
            continue
        lege("Stuetze", a + i * breit + (0.1 if i == 0 else 0.0), y, 0.18, oben - y - 0.02)
        if i == felder - 1:
            lege("Stuetze", e - 0.1, y, 0.18, oben - y - 0.02)
        h = misch(u, ebene, 3.0)
        vorn = [grund(u + q, r) for q in (-1.4, 1.4) for r in (1.5, 4.0)]
        befahrbar = all(v and v[1] in FEST and abs(v[0] - fuss[i][0]) < 0.35 for v in vorn) and streuung < 0.15
        tor = befahrbar and hoch > 4.4 and breit > 4.6 and tore < 4 and h < 0.55
        tuer = not tor and befahrbar and h > 0.80 and breit > 2.5
        if tor:
            tore += 1
            lege("Tor", u, max(hoehen), 3.6, 3.8 if hoch > 4.9 else 3.5)
            for q in (-1, 1):
                lege("Sockel", u + q * (breit / 4 + 0.95), y, breit / 2 - 1.95, 0.45 + streuung)
        elif tuer:
            lege("Tuer", u, max(hoehen), 1.0, 2.1)
            for q in (-1, 1):
                lege("Sockel", u + q * (breit / 4 + 0.3), y, breit / 2 - 0.62, 0.45 + streuung)
        else:
            lege("Sockel", u, y, breit, 0.45 + streuung)
        # Fensterband unter der Dachkante, je Halle ganz oder gar nicht.
        if hash_ < 0.62 and hoch > (5.2 if tor else 3.4) and breit > 3.0:
            lege("Lichtband", u, oben - (1.75 if hoch > 4.6 else 1.35), breit - 0.7, 1.0 if hoch > 4.6 else 0.7)


if __name__ == "__main__":
    import sys
    main(*sys.argv[1:2])
