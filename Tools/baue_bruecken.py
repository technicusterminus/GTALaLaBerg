"""Schreibt Godot/strecke/bruecken.json: Bruecken und Stege, die im Sektorexport fehlen.

    python Tools/baue_bruecken.py            # rund drei Minuten

Der Konverter schnitt unter allen Bruecken aus lechbruecken.py den Asphalt aus, legte aber nur
im ersten Sektor neue Decks. Dieses Werkzeug laesst ihn in einen Probeordner laufen, schreibt
die entfernten Strassendreiecke mit und liefert sie zusammen mit den Brueckenprofilen und den
Ecken der flachen LoD2-Kloetze als versionierte Ergaenzung. Die Sektordaten und die vorgebackenen
Bodenpakete behalten damit ihre Nummern; das Spiel liest den Plan in brueckenplan.gd.
"""

import json
import pickle
import sys
import tempfile
from pathlib import Path

import numpy as np

import konvertiere_sektoren as konverter
import lechbruecken
from lechbruecken import BRUECKEN, Lechbruecke, kleine_bruecken

WURZEL = Path(__file__).resolve().parent.parent
DATEN = WURZEL / "Godot" / "daten"
ZIEL = WURZEL / "Godot" / "strecke" / "bruecken.json"
IM_EXPORT = (-1, -1)          # diesen Sektor hat der Konverter selbst mit Decks versorgt
SEKTOREN = {"S_N1_N2", "S_P0_N1", "S_N2_N2", "S_N1_P0", "S_P0_N2"}
BELAG = {"Road": "Road_111", "Gehweg": "Gehweg_332", "Sidewalk": "Sidewalk_222"}
# Belagbreite links und rechts der Achse, an den durchlaufenden Strassen gemessen.
STRASSEN = {"MuehlbachbrueckeSandauerTor": (4.70, 4.25), "AdolphKolpingStrasse": (3.75, 3.65),
            "BahnbrueckeAugsburgerStrasse": (9.65, 4.15), "Wildparkweg": None}
# Sandauer Bruecke: Fahrlinie, Zufahrten und LoD2-Umriss liegen auf derselben Achse. Das Deck
# loest sich hinter der Einmuendung am Westufer von der Strasse und trifft sie am Osthang wieder.
SANDAUER = ((-74.2, -603.4), (-27.5, -547.9))
SANDAUER_VON, SANDAUER_BIS = -5.0, 71.0
FAHRBAHN, RAND = 3.30, 5.20
GEHWEG = 0.11
# Offene Fugen im Bestand an den Enden von Muehlbach- und Kolpingbruecke, bis einen Viertelmeter breit.
FUGEN = [("S_P0_N1", "Gehweg_332", [(26.84, 5.46, -488.05), (28.22, 5.56, -489.19), (28.39, 5.60, -488.98), (26.94, 5.48, -487.91)]),
         ("S_P0_N2", "Road_111", [(15.40, 2.97, -500.0), (16.25, 2.98, -500.85), (16.44, 3.01, -500.65), (15.65, 2.99, -500.0)]),
         ("S_N1_P0", "Gehweg_332", [(-134.46, 3.66, 18.50), (-134.88, 3.53, 19.63), (-132.90, 3.66, 19.32), (-133.60, 3.62, 19.02)])]
# Am Pater-Rupert-Mayer-Steg quert die Fuchstalbahn im Spiel auf eigenem Damm (bahndamm.gd,
# DURCHGANG). Ein Steg stiesse ans Gleis, deshalb fuehrt der Weg darunter durch (unterfuehrung).
OHNE = {"PaterRupertMayerSteg", "PaterRupertMayerRampe", "PaterRupertMayerLandung", "PaterRupertMayerRuecklauf"}


def raster(werte):
    return [round(float(w), 3) for w in np.asarray(werte).reshape(-1)]


class Boden:
    """Oberste Flaeche der gewaehlten Arten an einem Punkt."""

    def __init__(self, dreiecke, arten):
        self.t = np.concatenate(dreiecke).astype(float)
        self.arten = np.asarray(arten)
        self.lo, self.hi = self.t.min(axis=1), self.t.max(axis=1)

    def hoehe(self, ort, arten=("Road", "Gehweg", "Sidewalk")):
        x, z = ort
        beste = None
        for j in np.flatnonzero((self.lo[:, 0] <= x) & (self.hi[:, 0] >= x)
                                & (self.lo[:, 2] <= z) & (self.hi[:, 2] >= z)):
            if self.arten[j] not in arten:
                continue
            a, b, c = self.t[j]
            m = np.array([[b[0] - a[0], c[0] - a[0]], [b[2] - a[2], c[2] - a[2]]])
            if abs(np.linalg.det(m)) < 1e-9:
                continue
            u = np.linalg.solve(m, [x - a[0], z - a[2]])
            if u.min() < -1e-6 or u.sum() > 1 + 1e-6:
                continue
            y = float(a[1] + u[0] * (b[1] - a[1]) + u[1] * (c[1] - a[1]))
            beste = y if beste is None else max(beste, y)
        return beste


