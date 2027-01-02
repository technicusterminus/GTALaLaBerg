"""B 17 von der Stadtkante bei Z 2180 bis zum südlichen Kartenrand.

baue_bahnflur.py ruft strasse() auf: Fahrbahn, Gelände darunter und Godot/strecke/b17.json.
Aufruf für den Rundkurs des Verkehrs (danach): python Tools/baue_b17.py
Der Rundkurs braucht Godot/daten (Stadtnetz und Fahrbahnhöhen) und schreibt strecke/b17_kurs.json.
Lage nach OpenStreetMap (bahnflur_quellen/b17.json). Erfunden oder vereinfacht: durchgehend zwei
Fahrstreifen statt zwei plus eins, die LL 18 kreuzt die B 17 ebenerdig. Unter Fuchstalbahn und
Schongauer Straße läuft die B 17 in einer Unterführung durch (baue_unterfuehrung.py). Nördlich von Z 2180 gehört die B 17 zum Stadtnetz und ist dort 6 m breit.
Neben dem Gleis rückt die Achse so weit nach Osten, dass 4,5 m neben der Gleismitte frei bleiben.
"""
import collections
import heapq
import json
import sys
from pathlib import Path

import numpy as np

import baue_unterfuehrung

WURZEL = Path(__file__).resolve().parents[1]
STRECKE = WURZEL / "Godot/strecke"
JE = 4.0                       # Abstand der Querschnitte
TIEFER = .15                   # So weit liegt das Gelände unter der Fahrbahn.
SUED = 8976.0
# Name: Art, halbe Breite je Zug, Glättung von Lage und Höhe (m), Fahrstreifen, freie Enden
ZUEGE = {
    "B 17": (4.25, 14, 45, 2, (0, 0)),
    "Schongauer Straße": (3.5, 5, 30, 2, (0, 0)),
    "LL 18": (3.25, 6, 24, 2, (1, 1)),
    "Abfahrt Landsberg": (2.9, 3, 18, 1, (0, 0)),
    "Zubringer Landsberg": (2.6, 3, 18, 1, (0, 0)),
    "Abfahrt Unterdießen": (2.9, 3, 18, 1, (0, 0)),
    "Auffahrt Landsberg": (2.9, 3, 18, 1, (0, 0)),
    "Abfahrt Süd": (2.6, 3, 18, 1, (0, 0)),
    "Auffahrt Schongau": (2.6, 3, 18, 1, (0, 0)),
    "Einbieger West": (2.6, 2, 18, 1, (0, 0)),
    "Einbieger Ost": (2.6, 2, 18, 1, (0, 0)),
}


STADTKANTE = ("B 17", "Schongauer Straße")      # beginnen mit dem Querschnitt der Stadt bei Z 2180
# Unter Brücken: Ort, Fahrbahnhöhe. Über der B 17 liegt der Friedheimer Waldweg (Unterkante
# 42,99 m laut amtlichem Modell), darunter bleiben gut 4 m frei.
DURCHFAHRT = {"B 17": [((-1523.0, 2314.0), 38.3)]}
# Über der Unterführung liegt das Land so, als kreuzte die B 17 bündig zwischen den Schienen.
UEBERGANG = {"B 17": (-1143.3, 2711.6)}
# Schongauer Straße aus Godot/daten/netz.json, Z und Fahrbahnhöhe (Netzhöhe minus 12 cm)
STADTNETZ = [(2180, 40.83), (2195.4, 39.98), (2246.4, 36.84), (2260.4, 36.31), (2296.6, 34.95), (2311.9, 34.54), (2355.8, 33.38)]


def weich(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def quelle():
    return json.loads((WURZEL / "Tools/bahnflur_quellen/b17.json").read_text("utf8"))["zuege"]


def laenge(p):
    return np.r_[0, np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T))]


def teile(p, je=JE):
    s = laenge(p)
    t = np.linspace(0, s[-1], max(3, round(s[-1] / je) + 1))
    return np.stack([np.interp(t, s, p[:, k]) for k in range(p.shape[1])], 1)


def glaette(p, sigma):
    """Ecken ausrunden, die Enden bleiben liegen."""
    n = int(3 * sigma)
    q = teile(p, 1.0)
    kern = np.exp(-.5 * (np.arange(-n, n + 1) / sigma) ** 2)
    kern /= kern.sum()
    rand = np.r_[2 * q[0] - q[n:0:-1], q, 2 * q[-1] - q[-2:-n - 2:-1]] if len(q) > n + 1 else None
    if rand is None:
        return teile(p)
    return teile(np.stack([np.convolve(rand[:, k], kern, "valid") for k in range(2)], 1))


def quer(p):
    t = np.gradient(p[:, :2], axis=0)
    t /= np.hypot(*t.T)[:, None]
    return np.stack([-t[:, 1], t[:, 0]], 1)      # rechts in Fahrtrichtung (x Ost, z Süd)


def naechste(punkte, achse):
    """Abstand zur Achse und Lage auf ihr, stückweise gerade."""
    ab, bei = np.full(len(punkte), np.inf), np.zeros(len(punkte))
    a, b = achse[:-1, :2], achse[1:, :2]
    d = b - a
    l2 = (d * d).sum(1)
    for i in range(0, len(punkte), 4000):
        q = punkte[i:i + 4000, None]
        t = np.clip(((q - a) * d).sum(2) / l2, 0, 1)
        e = np.hypot(*np.moveaxis(q - a - d * t[..., None], 2, 0))
        k = e.argmin(1)
        r = np.arange(len(k))
        ab[i:i + 4000], bei[i:i + 4000] = e[r, k], k + t[r, k]
    return ab, bei


