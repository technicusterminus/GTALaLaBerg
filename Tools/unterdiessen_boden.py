"""Boden von Unterdießen: Abstandskarte für Fahrbahn, Wege und Bach.

Kein eigenes Aufrufziel, baue_unterdiessen.py ruft baue() auf. Ergebnis: strecke/unterdiessen_boden.bin
R Abstand zum Fahrbahnrand, G zum Rand befestigter Wege, B zum Bachrand (innen heller als 128),
A Belag des nächsten Weges. 0,4 m je Bildpunkt, 2,5 cm je Graustufe.
"""
import math
from collections import defaultdict

import numpy as np
from PIL import Image

X0, Z0, BREIT, HOCH, JE, WEITE = -4000.0, 7200.0, 2700, 2600, .4, 3.2
ASPHALT, BETON, ROTPFLASTER, GRANIT, KIES, RASENGITTER, FURCHE = range(7)
# Halbe Breite der Fahrbahn
FAHRBAHN = {"Bahnhofstraße": 2.9, "Am Wiesbach": 2.9, "Ellighofer Straße": 2.75, "Schloßberg": 2.6, "Fuchstalstraße": 2.9, "Lindenhof": 2.9}
# Straßen mit Gehweg und dessen Seite in Richtung der Kartenlinie nach Osten oder Süden
GEHWEG = {"Bahnhofstraße": 1, "Am Wiesbach": 1, "Ellighofer Straße": 1, "Raiffeisenstraße": -1, "Schäferweg": 1, "Schloßberg": -1}


INSELN = [(-3702.5, 7788.5, 1.7), (-3686.0, 7785.5, 1.5), (-3712.0, 7797.5, 1.7)]


def strecke(feld, halb, a, b, rest=WEITE):
    """feld = max(feld, halb - Abstand zur Strecke) im betroffenen Ausschnitt."""
    w = halb + rest + JE
    i0, i1 = int((min(a[0], b[0]) - w - X0) / JE), int((max(a[0], b[0]) + w - X0) / JE) + 2
    j0, j1 = int((min(a[1], b[1]) - w - Z0) / JE), int((max(a[1], b[1]) + w - Z0) / JE) + 2
    i0, j0, i1, j1 = max(i0, 0), max(j0, 0), min(i1, BREIT), min(j1, HOCH)
    if i0 >= i1 or j0 >= j1:
        return None
    x = X0 + (np.arange(i0, i1) + .5) * JE
    z = (Z0 + (np.arange(j0, j1) + .5) * JE)[:, None]
    dx, dz = b[0] - a[0], b[1] - a[1]
    t = np.clip(((x - a[0]) * dx + (z - a[1]) * dz) / (dx * dx + dz * dz + 1e-9), 0, 1)
    d = halb - np.hypot(x - a[0] - dx * t, z - a[1] - dz * t)
    s = np.s_[j0:j1, i0:i1]
    return s, d


def viereck(feld, v):
    """Vorzeichenabstand zu einem konvexen Vieleck."""
    xs, zs = [p[0] for p in v], [p[1] for p in v]
    i0, i1 = max(int((min(xs) - WEITE - X0) / JE), 0), min(int((max(xs) + WEITE - X0) / JE) + 2, BREIT)
    j0, j1 = max(int((min(zs) - WEITE - Z0) / JE), 0), min(int((max(zs) + WEITE - Z0) / JE) + 2, HOCH)
    if i0 >= i1 or j0 >= j1:
        return None
    x = X0 + (np.arange(i0, i1) + .5) * JE
    z = (Z0 + (np.arange(j0, j1) + .5) * JE)[:, None]
    umlauf = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(v, v[1:] + v[:1]))
    vz = 1 if umlauf > 0 else -1
    innen = np.full((j1 - j0, i1 - i0), 1e9)
    aussen = np.full((j1 - j0, i1 - i0), 1e9)
    for a, b in zip(v, v[1:] + v[:1]):
        dx, dz = b[0] - a[0], b[1] - a[1]
        l = math.hypot(dx, dz) or 1e-9
        innen = np.minimum(innen, vz * (dx * (z - a[1]) - dz * (x - a[0])) / l)
        t = np.clip(((x - a[0]) * dx + (z - a[1]) * dz) / (l * l), 0, 1)
        aussen = np.minimum(aussen, np.hypot(x - a[0] - dx * t, z - a[1] - dz * t))
    return np.s_[j0:j1, i0:i1], np.where(innen >= 0, aussen, -aussen)


class Karte:
    def __init__(self):
        self.r, self.g, self.b = (np.full((HOCH, BREIT), -99.0, "f4") for _ in range(3))
        self.a = np.zeros((HOCH, BREIT), "u1")

    def weg(self, teil, belag):
        if teil is None:
            return
        s, d = teil
        neu = d > self.g[s]
        self.g[s] = np.where(neu, d, self.g[s])
        self.a[s] = np.where(neu, belag, self.a[s])

    def wert(self, feld, x, z):
        i, j = int((x - X0) / JE), int((z - Z0) / JE)
        return float(feld[j, i]) if 0 <= i < BREIT and 0 <= j < HOCH else -99.0


def halbe_breite(w):
    return FAHRBAHN.get(w["name"], 2.9 if w["art"] == "tertiary" else 2.3 if w["art"] == "residential" else 2.0)