def konverterlauf():
    """(entfernte Strassendreiecke, alle Brueckenprofile). Nichts davon beruehrt Godot/daten."""
    entfernt, profile = [], []
    schneiden, ufer, kleine = Lechbruecke.entferne_flaechen, konverter.plane_ufer, kleine_bruecken

    def mitschreiben(self, pos, idx):
        rest = schneiden(self, pos, idx)
        if len(rest) != len(idx):
            rahmen = sys._getframe(1).f_locals
            bleibt = {tuple(t) for t in rest.reshape(-1, 3)}
            weg = np.array([t for t in idx.reshape(-1, 3) if tuple(t) not in bleibt])
            entfernt.append((rahmen["eintrag"]["id"], rahmen["abschnittsart"], self.name, pos[weg].copy()))
        return rest

    def nur_betroffene(manifest, *rest):
        punkte = ufer(manifest, *rest)
        manifest["sectors"] = [s for s in manifest["sectors"] if s["id"] in SEKTOREN]
        return punkte

    def merken(hoehe):
        profile.extend(kleine(hoehe))
        return list(profile)

    with tempfile.TemporaryDirectory() as ordner:
        (Path(ordner) / "strecke").mkdir()
        konverter.ZIEL = Path(ordner) / "daten"
        konverter.ZIEL.mkdir()
        Lechbruecke.entferne_flaechen = mitschreiben
        konverter.plane_ufer = nur_betroffene
        konverter.kleine_bruecken = merken
        konverter.baue_lod2 = lambda *_: {}
        konverter.heckenplan = lambda *_, **__: {}
        konverter.main()
    return entfernt, [*BRUECKEN, *profile]


def lese_bestand(verzeichnis, sektoren):
    """Vorhandene Dreiecke der betroffenen Sektoren: (Sektor, Abschnitt, Art, Dreiecke)."""
    for e in verzeichnis:
        if e["id"] not in sektoren:
            continue
        with (DATEN / "sektoren" / f"{e['id']}.msh").open("rb") as f:
            for m in e["abschnitte"]:
                p = np.fromfile(f, "<f4", m["v"] * 3).reshape(-1, 3)
                i = np.fromfile(f, "<i4", m["i"]).reshape(-1, 3)
                if m.get("uv"):
                    f.seek(m["v"] * 8, 1)
                yield e["id"], m["n"], m["a"], p, i


def profil(name, bauart, xz, y, links, rechts, pfeiler=(), kanten=None, luecken=(), **mehr):
    s = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(xz, axis=0), axis=1))]
    r = np.gradient(xz, s, axis=0)
    quer = r[:, [1, 0]] * [-1, 1] / np.linalg.norm(r, axis=1)[:, None]
    spalten = [xz[:, 0], y, xz[:, 1], quer[:, 0], quer[:, 1], links, rechts, s]
    if kanten is not None:
        spalten += [kanten[0], kanten[1]]
    return {"name": name, "bauart": bauart, "laenge": round(float(s[-1]), 4), "pfeiler": list(pfeiler),
            "luecken": [list(l) for l in luecken], **mehr,
            "stationen": np.round(np.column_stack(np.broadcast_arrays(*spalten)), 4).tolist()}


def verfeinert(b, schritt=1.0):
    """Stationen einer Konverterbruecke dichter setzen, damit Gelaenderluecken genau sitzen."""
    s = np.unique(np.r_[np.linspace(0, b.laenge, max(2, int(np.ceil(b.laenge / schritt)) + 1)), b.s])
    s = s[np.r_[True, np.diff(s) > 0.05]]
    xz = np.column_stack([np.interp(s, b.s, b.xz[:, i]) for i in (0, 1)])
    return s, xz, np.interp(s, b.s, b.y)


def gelaenderluecken(b, andere):
    """Wo das Gelaender quer ueber das Deck einer Nachbarbruecke stuende, bleibt es offen."""
    s, xz, y = verfeinert(b, 0.25)
    quer = np.column_stack([np.interp(s, b.s, b.quer[:, i]) for i in (0, 1)])
    luecken = []
    for seite in (-1, 1):
        offen = np.zeros(len(s), bool)
        for a in andere:
            t, q, innen = a._projektion(xz + quer * seite * (b.seite - 0.1))
            offen |= innen & (abs(q) < a.seite - 0.05) & (abs(np.interp(t, a.s, a.y) - y) < 0.6)
        i = 0
        while i < len(s):
            if offen[i]:
                j = i
                while j + 1 < len(s) and offen[j + 1]:
                    j += 1
                luecken.append((seite, round(float(s[i]) - 0.15, 2), round(float(s[j]) + 0.15, 2)))
                i = j
            i += 1
    return luecken