class Kacheln:
    """Alle Flurhöhen westlich von X -1355 in einem Raster, Randpunkte nur einmal."""
    def __init__(self):
        self.h = np.full((901, 501), np.nan)
        self.ecken = []
        for f in (STRECKE / "fuchstal").glob("*.bin"):
            x, z = map(int, f.stem.split("_"))
            self.ecken.append((x, z))
            i, j = (x + 5355) // 8, (z - 1780) // 8
            self.h[j:j + 51, i:i + 51] = np.fromfile(f, "<f4", 2601).reshape(51, 51)


def dreieck(h, u, v):
    i = np.clip(np.floor(u).astype(int), 0, h.shape[1] - 2)
    j = np.clip(np.floor(v).astype(int), 0, h.shape[0] - 2)
    u, v = u - i, v - j
    return np.where(u + v <= 1, h[j, i] * (1 - u - v) + h[j, i + 1] * u + h[j + 1, i] * v,
                    h[j + 1, i + 1] * (u + v - 1) + h[j + 1, i] * (1 - u) + h[j, i + 1] * (1 - v))


def grund(streifen, west, p):
    ost = dreieck(streifen, (p[:, 0] + 1355) / 10, (p[:, 1] - 2180) / 8)
    return np.where(p[:, 0] >= -1355, ost, dreieck(west, (p[:, 0] + 5355) / 8, (p[:, 1] - 1780) / 8))


