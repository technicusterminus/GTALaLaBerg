"""Fuchstalbahn Landsberg - Geratshof - Unterdiessen: Trasse, Gelaende und Lueckenkacheln.

Aufruf: python Tools/baue_fuchstalbahn.py ORDNER_MIT_TERRARIUM_KACHELN
Braucht NumPy, Pillow und die umgewandelten Stadtsektoren (Godot/daten).

Die Achse stammt aus OpenStreetMap (DB-Strecke 5365), die Hoehen in der Stadt aus der
vorhandenen Gleisflaeche, ausserhalb aus denselben Terrain Tiles wie das Fuchstal
(Spielhoehe = Hoehe - 579,05 m). Die Kacheln oestlich von x = -1355 fehlten bisher.
Mehrfaches Ausfuehren ist erlaubt: das Gelaende wird immer aus fuchstal_quellen/original
neu geformt.
"""
import json
import math
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from baue_bahneinschnitt import lese_netz

WURZEL = Path(__file__).resolve().parents[1]
STRECKE = WURZEL / "Godot/strecke"
KACHELN = STRECKE / "fuchstal"
QUELLEN = WURZEL / "Tools/fuchstal_quellen"
ORIGINAL = QUELLEN / "original"
NULL = 579.05
SCHRITT = 4.0
NEU = [(x, z) for x in (-1355, -955) for z in range(2180, 4580, 400)]
WIESE, WALD, ACKER = (128, 148, 82), (67, 88, 52), (150, 165, 98)
STRASSE, WEG, HOF, GLEIS, WASSER = (149, 142, 128), (181, 157, 118), (181, 170, 145), (134, 121, 99), (91, 130, 132)
# Bahnsteige: Name, Lage auf der Achse (z), Seite (+1 Osten, -1 Westen).
FUSSWEG = [(round(-1883.4),6314), (-1899, 6322), (-1912, 6309), (-1935, 6288), (-1968, 6265)]
HALTE = [("Landsberg (Lech)", 262.0, 1), ("Geratshof", 6345.0, -1), ("Unterdießen", 7545.0, 1)]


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


def ecke(x, z):
    return math.floor((x + 5355) / 400) * 400 - 5355, math.floor((z - 1780) / 400) * 400 + 1780


def im_netz(a, e, x, z):
    u, v = (x - e[0]) / 8, (z - e[1]) / 8
    i, j = min(49, int(u)), min(49, int(v))
    u, v = u - i, v - j
    if u + v <= 1:
        return a[j, i] * (1 - u - v) + a[j, i + 1] * u + a[j + 1, i] * v
    return a[j + 1, i + 1] * (u + v - 1) + a[j + 1, i] * (1 - u) + a[j, i + 1] * (1 - v)


def gleichmaessig(p, schritt):
    p = np.asarray(p, float)
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    t = np.linspace(0, s[-1], int(s[-1] / schritt) + 1)
    return np.column_stack([np.interp(t, s, p[:, 0]), np.interp(t, s, p[:, 1])])