def kloetze(bestand, b):
    """Ecken der LoD2-Koerper, die als Platte ueber oder dicht unter der Strasse liegen."""
    teile = [(a, p[i]) for _, n, a, p, i in bestand if n in ("LoD2_Flachdach", "LoD2_WandBeton", "LoD2_Sockel")
             and len(i)]
    grund = set()
    for a, t in teile:
        if a != "Flachdach":
            continue
        s, q, innen = b._projektion(t.mean(axis=1)[:, [0, 2]])
        y = np.interp(s, b.s, b.y)
        nah = (abs(q) < b.seite) & (t[:, :, 1].mean(axis=1) < y + 1.5) & (t[:, :, 1].mean(axis=1) > y - 3.5)
        naehe = np.linalg.norm(t.mean(axis=1)[:, [0, 2]] - b.xz.mean(axis=0), axis=1) < b.laenge / 2 + 6
        grund |= {(round(float(e[0]), 2), round(float(e[2]), 2)) for d in t[nah & naehe] for e in d}
    ecken, anzahl = set(), {}
    for a, t in teile:
        for d in t:
            if all((round(float(e[0]), 2), round(float(e[2]), 2)) in grund for e in d):
                ecken |= {tuple(np.round(e.astype(float), 2)) for e in d}
                anzahl[a] = anzahl.get(a, 0) + 1
    return ecken, anzahl


def streifen(punkte, art):
    """Belagband aus zwei Laengsreihen (n, 2, 3)."""
    i = np.arange(len(punkte) - 1)[:, None] * 2
    return {"a": art, "p": raster(punkte), "i": (i + [0, 2, 3, 0, 3, 1]).reshape(-1).tolist()}


def sandauer(boden, alles):
    a, b = map(np.asarray, SANDAUER)
    r = (b - a) / np.linalg.norm(b - a)
    n = np.array([-r[1], r[0]])
    s = np.arange(SANDAUER_VON, SANDAUER_BIS + 0.01, 1.0)
    xz = a + s[:, None] * r
    # Laengsschnitt als glatte Kurve (Hermite, monotone Steigungen) durch wenige Hoehen.
    def strasse(t, q=0.0):
        return boden.hoehe(a + t * r + q * n)
    ks = np.array([SANDAUER_VON, -2.0, 2.0, 10.0, 18.0, 28.0, 40.0, 54.0, 64.0, SANDAUER_BIS])
    ky = np.array([strasse(SANDAUER_VON) + 0.012, 1.88, 2.07, 2.76, 3.33, 3.76, 3.93, 3.93, 3.93,
                   strasse(SANDAUER_BIS) + 0.012])
    km = np.gradient(ky, ks)
    km[0], km[-1] = -0.01, 0.09
    i = np.clip(np.searchsorted(ks, s, "right") - 1, 0, len(ks) - 2)
    h = ks[i + 1] - ks[i]
    t = (s - ks[i]) / h
    y = ((2 * t**3 - 3 * t**2 + 1) * ky[i] + (t**3 - 2 * t**2 + t) * h * km[i]
         + (3 * t**2 - 2 * t**3) * ky[i + 1] + (t**3 - t**2) * h * km[i + 1])
    # An beiden Enden die Querneigung der Strasse aufnehmen und auf dem Deck auslaufen lassen.
    def neigung(t0):
        hoehen = [(q, strasse(t0, q)) for q in (-2.8, -1.4, 0.0, 1.4, 2.8)]
        hoehen = [(q, v) for q, v in hoehen if v is not None]
        return np.polyfit(*zip(*hoehen), 1)[0]
    glatt = lambda v: np.clip(v, 0, 1) ** 2 * (3 - 2 * np.clip(v, 0, 1))
    quer = (neigung(SANDAUER_VON) * glatt(1 - (s - SANDAUER_VON) / 5)
            + neigung(SANDAUER_BIS) * glatt(1 - (SANDAUER_BIS - s) / 9))

    def reihe(q, dy=0.0):
        p = xz + q * n
        return np.column_stack((p[:, 0], y + quer * q + dy, p[:, 1]))

    def band(q0, q1, dy0, dy1, art):
        return streifen(np.stack((reihe(q0, dy0), reihe(q1, dy1)), axis=1), art)

    # Der Gehweg senkt sich an den Enden auf den Bestand ab.
    deck = [band(-FAHRBAHN, FAHRBAHN, 0, 0, "Road")]
    for v in (-1, 1):
        innen, aussen = sorted((v * FAHRBAHN, v * RAND))
        deck.append(band(innen, aussen, GEHWEG, GEHWEG, "Gehweg"))
        p, o = reihe(v * FAHRBAHN, -0.02), reihe(v * FAHRBAHN, GEHWEG)
        deck.append(streifen(np.stack((p, o) if v > 0 else (o, p), axis=1), "Bordstein"))
    # Fluegelwaende bis unter das Gelaende, wo das Deck auf dem Ufer steht.
    ufer = [np.flatnonzero(s <= 14.0), np.flatnonzero(s >= 53.0)]
    for v in (-1, 1):
        for j in ufer:
            o = reihe(v * RAND, GEHWEG)[j]
            u = o.copy()
            for k, punkt in enumerate(u):
                g = alles.hoehe(punkt[[0, 2]], ("Ground", "Road", "Gehweg"))
                u[k, 1] = min((g if g is not None else 1.0) - 0.45, punkt[1] - 0.3)
            deck.append(streifen(np.stack((o, u) if v > 0 else (u, o), axis=1), "Sockel"))
    # Querwaende am Ende des Uferstuecks, sonst saehe man vom Fluss in den hohlen Damm.
    for j in (ufer[0][-1], ufer[1][0]):
        o = np.array([reihe(-RAND, 0.0)[j], reihe(RAND, 0.0)[j]])
        u = o - [0, 3.4, 0]
        deck.append(streifen(np.stack((o, u), axis=1), "Sockel"))
        deck.append(streifen(np.stack((u, o), axis=1), "Sockel"))
    # Der Uferweg endet an der Boeschung: beidseits fuehren Stufen auf den Gehweg.
    treppen = []
    for v in (-1, 1):
        oben = float(np.interp(9.6, s, y)) + GEHWEG
        kante = a + 9.6 * r + v * RAND * n
        unten = alles.hoehe(kante + v * 3.4 * n, ("Ground", "Road", "Gehweg"))
        treppen.append({"x": round(float(kante[0]), 3), "z": round(float(kante[1]), 3), "oben": round(oben, 3),
                        "unten": round(float(unten), 3), "dx": round(float(v * n[0]), 5),
                        "dz": round(float(v * n[1]), 5), "breite": 2.0})
    # Der Radweg vom Suedwestufer muendet auf dem ersten Stueck: eine flache Rampe statt Kante.
    j = np.flatnonzero(s <= 1.0)
    innen = reihe(RAND - 0.02, GEHWEG)[j]
    aussen = innen + np.array([n[0], 0, n[1]]) * 2.4
    for punkt in aussen:
        g = alles.hoehe(punkt[[0, 2]], ("Ground", "Road", "Gehweg"))
        punkt[1] = (g if g is not None else punkt[1]) + 0.01
    deck.append(streifen(np.stack((innen, aussen), axis=1), "Gehweg"))
    versatz = SANDAUER_VON
    luecken = [(-1, -1.0, 6.0), (1, -1.0, 6.0), (-1, 8.6 - versatz, 10.6 - versatz),
               (1, 8.6 - versatz, 10.6 - versatz), (-1, 74.0, 80.0), (1, 74.0, 80.0)]
    kanten = (-quer * RAND, quer * RAND)
    p = profil("SandauerBruecke", "verbund", xz, y, np.full(len(s), RAND), np.full(len(s), RAND),
               (0.42, 0.66), kanten, luecken, fahrbahn=2.95, deck=deck, treppen=treppen)
    achse = np.column_stack((xz[:, 0], y, xz[:, 1]))
    return p, achse, (a, r, n)