def strasse(streifen, gleis):
    """Gibt das Streifengelände mit Fahrbahnbett und die Achsen (Punkte, Breite) zurück."""
    kacheln = Kacheln()
    west = kacheln.h.copy()
    streifen = streifen.copy()
    roh_o, roh_w = streifen.copy(), west.copy()

    def zum_gleis(p):
        x, y = np.interp(p[:, 1], gleis[:, 2], gleis[:, 0]), np.interp(p[:, 1], gleis[:, 2], gleis[:, 1])
        ab, _ = naechste(p, gleis[:, [0, 2]])
        return ab, y, p[:, 0] - x

    zuege = []
    for name, r in quelle():
        halb, sigma, lang, spuren, frei = ZUEGE[name]
        p = np.array(r, float)
        if name in STADTKANTE:
            k = int(np.argmax(p[:, 1] > 2180))
            t = (2180 - p[k - 1, 1]) / (p[k, 1] - p[k - 1, 1])
            p = np.r_[[p[k - 1] + (p[k] - p[k - 1]) * t], p[k:]]
        if p[-1, 1] > SUED:
            k = int(np.argmax(p[:, 1] > SUED))
            t = (SUED - p[k - 1, 1]) / (p[k, 1] - p[k - 1, 1])
            p = np.r_[p[:k], [p[k - 1] + (p[k] - p[k - 1]) * t]]
        p = glaette(p, sigma)
        breit = np.full(len(p), halb)
        if name == "Schongauer Straße":        # Am Ende einspurige Auffahrt auf die Bundesstraße
            breit = np.interp(p[:, 1], [2668, 2720, 2950, 2975], [3.5, 3.25, 3.25, 2.6])
        if name == "Abfahrt Landsberg":
            s = laenge(p)
            breit = np.interp(s, [0, 80, 110], [2.6, 2.6, 3.25])
        ab, y, dx = zum_gleis(p)
        fehlt = np.where((dx > 0) & (ab < 40), np.clip(breit + 4.5 - ab, 0, None), 0)
        if fehlt.max() > 0:
            n = 25
            voll = np.array([fehlt[max(0, i - n):i + n + 1].max() for i in range(len(p))])
            kern = np.hanning(2 * n + 1)
            schub = np.convolve(np.pad(voll, n, "edge"), kern / kern.sum(), "valid")
            p = p + quer(p) * -schub[:, None]    # Fahrtrichtung Süd, links ist Osten
        zuege.append(dict(name=name, p=p, halb=breit, lang=lang, spuren=spuren, frei=frei))

    # Einmündungen: Punkte im Bereich eines früheren Zuges übernehmen dessen Höhe, 2 cm tiefer.
    for nr, z in enumerate(zuege):
        p, n = z["p"], len(z["p"])
        boden = grund(roh_o, roh_w, p)
        ab, y, _ = zum_gleis(p)
        nah = 1 - weich((ab - 16) / 20)
        zum_kreuz = np.hypot(*(p - UEBERGANG.get(z["name"], (1e6, 1e6))).T)
        nah *= weich((zum_kreuz - 40) / 50)
        ziel = boden + TIEFER + (y - .46 + TIEFER - boden - TIEFER) * nah
        gewicht = 1 + 20 * nah
        for frueher in zuege[:nr]:
            d, s = naechste(p, frueher["p"])
            h = np.interp(s, np.arange(len(frueher["p"])), frueher["y"])
            b = np.interp(s, np.arange(len(frueher["p"])), frueher["halb"])
            drin = d < b + z["halb"] + 1.2
            ziel[drin], gewicht[drin] = h[drin] - .02, 3e4
        if z["name"] == "Schongauer Straße":
            # Bis zur Kuppe gelten die Höhen des Stadtnetzes, dort steht die Straße auf ihrem Damm.
            stadt = np.interp(p[:, 1], *zip(*STADTNETZ))
            a = 1 - weich((p[:, 1] - 2290) / 66)
            ziel, gewicht = ziel + (stadt - ziel) * a, gewicht + 30 * a
        drin = zum_kreuz < 11
        ziel[drin], gewicht[drin] = y[drin] - .015, 3e3
        gewicht[~drin & (zum_kreuz < 60)] = .1
        schiene = y.copy()
        for ort, hoehe in DURCHFAHRT.get(z["name"], []):
            unter = np.hypot(*(p - ort).T) < 9
            ziel[unter], gewicht[unter] = hoehe, 400
            gewicht[~unter & (np.hypot(*(p - ort).T) < 190)] = .02
            ziel[1], gewicht[1] = boden[0] + .03, 3e4      # ohne Knick aus der Stadt heraus
        # Die B 17 kommt als eigene Fahrbahn aus der Stadt (baue_b17stadt.py) und liegt auch über der Krone des alten Belags.
        saum = .14 if z["name"] == "B 17" else .012
        if z["name"] in STADTKANTE:
            ziel[0], gewicht[0] = boden[0] + saum - .012, 1e6
            if z["name"] == "B 17":
                ziel[1] += .13
        D = np.diff(np.eye(n), 2, axis=0)
        lang = np.full(n - 2, float(z["lang"]))
        if z["name"] == "B 17":                # Der Hang südlich der Stadt liegt in einem langen Einschnitt.
            lang = np.interp(p[1:-1, 1], [2480, 2640], [95, z["lang"]])
        y = np.linalg.solve(np.diag(gewicht) + D.T @ ((lang / JE)[:, None] ** 4 * D), gewicht * ziel)
        z["y"] = y
        s = laenge(p)
        e = np.ones(n)
        if z["frei"][0]:
            e = np.minimum(e, weich(s / 24))
        if z["frei"][1]:
            e = np.minimum(e, weich((s[-1] - s) / 24))
        z["quer"] = quer(p)
        seiten = [p + z["quer"] * (v * z["halb"])[:, None] for v in (-1, 1)]
        # Nördlich von Z 2180 gibt es hier keine Kachel: schräge Querschnitte an der Stadtkante begrenzen.
        kante = np.stack([grund(roh_o, roh_w, np.c_[q[:, 0], np.maximum(q[:, 1], 2180)]) for q in seiten], 1)
        # An freien Enden geht die Fahrbahn in das vorhandene Gelände über.
        z["t"], z["yr"] = e, kante * (1 - e)[:, None] + y[:, None] * e[:, None] + saum * (1 - e)[:, None]
        # Am Bahnübergang folgt auch der Querschnitt dem Gleis.
        z["yr"] += np.stack([zum_gleis(q)[1] - schiene for q in seiten], 1) * (1 - weich((zum_kreuz - 11) / 25))[:, None]
        z["ernst"] = e > .3
        if z["name"] in STADTKANTE:     # Quergefälle der Stadtkante läuft auf 40 m aus.
            hier = kante[0].mean() if z["name"] == "B 17" else y[0]
            z["yr"] += (kante[0] - hier) * (1 - weich((p[:, 1] - 2180) / 40))[:, None]
            z["ernst"][:1 if z["name"] == "B 17" else 2] = False

    # Gelände: im Bereich der Straßen flach auf Fahrbahnhöhe minus TIEFER.
    def bette(raster, x, z, gesperrt):
        X, Z = np.meshgrid(x, z)
        alle = np.stack([X.ravel(), Z.ravel()], 1)
        h = raster.ravel().copy()
        nahe = np.zeros(len(alle), bool)
        for zug in zuege:
            lo, hi = zug["p"].min(0) - 75, zug["p"].max(0) + 75
            kasten = np.flatnonzero(((alle > lo) & (alle < hi)).all(1) & np.isfinite(h) & ~nahe)
            grob, _ = naechste(alle[kasten], zug["p"][::4])
            nahe[kasten[grob < 75]] = True
        nr = np.flatnonzero(nahe & ~gesperrt.ravel())
        p = alle[nr]
        summe, gewicht, anteil = np.zeros(len(p)), np.zeros(len(p)), np.zeros(len(p))
        for zug in zuege:
            d, s = naechste(p, zug["p"])
            k = np.arange(len(zug["p"]))
            hoch, halb, t = (np.interp(s, k, zug[f]) for f in ("y", "halb", "t"))
            hang = np.clip(abs(h[nr] - hoch) * 4.5, 8, 55)
            # An der Waldwegbrücke steile Böschungen, sonst endeten die Brückenköpfe in der Luft.
            flach = np.full(len(p), 12.5)
            for ort, _ in DURCHFAHRT.get(zug["name"], []):
                v = p - ort
                eng = (1 - weich((abs(v @ (.118, .993)) - 7) / 26)) * (np.hypot(*v.T) < 90)
                flach, hang = flach + (1.8 - flach) * eng, hang + (9 - hang) * eng
            g = 1 / (np.clip(d - halb, 0, None) + 1) ** 3
            summe += g * (hoch - TIEFER)
            gewicht += g
            anteil = np.maximum(anteil, t * (1 - weich((d - halb - flach) / hang)))
        ab, y, _ = zum_gleis(p)
        g = np.where((p[:, 1] < 5700) & (ab < 40), 1 / (np.clip(ab - 2.2, 0, None) + 1) ** 3, 0)
        summe += g * (y - .46)
        gewicht += g
        h[nr] += (summe / gewicht - h[nr]) * anteil
        return h.reshape(raster.shape)

    sx, sz = -1355 + 10. * np.arange(87), 2180 + 8. * np.arange(705)
    kx, kz = -5355 + 8. * np.arange(501), 1780 + 8. * np.arange(901)
    fest = np.zeros(streifen.shape, bool)
    fest[0] = True
    streifen = bette(streifen, sx, sz, fest)
    fest = np.zeros(west.shape, bool)
    fest[:51] = True
    west = bette(west, kx, kz, fest)
    reihen = slice(51, 51 + 704)               # Z 2188 bis 7812 auf der gemeinsamen Kante X -1355
    print("Kante X -1355: Abweichung vor dem Angleichen %.3f m" % np.nanmax(abs(west[reihen, 500] - streifen[1:, 0])))
    streifen[1:, 0] = west[reihen, 500]

    # Prüfpunkte quer über jede Fahrbahn. Wo das Gelände noch durchstößt, die Ecken absenken.
    probe, soll = [], []
    for z in zuege:
        for v in np.linspace(-1, 1, 7):
            probe.append(z["p"] + z["quer"] * (v * z["halb"])[:, None])
            hoehe = z["yr"][:, 0] * (1 - v) / 2 + z["yr"][:, 1] * (1 + v) / 2
            soll.append(hoehe - .05)
    ernst = [np.tile(z["ernst"], 7) for z in zuege]
    # Steile Böschungen an der Waldwegbrücke: Dort dichter nachsehen, sonst bleiben Grate zwischen den Punkten.
    for z in zuege:
        for ort, _ in DURCHFAHRT.get(z["name"], []):
            n = np.arange(len(z["p"]))
            f = np.arange(0, n[-1], .25)
            fein = np.stack([np.interp(f, n, z["p"][:, k]) for k in (0, 1)], 1)
            f = f[np.hypot(*(fein - ort).T) < 70]
            lies = lambda a: np.stack([np.interp(f, n, a[:, k]) for k in (0, 1)], 1)
            for v in np.linspace(-1, 1, 13):
                probe.append(lies(z["p"]) + lies(z["quer"]) * (v * np.interp(f, n, z["halb"]))[:, None])
                soll.append(lies(z["yr"]) @ np.array([1 - v, 1 + v]) / 2 - .05)
                ernst.append(np.ones(len(f), bool))
    probe, soll, ernst = np.concatenate(probe), np.concatenate(soll), np.concatenate(ernst)
    for runde in range(60):
        zuviel = grund(streifen, west, probe) - soll
        k = np.flatnonzero((zuviel > .001) & ernst)
        if not len(k):
            break
        for raster, x0, z0, je, wahl in ((streifen, -1355, 2180, 10, probe[k, 0] >= -1355), (west, -5355, 1780, 8, probe[k, 0] < -1355)):
            q, ab = probe[k][wahl], zuviel[k][wahl]
            i, j = np.floor((q[:, 0] - x0) / je).astype(int), np.floor((q[:, 1] - z0) / 8).astype(int)
            minus = np.zeros(raster.shape)
            for a in (0, 1):
                for b in (0, 1):
                    np.maximum.at(minus, (np.minimum(j + a, raster.shape[0] - 1), np.minimum(i + b, raster.shape[1] - 1)), ab)
            raster -= minus
        streifen[0], west[:51] = roh_o[0], roh_w[:51]
        kante = np.minimum(streifen[1:, 0], west[reihen, 500])
        streifen[1:, 0] = west[reihen, 500] = kante
    rest = (grund(streifen, west, probe) - soll)[ernst]
    print("Gelände über der Fahrbahn nach %d Runden: höchstens %.3f m" % (runde, rest.max() - .05))

    streifen, tief = baue_unterfuehrung.erzeuge(streifen, zuege, gleis, naechste, dreieck, laenge)

    # Durchbrochene Randlinien und ausgesetzte Leitpfosten an Einmündungen, nicht über und unter dem Deckel.
    for nr, z in enumerate(zuege):
        z["offen"] = np.zeros((len(z["p"]), 2), bool)
        for v, seite in ((-1, 0), (1, 1)):
            rand = z["p"] + z["quer"] * (v * (z["halb"] - .3))[:, None]
            for andere_nr, andere in enumerate(zuege):
                if andere_nr != nr:
                    d, s = naechste(rand, andere["p"])
                    b = np.interp(s, np.arange(len(andere["p"])), andere["halb"])
                    hoch = np.interp(s, np.arange(len(andere["p"])), andere["y"])
                    z["offen"][:, seite] |= (d < b + .4) & (abs(hoch - z["y"]) < 1.5)
    aus = []
    for z in zuege:
        s = laenge(z["p"])
        nah = z["offen"].any(1)
        voll = np.array([nah[max(0, i - 20):i + 21].any() for i in range(len(nah))])
        art = z["offen"][:, 0] * 1 + z["offen"][:, 1] * 2 + voll * 4 + (z["halb"] < 3) * 8
        if "tunnel" in z:
            # Kein Leitpfosten im Durchlass und 8 m davor, dort steht schon die Wand.
            art = art + (np.convolve(z["tunnel"], np.ones(5), "same") > 0) * 128
        cm = lambda a: np.rint(np.asarray(a) * 100).astype(int).tolist()
        aus.append({"name": z["name"], "p": cm(z["p"].ravel()), "y": cm(z["yr"].ravel()), "h": cm(z["halb"]), "m": art.astype(int).tolist()})
        print("%-22s %6.0f m, Steigung bis %.1f %%" % (z["name"], s[-1], 100 * np.abs(np.gradient(z["y"], s)).max()))
    flur, punkte = {}, 0
    for x, z in sorted(kacheln.ecken):
        i, j = (x + 5355) // 8, (z - 1780) // 8
        neu, alt = west[j:j + 51, i:i + 51].ravel(), roh_w[j:j + 51, i:i + 51].ravel()
        k = np.flatnonzero(abs(neu - alt) > .002)
        if len(k):
            flur["%d_%d" % (x, z)] = [v for a in k for v in (int(a), int(round(neu[a] * 1000)))]
            punkte += len(k)
    # Schutzplanken im Einschnitt und auf dem Deckel: Zug, Seite (0 links, 1 rechts), von, bis.
    planken = []
    for nr, wo in ((0, lambda z: z["y_alt"] - z["y"] > 1.2), (1, lambda z: abs(z["p"][:, 1] - 2741) < 52)):
        for seite in (0, 1) if nr == 0 else (0,):
            k = np.flatnonzero(wo(zuege[nr]) & ~zuege[nr]["offen"][:, seite])
            planken += [[nr, seite, int(g[0]), int(g[-1])] for g in np.split(k, np.flatnonzero(np.diff(k) > 4) + 1) if len(g) > 3]
    mitte = int(np.flatnonzero(zuege[0]["tunnel"]).mean())
    (STRECKE / "b17.json").write_text(json.dumps({"quelle": "Tools/baue_b17.py, Lage: OpenStreetMap-Mitwirkende (ODbL)", "zuege": aus, "flur": flur,
                                                  "planken": planken, "tunnel": [0, mitte]},
                                                 ensure_ascii=False, separators=(",", ":")), encoding="utf8", newline="\n")
    print("Kacheln mit Fahrbahnbett", len(flur), "Punkte", punkte)
    # Auf dem Deckel ist von der B 17 nichts zu sehen, auch nicht in der gemalten Karte.
    achsen = [(z["p"], z["halb"]) for z in zuege[1:]]
    b17, k = zuege[0], np.flatnonzero(zuege[0]["tunnel"])
    return streifen, [(b17["p"][:k[0] + 1], b17["halb"][:k[0] + 1]), (b17["p"][k[-1]:], b17["halb"][k[-1]:])] + achsen, tief