def glatt(w, sigma):
    r = int(3 * sigma)
    k = np.exp(-.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    k /= k.sum()
    # An den Enden linear spiegeln, damit Anfang und Ende liegen bleiben.
    v = np.r_[2 * w[0] - w[r:0:-1], w, 2 * w[-1] - w[-2:-r - 2:-1]]
    return np.convolve(v, k, "valid")


def stadtnetze():
    ordner = WURZEL / "Godot/daten/sektoren"
    gleis, boden = [], []
    for s in json.loads((WURZEL / "Godot/daten/sektoren.json").read_bytes())["sektoren"]:
        x, z = s["index"]
        if x not in (-1, -2, -3) or z not in (0, 1, 2, 3, 4):
            continue
        for teil, tri in lese_netz(ordner, s):
            if teil["a"] == "Rail":
                gleis.append(tri)
            elif teil["a"] in ("Ground", "Road", "Gehweg", "Water") and z == 4:
                boden.append(tri)
    return np.concatenate(gleis), np.concatenate(boden)


def quer(tri, p, n, weite):
    """Schnitt der Gleisflaeche mit der Querachse: seitliche Lage und Hoehe der Treffer."""
    rel = tri[..., [0, 2]] - p
    t = np.array([-n[1], n[0]])
    l, q = rel @ t, rel @ n
    nah = (l.min(1) <= 0) & (l.max(1) >= 0) & (abs(q).min(1) < weite)
    treffer = []
    for L, Q, Y in zip(l[nah], q[nah], tri[nah][:, :, 1]):
        for a, b in ((0, 1), (1, 2), (2, 0)):
            if (L[a] <= 0) != (L[b] <= 0):
                f = L[a] / (L[a] - L[b])
                treffer.append((Q[a] + (Q[b] - Q[a]) * f, Y[a] + (Y[b] - Y[a]) * f))
    return np.array([t for t in treffer if abs(t[0]) < weite])


def im_boden(tri, x, z):
    lo, hi = tri[..., [0, 2]].min(1), tri[..., [0, 2]].max(1)
    beste = None
    for a, b, c in tri[((lo <= (x, z)) & (hi >= (x, z))).all(1)]:
        d = (b[0] - a[0]) * (c[2] - a[2]) - (b[2] - a[2]) * (c[0] - a[0])
        if abs(d) < 1e-9:
            continue
        u = ((x - a[0]) * (c[2] - a[2]) - (z - a[2]) * (c[0] - a[0])) / d
        v = ((b[0] - a[0]) * (z - a[2]) - (b[2] - a[2]) * (x - a[0])) / d
        if min(u, v) >= -.001 and u + v <= 1.001:
            y = a[1] + (b[1] - a[1]) * u + (c[1] - a[1]) * v
            beste = y if beste is None else max(beste, y)
    return beste


def innen(poly, x, z):
    drin = False
    for (a, b), (c, d) in zip(poly, poly[1:] + poly[:1]):
        if (b > z) != (d > z) and x < (c - a) * (z - b) / (d - b) + a:
            drin = not drin
    return drin


def ringe_schliessen(teile):
    offen, fertig = [list(t) for t in teile], []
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


def neue_kacheln(dem, alt, boden, osm):
    raster = {}
    # Korrektur an den gemeinsamen Raendern: Westen Fuchstal, Norden Stadt.
    west, nord = {}, {}
    for z in range(2180, 4588, 8):
        e = (-1755, ecke(0, min(z, 4579))[1])
        west[z] = alt[e][(z - e[1]) // 8, 50] - dem(-1355, z)
    for x in range(-1355, -547, 8):
        y = im_boden(boden, x, 2179.9)
        nord[x] = None if y is None else y - dem(x, 2180)
    bekannt = [x for x in nord if nord[x] is not None]
    print("Nordrand: %d von %d Punkten an der Stadt, groesste Korrektur %.2f m" % (
        len(bekannt), len(nord), max(abs(nord[x]) for x in bekannt)))
    nord = {x: float(np.interp(x, bekannt, [nord[b] for b in bekannt])) for x in nord}
    ecke_nw = west[2180]
    for e in NEU:
        a = np.zeros((51, 51), "<f4")
        for j in range(51):
            for i in range(51):
                x, z = e[0] + 8 * i, e[1] + 8 * j
                fw, fn = max(0, 1 - (x + 1355) / 160), max(0, 1 - (z - 2180) / 160)
                if fw == 1:
                    k = west[z]
                elif fn == 1:
                    k = nord[x] * (1 - fw) + (nord[x] if x > -1355 else ecke_nw) * fw
                else:
                    k = west[z] * fw * (1 - fn) + nord[x] * fn
                a[j, i] = dem(x, z) + k
        raster[e] = a
    wald, bilder = [], {}
    farben = {"landuse=forest": WALD, "natural=wood": WALD, "natural=scrub": WALD, "landuse=farmland": ACKER,
              "landuse=farmyard": HOF, "landuse=industrial": HOF, "landuse=residential": WIESE,
              "landuse=meadow": WIESE, "landuse=grass": WIESE, "natural=grassland": WIESE, "natural=water": WASSER,
              "landuse=orchard": WIESE}
    breite = {"motorway": 10, "trunk": 9, "trunk_link": 5.5, "primary": 7.5, "secondary": 7, "tertiary": 6.2,
              "unclassified": 5, "residential": 5.5, "living_street": 5, "service": 3.6, "track": 2.8,
              "path": 1.3, "footway": 1.6, "cycleway": 2.2}
    ordnung = {WIESE: 0, ACKER: 1, HOF: 2, WALD: 3, WASSER: 4}
    flaechen = []
    for art, ringe in osm["flaechen"]:
        if art in farben:
            aussen = ringe_schliessen([r for rolle, r in ringe if rolle != "inner"])
            loecher = ringe_schliessen([r for rolle, r in ringe if rolle == "inner"])
            flaechen.append((ordnung[farben[art]], farben[art], aussen, loecher))
            if farben[art] == WALD:
                wald.append((aussen, loecher, .45 if art == "natural=scrub" else 1))
    flaechen.sort(key=lambda f: f[0])
    achse = osm["achse"]
    for e in NEU:
        # Dreifach gerechnet waere zu gross: 1201 Punkte auf 400 m wie im Bestand.
        bild = Image.new("RGB", (1201, 1201), WIESE)
        d = ImageDraw.Draw(bild)
        P = lambda r: [((x - e[0]) * 3, (z - e[1]) * 3) for x, z in r]
        for _, f, aussen, loecher in flaechen:
            for r in aussen:
                if len(r) > 2:
                    d.polygon(P(r), fill=f)
            for r in loecher:
                if len(r) > 2:
                    d.polygon(P(r), fill=WIESE)
        for art, ringe in osm["flaechen"]:
            k, _, w = art.partition("=")
            if k == "waterway":
                d.line(P(ringe[0][1]), fill=WASSER, width=5, joint="curve")
        for art, ringe in sorted(osm["flaechen"], key=lambda q: breite.get(q[0].partition("=")[2], 0)):
            k, _, w = art.partition("=")
            if k == "highway" and w in breite:
                fest = w not in ("track", "path", "footway")
                d.line(P(ringe[0][1]), fill=STRASSE if fest else WEG, width=max(3, round(breite[w] * 3)), joint="curve")
        d.line(P(achse), fill=GLEIS, width=14, joint="curve")
        bilder[e] = bild
    return raster, bilder, wald


def haeuser(osm, raster):
    """Einfache Haeuser aus OSM-Grundrissen; Viereck mit Satteldach, sonst flach."""
    geo = {}
    for art, ringe in osm["flaechen"]:
        if not art.startswith("building="):
            continue
        p = np.array(ringe[0][1][:-1])
        m = p.mean(0)
        e = ecke(*m)
        if e not in raster or len(p) < 3:
            continue
        x, z = p.T
        if (np.dot(x, np.roll(z, -1)) - np.dot(z, np.roll(x, -1))) < 0:
            p = p[::-1]
        boden = [im_netz(raster[ecke(*q)], ecke(*q), *q) for q in p if ecke(*q) in raster]
        fuss, unten = max(boden), min(boden) - .4
        klein = art.split("=")[1] in ("garage", "garages", "shed", "roof")
        h = 2.7 if klein else 5.6
        ton = (m[0] * .137 + m[1] * .071) % 1
        ton = .15 + .84 * ton
        liste = geo.setdefault(e, [])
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
            first = .42 * np.hypot(q[0][0] - q[1][0], q[0][2] - q[1][2])
            f1 = ((q[0][0] + q[1][0]) / 2, q[0][1] + first, (q[0][2] + q[1][2]) / 2)
            f2 = ((q[2][0] + q[3][0]) / 2, q[0][1] + first, (q[2][2] + q[3][2]) / 2)
            dreieck(q[0], q[1], f1, 0)
            dreieck(q[2], q[3], f2, 0)
            for t in ((q[1], q[2], f2), (q[1], f2, f1), (q[3], q[0], f1), (q[3], f1, f2)):
                dreieck(*t, 1)
        else:
            for i in range(1, n - 1):
                dreieck(oben[0], oben[i], oben[i + 1], 1)
    return geo


def baeume(wald, e, r):
    ergebnis = []
    kaesten = []
    for aussen, loecher, dichte in wald:
        for q in aussen:
            a = np.array(q)
            kaesten.append((a.min(0), a.max(0), q, loecher, dichte))
    for x in np.arange(e[0] + 4, e[0] + 400, 11.0):
        for z in np.arange(e[1] + 4, e[1] + 400, 11.0):
            u, v = x + r.uniform(-4, 4), z + r.uniform(-4, 4)
            if not (e[0] < u < e[0] + 400 and e[1] < v < e[1] + 400):
                continue
            for lo, hi, q, loecher, dichte in kaesten:
                if lo[0] < u < hi[0] and lo[1] < v < hi[1] and innen(q, u, v) \
                        and not any(innen(o, u, v) for o in loecher if len(o) > 2):
                    if r.random() < dichte:
                        ergebnis.append((u, v, float(r.integers(0, 4))))
                    break
    return ergebnis


def gehoelz_freischneiden(achse, halte):
    """Gehoelze aus flurholz.bin im Lichtraum auf Groesse null setzen; der Aufbau der Datei bleibt.

    Nach Tools/erzeuge_flurholz.py dieses Werkzeug erneut ausfuehren.
    """
    p = STRECKE / "flurholz.bin"
    roh = bytearray(p.read_bytes())
    stelle, weg = 4, 0
    for _ in range(int.from_bytes(roh[:4], "little")):
        ende = int.from_bytes(roh[stelle + 8:stelle + 12], "little")
        q = stelle + 12
        for art in range(3):
            n = int.from_bytes(roh[q:q + 4], "little")
            q += 4
            a = np.frombuffer(roh, "<f4", n * 16, q).reshape(-1, 16)
            for i in range(n):
                ort = a[i, [3, 11]]
                nah = np.hypot(*(achse - ort).T).min() < 7
                if (nah or min(np.hypot(*(h - ort)) for h in halte) < 34) and a[i, :3].any():
                    a[i, [0, 1, 2, 4, 5, 6, 8, 9, 10]] = 0
                    weg += 1
            q += n * 64
        assert q == ende
        stelle = ende
    p.write_bytes(roh)
    return weg


def main():
    dem = Hoehe(sys.argv[1])
    osm = json.loads((QUELLEN / "osm.json").read_bytes())
    ORIGINAL.mkdir(exist_ok=True)
    gleisflaeche, boden = stadtnetze()

    # 1. Achse: in der Stadt auf die Mitte der vorhandenen Gleisflaeche ziehen.
    achse = gleichmaessig(osm["achse"], SCHRITT)
    achse = achse[(achse[:, 1] > 200) & (achse[:, 1] < 8940)]
    ab = json.loads((STRECKE / "rueckweg.json").read_bytes())["gleis"][0]
    for runde in range(2):
        t = np.gradient(achse, axis=0)
        t /= np.hypot(*t.T)[:, None]
        n = np.column_stack([-t[:, 1], t[:, 0]])
        versatz = np.full(len(achse), np.nan)
        hoch = np.full(len(achse), np.nan)
        for i, p in enumerate(achse):
            if p[1] > 2180:
                break
            q = quer(gleisflaeche, p, n[i], 7.0 if runde == 0 else 4.0)
            if len(q):
                versatz[i] = (q[:, 0].min() + q[:, 0].max()) / 2
                hoch[i] = np.median(q[:, 1])
        ok = np.isfinite(versatz)
        print("Runde", runde, "Gleisflaeche getroffen", ok.sum(), "Versatz im Mittel %.2f, groesster %.2f m" % (
            np.nanmean(versatz), np.nanmax(abs(versatz))))
        idx = np.arange(len(achse))
        letzter = idx[ok][-1]
        voll = np.interp(idx, idx[ok], versatz[ok])
        voll[letzter:] = voll[letzter] * np.clip(1 - (idx[letzter:] - letzter) / 40, 0, 1)
        achse = achse + n * glatt(voll, 6)[:, None]
    achse = np.column_stack([glatt(achse[:, 0], 2), glatt(achse[:, 1], 2)])
    # An die RB 69 anschliessen, ohne dass sich die beiden Zuege beruehren.
    achse = achse[achse[:, 1] > ab[2] + 3]
    achse = gleichmaessig(np.vstack([[ab[0], ab[2]], achse]), SCHRITT)
    achse = np.column_stack([glatt(achse[:, 0], 3), glatt(achse[:, 1], 3)])

    # 2. Gelaende im Urzustand, dazu die neuen Kacheln.
    alt = {}
    kreuzt = {ecke(x + dx, z + dz) for x, z in achse if z > 2140 for dx in (-30, 0, 30) for dz in (-30, 0, 30)}
    for p in KACHELN.glob("*_*.bin"):
        e = tuple(map(int, p.stem.split("_")))
        if e in NEU:
            continue
        sicher = ORIGINAL / p.name
        if e in kreuzt and not sicher.exists():
            shutil.copy(p, sicher)
        daten = np.fromfile(sicher if sicher.exists() else p, "<f4")
        alt[e] = daten[:2601].reshape(51, 51).copy()
        alt[e, "baum"] = daten[2601:].reshape(-1, 3)
    raster, bilder, wald = neue_kacheln(dem, alt, boden, osm)
    r = np.random.default_rng(5365)
    for e in NEU:
        alt[e] = raster[e]
        alt[e, "baum"] = np.array(baeume(wald, e, r), "<f4").reshape(-1, 3)

    # 3. Laengsprofil.
    roh = np.zeros(len(achse))
    stadt = np.zeros(len(achse), bool)
    t = np.gradient(achse, axis=0)
    t /= np.hypot(*t.T)[:, None]
    n = np.column_stack([-t[:, 1], t[:, 0]])
    for i, (x, z) in enumerate(achse):
        if z < 2180:
            stadt[i] = True
            q = quer(gleisflaeche, achse[i], n[i], 4.0)
            roh[i] = np.median(q[:, 1]) + .04 if len(q) else np.nan
        else:
            roh[i] = im_netz(alt[ecke(x, z)], ecke(x, z), x, z) + .35
    ok = np.isfinite(roh)
    roh = np.interp(np.arange(len(roh)), np.flatnonzero(ok), roh[ok])
    roh[0] = ab[1]
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(achse, axis=0).T))]
    weg = abs(s[:, None] - s[None, :])
    fein = glatt(roh, 1.5)
    # Stadt: Boden bleibt, wie er ist. Der Bahnkoerper liegt nie darunter und steigt
    # hoechstens mit 35 Promille, Senken ueberbrueckt ein Damm.
    oben = (fein[None, :] - .035 * weg).max(1)
    # Draussen gleichen sich Damm und Einschnitt aus, hoechstens 22 Promille.
    mitte = ((fein[None, :] - .022 * weg).max(1) + (fein[None, :] + .022 * weg).min(1)) / 2
    ende = np.flatnonzero(stadt)[-1]
    w = np.clip((np.arange(len(roh)) - ende - 2) / 45, 0, 1)
    w = w * w * (3 - 2 * w)
    y = np.maximum(glatt(oben, 4), np.where(stadt, fein - .02, -99)) * (1 - w) + glatt(mitte, 6) * w
    y[0] = ab[1]
    steig = np.diff(y) / np.diff(s) * 1000
    print("Laenge %.0f m, Hoehe %.1f bis %.1f, Steigung bis %.1f Promille (aussen %.1f)" % (
        s[-1], y.min(), y.max(), abs(steig).max(), abs(steig[ende + 25:]).max()))
    print("Damm in der Stadt bis %.2f m, draussen Damm %.2f / Einschnitt %.2f m" % (
        (y - roh)[stadt].max(), (y - roh)[ende:].max(), (y - roh)[ende:].min()))

    # 4. Bahnuebergaenge: naechster Achspunkt; dort liegt die Strasse schienengleich.
    uebergaenge = []
    for x, z, schranke in osm["uebergaenge"]:
        d = np.hypot(achse[:, 0] - x, achse[:, 1] - z)
        if d.min() < 12:
            uebergaenge.append([int(d.argmin()), schranke])
    uebergaenge.sort()

    # 5. Gelaende an Damm und Einschnitt anpassen, Baeume im Lichtraum entfernen.
    aussen = achse[:, 1] > 2150
    A, Y = achse[aussen], y[aussen]
    nah_bue = np.array([min([abs(i - k) * SCHRITT for k, _ in uebergaenge]) for i in np.flatnonzero(aussen)])
    tiefe = .42 - .40 * np.clip(1 - (nah_bue - 5) / 9, 0, 1)
    halte = []
    for name, z, seite in HALTE:
        halte.append([name, int(abs(achse[:, 1] - z).argmin()), seite])
    geaendert, gefaellt = 0, 0
    weg = gleichmaessig(FUSSWEG, 1.0)
    e = ecke(*FUSSWEG[1])
    sicher = ORIGINAL / ("%d_%d.rgb" % e)
    if not sicher.exists():
        shutil.copy(KACHELN / sicher.name, sicher)
    bild = Image.open(sicher).convert("RGB")
    ImageDraw.Draw(bild).line([((x - e[0]) * 3, (z - e[1]) * 3) for x, z in FUSSWEG], fill=WEG, width=8, joint="curve")
    bild.save(KACHELN / sicher.name, format="PNG", optimize=True)
    for e in [k for k in alt if isinstance(k[0], int)]:
        mitte = np.array(e) + 200
        if np.hypot(*(A - mitte).T).min() > 320:
            continue
        a = alt[e]
        for j in range(51):
            for i in range(51):
                p = np.array([e[0] + 8 * i, e[1] + 8 * j])
                if p[1] <= 2180:       # Naht zur Stadt unveraendert lassen
                    continue
                d = np.hypot(*(A - p).T)
                k = d.argmin()
                if d[k] > 60:
                    continue
                ziel = Y[k] - tiefe[k]
                frei = max(0, d[k] - 12) * .55
                neu = min(max(a[j, i], ziel - frei), ziel + frei)
                geaendert += abs(neu - a[j, i]) > .01
                a[j, i] = neu
        b = alt[e, "baum"]
        if len(b):
            d = np.array([min(np.hypot(*(A - q[:2]).T).min(), np.hypot(*(weg - q[:2]).T).min() + 5.5,
                               min(np.hypot(*(achse[i] - q[:2])) for _, i, _ in halte) - 26) for q in b])
            gefaellt += int((d < 8.5).sum())
            alt[e, "baum"] = b[d >= 8.5]
        np.r_[a.ravel(), alt[e, "baum"].ravel()].astype("<f4").tofile(KACHELN / ("%d_%d.bin" % e))
    geo = haeuser(osm, {e: alt[e] for e in NEU})
    for e in NEU:
        np.r_[alt[e].ravel(), alt[e, "baum"].ravel()].astype("<f4").tofile(KACHELN / ("%d_%d.bin" % e))
        bilder[e].save(KACHELN / ("%d_%d.rgb" % e), format="PNG", optimize=True)
        if e in geo:
            np.array(geo[e], "<f4").tofile(KACHELN / ("%d_%d.geo" % e))
    print(len(NEU), "neue Kacheln,", sum(len(alt[e, "baum"]) for e in NEU), "Baeume,", geaendert,
          "Hoehenpunkte geformt,", gefaellt, "Baeume im Lichtraum entfernt")

    print(gehoelz_freischneiden(A, [achse[i] for _, i, _ in halte]), "Obstbaeume und Hecken am Gleis entfernt")

    # Fernbild der neuen Kacheln, 2 m je Punkt.
    fern = Image.new("RGB", (400, 1200))
    for x, z in NEU:
        fern.paste(bilder[x, z].resize((200, 200), Image.LANCZOS), ((x + 1355) // 2, (z - 2180) // 2))
    fern.save(STRECKE / "flurost.bin", format="PNG", optimize=True)

    # 6. Strecke fuer das Spiel.
    ziel = {"quelle": "Achse: OpenStreetMap-Mitwirkende, ODbL 1.0", "stadtende": int(ende),
            "gleis": [[round(float(p[0]), 3), round(float(h), 3), round(float(p[1]), 3)] for p, h in zip(achse, y)],
            "damm": [round(float(max(0, h - b)), 2) if in_stadt else 0 for h, b, in_stadt in zip(y, fein, stadt)],
            "halte": halte, "uebergaenge": uebergaenge}
    (STRECKE / "fuchstalbahn.json").write_text(json.dumps(ziel, separators=(",", ":"), ensure_ascii=False), "utf-8")
    print("Halte", halte, "\nUebergaenge", [(u, [round(v) for v in achse[u[0]]]) for u in uebergaenge])


if __name__ == "__main__":
    main()