def anschluss(boden, xz, y, seite):
    """Kurze Schwellen, wo der Weg vor dem Steg aufhoert. Ohne sie bliebe eine offene Fuge."""
    teile = []
    for ende, davor in ((0, 1), (-1, -2)):
        aus = xz[ende] - xz[davor]
        aus = aus / np.hypot(*aus)
        quer = np.array([-aus[1], aus[0]])
        if boden.hoehe(xz[ende] + aus * 0.08) is not None:
            continue
        for weite in np.arange(0.15, 1.3, 0.1):
            h = boden.hoehe(xz[ende] + aus * weite)
            if h is not None:
                break
        if h is None or abs(h - y[ende]) > 0.3:
            continue
        weit = xz[ende] + aus * (weite + 0.12)
        reihen = [(xz[ende], y[ende]), (weit, h + 0.01)]
        p = [[o[0] + quer[0] * v, hoch, o[1] + quer[1] * v] for o, hoch in reihen for v in (-seite, seite)]
        teile.append({"a": "Stegdeck", "p": raster(np.array(p)), "i": [0, 2, 1, 1, 2, 3]})
        print("   Schwelle", xz[ende].round(1), "Fuge", round(float(weite), 2), "m")
    return teile


def quersteine(steine, boden, bruecken):
    """Bordsteine im Umkreis der Strassenbruecken, die beiderseits Asphalt neben sich haben."""
    quer = []
    for nr, stein in enumerate(steine):
        mitte = stein.mean(axis=0)
        if not any(np.hypot(*(b.xz - mitte[[0, 2]]).T).min() < 12.0 for b in bruecken):
            continue
        ecken = stein[:, [0, 2]]
        d = ecken - ecken.mean(axis=0)
        laengs = np.linalg.svd(d)[2][0]
        n = np.array([-laengs[1], laengs[0]])
        punkte = [mitte[[0, 2]] + laengs * u + n * v for u in (-0.2, 0.2) for v in (-0.45, 0.45)]
        hoehen = [boden.hoehe(q, ("Road",)) for q in punkte]
        gehweg = [boden.hoehe(q, ("Gehweg", "Sidewalk")) for q in punkte]
        if all(h is not None and abs(h - mitte[1]) < 0.35 for h in hoehen) and not any(
                g is not None and g > h for g, h in zip(gehweg, hoehen)):
            quer.append(nr)
    return quer