# --- Rundkurs ---------------------------------------------------------------------------------

def stadthoehe(spalten=(-3, -2), reihen=(1, 2, 3, 4), arten=("Road", "Ground")):
    from baue_bahneinschnitt import lese_netz
    d = WURZEL / "Godot/daten"
    tri = []
    for s in json.loads((d / "sektoren.json").read_text("utf8"))["sektoren"]:
        if s["index"][0] in spalten and s["index"][1] in reihen:
            tri += [t for a, t in lese_netz(d / "sektoren", s) if a["a"] in arten and len(t)]
    t = np.concatenate(tri)
    kasten = collections.defaultdict(list)
    lo, hi = np.floor(t[:, :, [0, 2]].min(1) / 20).astype(int), np.floor(t[:, :, [0, 2]].max(1) / 20).astype(int)
    for k in range(len(t)):
        for i in range(lo[k, 0], hi[k, 0] + 1):
            for j in range(lo[k, 1], hi[k, 1] + 1):
                kasten[i, j].append(k)

    def hoehe(x, z, ersatz):
        beste = None
        for k in kasten.get((int(np.floor(x / 20)), int(np.floor(z / 20))), []):
            a, b, c = t[k]
            u, v, w = b - a, c - a, (x - a[0], z - a[2])
            det = u[0] * v[2] - u[2] * v[0]
            if abs(det) < 1e-6:
                continue
            p, q = (w[0] * v[2] - w[1] * v[0]) / det, (w[1] * u[0] - w[0] * u[2]) / det
            if p >= -1e-4 and q >= -1e-4 and p + q <= 1.0001:
                y = a[1] + p * u[1] + q * v[1]
                if abs(y - ersatz) < 1.6 and (beste is None or y > beste):
                    beste = y
        return ersatz if beste is None else beste
    return hoehe