def gehwegseite(w):
    """+1 rechts der Linie, -1 links, 0 ohne."""
    s = GEHWEG.get(w["name"], 0)
    if not s or (w["art"] not in ("tertiary", "residential")) or (w["name"] == "Am Wiesbach" and w["art"] != "tertiary"):
        return 0
    a, b = w["p"][0], w["p"][-1]
    dx, dz = b[0] - a[0], b[1] - a[1]
    return s if (dx > 0 if abs(dx) > abs(dz) else dz > 0) else -s


def versetzt(p, seite):
    """Linie um seite Meter nach rechts (x Ost, z Süd) verschieben."""
    aus = []
    for i, q in enumerate(p):
        a, b = p[max(i - 1, 0)], p[min(i + 1, len(p) - 1)]
        dx, dz = b[0] - a[0], b[1] - a[1]
        l = math.hypot(dx, dz) or 1e-9
        aus.append((q[0] - dz / l * seite, q[1] + dx / l * seite))
    return aus


def baue(q, zusatz, ziel, zufall):
    """zusatz: [(Linie oder Vieleck, halbe Breite oder None, Belag)] aus Garagen und Haustüren."""
    k = Karte()
    namen = defaultdict(list)
    for w in q["wege"]:
        if w["art"] in ("tertiary", "residential", "unclassified"):
            namen[w["name"] or str(w["p"][0])].append(w)
    for name, ws in sorted(namen.items()):
        f = np.full((HOCH, BREIT), -99.0, "f4")
        for w in ws:
            for a, b in zip(w["p"], w["p"][1:]):
                t = strecke(f, halbe_breite(w), a, b, 6.0)
                if t:
                    f[t[0]] = np.maximum(f[t[0]], t[1])
        # Einmündungen ausrunden: weiche Vereinigung verschiedener Straßen.
        m = (f > -7) & (k.r > -7)
        h = np.clip(3.4 - np.abs(f - k.r), 0, None) / 3.4
        k.r = np.where(m, np.maximum(f, k.r) + h * h * 3.4 * .25, np.maximum(f, k.r))
    for w in q["wege"]:
        s = gehwegseite(w)
        if s:
            v = versetzt(w["p"], s * (halbe_breite(w) + 1.0))
            for a, b in zip(v, v[1:]):
                k.weg(strecke(k.g, 1.0, a, b), ASPHALT)
    for w in q["wege"]:
        z = zufall("weg", w["p"][0])
        if w["art"] == "service":
            belag, halb = (ASPHALT if z < .42 else BETON if z < .74 else ROTPFLASTER if z < .84 else KIES if z < .95 else GRANIT), 1.6
            if w.get("dienst") == "driveway":
                halb = 1.5
        elif w["art"] == "track":
            belag, halb = FURCHE, 1.35
        elif w["art"] in ("path", "footway", "cycleway", "steps"):
            belag, halb = (KIES if w["art"] == "path" else BETON), .8
        else:
            continue
        for a, b in zip(w["p"], w["p"][1:]):
            k.weg(strecke(k.g, halb, a, b), belag)
    for f in q["flaechen"]:
        if f["art"] == "parking":
            v = [tuple(p) for p in f["p"][:-1]]
            # Nichtkonvexe Plätze genügen hier als Hülle ihrer Ecken.
            k.weg(viereck(k.g, huelle(v)), ASPHALT)
    for v, halb, belag in zusatz:
        if halb is None:
            k.weg(viereck(k.g, v), belag)
        else:
            for a, b in zip(v, v[1:]):
                k.weg(strecke(k.g, halb, a, b), belag)
    for w in q["wege"]:
        if w["art"] in ("stream", "ditch", "drain"):
            for a, b in zip(w["p"], w["p"][1:]):
                t = strecke(k.b, 1.25 if w["art"] == "stream" else .6, a, b)
                if t:
                    k.b[t[0]] = np.maximum(k.b[t[0]], t[1])
    # Baumscheiben auf dem Dorfplatz
    for x, z, r in INSELN:
        gx = X0 + (np.arange(BREIT) + .5) * JE - x
        gz = (Z0 + (np.arange(HOCH) + .5) * JE - z)[:, None]
        k.g = np.minimum(k.g, np.hypot(gx, gz) - r).astype("f4")
    # Unter Straßen und Wegen läuft der Bach im Durchlass.
    k.b = np.minimum(k.b, -np.maximum(k.r, k.g) - .1)
    k.b = np.where(np.maximum(k.r, k.g) < -WEITE, np.maximum(k.b, -99), k.b)
    pack = lambda f: np.clip(np.round(f / WEITE * 127 + 128), 0, 255).astype("u1")
    Image.fromarray(np.dstack([pack(k.r), pack(k.g), pack(k.b), 255 - k.a * 20]), "RGBA").save(ziel, format="PNG", optimize=True)
    return k


def huelle(p):
    p = sorted(set(p))
    def halb(q):
        h = []
        for a in q:
            while len(h) > 1 and (h[-1][0] - h[-2][0]) * (a[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (a[0] - h[-2][0]) <= 0:
                h.pop()
            h.append(a)
        return h
    return halb(p)[:-1] + halb(p[::-1])[:-1]