def fahrbahn(achse, halb, boden):
    # Fuenf Meter Anfahrt mitnehmen: Das Strassennetz faellt dort noch auf die alte Hoehe.
    for ende, davor in ((0, 3), (-1, -4)):
        aus = achse[ende] - achse[davor]
        aus = aus[[0, 2]] / np.hypot(aus[0], aus[2])
        for _ in range(5):
            ort = achse[ende][[0, 2]] + aus * 1.0
            h = boden.hoehe(ort, ("Road",))
            if h is None or abs(h - achse[ende][1]) > 0.25:
                break
            punkt = np.array([[ort[0], h, ort[1]]])
            achse = np.vstack((punkt, achse) if ende == 0 else (achse, punkt))
    lo, hi = achse.min(axis=0), achse.max(axis=0)
    return {"halb": halb, "grenzen": raster([lo[0] - halb, lo[2] - halb, hi[0] + halb, hi[2] + halb]),
            "achse": [raster(p) for p in achse]}


def unterfuehrung():
    """Pater-Rupert-Mayer-Weg unter der Fuchstalbahn: Treppe, Durchgang, Rampe zur Strasse.

    Laengs s ab dem Wegende im Westen, quer v. Das Gleis liegt bei s = 14.87 auf 18.5 m,
    Traegerunterkante 17.7 m. Masse aus Gelaenderaster und Gleisachse.
    """
    a, r = np.array([-425.5, 941.595]), np.array([0.9163, 0.4005])
    r = r / np.linalg.norm(r)
    n = np.array([-r[1], r[0]])

    def ort(s, y, v=0.0):
        x, z = a + r * s + n * v
        return [x, y, z]

    def platten(s0, y0, s1, y1, breite, dicke):
        """Platten von rund 2 m mit 12 mm Fuge, eine 6 cm tiefere Lage schliesst sie von unten."""
        zahl = max(1, round((s1 - s0) / 2.0))
        lage = np.linspace(0.0, 1.0, zahl + 1)
        hoehe = [y0 + (y1 - y0) * w for w in lage]
        ende = [s0 + (s1 - s0) * w for w in lage]
        teile = [raster(ort(ende[k] + (0.012 if k else 0.0), hoehe[k]) + ort(ende[k + 1], hoehe[k + 1]) + [breite, 0.3])
                 for k in range(zahl)]
        return teile + [raster(ort(s0, y0 - 0.06) + ort(s1, y1 - 0.06) + [breite - 0.02, dicke])]

    boden, oben, kante, halb = 15.50, 19.22, 2.2, 2.95
    fuss = kante + 0.30 * int(np.ceil((oben - boden) / 0.17))
    x, _, z = ort(kante, oben)
    # Zwischen den Gehwegstreifen fehlt westlich der Belag (s, Hoehe links, rechts).
    linie = [(-8.4, 20.07, 20.24), (-7, 19.98, 20.12), (-5, 19.77, 19.99), (-3, 19.54, 19.75),
             (-1, 19.31, 19.52), (0.05, 19.20, 19.40)]
    belag = []
    for (s0, l0, r0), (s1, l1, r1) in zip(linie, linie[1:]):
        e = [np.array(ort(*p)) for p in ((s0, l0, -2.7), (s1, l1, -2.7), (s1, r1, 2.7), (s0, r0, 2.7))]
        for t in ([e[0], e[1], e[2]], [e[0], e[2], e[3]]):
            if np.cross(t[1] - t[0], t[2] - t[0])[1] > 0:
                t = t[::-1]
            belag += raster(t)
    # Vor der Rampe klafft zwischen zwei Fahrbahnstuecken ein Keil bis auf die Wiese.
    keil = [np.array(ort(*w)) for w in ((21.70, 15.425, -2.55), (21.70, 15.445, -0.25), (22.2, 15.355, -0.45), (27.15, 14.675, -2.6))]
    for t in ([keil[0], keil[1], keil[2]], [keil[0], keil[2], keil[3]]):
        if np.cross(t[1] - t[0], t[2] - t[0])[1] > 0:
            t = t[::-1]
        belag += raster(t)
    gitter = [raster(ort(s0, y0, v) + ort(s1, y1, v)) for v in (-halb + 0.08, halb - 0.08)
              for s0, y0, s1, y1 in ((0.0, 19.30, kante, oben), (fuss, boden, 12.9, boden), (16.9, 15.56, 18.4, 15.88))]
    return {
        "bruecken": [{"name": "PaterRupertMayerUnterfuehrung", "bauart": "massiv", "laenge": 20.0, "pfeiler": [],
                      "luecken": [], "deck": [], "stationen": [],
                      "treppen": [{"x": round(x, 3), "z": round(z, 3), "oben": oben, "unten": boden,
                                   "dx": round(float(r[0]), 5), "dz": round(float(r[1]), 5), "breite": 2 * halb}],
                      "bloecke": platten(-0.05, 19.35, kante, oben, 2 * halb, 1.7)
                      + platten(fuss - 0.4, boden, 16.6, boden, 2 * halb, 3.1)
                      + platten(13.2, boden - 0.004, 16.6, boden - 0.004, 7.7, 3.1)
                      + platten(16.6, boden, 18.65, 15.98, 2 * halb, 2.6)
                      # Quer ueber den versetzten Gehweg bis zur Fahrbahn, am Ende abgesenkt.
                      + platten(18.65, 15.98, 21.3, 15.56, 2 * halb, 1.5)
                      + platten(21.3, 15.56, 21.9, 15.46, 2 * halb, 1.5),
                      "gitter": gitter,
                      # Laufprobe: Punkte und Durchgangshoehe fuer pruefung/bruecken.gd.
                      "gang": [raster(ort(*p)) for p in ((-6.0, 19.9), (1.0, 19.3), (fuss + 1, boden), (14.87, boden),
                                                         (18.65, 15.98), (23.5, 15.2))]}],
        "belag": {"Road_111": belag}, "huelle": [], "steine": [],
        # Alter Steg samt Gehwegstreifen, dann der Gehweg der Strasse in Wegbreite (er springt hier
        # um 1,4 m) und die Bordkante davor.
        "ausschnitt": [{"arten": arten, "ecken": [round(float(w), 3) for s, v in ecken for w in a + r * s + n * v]}
                       for arten, ecken in (
                           (["Road", "Gehweg", "Bordstein"], ((0.0, -4.2), (18.3, -4.2), (18.3, 4.2), (0.0, 4.2))),
                           (["Gehweg", "Bordstein"], ((18.25, -2.92), (21.8, -2.92), (21.8, 2.92), (18.25, 2.92))),
                           (["Bordstein"], ((21.7, -2.95), (22.7, -2.95), (22.7, 2.95), (21.7, 2.95))))]}