def stadtschleife():
    """Kürzester Umlauf im Stadtnetz: Schongauer Straße nach Norden, um den Block und zurück."""
    n = json.loads((WURZEL / "Godot/daten/netz.json").read_text("utf8"))
    P = np.array(n["p"], float).reshape(-1, 3) / 100
    nb = collections.defaultdict(set)
    for a, b, k in np.array(n["e"]).reshape(-1, 3).tolist():
        nb[a].add((b, k))
    a, b = (int(np.hypot(P[:, 0] - x, P[:, 1] - z).argmin()) for x, z in ((-1045.3, 2195.4), (-1014.2, 2111.1)))
    start = (a, b)
    weg, vor, offen = {start: 0}, {}, [(0, start)]
    while offen:
        d, (a, b) = heapq.heappop(offen)
        if (a, b) == start[::-1]:
            break
        if d > weg[a, b]:
            continue
        for c, k in nb[b]:
            u, v = P[b, :2] - P[a, :2], P[c, :2] - P[b, :2]
            l = np.hypot(*v)
            if c == a or u @ v < -.35 * np.hypot(*u) * l:
                continue
            q = d + l * (1 + (k - 1) * .6) * (4 if abs(P[c, 2] - P[b, 2]) > .09 * l else 1)
            if q < weg.get((b, c), 1e9):
                weg[b, c], vor[b, c] = q, (a, b)
                heapq.heappush(offen, (q, (b, c)))
    r = [start[::-1]]
    while r[-1] != start:
        r.append(vor[r[-1]])
    knoten = [e[1] for e in r[::-1]][:-1]
    return P[knoten], P