def klotz_b17(plan):
    """Was in der Stadt auf der Fahrbahn der B 17 liegt: Die Bruecke ueber die B 17 bei (-2070, 1386) fuehren die LoD2-Daten als
    Flachdachhaus, das einen Meter hoch auf der Strasse steht. Dazu alle Bordsteine unter der Bundesstrasse aus
    b17_stadt.json: die Kanten der alten Wohnstrasse und die Steine, die an Sektorgrenzen quer lagen. Im Einschnitt unter
    der Erpftinger Strasse kommen Ausschnitte und Boeschungen dazu (baue_b17einschnitt.py)."""
    import baue_b17einschnitt as einschnitt
    from baue_b17 import naechste
    from baue_bahneinschnitt import lese_netz
    stadt = json.loads((WURZEL / "Godot/strecke/b17_stadt.json").read_text("utf8"))
    zug = stadt["zuege"][0]
    achse, breit = np.array(zug["p"]).reshape(-1, 2) / 100, zug["h"][0] / 100 + 1.1
    hang = einschnitt.Hang(zug, stadt["einschnitt"])
    grund = einschnitt.Flaeche(("Ground",))
    sektoren = [s for s in json.loads((DATEN / "sektoren.json").read_text("utf8"))["sektoren"] if s["id"] in einschnitt.SEKTOREN]
    boden, plan["fuesse"] = einschnitt.sektorplan(hang, grund, [b for s in sektoren for b in s["baeume"]], [w for s in sektoren for w in s["wiese"]])
    strasse = einschnitt.Flaeche(("Road",))
    for sektor, teile in einschnitt.flicken(strasse, einschnitt.radweg(strasse)[:, :2], hang).items():
        boden[sektor]["belag"].setdefault("Road_111", []).extend(teile["belag"])
        boden[sektor]["ausschnitt"] += teile["ausschnitt"]
    achsen = [np.array(z["p"]).reshape(-1, 2) / 100 for z in stadt["zuege"][1:]]
    plan["hangbuesche"], plan["hangbaeume"] = einschnitt.bewuchs(hang, achsen)
    for s in sektoren:
        ecken, steine = set(), []
        for a, t in lese_netz(DATEN / "sektoren", s):
            if not len(t):
                continue
            if a["n"] in ("LoD2_Flachdach", "LoD2_WandBeton", "LoD2_Sockel") and s["id"] == "S_N5_P2":
                drin = ((t[:, :, 0] > -2093) & (t[:, :, 0] < -2047) & (t[:, :, 2] > 1370) & (t[:, :, 2] < 1401)).all(1)
                ecken |= {tuple(np.round(e.astype(float), 2)) for d in t[drin] for e in d}
            elif a["n"] == "Bordstein_0":
                punkte = t.reshape(-1, 3)[:, [0, 2]]
                d, lage = naechste(punkte, achse)
                i = np.clip(np.rint(lage).astype(int), 0, len(achse) - 1)
                v = ((punkte - achse[i]) * hang.q[i]).sum(1) > 0
                drin = (i >= hang.a) & (i <= hang.b)
                weit = np.where(drin, hang.weite[np.clip(i - hang.a, 0, hang.b - hang.a), v.astype(int)], breit)
                steine = np.flatnonzero((d < weit).reshape(-1, 12).any(1)).tolist()         # vier Dreiecke je Stein
        plan["sektoren"][s["id"]] = {"bruecken": [], "belag": boden[s["id"]]["belag"], "huelle": raster(sorted(ecken)), "steine": steine}
        if boden[s["id"]]["ausschnitt"]:
            plan["sektoren"][s["id"]]["ausschnitt"] = boden[s["id"]]["ausschnitt"]
        print("B 17,", s["id"], "Ecken", len(ecken), "Steine", len(steine), "Ausschnitte", len(boden[s["id"]]["ausschnitt"]),
              "Bodendreiecke", {n: len(w) // 9 for n, w in boden[s["id"]]["belag"].items()})
    print("Füße versetzt", len(plan["fuesse"]), "Büsche", len(plan["hangbuesche"]), "Bäume", len(plan["hangbaeume"]))


def main():
    if "--nur-b17" in sys.argv:          # schreibt nur diesen Koerper neu, ohne den langen Konverterlauf
        plan = json.loads(ZIEL.read_text("utf8"))
        klotz_b17(plan)
        ZIEL.write_text(json.dumps(plan, separators=(",", ":"), default=float) + "\n", encoding="utf-8", newline="\n")
        return
    ablage = Path(sys.argv[1]) if len(sys.argv) > 1 else None   # Zwischenstand, spart den Konverterlauf
    if ablage and ablage.exists():
        entfernt, bruecken = pickle.loads(ablage.read_bytes())
    else:
        entfernt, bruecken = konverterlauf()
        if ablage:
            ablage.write_bytes(pickle.dumps((entfernt, bruecken)))
    verzeichnis = json.loads((DATEN / "sektoren.json").read_text())["sektoren"]
    bestand = list(lese_bestand(verzeichnis, SEKTOREN))
    dreiecke = [p[i] for *_, p, i in bestand if len(i)] + [t for *_, t in entfernt]
    arten = [a for *_, a, _, i in bestand for _ in range(len(i))] + [a for _, a, _, t in entfernt for _ in t]
    boden = Boden(dreiecke, arten)
    fehlend = [b for b in bruecken if b.sektor(500.0) != IM_EXPORT and b.name not in OHNE]
    # Nur was im Export wirklich noch da ist, ohne die herausgeschnittenen Flaechen.
    da = [t for t in lese_bestand(verzeichnis, {f"S_{'NP'[i >= 0]}{abs(i)}_{'NP'[j >= 0]}{abs(j)}"
                                               for i, j in (map(int, b.sektor(500.0)) for b in fehlend)}) if len(t[4]) and t[1].startswith(("Road", "Gehweg", "Sidewalk"))]
    rest = Boden([p[i] for *_, p, i in da], [t[2] for t in da for _ in range(len(t[4]))])
    plan = {"fahrbahnen": [], "sektoren": {}}

    def sektor(kennung):
        return plan["sektoren"].setdefault(kennung, {"bruecken": [], "belag": {}, "huelle": [], "steine": []})

    kennung = {tuple(e["index"]): e["id"] for e in verzeichnis}
    achsen = None
    for b in fehlend:
        ort = sektor(kennung[tuple(int(v) for v in b.sektor(500.0))])
        if b.name == "SandauerBruecke":
            p, achse, achsen = sandauer(boden, boden)
            ort["bruecken"].append(p)
            plan["fahrbahnen"].append(fahrbahn(achse, FAHRBAHN + 0.9, boden))
        elif b.name in STRASSEN:
            s, xz, y = verfeinert(b)
            y = np.array([boden.hoehe(q) or np.nan for q in xz])
            y = np.interp(s, s[np.isfinite(y)], y[np.isfinite(y)])
            plan["fahrbahnen"].append(fahrbahn(np.column_stack((xz[:, 0], y, xz[:, 1])), 2.4, boden))
            if STRASSEN[b.name] is None:
                continue
            quer = np.column_stack([np.interp(s, b.s, b.quer[:, i]) for i in (0, 1)])
            raender = []
            for v, breite in zip((-1, 1), STRASSEN[b.name]):
                h = np.array([next((g for q in (breite - 0.35, breite - 0.7, breite - 1.1, breite - 1.5)
                                    if (g := boden.hoehe(xz[i] + quer[i] * v * q)) is not None), np.nan)
                              for i in range(len(s))])
                gut = np.isfinite(h)
                raender.append(np.interp(s, s[gut], h[gut]) - y)
            links, rechts = STRASSEN[b.name]
            ort["bruecken"].append(profil(b.name, b.bauart, xz, y, np.full(len(s), links),
                                          np.full(len(s), rechts), kanten=raender, deck=[], treppen=[]))
        else:
            s, xz, y = verfeinert(b)
            deck = [{"a": name, "p": raster(p), "i": idx.tolist()} for name, p, idx, _ in b.streifen()]
            deck += anschluss(rest, xz, y, b.seite)
            ort["bruecken"].append(profil(b.name, b.bauart, xz, y, np.full(len(s), b.seite),
                                          np.full(len(s), b.seite), b.pfeiler,
                                          luecken=gelaenderluecken(b, [a for a in fehlend if a is not b]),
                                          deck=deck, treppen=[]))
        if b.name in STRASSEN or b.name == "SandauerBruecke":
            ecken, anzahl = kloetze([t for t in bestand if t[0] == kennung[tuple(int(v) for v in b.sektor(500.0))]], b)
            ort["huelle"] += raster(sorted(ecken))
            print(b.name, "Klotz", anzahl, "Hoehen", sorted({e[1] for e in ecken})[:6])

    a, r, n = achsen
    for sid, art, name, t in entfernt:
        if sid not in SEKTOREN or (name not in STRASSEN and name != "SandauerBruecke"):
            continue
        if name == "SandauerBruecke":
            d = t[:, :, [0, 2]] - a
            laengs, quer = d @ r, d @ n
            ms, mq = laengs.mean(axis=1), quer.mean(axis=1)
            unter = (ms > SANDAUER_VON + 1.6) & (ms < SANDAUER_BIS) & (abs(mq) < RAND + 0.15)
            im_fluss = (ms > 14.0) & (ms < 64.0)
            t = t[~(unter | im_fluss)]
        if len(t):
            belag = sektor(sid)["belag"].setdefault(BELAG[art], [])
            belag += raster(t)
    for sid, abschnitt, ecken in FUGEN:
        e = np.array(ecken)
        for t in (e[[0, 1, 2]], e[[0, 2, 3]]):
            # Im Uhrzeigersinn von oben, wie der uebrige Belag.
            if np.cross(t[1] - t[0], t[2] - t[0])[1] > 0:
                t = t[::-1]
            sektor(sid)["belag"].setdefault(abschnitt, []).extend(raster(t))
    # Bordsteine der alten, ins Flussbett laufenden Strasse unter dem neuen Deck.
    for sid, name, _, p, i in bestand:
        if sid == "S_N1_N2" and name == "Bordstein_0":
            stein = p.reshape(-1, 6, 3)
            assert (i.min() if len(i) else 0) == 0
            m = stein.mean(axis=1)[:, [0, 2]] - a
            weg = (m @ r > SANDAUER_VON + 0.4) & (m @ r < SANDAUER_BIS - 0.4) & (abs(m @ n) < RAND + 1.2)
            sektor(sid)["steine"] = np.flatnonzero(weg).tolist()
        elif name == "Bordstein_0" and sid in plan["sektoren"]:
            sektor(sid)["steine"] = quersteine(p.reshape(-1, 6, 3), boden, [
                f for f in fehlend if f.name in STRASSEN])
    plan["sektoren"]["S_N1_P1"] = unterfuehrung()
    # In echt quert der Hangwegsteg die Neue Bergstraße in einem Einschnitt. Der fehlt im Gelände, die
    # Platte liegt auf der Fahrbahn. Bis dahin: Straßenbelag ohne Geländer.
    for b in plan["sektoren"]["S_P0_P0"]["bruecken"]:
        if b["name"] == "Hangwegsteg":
            b["luecken"] = [[-1, -1.0, 20.0], [1, -1.0, 20.0]]
            for teil in b["deck"]:
                teil["a"] = "Road"
    klotz_b17(plan)
    ZIEL.write_text(json.dumps(plan, separators=(",", ":"), default=float) + "\n", encoding="utf-8", newline="\n")
    for sid, inhalt in plan["sektoren"].items():
        print(sid, [b["name"] for b in inhalt["bruecken"]],
              {k: len(v) // 9 for k, v in inhalt["belag"].items()}, "Steine", len(inhalt["steine"]))
        for b in inhalt["bruecken"]:
            if b["luecken"]:
                print("   Luecken", b["name"], b["luecken"])
    print("Groesse", ZIEL.stat().st_size)


if __name__ == "__main__":
    main()