def zuege_lesen():
    plan = {z["name"]: z for d in ("b17.json", "nordwest/plan.json", "b17_stadt.json") for z in json.loads((STRECKE / d).read_text("utf8"))["zuege"]}

    def zug(name):
        z = plan[name]
        return np.c_[np.array(z["p"]).reshape(-1, 2) / 100, np.array(z["y"]).reshape(-1, 2).mean(1) / 100, np.array(z["h"]) / 50]

    return zug


def stueck(a, von=None, bis=None):
    i = 0 if von is None else int(np.hypot(*(a[:, :2] - von).T).argmin())
    j = len(a) - 1 if bis is None else int(np.hypot(*(a[:, :2] - bis).T).argmin())
    return a[i:j + 1] if i <= j else a[j:i + 1][::-1]


# Einmündungen enden auf der Achse der Zielstraße. Dort schon vor der eigenen Fahrspur aufhören.
def kappe(a, ziel, spur, vorn):
    d, _ = naechste(a[:, :2], ziel)
    k = np.flatnonzero(d > spur)
    return a[k[0]:] if vorn else a[:k[-1] + 1]


def kurs():
    zug = zuege_lesen()
    b17, stadt, ll, ab, unter, auf = (zug(n) for n in ("B 17", "Schongauer Straße", "LL 18", "Abfahrt Landsberg", "Abfahrt Unterdießen", "Auffahrt Landsberg"))
    stadt_hin = kappe(stadt, b17, 2.2, False)
    unter = kappe(kappe(unter, b17, 2.2, True), ll, 1.7, False)
    auf = kappe(kappe(auf, ll, 1.7, True), b17, 2.2, False)
    ab = kappe(kappe(ab, b17, 2.2, True), stadt[stadt[:, 1] < 2668], 1.8, False)
    # Bereiche: Tempo in m/s, zweispurig, Klasse
    bau = [(stadt_hin, 19.4, 1, 0), (stueck(b17, stadt_hin[-1, :2], unter[0, :2])[2:-2], 26.4, 1, 0), (unter, 13, 0, 2),
           (stueck(ll, unter[-1, :2], auf[0, :2]), 13, 1, 2), (auf, 13, 0, 2),
           (stueck(b17, auf[-1, :2], ab[0, :2])[2:-2], 26.4, 1, 0), (ab, 13, 2, 1), (stueck(stadt, ab[-1, :2], stadt[0, :2]), 19.4, 1, 0)]
    zeilen = []
    for a, v, art, k in bau:
        for i, (x, z, y, b) in enumerate(a):
            zwei = art == 1 or (art == 2 and b > 6)
            if a is stadt_hin and z > 2968:
                zwei = False
            zeilen.append((x, z, y, b, b / 4 if zwei else 0, v, k, 0))
    knoten, P = stadtschleife()
    naht = np.r_[stadt[0, :2], stadt[0, 2] + .12]
    knoten = np.r_[[naht], knoten, [naht]]
    p = glaette(knoten[:, :2], 2.2)
    hoehe = stadthoehe()
    s, sk = laenge(p), laenge(knoten)
    netz_y = np.interp(s * sk[-1] / s[-1], sk, knoten[:, 2]) - .12
    kurse = json.loads((STRECKE / "fahrkurse.json").read_text("utf8"))["kurse"]
    kp = np.concatenate([np.c_[np.array(k["p"], float).reshape(-1, 3)[:, :2] / 100, k["bp"]] for k in kurse])
    treffer = 0
    for (x, z), y in zip(p, netz_y):
        d = np.hypot(kp[:, 0] - x, kp[:, 1] - z)
        b = float(np.clip(kp[d.argmin(), 2] if d.min() < 4 else 6.4, 5.4, 8.5))
        neu = hoehe(x, z, y)
        treffer += neu != y
        zeilen.append((x, z, neu, b, b / 4, 12.5, 0, 1))
    aus, r, d = ausarbeiten(zeilen)
    # Straßenparker auf der Fahrlinie: Bisher endete hier jeder Rundkurs, jetzt ist es eine Fahrspur.
    linie = r[:, :2] + quer(r) * r[:, 4:5]
    parker = json.loads((STRECKE / "strassenparker.json").read_text("utf8"))["geparkt"]
    ort = np.array([(g["x"], g["y"]) for g in parker]) / 100
    ab, _ = naechste(ort, linie)
    frei = [[parker[i]["x"], parker[i]["y"]] for i in np.flatnonzero(ab < 2.3)]
    print("Straßenparker auf der Fahrlinie entfernt:", len(frei))
    stadtteil = r[:, 7] > 0
    vk = json.loads((WURZEL / "Godot/daten/verkehr.json").read_text("utf8"))["kreuzungen"]
    kreuz = [i for i, k in enumerate(vk) if np.hypot(r[stadtteil, 0] - k["x"] / 100, r[stadtteil, 1] - k["y"] / 100).min() < 4]
    print("Stadt: %d von %d Höhen aus dem Netz, Kreuzungen %d" % (treffer, stadtteil.sum(), len(kreuz)))
    # Der Zubringer aus der Stadt wartet auf die Bundesstraße.
    zubringer = int(np.hypot(*(r[:, :2] - stadt_hin[-1, :2]).T)[:len(r) // 2].argmin())
    schreibe("b17_kurs.json", {"frei": frei, **aus, "kreuzungen": kreuz, "zubringer": zubringer})


def nordkurs():
    """Zweiter Rundkurs: Autobahnkreisel, B 17 durch die Stadtkante und die Unterführung bis Unterdießen und zurück."""
    zug = zuege_lesen()
    b17, sued, ll, unter, auf = (zug(n) for n in ("B 17", "B 17 Süd", "LL 18", "Abfahrt Unterdießen", "Auffahrt Landsberg"))
    ein, aus_, ring = (zug(n) for n in ("Einfahrt B 17", "Ausfahrt B 17", "Kreisel"))
    unter = kappe(kappe(unter, b17, 2.2, True), ll, 1.7, False)
    auf = kappe(kappe(auf, ll, 1.7, True), b17, 2.2, False)
    stadt = zug("B 17 Stadt")       # Tools/baue_b17stadt.py
    # Mitte und Halbmesser für die Vorfahrt im Ring.
    m = ring[:-1, :2].mean(0)
    halb = np.hypot(*(ring[:-1, :2] - m).T)
    print("Ring um %s, Halbmesser %.1f bis %.1f m" % (m.round(1), halb.min(), halb.max()))
    i = int(np.hypot(*(ring[:, :2] - ein[-1, :2]).T).argmin()) + 6
    j = int(np.hypot(*(ring[:, :2] - aus_[0, :2]).T).argmin()) - 6
    ring = np.r_[ring[i:-1], ring[:j + 1]]
    bau = [(aus_, 13, 0, 1, 0), (sued[2:], 24, 1, 0, 0), (stadt[1:-1], 24, 1, 0, 1), (stueck(b17, b17[0, :2], unter[0, :2])[:-2], 26.4, 1, 0, 0),
           (unter, 13, 0, 2, 0), (stueck(ll, unter[-1, :2], auf[0, :2]), 13, 1, 2, 0), (auf, 13, 0, 2, 0),
           (stueck(b17, auf[-1, :2], b17[0, :2])[2:], 26.4, 1, 0, 0), (stadt[1:-1][::-1], 24, 1, 0, 1),
           (stueck(sued, sued[-1, :2], ein[0, :2]), 24, 1, 0, 0), (ein, 13, 0, 1, 0), (ring, 19, 1, 1, 0)]
    zeilen = [(x, z, h, b, b / 4 if zwei else 0, v, k, s) for a, v, zwei, k, s in bau for x, z, h, b in a]
    aus, r, _ = ausarbeiten(zeilen)
    mitte = b17[np.hypot(*(b17[:, :2] - zug("Schongauer Straße")[-1, :2]).T).argmin(), :2]
    # In der Stadt galt die B 17 beim Setzen der Parker als Wohnstraße. Auf einer Bundesstraße parkt niemand.
    parker = json.loads((STRECKE / "strassenparker.json").read_text("utf8"))["geparkt"]
    ab, _ = naechste(np.array([(g["x"], g["y"]) for g in parker]) / 100, stadt[:, :2])
    frei = [[g["x"], g["y"]] for g, w in zip(parker, ab) if w < 6]
    print("Parker von der Bundesstraße genommen:", len(frei))
    einfahrt = len(r) // 2 + int(np.hypot(*(r[:, :2] - ein[-1, :2]).T)[len(r) // 2:].argmin())
    # Ebenerdige Kreuzungen mit Kursen der Stadt: Ort, Stelle auf der Hin- und der Rückfahrt.
    queren = []
    for k in json.loads((STRECKE / "fahrkurse.json").read_text("utf8"))["kurse"]:
        q = np.array(k["p"], float).reshape(-1, 3)[:, :2] / 100
        for a, b in zip(q, q[1:]):
            for c, d in zip(stadt[:, :2], stadt[1:, :2]):
                n = (b[0] - a[0]) * (d[1] - c[1]) - (b[1] - a[1]) * (d[0] - c[0])
                if abs(n) < 1e-6 or np.hypot(*(a - c)) > 60:
                    continue
                s = ((c[0] - a[0]) * (d[1] - c[1]) - (c[1] - a[1]) * (d[0] - c[0])) / n
                t = ((c[0] - a[0]) * (b[1] - a[1]) - (c[1] - a[1]) * (b[0] - a[0])) / n
                o = a + (b - a) * s
                if 0 <= s <= 1 and 0 <= t <= 1 and not any(np.hypot(o[0] - e[0], o[1] - e[1]) < 15 for e in queren):
                    w = np.hypot(*(r[:, :2] - o).T)
                    h = len(r) // 2
                    queren.append([round(float(o[0]), 2), round(float(o[1]), 2), int(w[:h].argmin()), h + int(w[h:].argmin())])
    print("Kreuzungen mit Stadtkursen:", queren)
    schreibe("b17_nordkurs.json", {"frei": frei, **aus, "queren": queren, "kreuzungen": [], "einfahrt": einfahrt, "ring": [round(float(w), 2) for w in (*m, halb.mean())], "zubringer": int(np.hypot(*(r[:, :2] - mitte).T)[:len(r) // 2].argmin())})


def schreibe(datei, aus):
    (STRECKE / datei).write_text(json.dumps(aus, separators=(",", ":")), encoding="utf8", newline="\n")


def ausarbeiten(zeilen):
    # Von hier an die gefahrene Linie: Achse plus Spurversatz nach rechts.
    zeilen = np.array(zeilen, float)
    zeilen[:, :2] += quer(zeilen) * zeilen[:, 4:5]
    r = [zeilen[0]]
    for q in zeilen[1:]:                      # doppelte Punkte an den Nahtstellen
        if np.hypot(q[0] - r[-1][0], q[1] - r[-1][1]) > 1.5:
            r.append(q)
    if np.hypot(r[0][0] - r[-1][0], r[0][1] - r[-1][1]) < 1.5:
        r.pop()
    r = np.array(r, float)
    n = len(r)
    # Ecken an den Einmündungen ausrunden.
    for _ in range(6):
        t = np.roll(r[:, :2], -1, 0) - r[:, :2]
        w = np.arctan2(t[:, 1], t[:, 0])
        knick = abs((w - np.roll(w, 1) + np.pi) % (2 * np.pi) - np.pi)
        eng = np.convolve(np.r_[knick[-1:], knick, knick[:1]] > .3, np.ones(3), "valid") > 0
        r[eng, :3] = ((np.roll(r, 1, 0) + r + np.roll(r, -1, 0)) / 3)[eng, :3]
    # Zwischen ein- und zweispurigen Stücken wandert der Versatz langsam, die Linie bleibt gleich.
    f = 9
    r[:, 4] = np.convolve(np.r_[r[-f:, 4], r[:, 4], r[:f, 4]], np.ones(2 * f + 1) / (2 * f + 1), "valid")
    t = np.roll(r[:, :2], -2, 0) - np.roll(r[:, :2], 2, 0)
    t /= np.hypot(*t.T)[:, None]
    r[:, :2] -= np.stack([-t[:, 1], t[:, 0]], 1) * r[:, 4:5]
    d = np.hypot(*(np.roll(r[:, :2], -1, 0) - r[:, :2]).T)
    # Kurven: höchstens 2,6 m/s² quer. Rückwärts mit 2,2 m/s² vorausbremsen.
    w = np.unwrap(np.arctan2(*(np.roll(r[:, :2], -2, 0) - np.roll(r[:, :2], 2, 0)).T))
    kruemmung = abs((np.roll(w, -2) - np.roll(w, 2) + np.pi) % (2 * np.pi) - np.pi) / (4 * np.maximum(d, 1))
    v = np.minimum(r[:, 5], np.sqrt(2.6 / np.maximum(kruemmung, 1e-4)))
    v = np.maximum(v, 4.5)
    for _ in range(2):
        for i in range(n - 1, -1, -1):
            v[i] = min(v[i], np.sqrt(v[(i + 1) % n] ** 2 + 4.4 * d[i]))
    y = r[:, 2].copy()
    stadtteil = r[:, 7] > 0
    glatt = np.convolve(np.r_[y[-2:], y, y[:2]], np.ones(5) / 5, "valid")
    y[stadtteil] = glatt[stadtteil]
    schritt = abs(np.roll(y, -1) - y) / np.maximum(d, 1)
    mitte = np.array([-1748.0, 7571.5])       # LL 18 auf B 17
    dm = np.hypot(*(r[:, :2] - mitte).T)
    sued = int(np.where(r[:, 6] == 0, dm, 1e9)[:n // 2].argmin())
    west = int(np.where(r[:, 6] == 2, dm, 1e9).argmin())
    cm = lambda a: np.rint(np.asarray(a) * 100).astype(int).tolist()
    aus = {"p": cm(np.c_[r[:, :2], y].ravel()), "bp": np.round(r[:, 3], 2).tolist(), "sp": np.round(r[:, 4], 2).tolist(),
           "kp": r[:, 6].astype(int).tolist(), "v": np.round(v, 1).tolist(), "vorfahrt": [sued, west]}
    print("Rundkurs %.1f km, %d Punkte, Punktabstand %.1f bis %.1f m, Steigung bis %.0f %%, größte Stufe bei %s" % (
        d.sum() / 1000, n, d.min(), d.max(), schritt.max() * 100, r[schritt.argmax(), :3].round(1)))
    print("Vorfahrt %s %s, Tempo %.1f bis %.1f" % (sued, west, v.min(), v.max()))
    knick = abs((np.diff(np.unwrap(np.arctan2(*(np.roll(r[:, :2], -1, 0) - r[:, :2]).T)))))
    for i in np.argsort(-knick)[:4]:
        print("  Knick %.0f° bei %s" % (np.degrees(knick[i]), r[i + 1, :2].round(1)))
    return aus, r, d


if __name__ == "__main__":
    kurs()
    nordkurs()
