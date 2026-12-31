#!/usr/bin/env python3
"""Wandelt die Stadtsektoren (Content/SourceData/Sectors/*.json) in das kompakte
Binaerformat, das das Godot-Projekt unter Godot/ direkt einliest.

Aufruf:  python3 Tools/konvertiere_sektoren.py

Koordinaten: Die Quelle liegt in Zentimetern, x vorwaerts, y rechts, z oben.
Godot bekommt Meter und (x, z, y), also y nach oben. Die Achsen werden dabei
getauscht (Determinante -1); das gleicht den Wechsel von Unreals linkshaendigem
zum rechtshaendigen Godot-System aus. Die Wicklung muss dabei gedreht werden:
nach dem Achsentausch laeuft sie gegen den Uhrzeigersinn, Godot erwartet die
Vorderseite im Uhrzeigersinn. Ohne Drehung traegt der Boden von oben nicht
(Kollisionsform) und liegt mit der Rueckseite nach oben. Gemessen am Spawn:
Normale vorher +1, nachher -1 (rechtshaendig gerechnet, Godot-Vorderseite).

Je Sektor entstehen zwei Dateien in Godot/daten/sektoren/:
  <id>.msh  je Abschnitt hintereinander: float32 Positionen (3 je Ecke),
            dann int32 Indizes, bei Fassaden danach float32 UVs (2 je Ecke)
  <id>.col  float32, 9 je Dreieck (Kollision: Boden, Strassen, Waende ...)
sowie Godot/daten/sektoren.json als Verzeichnis dazu.
"""
import json
import os
import re
import shutil
import sys
from collections import Counter
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import menschenform
from breslauer_strasse import KREUZUNGEN, breslauer_karte, breslauer_raster, strassenpunkt
from karolinenbruecke import (BRUECKENSEKTOR, LAENGE, LAENGS, WEST, brueckenprofil, entferne_versunkene_fahrbahn,
                             fahrbahnstreifen, verkehr_auf_bruecke, wasser_am_brueckenkopf)
from katharinenachse import (FAHRBAHN, FLICKEN, KREUZUNGEN as KATHARINEN_KREUZUNGEN, karolinenwehr,
                            katharinenachse_karte, katharinenachse_raster, uferkante_ost)
from lechbruecken import BRUECKEN, KLEINBRUECKEN, bahneinschnitte, kleine_bruecken, verkehr_auf_lechbruecken
from stadtfreiflaechen import ACKER, ASPHALT, INSEL, RASEN, hartmann_karte, katharinen_karte
from gelaendekorrektur import GEBIETE, Korrektur
from uferlinie import KIESBANK, WIESE, _key, begruene, umfaerben, verschiebe, verschiebungen
from lod2_gebaeude import naturputz, Gelaende, Lod2, RASTER as LOD2_RASTER, baue as baue_lod2

WURZEL = Path(__file__).resolve().parent.parent
QUELLE = WURZEL / "Content" / "SourceData"
ZIEL = WURZEL / "Godot" / "daten"

# Diese Abschnittsarten tragen: man steht darauf oder stoesst dagegen.
KOLLISION = {"Ground", "Road", "Sidewalk", "Gehweg", "Plaza", "Wall", "Sockel", "Roof", "Rail", "Stone",
             "Echtdach", "Haube", "Kamin", "WandBlind", "WandModern", "WandHalle", "WandSchuppen", "WandBeton", "Flachdach"}
# "Giebel" entsteht erst hier (siehe genaue_art) und traegt wie die Wand.
KOLLISION_GENAU = KOLLISION | {"Giebel"}
STADTTEXTUREN = ("Fassade", "Ziegel", "Pflaster", "Asphalt_Real", "Gehweg", "Wiese")
FREIHALTEN = {"Road", "Rail", "Plaza", "Sidewalk", "Gehweg", "Roof", "Wall", "Water"}
# Laserscanpunkte, die das Pflaster am Europaplatz bzw. in der
# Pater-Rupert-Mayer-Straße durchstoßen: x, z, ursprüngliche Höhe, freie Höhe.
PFLASTERKANTEN = ((-505, -190, 7.14, 6.92), (-505, -180, 7.18, 6.99),
                  (-505, -200, 7.11, 6.92), (-1245, -670, 20.92, 20.81),
                  (-1225, -680, 20.68, 20.58))
MARKIERTE_STRASSEN = {"Münchener Straße", "Weilheimer Straße", "Siemensstraße",
                      "Bürgermeister-Doktor-Hartmann-Straße"}
JVA_DACHSEKTOREN = {"S_N2_N1", "S_N2_N2"}
PLATANENSCHULE_SEKTOREN = {"S_N3_N1", "S_N3_N2"}
# Die sechs Flachdachhäuser sind in älteren LoD2-Daten als Doppelgiebel enthalten.
HARTMANN_FLACHDAECHER = ((-1549.60, 404.02, 39.45), (-1513.75, 391.25, 39.26),
                        (-1484.95, 381.22, 39.22), (-1557.75, 433.05, 39.62),
                        (-1528.45, 422.27, 39.43), (-1473.10, 403.15, 39.00))


def art(name: str) -> str:
    return re.sub(r"_.*", "", name)


def wohnzeilen_punkte() -> list:
    """Wandanfang, Wandende (x, z) und Traufhoehe der Wohnzeilen aus wohnzeilen.gd: an ihnen haengen Balkone und Eingaenge,
    dort muss das Exporterhaus vollstaendig stehen bleiben."""
    quelltext = (WURZEL / "Godot" / "scripts" / "wohnzeilen.gd").read_text(encoding="utf-8")
    zahl = r"([-\d.]+)"
    funde = re.findall(rf"\[Vector3\({zahl},\s*{zahl},\s*{zahl}\),\s*Vector2\({zahl},\s*{zahl}\),\s*{zahl}", quelltext)
    if not funde:
        raise ValueError("wohnzeilen.gd: keine Wandsegmente gefunden")
    return [((float(a), float(c)), (float(d), float(e)), float(h)) for a, _, c, d, e, h in funde]


def genaue_art(name: str, pos: np.ndarray, idx: np.ndarray) -> str:
    """Wie art(), aber mit einer Korrektur: der Exporter (prepare-stadt.cjs) legt
    die Giebeldreiecke unter "Sockel" ab - sie bekommen dort nur eine eigene Farbe.
    Fuer den Shader sind Sockel und Giebel aber zweierlei: unten Naturstein, oben
    Putz mit Fenstern. Merkmal: ein Sockelband steht 10 cm vor der Wand und hat
    deshalb eine waagerechte Oberseite (haussband in prepare-stadt.cjs); ein
    Giebeldreieck ist rein senkrecht. Die Hoehe taugt nicht - am Hang reicht der
    Sockel bis zum Gelaende hinunter, oft mehrere Meter."""
    a = art(name)
    if a != "Sockel" or len(idx) == 0:
        return a
    d = pos[idx.reshape(-1, 3)].astype(np.float64)
    nrm = np.cross(d[:, 1] - d[:, 0], d[:, 2] - d[:, 0])
    laenge = np.linalg.norm(nrm, axis=1)
    gueltig = laenge > 1e-9
    waagerecht = np.abs(nrm[gueltig, 1]) / laenge[gueltig] > 0.9
    return a if waagerecht.any() else "Giebel"


def _streuung(x: float, z: float) -> float:
    """Wie streuung() im Exporter (prepare-stadt.cjs), bitgenau mit Int32-XOR:
    gleiche Lage, gleicher Wert - so wird derselbe Baum wieder zur Fichte."""
    def runde(v):
        return int(np.floor(v + 0.5))

    def int32(v):
        v &= 0xFFFFFFFF
        return v - (1 << 32) if v >= (1 << 31) else v
    h = abs(int32(int32(runde(x * 7.3) * 73856093) ^ int32(runde(z * 7.3) * 19349663)))
    return (h % 1000) / 1000


def baeume_aus_staemmen(pos: np.ndarray, idx: np.ndarray) -> list:
    """Die Baumstandorte stecken in den Staemmen der Daten: je Baum ein
    fuenfseitiger Kegelstumpf (zehn Ecken, siehe prepare-stadt.cjs). Je
    zusammenhaengendem Stamm: Fusspunkt, Groesse und der Streuwert, aus dem der
    Exporter Laub- oder Nadelbaum gewaehlt hat. Liste aus [x, y, z, groesse, t]."""
    eltern = np.arange(len(pos))

    def wurzel(i):
        while eltern[i] != i:
            eltern[i] = eltern[eltern[i]]
            i = eltern[i]
        return i
    for d in idx.reshape(-1, 3):
        a, b, c = wurzel(d[0]), wurzel(d[1]), wurzel(d[2])
        eltern[b] = a
        eltern[wurzel(c)] = a
    gruppen = {}
    for i in range(len(pos)):
        gruppen.setdefault(wurzel(i), []).append(i)
    liste = []
    for ecken in gruppen.values():
        p = pos[ecken]
        unten_y = p[:, 1].min()
        unten = p[p[:, 1] < unten_y + 0.05]
        oben = p[p[:, 1] > p[:, 1].max() - 0.05]
        mx, mz = float(unten[:, 0].mean()), float(unten[:, 2].mean())
        r_oben = float(np.hypot(oben[:, 0] - oben[:, 0].mean(), oben[:, 2] - oben[:, 2].mean()).mean())
        groesse = max(0.4, r_oben / 0.16)
        t = _streuung(mx + 605.0, mz - 100.0)
        liste.append([round(mx, 2), round(float(unten_y) + 0.2, 2), round(mz, 2), round(groesse, 2), round(t, 3)])
    return liste


def teile_nach_art(name: str, pos: np.ndarray, idx: np.ndarray) -> list:
    """Teilt einen Sockel-Abschnitt je Dreieck in echten Sockel und den Rest.

    Der Exporter legt unter "Sockel" nicht nur das umlaufende Band ab, sondern
    auch Giebeldreiecke und bei Reihenhaeusern Dachschraegen derselben Farbe.
    Ein Abschnitt kann beides enthalten; als Ganzes eingeordnet standen die
    Schraegen als graue Natursteindreiecke zwischen den Ziegeldaechern. Zum
    Sockelband gehoeren waagerechte Flaechen (seine Oberseite) und senkrechte
    Dreiecke mit einer senkrechten Kante (die Haelften seiner Rechtecke); alles
    andere - Giebel ohne senkrechte Kante, schraege Flaechen - ist Giebel."""
    a = art(name)
    if a != "Sockel" or len(idx) == 0:
        return [(genaue_art(name, pos, idx), idx)]
    d = pos[idx.reshape(-1, 3)].astype(np.float64)
    nrm = np.cross(d[:, 1] - d[:, 0], d[:, 2] - d[:, 0])
    laenge = np.linalg.norm(nrm, axis=1) + 1e-12
    ny = np.abs(nrm[:, 1]) / laenge
    waagerecht = ny > 0.9
    senkrecht = ny < 0.1
    # Ein senkrechtes Dreieck gehoert zum Band, wenn es genau bis zur Hoehe der
    # waagerechten Oberseite des Bandes reicht. Die erste Fassung fragte nach
    # einer senkrechten Kante - die haben aber auch die Halbgiebel der
    # Saegezahndaecher, die dann als graue Steinflaechen zwischen den Ziegeln
    # standen.
    oberkanten = np.unique(np.round(d[waagerecht][:, :, 1].ravel(), 2))
    spitze = np.round(d[:, :, 1].max(axis=1), 2)
    bis_oberkante = np.isin(spitze, oberkanten) | np.isin(np.round(spitze - 0.01, 2), oberkanten)         | np.isin(np.round(spitze + 0.01, 2), oberkanten)
    band = waagerecht | (senkrecht & bis_oberkante)
    dr = idx.reshape(-1, 3)
    teile = []
    if band.any():
        teile.append(("Sockel", np.ascontiguousarray(dr[band]).reshape(-1)))
    if (~band).any():
        teile.append(("Giebel", np.ascontiguousarray(dr[~band]).reshape(-1)))
    return teile


def nach_godot(p: np.ndarray) -> np.ndarray:
    """(n*3) Zentimeter in Unreal-Achsen -> (n,3) Meter in Godot-Achsen."""
    v = p.reshape(-1, 3).astype(np.float64) / 100.0
    return v[:, [0, 2, 1]].astype(np.float32)


def freie_pflasterkanten(pos):
    for x, z, vorher, nachher in PFLASTERKANTEN:
        trifft = (pos[:, 0] == x) & (pos[:, 2] == z) & (np.abs(pos[:, 1] - vorher) < 0.005)
        pos[trifft, 1] = nachher


def jva_dachflaechen(dreiecke):
    """Das flache LoD2-Netz des historischen Hauptbaus."""
    x, y, z = dreiecke.transpose(2, 0, 1)
    return np.all((x > -865) & (x < -665) & (z > -594) & (z < -454) &
                  (np.abs(y - 24.87) < 0.003), axis=1)


def platanenschule_dachprofil(pos):
    """LoD2-Grundrisse behalten, die Dachstaffelung an Fotos anpassen."""
    x, y, z = pos.T
    rund = (x > -1170) & (x < -1124) & (z > -521) & (z < -477)
    anbau = (x >= -1214) & (x <= -1167.3) & (z >= -500.2) & (z <= -480)
    halle = (x >= -1156.1) & (x <= -1129.9) & (z >= -563.4) & (z <= -532.3)
    y[rund & (np.abs(y - 30.86) < 0.005)] = 28.02
    dachkante = anbau & (y > 29.99) & (y < 30.80)
    y[dachkante] -= 5.76
    # Das amtliche Luftbild zeigt ein weitgehend ebenes Gründach.
    hoehere_dachteile = halle & (y > 28.01)
    y[hoehere_dachteile] = 28.0 + (y[hoehere_dachteile] - 28.0) * 0.035


def pflege_altbau_entfernen(pos, idx):
    """Entfernt den vom Neubau überlagerten Teil des alten LoD2-Bestands."""
    dreiecke = idx.reshape(-1, 3)
    x, y, z = pos[dreiecke].mean(axis=1).T
    dx, dz = x + 1711.42, z - 188.43
    u, v = dx * 0.944 - dz * 0.331, dx * 0.331 + dz * 0.944
    altbau = (np.abs(u) < 19.2) & (np.abs(v) < 14.8) & (y < 34.2) & (y > 25.5)
    return np.ascontiguousarray(dreiecke[~altbau]).reshape(-1)


def katharinenschule_altes_dach_entfernen(pos, idx):
    dreiecke = idx.reshape(-1, 3)
    x, y, z = pos[dreiecke].mean(axis=1).T
    dx, dz = x + 744.20, z - 1068.75
    u, v = dx * 0.259 + dz * 0.966, -dx * 0.966 + dz * 0.259
    dach = (np.abs(u) < 26.80) & (v > -18.30) & (v < 0.75) & (y >= 32.63)
    return np.ascontiguousarray(dreiecke[~dach]).reshape(-1)


def hartmann_flachdaecher(pos):
    x, y, z = pos.T
    for x0, z0, traufe in HARTMANN_FLACHDAECHER:
        dx, dz = x - x0, z - z0
        u, v = dx * 0.941 - dz * 0.338, dx * 0.338 + dz * 0.941
        first = (np.abs(u) < 12.3) & (np.abs(v) < 9.3) & (y > traufe + 0.40) & (y < 46.1)
        y[first] = traufe + 0.08


def jva_dachkanten(manifest):
    haeufigkeit = Counter()
    for eintrag in manifest["sectors"]:
        if eintrag["id"] not in JVA_DACHSEKTOREN:
            continue
        daten = json.loads((QUELLE / "Sectors" / eintrag["file"]).read_bytes())
        for abschnitt in daten["sections"]:
            if art(abschnitt["name"]) != "Roof":
                continue
            pos = nach_godot(np.asarray(abschnitt["positions"], dtype=np.float64))
            dreiecke = pos[np.asarray(abschnitt["indices"])].reshape(-1, 3, 3)
            for dreieck in dreiecke[jva_dachflaechen(dreiecke)]:
                kanten = dreieck[:, [0, 2]]
                for i in range(3):
                    haeufigkeit[tuple(sorted((tuple(kanten[i]), tuple(kanten[(i + 1) % 3]))))] += 1
    return np.asarray([k for k, anzahl in haeufigkeit.items() if anzahl == 1], dtype=np.float64)


def jva_walmdach(pos, idx, kanten):
    """Hebt das Dach entlang der äußeren Traufen an, inklusive Sektorgrenzen."""
    if not kanten.size:
        return pos, idx
    dreiecke = idx.reshape(-1, 3)
    auswahl = jva_dachflaechen(pos[dreiecke])
    if not np.any(auswahl):
        return pos, idx

    teile = 16
    nummer, gewichte, raster = {}, [], []
    for i in range(teile + 1):
        for j in range(teile + 1 - i):
            nummer[i, j] = len(gewichte)
            gewichte.append((1 - (i + j) / teile, i / teile, j / teile))
    for i in range(teile):
        for j in range(teile - i):
            raster.extend([nummer[i, j], nummer[i + 1, j], nummer[i, j + 1]])
            if i + j < teile - 1:
                raster.extend([nummer[i + 1, j], nummer[i + 1, j + 1], nummer[i, j + 1]])

    quelle = pos[dreiecke[auswahl]]
    unterteilt = (np.asarray(gewichte) @ quelle).reshape(-1, 3)
    xz = unterteilt[:, [0, 2]]
    abstand = np.full(len(xz), np.inf)
    for beginn, ende in kanten:
        v = ende - beginn
        laenge = v @ v
        if laenge < 1e-8:
            continue
        t = np.clip(np.sum((xz - beginn) * v, axis=1) / laenge, 0, 1)
        abstand = np.minimum(abstand, np.linalg.norm(xz - (beginn + t[:, None] * v), axis=1))
    unterteilt[:, 1] += np.minimum(abstand * 0.61, 5.16)
    versatz = len(pos) + np.arange(len(quelle)) * len(gewichte)
    neue_idx = versatz[:, None] + np.asarray(raster)
    return (np.concatenate((pos, unterteilt.astype(np.float32))),
            np.concatenate((dreiecke[~auswahl].ravel(), neue_idx.ravel())).astype(np.int32))


def verbundene_ecken(anzahl, dreiecke):
    eltern = list(range(anzahl))

    def wurzel(i):
        while eltern[i] != i:
            eltern[i] = eltern[eltern[i]]
            i = eltern[i]
        return i

    for a, b, c in dreiecke.tolist():
        anker = wurzel(a)
        eltern[wurzel(b)] = anker
        eltern[wurzel(c)] = anker
    gruppen = {}
    for i in range(anzahl):
        gruppen.setdefault(wurzel(i), []).append(i)
    return gruppen.values()


def laden_uvs(pos, idx):
    """Misst jede vertikale Auslage in ihren eigenen Fassadenkoordinaten."""
    uv = np.zeros((len(pos), 2), dtype=np.float32)
    for ecken in verbundene_ecken(len(pos), idx.reshape(-1, 3)):
        wand = pos[ecken]
        boden, decke = wand[:, 1].min(), wand[:, 1].max()
        if decke - boden < 0.05:
            continue
        xz = wand[:, [0, 2]]
        differenzen = xz[:, None, :] - xz[None, :, :]
        distanzen = np.sum(differenzen ** 2, axis=2)
        a, b = np.unravel_index(distanzen.argmax(), distanzen.shape)
        laenge = np.sqrt(distanzen[a, b])
        if laenge < 0.18:
            continue
        achsen = max(1, round(float(laenge) / 3.25))
        uv[ecken, 0] = (xz - xz[b]) @ (differenzen[a, b] / laenge ** 2) * achsen
        uv[ecken, 1] = (wand[:, 1] - boden) / (decke - boden)
    return uv


def extrahiere_kronen(pos, idx, nadelbaum):
    """Ersetzt vollständige Kronen, belässt am Sektorrand zerschnittene Netze."""
    dreiecke = idx.reshape(-1, 3)
    ersetzbar = np.zeros(len(pos), dtype=bool)
    kronen = []
    for ecken in verbundene_ecken(len(pos), dreiecke):
        if len(ecken) != (31 if nadelbaum else 41):
            continue
        punkte = pos[ecken]
        minimum, maximum = punkte.min(axis=0), punkte.max(axis=0)
        masse = maximum - minimum
        if min(masse) < 0.6 or max(masse) > 30:
            continue
        mitte = (minimum + maximum) * 0.5
        kronen.append([*np.round(mitte, 3).astype(float), *np.round(masse, 3).astype(float),
                       int(nadelbaum)])
        ersetzbar[ecken] = True
    if not kronen:
        return pos, idx, kronen
    rest = dreiecke[~ersetzbar[dreiecke[:, 0]]].reshape(-1)
    ecken, neu = np.unique(rest, return_inverse=True)
    return pos[ecken], neu.astype(np.int32), kronen


def wiesenpunkte(wiesen, hindernisse, eintrag):
    """Verteilt Horste auf den tatsächlichen Geländedreiecken."""
    if not wiesen:
        return []
    grenzen = np.asarray(eintrag["boundsCm"], dtype=np.float64) / 100
    ursprung = grenzen[:2]
    zellweite = 2.0
    breite, tiefe = np.ceil((grenzen[2:] - ursprung) / zellweite).astype(int)
    belegt = np.zeros((breite, tiefe), dtype=bool)
    for dreiecke in hindernisse:
        xz = dreiecke[:, :, [0, 2]]
        minimum = np.floor((xz.min(axis=1) - ursprung - 1.3) / zellweite).astype(int)
        maximum = np.floor((xz.max(axis=1) - ursprung + 1.3) / zellweite).astype(int)
        for (x0, z0), (x1, z1) in zip(minimum, maximum):
            if x1 >= 0 and z1 >= 0 and x0 < breite and z0 < tiefe:
                belegt[max(0, x0):x1 + 1, max(0, z0):z1 + 1] = True

    dreiecke = np.concatenate(wiesen)
    v1 = dreiecke[:, 1] - dreiecke[:, 0]
    v2 = dreiecke[:, 2] - dreiecke[:, 0]
    normalen = np.cross(v1, v2)
    flaeche = np.abs(normalen[:, 1])
    flaeche[flaeche < np.linalg.norm(normalen, axis=1) * 0.88] = 0
    summe = flaeche.sum(dtype=np.float64)
    if summe == 0:
        return []
    sx, sz = eintrag["index"]
    rng = np.random.default_rng((sx + 32768) * 65536 + sz + 32768)
    anzahl = min(520, int(summe / 145))
    wahl = rng.choice(len(dreiecke), anzahl, p=flaeche.astype(np.float64) / summe)
    uv = rng.random((anzahl, 2))
    uv[uv.sum(axis=1) > 1] = 1 - uv[uv.sum(axis=1) > 1]
    punkte = dreiecke[wahl, 0] + uv[:, :1] * v1[wahl] + uv[:, 1:] * v2[wahl]
    raster = np.floor((punkte[:, [0, 2]] - ursprung) / zellweite).astype(int)
    uebernommen = []
    for punkt, (x, z) in zip(punkte, raster):
        if 0 < x < breite - 1 and 0 < z < tiefe - 1 and not belegt[x, z]:
            uebernommen.append([round(float(wert), 3) for wert in punkt])
            belegt[x, z] = True
            if len(uebernommen) >= 208:
                break
    return uebernommen


def markierungsachsen(sektorgroesse, verkehr):
    """Leitlinien entlang breiter Straßenabschnitte; Kreuzungen bleiben frei."""
    orte = json.loads((QUELLE / "Orte/orte.json").read_text(encoding="utf-8"))
    knoten = np.array([[k["x"], k["y"]] for k in verkehr["kreuzungen"]], dtype=float) / 100
    gruppen, belegt = {}, set()
    for strasse in orte["strassen"]:
        if strasse["n"] not in MARKIERTE_STRASSEN:
            continue
        for linie in strasse["teile"]:
            punkte = np.asarray(linie, dtype=float).reshape(-1, 2) / 100
            for anfang, ende in zip(punkte, punkte[1:]):
                laenge = np.linalg.norm(ende - anfang)
                if laenge < 9:
                    continue
                richtung = (ende - anfang) / laenge
                for abstand in np.arange(4.0, laenge - 3.0, 8.0):
                    mitte = anfang + richtung * abstand
                    if len(knoten) and np.any(np.sum((knoten - mitte) ** 2, axis=1) < 11 ** 2):
                        continue
                    zelle = tuple(np.round(mitte / 3).astype(int))
                    if zelle not in belegt:
                        belegt.add(zelle)
                        sektor = tuple(np.floor(mitte / sektorgroesse).astype(int))
                        gruppen.setdefault(sektor, []).append((mitte, richtung))
    return gruppen


def hoehenabfrage(flaechen):
    if not flaechen:
        return lambda _punkt: None
    dreiecke = np.concatenate(flaechen).astype(np.float64)
    grundriss = dreiecke[:, :, [0, 2]]
    minimum, maximum = grundriss.min(axis=1), grundriss.max(axis=1)
    v = grundriss[:, 1] - grundriss[:, 0]
    w = grundriss[:, 2] - grundriss[:, 0]
    nenner = v[:, 0] * w[:, 1] - v[:, 1] * w[:, 0]

    def hoehe(punkt):
        maske = np.all((minimum - 1e-6 <= punkt) & (maximum + 1e-6 >= punkt), axis=1)
        maske &= np.abs(nenner) > 1e-8
        i = np.flatnonzero(maske)
        delta = punkt - grundriss[i, 0]
        u = (delta[:, 0] * w[i, 1] - delta[:, 1] * w[i, 0]) / nenner[i]
        q = (v[i, 0] * delta[:, 1] - v[i, 1] * delta[:, 0]) / nenner[i]
        innen = (u >= -1e-6) & (q >= -1e-6) & (u + q <= 1.000001)
        if not np.any(innen):
            return None
        y = dreiecke[i[innen], :, 1]
        return np.max(y[:, 0] + u[innen] * (y[:, 1] - y[:, 0]) + q[innen] * (y[:, 2] - y[:, 0]))

    return hoehe


def zeichne_markierungen(achsen, hoehe):
    pos, idx = [], []
    for mitte, richtung in achsen:
        quer = np.array([-richtung[1], richtung[0]])
        if hoehe(mitte + quer * 1.85) is None or hoehe(mitte - quer * 1.85) is None:
            continue
        ecken = [mitte + richtung * a + quer * b
                 for a, b in [(-1.1, -0.065), (1.1, -0.065), (1.1, 0.065), (-1.1, 0.065)]]
        y = [hoehe(punkt) for punkt in ecken]
        if any(h is None for h in y) or max(y) - min(y) > 0.55:
            continue
        start = len(pos)
        pos.extend((x, h + 0.013, z) for (x, z), h in zip(ecken, y))
        idx.extend(start + i for i in (0, 1, 2, 0, 2, 3))
    return np.asarray(pos, dtype=np.float32), np.asarray(idx, dtype=np.int32)


def zeichne_furten(polygone, hoehe):
    pos, idx = [], []
    for ecken in polygone:
        y = [hoehe(p) for p in ecken]
        if any(h is None for h in y) or max(y) - min(y) > 0.38:
            continue
        flaeche = np.sum(ecken[:, 0] * np.roll(ecken[:, 1], -1) - ecken[:, 1] * np.roll(ecken[:, 0], -1))
        if flaeche < 0:
            ecken, y = ecken[::-1], y[::-1]
        start = len(pos)
        pos.extend((x, h + 0.015, z) for (x, z), h in zip(ecken, y))
        for i in range(1, len(ecken) - 1):
            idx.extend([start, start + i, start + i + 1])
    return np.asarray(pos, dtype=np.float32), np.asarray(idx, dtype=np.int32)


def positioniere_ampeln(ampeln, fahrbahn, untergrund, gehweg):
    """Löst den Ampelmast vom OSM-Knoten und stellt ihn neben die Fahrbahn."""
    for ampel in ampeln:
        mitte = np.array([ampel["x"], ampel["y"]], dtype=float) / 100
        y = ampel["z"] / 100
        winkel = np.deg2rad(ampel["gier"])
        quer = np.array([np.cos(winkel), np.sin(winkel)])
        kandidaten = []
        for seite in (1, -1):
            for abstand in np.arange(2.75, 13.0, 0.40):
                punkt = mitte + quer * seite * abstand
                fahrhoehe = fahrbahn(punkt)
                if fahrhoehe is not None and abs(fahrhoehe - y) < 1.7:
                    continue
                h = untergrund(punkt)
                if h is None or abs(h - y) > 1.7:
                    continue
                buergersteig = gehweg(punkt)
                score = abstand - (2.5 if buergersteig is not None and abs(buergersteig - h) < 0.10 else 0)
                kandidaten.append((score, seite * abstand, h - y))
        if kandidaten:
            _, x, dy = min(kandidaten)
            ampel["mast"] = [round(x, 3), round(dy, 3)]


def stelle_parkautos(verkehr, karte, stellplaetze, untergrund):
    """Richtet die dekorativen Autos an den neu gezeichneten Stellplätzen aus."""
    rng = np.random.default_rng(3819)
    for punkt, richtung in stellplaetze:
        if rng.random() > 0.30 or karte.farbe_an(punkt)[:3] != ASPHALT:
            continue
        hoehe = untergrund(punkt)
        if hoehe is None:
            continue
        x, z = np.rint(punkt * 100).astype(int)
        lacks = [[0.22, 0.30, 0.40], [0.62, 0.64, 0.64], [0.49, 0.13, 0.13],
                 [0.20, 0.23, 0.23], [0.85, 0.83, 0.78], [0.19, 0.29, 0.20]]
        winkel = np.rad2deg(np.arctan2(richtung[1], richtung[0]))
        verkehr["geparkt"].append({"x": int(x), "y": int(z), "z": round(hoehe * 100),
                                  "gier": round(winkel, 1), "lack": lacks[rng.integers(len(lacks))]})


## Wohnstraßen der Katharinenvorstadt (Godot x, z): dort parken die Anwohner am Bordstein.
PARKGEBIET = (-1110.0, 470.0, -430.0, 1350.0)
PARKLACKE = ([0.62, 0.64, 0.64], [0.62, 0.64, 0.64], [0.40, 0.42, 0.44], [0.40, 0.42, 0.44],
             [0.08, 0.08, 0.09], [0.08, 0.08, 0.09], [0.85, 0.85, 0.83], [0.85, 0.85, 0.83],
             [0.20, 0.23, 0.23], [0.22, 0.30, 0.40], [0.12, 0.23, 0.36], [0.49, 0.13, 0.13],
             [0.19, 0.29, 0.20], [0.55, 0.47, 0.36])


def strassenparker(manifest, verkehr, gebiet=PARKGEBIET, abstand=6.1, anteil=0.55, schmal=4.4, beidseitig=5.6,
                   samen=55120, teile=None, rand=1.15, breit=9.0):
    """Parkt Autos längs am Bordstein: Fahrtrichtung so, dass der Bordstein rechts liegt,
    1.15 m vom Rand. Nur wo der Bordstein über die Wagenlänge durchläuft (keine Kreuzung,
    keine Einfahrt) und kein geparktes Auto im Weg ist. Wohnstraßen ohne KI-Verkehr: 4.4-9 m
    breit. Straßen mit KI-Route: ab 6 m auf einer Seite, ab 8.1 m auf beiden - so bleiben
    zwei Spuren frei, an denen sich zwei Wagen begegnen können (spuren_an_parkern rückt die
    Fahrlinien dafür zurecht). Liefert die Anzahl der neuen Wagen."""
    x0, z0, x1, z1 = gebiet
    if teile is None:
        teile = []
        for sektor in manifest["sectors"]:
            b = np.asarray(sektor["boundsCm"]) / 100
            if b[2] < x0 or b[0] > x1 or b[3] < z0 or b[1] > z1:
                continue
            for a in json.loads((QUELLE / "Sectors" / sektor["file"]).read_bytes())["sections"]:
                if art(a["name"]) == "Road":
                    teile.append((nach_godot(np.asarray(a["positions"], dtype=np.float64)),
                                  np.asarray(a["indices"], dtype=np.int32)))
    if not teile:
        return 0
    raster = Flaechenraster(teile)

    # Sperrpunkte: KI-Routen (alle 1 m), Kreuzungen, schon geparkte Wagen.
    zelle = 8.0
    sperre: dict = {}

    def sperr(x, z, r):
        for i in range(int(np.floor((x - r) / zelle)), int(np.floor((x + r) / zelle)) + 1):
            for j in range(int(np.floor((z - r) / zelle)), int(np.floor((z + r) / zelle)) + 1):
                sperre.setdefault((i, j), []).append((x, z, r))

    def gesperrt(x, z):
        for px, pz, r in sperre.get((int(np.floor(x / zelle)), int(np.floor(z / zelle))), ()):
            if (px - x) ** 2 + (pz - z) ** 2 < r * r:
                return True
        return False

    # KI-Routen alle 1 m: dort fährt Verkehr, die Parker brauchen die Straßenbreite.
    route: dict = {}
    for auto in verkehr["autos"]:
        p = np.asarray(auto["p"], dtype=np.float64).reshape(-1, 3)[:, :2] / 100
        for a, b in zip(p[:-1], p[1:]):
            n = max(1, int(np.linalg.norm(b - a)))
            for t in np.linspace(0, 1, n + 1):
                q = a + (b - a) * t
                if x0 - 10 < q[0] < x1 + 10 and z0 - 10 < q[1] < z1 + 10:
                    route.setdefault((int(np.floor(q[0] / zelle)), int(np.floor(q[1] / zelle))), []).append(q)

    def befahren(c):
        """Abstand zur nächsten KI-Route (bis 6.5 m, sonst None)."""
        i, j = int(np.floor(c[0] / zelle)), int(np.floor(c[1] / zelle))
        d2 = 6.5 ** 2
        for di in (-1, 0, 1):
            for dj in (-1, 0, 1):
                for q in route.get((i + di, j + dj), ()):
                    d2 = min(d2, (q[0] - c[0]) ** 2 + (q[1] - c[1]) ** 2)
        return None if d2 >= 6.5 ** 2 else float(np.sqrt(d2))

    # Geparkte Wagen an Straßen mit Verkehr, mit Bordsteinnormale: für die Gegenseite.
    belegt: dict = {}

    def gegenueber(c, n, weit):
        i, j = int(np.floor(c[0] / zelle)), int(np.floor(c[1] / zelle))
        for di in (-1, 0, 1):
            for dj in (-1, 0, 1):
                for q, m in belegt.get((i + di, j + dj), ()):
                    if np.dot(m, n) < -0.7 and np.linalg.norm(q - c) < weit:
                        return True
        return False
    for k in verkehr["kreuzungen"]:
        x, z = k["x"] / 100, k["y"] / 100
        if x0 - 20 < x < x1 + 20 and z0 - 20 < z < z1 + 20:
            sperr(x, z, float(k.get("breite", 7.5)) + 6.0)
    for g in verkehr["geparkt"]:
        x, z = g["x"] / 100, g["y"] / 100
        if x0 - 10 < x < x1 + 10 and z0 - 10 < z < z1 + 10:
            sperr(x, z, 5.4)

    def bordstein_laeuft(c, e, n):
        # Fahrbahn unter dem Wagen; außen kein Asphalt über die Wagenlänge und 5 m davor
        # und dahinter (Einfahrt, Einmündung: dort ist Parken verboten).
        for s in (-2.6, 0.0, 2.6):
            if not raster.enthaelt(*(c + e * s)):
                return False
        for s in (-7.0, -5.0, -2.6, 0.0, 2.6, 5.0, 7.0):
            if raster.enthaelt(*(c + e * s + n * (0.6 + rand))):
                return False
        return True

    def breite(c, n):
        for t in np.arange(0.5, 11.0, 0.5):
            if not raster.enthaelt(*(c - n * t)):
                return t + rand
        return 99.0

    rng = np.random.default_rng(samen)
    neu = []
    for pos, idx in teile:
        tri = idx.reshape(-1, 3)
        kanten: dict = {}
        for t in tri:
            for i in range(3):
                a, b, c = t[i], t[(i + 1) % 3], t[(i + 2) % 3]
                kanten.setdefault((min(a, b), max(a, b)), []).append(c)
        for (a, b), gegen in kanten.items():
            if len(gegen) != 1:
                continue
            pa, pb = pos[a][[0, 2]].astype(np.float64), pos[b][[0, 2]].astype(np.float64)
            laenge = float(np.linalg.norm(pb - pa))
            if laenge < 1.0:
                continue
            e = (pb - pa) / laenge
            n = np.array([e[1], -e[0]])
            if np.dot(n, pos[gegen[0]][[0, 2]] - pa) > 0:
                n = -n
            mitte = (pa + pb) / 2
            if not (x0 < mitte[0] < x1 and z0 < mitte[1] < z1):
                continue
            # Kurze Randkanten (Kurven) bekommen einen Kandidaten in der Mitte; den Abstand
            # zwischen den Wagen halten die Sperrkreise.
            stellen = [laenge / 2] if laenge < abstand else np.arange(abstand / 2, laenge, abstand)
            for s in stellen:
                c = pa + e * s - n * rand
                if rng.random() > anteil or gesperrt(*c):
                    continue
                b_m = breite(c, n)
                zur_route = befahren(c)
                verkehrt = zur_route is not None
                if not (5.95 <= b_m <= 13.0 if verkehrt else schmal <= b_m <= breit):
                    continue
                # Die Route liegt nicht immer mittig: neben dem Wagen muss eine Spur bleiben.
                if verkehrt and zur_route < 1.85:
                    continue
                if not bordstein_laeuft(c, e, n):
                    continue
                # Schmale Straße: nur eine Seite, gewählt nach der Straßenrichtung, damit sie
                # über die ganze Länge dieselbe bleibt. An Straßen mit Verkehr gegenüber nie
                # ein zweiter Wagen, solange die Breite nicht für beide Seiten reicht.
                einseitig = b_m < (8.1 if verkehrt else beidseitig)
                if einseitig and (n[0] * 0.8 + n[1] * 0.6) < 0.0:
                    continue
                if verkehrt and einseitig and gegenueber(c, n, b_m + 6.0):
                    continue
                hoehe = pos[a][1] + (pos[b][1] - pos[a][1]) * (np.dot(c - pa, e) / laenge)
                richtung = np.array([n[1], -n[0]])   # Bordstein rechts
                neu.append({"x": int(round(c[0] * 100)), "y": int(round(c[1] * 100)),
                            "z": int(round(hoehe * 100)),
                            "gier": round(float(np.rad2deg(np.arctan2(richtung[1], richtung[0]))), 1),
                            "lack": PARKLACKE[int(rng.integers(len(PARKLACKE)))]})
                sperr(c[0], c[1], 5.4)
                if verkehrt:
                    belegt.setdefault((int(np.floor(c[0] / zelle)), int(np.floor(c[1] / zelle))), []).append((c, n))
    verkehr["geparkt"].extend(neu)
    return len(neu)


HALBE_WAGENBREITE = 0.88    # wie verkehrsauto.gd
PARKERHALB = 1.0            # halbe Breite eines geparkten Wagens mit Spiegel


def parker_auf_spur_pruefen(verkehr, vor, gebiet=PARKGEBIET, tempo_ms=14.3, schritt_s=0.1,
                            abklingen=0.7, ausweichen=2.2):
    """Simuliert jede KI-Fahrlinie wie verkehrsauto.gd: der Seitversatz klingt zum Ziel hin
    mit Rate 0.7/s ab, das Ziel ist spur (sp/sg) bzw. spur + Ausweichen, begrenzt durch den
    Rand (rr/rg). Fährt der Wagen bei 14.3 m/s über einen Parker, wird der Parker gestrichen.
    Nur neu gesetzte Parker (Index >= vor) werden gestrichen; alte Kollisionen werden gezählt.
    Liefert (gestrichen, alte Kollisionen). Die Prüfung läuft, bis keine neue mehr auftritt."""
    x0, z0, x1, z1 = gebiet
    zelle = 8.0
    grid: dict = {}
    for i, g in enumerate(verkehr["geparkt"]):
        x, z = g["x"] / 100, g["y"] / 100
        if x0 - 30 < x < x1 + 30 and z0 - 30 < z < z1 + 30:
            w = np.deg2rad(g["gier"])
            grid.setdefault((int(np.floor(x / zelle)), int(np.floor(z / zelle))), []).append(
                (i, np.array([x, z]), np.array([np.cos(w), np.sin(w)])))

    def treffer(c, e, r, o):
        """Index des ersten Parkers, den der Wagen bei Versatz o streift, sonst None."""
        pos = c + r * o
        i, j = int(np.floor(pos[0] / zelle)), int(np.floor(pos[1] / zelle))
        for di in (-1, 0, 1):
            for dj in (-1, 0, 1):
                for idx, q, rq in grid.get((i + di, j + dj), ()):
                    d = q - pos
                    if abs(np.dot(d, e)) < 3.4 and abs(np.dot(rq, e)) > 0.8 and abs(np.dot(d, r)) < HALBE_WAGENBREITE + PARKERHALB:
                        return idx
        return None

    def fahre(p_seg, e_list, ziele, o):
        """Eine Fahrt über eine Folge Segmente: ziele[k] = (spur, rand) für das Segment k."""
        getroffen = set()
        schritt = tempo_ms * schritt_s
        for k, (a, b) in enumerate(p_seg):
            laenge = float(np.linalg.norm(b - a))
            if laenge < 0.05:
                continue
            e = (b - a) / laenge
            r = np.array([-e[1], e[0]])
            spur, rand = ziele[k]
            t = 0.0
            while True:
                ziel = min(spur + ausweichen, max(spur, rand))
                o += (ziel - o) * min(abklingen * schritt_s, 1.0)
                c = a + e * min(t, laenge)
                hit = treffer(c, e, r, o)
                if hit is not None:
                    getroffen.add(hit)
                if t >= laenge:
                    break
                t += schritt
        return getroffen, o

    neu_gestrichen: set = set()
    alte = 0
    for _ in range(3):
        treffen: set = set()
        for auto in verkehr["autos"]:
            p = np.asarray(auto["p"], dtype=np.float64).reshape(-1, 3)[:, :2] / 100
            n = len(p)
            if n < 2:
                continue
            bp = list(auto.get("bp", []))
            if len(bp) != n:
                bp = [6.0] * n
            sp = auto.get("sp") or [round(b * 0.25, 2) for b in bp]
            rr = auto.get("rr") or [round(max(0.0, b * 0.5 - HALBE_WAGENBREITE), 2) for b in bp]
            sg = auto.get("sg") or sp
            rg = auto.get("rg") or rr
            vorwaerts = [(p[k], p[k + 1]) for k in range(n - 1)]
            hin = [(sp[k + 1], rr[k + 1]) for k in range(n - 1)]
            o = sp[0]
            g1, o = fahre(vorwaerts, None, hin, o)
            treffen |= g1
            rueck = [(p[k + 1], p[k]) for k in reversed(range(n - 1))]
            zurueck = [(sg[k], rg[k]) for k in reversed(range(n - 1))]
            g2, _ = fahre(rueck, None, zurueck, o)
            treffen |= g2
        neu = {i for i in treffen if i >= vor} - neu_gestrichen
        alte = len({i for i in treffen if i < vor})
        if not neu:
            break
        neu_gestrichen |= neu
    if neu_gestrichen:
        verkehr["geparkt"] = [g for i, g in enumerate(verkehr["geparkt"]) if i not in neu_gestrichen]
    return len(neu_gestrichen), alte


HALBE_WAGENBREITE_PRUEF = HALBE_WAGENBREITE


def spuren_an_parkern(verkehr, gebiet=PARKGEBIET):
    """Fahrlinien neben geparkten Wagen: je Wegpunkt der Spurversatz 'sp' (Meter rechts der
    Mitte) und der äußerste Versatz 'rr', für die Gegenrichtung 'sg' und 'rg'. Neben einem Parker rückt die Spur zur Mitte, die
    Gegenspur weicht dafür nach rechts aus, so dass sich zwei Wagen noch begegnen können.
    Ohne Parker in der Nähe gilt wie in verkehrsauto.gd ein Viertel der Breite. Liefert die
    Zahl der Routen mit angepasster Spur."""
    x0, z0, x1, z1 = gebiet
    zelle = 8.0
    parker: dict = {}
    for g in verkehr["geparkt"]:
        x, z = g["x"] / 100, g["y"] / 100
        if x0 - 20 < x < x1 + 20 and z0 - 20 < z < z1 + 20:
            w = np.deg2rad(g["gier"])
            parker.setdefault((int(np.floor(x / zelle)), int(np.floor(z / zelle))), []).append(
                (np.array([x, z]), np.array([np.cos(w), np.sin(w)])))
    rand_abstand = HALBE_WAGENBREITE + 0.12

    def lage(frei_r, frei_l, halb, breite):
        """Spurversatz und aeusserster Versatz fuer eine Fahrtrichtung."""
        grenze = frei_r - rand_abstand
        if frei_r < halb:
            # Parker rechts: so nah wie es geht an ihm vorbei.
            versatz = grenze
        else:
            # Parker links (die Gegenspur rueckt zur Mitte): nach rechts ausweichen, so dass
            # beide Versaetze zusammen eine Wagenbreite plus 10 cm ergeben.
            versatz = min(grenze, max(breite * 0.25, 2 * HALBE_WAGENBREITE + 0.1 - (frei_l - rand_abstand)))
        versatz = max(-0.3, versatz)
        return round(versatz, 2), round(max(versatz, frei_r - HALBE_WAGENBREITE - 0.05), 2)

    angepasst = 0
    for auto in verkehr["autos"]:
        p = np.asarray(auto["p"], dtype=np.float64).reshape(-1, 3)[:, :2] / 100
        bp = auto.get("bp", [])
        if len(bp) != len(p) or len(p) < 2:
            continue
        # Wegfolger: vorwaerts zielt index auf das Ende des Abschnitts (k + 1), rueckwaerts
        # (Pendelroute nach dem Wenden) auf dessen Anfang (k). Daher zwei Listen.
        sp = [round(b * 0.25, 2) for b in bp]
        rr = [round(max(0.0, b * 0.5 - HALBE_WAGENBREITE), 2) for b in bp]
        sg, rg = list(sp), list(rr)
        geaendert = False
        for k in range(len(p) - 1):
            a, b = p[k], p[k + 1]
            laenge = float(np.linalg.norm(b - a))
            if laenge < 0.1:
                continue
            e = (b - a) / laenge
            r = np.array([-e[1], e[0]])     # rechts in Fahrtrichtung (wie verkehrsauto.gd)
            halb = bp[k] * 0.5
            frei_r, frei_l = halb, halb
            for t in np.arange(0.0, laenge + 0.01, 2.0):
                c = a + e * t
                if not (x0 - 10 < c[0] < x1 + 10 and z0 - 10 < c[1] < z1 + 10):
                    continue
                i, j = int(np.floor(c[0] / zelle)), int(np.floor(c[1] / zelle))
                for di in (-1, 0, 1):
                    for dj in (-1, 0, 1):
                        for q, rq in parker.get((i + di, j + dj), ()):
                            d = q - c
                            if abs(np.dot(d, e)) > 3.4 or abs(np.dot(rq, e)) < 0.8:
                                continue
                            quer = float(np.dot(d, r))
                            if 0.3 < quer < halb + 1.5:
                                frei_r = min(frei_r, quer - PARKERHALB)
                            elif -halb - 1.5 < quer < -0.3:
                                frei_l = min(frei_l, -quer - PARKERHALB)
            if frei_r >= halb and frei_l >= halb:
                continue
            sp[k + 1], rr[k + 1] = lage(frei_r, frei_l, halb, bp[k])
            sg[k], rg[k] = lage(frei_l, frei_r, halb, bp[k])
            geaendert = True
        if geaendert:
            auto["sp"], auto["rr"], auto["sg"], auto["rg"] = sp, rr, sg, rg
            angepasst += 1
    return angepasst


def heckenplan(manifest, groesse, lod=None, gebiet=PARKGEBIET):
    """Geschnittene Hecken als Grundstücksgrenze: 0.55 m hinter der Außenkante der Gehwege,
    wo dahinter Rasen liegt und innerhalb von 2.5-16 m eine Hauswand folgt (Vorgarten), aber
    keine Fahrbahn dazwischen. Zugänge, Einfahrten und Wege bleiben als Lücken. Ob ein
    Grundstück eine Hecke hat, entscheidet ein 18-m-Block, damit sie am Stück durchläuft.
    Liefert {Sektorindex: [[x0, y0, z0, x1, y1, z1, hoehe, art], ...]}."""
    x0, z0, x1, z1 = gebiet
    gehwege, fahrbahn, waende = [], [], set()
    for sektor in manifest["sectors"]:
        b = np.asarray(sektor["boundsCm"]) / 100
        if b[2] < x0 - 20 or b[0] > x1 + 20 or b[3] < z0 - 20 or b[1] > z1 + 20:
            continue
        for a in json.loads((QUELLE / "Sectors" / sektor["file"]).read_bytes())["sections"]:
            sorte = art(a["name"])
            if sorte not in ("Gehweg", "Sidewalk", "Plaza", "Road", "Wall", "Sockel"):
                continue
            pos = nach_godot(np.asarray(a["positions"], dtype=np.float64))
            idx = np.asarray(a["indices"], dtype=np.int32)
            if sorte in ("Wall", "Sockel"):
                for t in idx.reshape(-1, 3):
                    for i in range(3):
                        p, q = pos[t[i]][[0, 2]], pos[t[(i + 1) % 3]][[0, 2]]
                        n = max(1, int(np.linalg.norm(q - p) / 0.5))
                        for s in np.linspace(0, 1, n + 1):
                            w = p + (q - p) * s
                            waende.add((int(np.floor(w[0])), int(np.floor(w[1]))))
            elif sorte == "Road":
                fahrbahn.append((pos, idx))
            else:
                gehwege.append((pos, idx))
    if not gehwege:
        return {}
    G, R = Flaechenraster(gehwege), Flaechenraster(fahrbahn)

    def hart(p):
        return G.enthaelt(*p) or R.enthaelt(*p)

    def wand(x, z):
        # Exporterwand oder echtes LoD2-Haus (Grundriss) an dieser Stelle.
        return (int(np.floor(x)), int(np.floor(z))) in waende or (lod is not None and lod.haus_an(x, z) >= 0)

    def hauswand_hinter(p, n):
        for t in np.arange(0.3, 16.5, 0.4):
            q = p + n * t
            if wand(*q):
                return t >= 2.5
            if R.enthaelt(*q):
                return False
        return False

    def im_haus(p, e, n):
        # In allen vier Richtungen eine Wand innerhalb von 14 m: der Punkt liegt im Grundriss.
        for r in (e, -e, n, -n):
            for t in np.arange(0.0, 14.0, 0.4):
                q = p + r * t
                if wand(*q):
                    break
            else:
                return False
        return True

    plan: dict = {}
    for pos, idx in gehwege:
        kanten: dict = {}
        for t in idx.reshape(-1, 3):
            for i in range(3):
                a, b, c = t[i], t[(i + 1) % 3], t[(i + 2) % 3]
                kanten.setdefault((min(a, b), max(a, b)), []).append(c)
        for (a, b), gegen in kanten.items():
            if len(gegen) != 1:
                continue
            pa, pb = pos[a][[0, 2]].astype(np.float64), pos[b][[0, 2]].astype(np.float64)
            laenge = float(np.linalg.norm(pb - pa))
            mitte = (pa + pb) / 2
            if laenge < 0.8 or not (x0 < mitte[0] < x1 and z0 < mitte[1] < z1):
                continue
            e = (pb - pa) / laenge
            n = np.array([e[1], -e[0]])
            if np.dot(n, pos[gegen[0]][[0, 2]] - pa) > 0:
                n = -n
            block = (int(np.floor(mitte[0] / 18.0)), int(np.floor(mitte[1] / 18.0)))
            wurf = (np.sin(block[0] * 12.9898 + block[1] * 78.233) * 43758.5453) % 1.0
            if wurf > 0.62:
                continue
            if hart(mitte + n * 0.55) or hart(mitte + n * 1.4) or not hauswand_hinter(mitte, n):
                continue
            # Abschnitt in 0.5-m-Schritten; wo ein Weg kreuzt, bleibt eine Lücke.
            schritte = max(1, int(laenge / 0.5))
            lauf = []
            for i in range(schritte + 1):
                s = laenge * i / schritte
                p = pa + e * s + n * 0.55
                frei = not hart(p) and not hart(p + n * 0.5) and not any(
                    wand(p[0] + dx, p[1] + dz)
                    for dx, dz in ((0, 0), (0.6, 0), (-0.6, 0), (0, 0.6), (0, -0.6)))                     and not im_haus(p, e, n)
                if frei:
                    lauf.append(s)
                if (not frei or i == schritte) and len(lauf) >= 2 and lauf[-1] - lauf[0] >= 0.9:
                    s0, s1 = lauf[0], lauf[-1]
                    p0, p1 = pa + e * s0 + n * 0.55, pa + e * s1 + n * 0.55
                    y0 = pos[a][1] + (pos[b][1] - pos[a][1]) * s0 / laenge
                    y1 = pos[a][1] + (pos[b][1] - pos[a][1]) * s1 / laenge
                    sorte = int(abs(np.sin(block[0] * 3.1 + block[1] * 7.7)) * 3.99)
                    hoehe = (1.05, 1.3, 1.6, 0.85)[sorte]
                    k = tuple(np.floor(((p0 + p1) / 2) / groesse).astype(int))
                    plan.setdefault(k, []).append([round(float(v), 2) for v in
                                                   (p0[0], y0, p0[1], p1[0], y1, p1[1])] + [hoehe, sorte])
                if not frei:
                    lauf = []
    return plan


def kreuzungsdecken(manifest, kreuzungen):
    """Liest die Fahrbahnumrisse der Kreuzungen sektorübergreifend."""
    kreuzungen = [(np.asarray(p), radius) for p, radius in kreuzungen]
    for sektor in manifest["sectors"]:
        x0, z0, x1, z1 = np.asarray(sektor["boundsCm"]) / 100
        aktiv = [(p, radius) for p, radius in kreuzungen
                 if x0 - radius <= p[0] <= x1 + radius and z0 - radius <= p[1] <= z1 + radius]
        if not aktiv:
            continue
        quelle = QUELLE / "Sectors" / sektor["file"]
        for abschnitt in json.loads(quelle.read_bytes())["sections"]:
            if art(abschnitt["name"]) != "Road":
                continue
            pos = nach_godot(np.asarray(abschnitt["positions"]))
            dreiecke = pos[np.asarray(abschnitt["indices"])].reshape(-1, 3, 3)[:, :, [0, 2]]
            minimum, maximum = dreiecke.min(axis=1), dreiecke.max(axis=1)
            for mitte, radius in aktiv:
                relevant = ((minimum <= mitte + radius) & (maximum >= mitte - radius)).all(axis=1)
                for dreieck in dreiecke[relevant]:
                    yield dreieck, mitte, radius


def brueckenanschluesse(manifest):
    enden = np.asarray([achse[i] for _, _, _, achse in KLEINBRUECKEN for i in (0, -1)])
    flaechen = []
    for sektor in manifest["sectors"]:
        x0, z0, x1, z1 = np.asarray(sektor["boundsCm"]) / 100
        relevant = enden[((enden >= [x0, z0]) & (enden <= [x1, z1])).all(axis=1)]
        if not relevant.size:
            continue
        for abschnitt in json.loads((QUELLE / "Sectors" / sektor["file"]).read_bytes())["sections"]:
            if art(abschnitt["name"]) not in {"Road", "Ground", "Gehweg", "Sidewalk", "Plaza"}:
                continue
            pos = nach_godot(np.asarray(abschnitt["positions"]))
            drei = pos[np.asarray(abschnitt["indices"])].reshape(-1, 3, 3)
            von, bis = drei[:, :, ::2].min(axis=1), drei[:, :, ::2].max(axis=1)
            maske = ((von[:, None] <= relevant) & (bis[:, None] >= relevant)).all(axis=2).any(axis=1)
            if np.any(maske):
                flaechen.append(drei[maske])
    return hoehenabfrage(flaechen)


# Diese Abschnitte folgen dem Gelaende Punkt fuer Punkt; alles andere (Haeuser, Baeume ...) wird
# je zusammenhaengendem Teil um denselben Betrag am Standort verschoben.
VERTEXWEISE = {"Ground", "Road", "Sidewalk", "Gehweg", "Plaza", "Rail", "Stone", "Water"}


def baue_korrektur(manifest, lod) -> Korrektur:
    """Gelaendekorrektur aus Boden und Wasser aller Sektoren, die ein Gebiet beruehren."""
    boden, fest = [], []
    for eintrag in manifest["sectors"]:
        b = [v / 100 for v in eintrag["boundsCm"]]
        if not any(b[0] < x1 + 100 and b[2] > x0 - 100 and b[1] < z1 + 100 and b[3] > z0 - 100
                   for x0, z0, x1, z1 in GEBIETE):
            continue
        for a in json.loads((QUELLE / "Sectors" / eintrag["file"]).read_text())["sections"]:
            sorte = art(a["name"])
            if sorte not in ("Ground", "Plaza", "Road", "Sidewalk", "Gehweg", "Water"):
                continue
            pos = nach_godot(np.asarray(a["positions"], dtype=np.float64))
            if sorte == "Water":
                fest.append(pos[:, [0, 2]])
            else:
                boden.append(pos[np.asarray(a["indices"]).reshape(-1, 3)])
    # Die grossen Bruecken stehen auf vermessenen Widerlagern: auch dort bleibt der Boden.
    enden = [b.xz[i] for b in BRUECKEN for i in (0, -1)] + [WEST, WEST + LAENGS * LAENGE]
    # Bayertor: Durchfahrt und Torbild im Shader sitzen auf der alten Bodenhoehe.
    enden += [np.array(p) for p in ((371, 112), (380, 110), (390, 109), (400, 107))]
    return Korrektur(lod.haeuser, Gelaende(np.concatenate(boden)), np.concatenate(fest), np.array(enden))


def plane_ufer(manifest, bruecken, wehr=()):
    """Gemeinsame Randecken von Wasser und Land auf eine glatte Uferlinie (uferlinie.py)."""
    wasser, land, kies, wiese = [], [], [], []
    gesperrt = set()     # Ecken, die ausser Gelaende noch andere Netze tragen
    for eintrag in manifest["sectors"]:
        for a in json.loads((QUELLE / "Sectors" / eintrag["file"]).read_text())["sections"]:
            if "positions" not in a or "indices" not in a:
                continue
            pos = nach_godot(np.asarray(a["positions"], dtype=np.float64))
            if art(a["name"]) in ("Water", "Ground", "Plaza"):
                t = pos[np.asarray(a["indices"]).reshape(-1, 3)]
                (wasser if art(a["name"]) == "Water" else land).append(t)
                if art(a["name"]) == "Ground":
                    (kies if umfaerben(a["color"])[:3] == KIESBANK else wiese).append(t)
                    continue
            gesperrt.update(_key(p[0], p[2]) for p in pos)
    fest = [b.xz[i] for b in bruecken for i in (0, -1)] + [np.asarray(p, float) for p in wehr]
    plan = verschiebungen(np.concatenate(wasser), np.concatenate(land), fest)
    # Kiesbaenke liegen in den Quelldaten auf demselben 10-m-Raster: ihre Grenze zur Wiese
    # ebenso glaetten. Ecken am Wasser, an Plaetzen und Strassen bleiben stehen.
    if kies and wiese:
        for k, d in verschiebungen(np.concatenate(kies), np.concatenate(wiese)).items():
            if k not in plan and k not in gesperrt:
                plan[k] = d
    return plan


def stadtgruen_abfrage():
    """Gruenanteil 0..1 aus dem Luftbild, dieselbe Karte wie im Shader (rasen.gdshaderinc)."""
    from PIL import Image
    bild = np.asarray(Image.open(WURZEL / "Godot" / "strecke" / "stadtgruen.png").convert("RGB"))[:, :, 0] / 255.0
    h, b = bild.shape

    def gruen(x, z):
        i, j = int((x + 3000) / 5000 * b), int((z + 2500) / 5000 * h)
        return float(bild[j, i]) if 0 <= i < b and 0 <= j < h else 0.0
    return gruen


def gruenflaechen_teilen(abschnitte, gruen, ufer):
    """Setzt die Uferecken um und legt graues Gelaende mit Bewuchs als Wiesenabschnitt an.
    Das Altstadtpflaster begruent der Shader selbst, aber nur auf dem unveraenderten Raster;
    am Ufer uebernimmt das deshalb auch hier die Teilung."""
    aus = []
    for a in abschnitte:
        sorte = art(a["name"])
        if sorte not in ("Water", "Ground", "Plaza"):
            aus.append(a)
            continue
        pos = nach_godot(np.asarray(a["positions"], dtype=np.float64))
        idx = np.asarray(a["indices"], dtype=np.int32)
        bewegt = verschiebe(pos, ufer)
        r, g, b = a["color"][:3]
        grau = abs(r - g) < 0.02 and abs(g - b) < 0.02
        if sorte == "Plaza" and grau:
            wahl = bewegt[idx.reshape(-1, 3)].any(axis=1)
        else:
            wahl = np.full(len(idx) // 3, sorte == "Ground" and grau)
        rest = idx.reshape(-1, 3)[~wahl].reshape(-1)
        if sorte == "Ground":
            a = {**a, "color": umfaerben(a["color"])}
        if len(rest):
            aus.append({**a, "godot": pos, "indices": rest})
        if wahl.any():
            teile = begruene(pos, idx.reshape(-1, 3)[wahl].reshape(-1), gruen)
            for (p, i), farbe, name in zip(teile, (a["color"], WIESE + list(a["color"][3:])),
                                           (a["name"], "Ground_221gruen")):
                if len(i):
                    aus.append({**a, "name": name, "color": farbe, "godot": p, "indices": i})
    return aus


def relief_anwenden(relief, name: str, pos: np.ndarray, idx: np.ndarray) -> None:
    """Verschiebt pos (n, 3; Godot-Achsen, Meter) in der Hoehe um die Reliefverschiebung."""
    if relief is None:
        return
    schub = relief.delta(pos[:, 0], pos[:, 2])
    if art(name) == "Water" or np.abs(schub).max(initial=0.0) < 0.01:
        return
    if art(name) in VERTEXWEISE:
        pos[:, 1] += schub
        return
    for g in komponenten(pos, idx.reshape(-1, 3)):
        p = pos[g]
        pos[g, 1] += float(relief.delta((p[:, 0].min() + p[:, 0].max()) / 2,
                                        (p[:, 2].min() + p[:, 2].max()) / 2))


def verschiebe_flach(relief, zahlen: list) -> list:
    """Flache Liste x, y, z, x, y, z ... in Zentimetern (Unreal-Achsen): z um die Verschiebung."""
    if relief is None:
        return zahlen
    a = np.asarray(zahlen, dtype=np.float64).reshape(-1, 3)
    a[:, 2] += relief.delta(a[:, 0] / 100.0, a[:, 1] / 100.0) * 100.0
    return np.rint(a).astype(int).reshape(-1).tolist()


def gehweg_beschneiden(pos, idx, raster, immer=frozenset()):
    """Schneidet Gehwegflaechen an der Fahrbahn ab, die an Einmuendungen quer darueber liegen.

    Nur Dreiecke, die mehr als 40 cm tief in die Fahrbahn reichen: schmale
    Ueberlappungen am Bordstein sind gewollt und bleiben. 'immer': Nummern der Dreiecke,
    die in jedem Fall zugeschnitten werden. -> (pos, idx) mit neuen Ecken."""
    def tief(x, z):
        return all(raster.enthaelt(x + dx, z + dz) for dx, dz in
                   ((0, 0), (0.4, 0), (-0.4, 0), (0, 0.4), (0, -0.4)))

    neu_pos, neu_idx, zahl = [], [], len(pos)
    for nr, t in enumerate(idx.reshape(-1, 3)):
        d = pos[t].astype(float)
        e1, e2 = d[1] - d[0], d[2] - d[0]
        nrm = np.cross(e1, e2)
        n = max(2, int(np.ceil(max(np.linalg.norm(e1), np.linalg.norm(e2), np.linalg.norm(e2 - e1)) / 0.8)))
        proben = [d[0] + e1 * (i / n) + e2 * (j / n) for i in range(n + 1) for j in range(n + 1 - i)]
        if nr not in immer and not any(tief(q[0], q[2]) for q in proben):
            neu_idx.extend(int(v) for v in t)
            continue
        if abs(nrm[1]) < 0.02:    # senkrechte Schuerze: faellt, wenn sie auf der Fahrbahn steht
            m = d.mean(axis=0)
            if not (raster.enthaelt(m[0], m[2]) if nr in immer else tief(m[0], m[2])):
                neu_idx.extend(int(v) for v in t)
            continue
        # Nacheinander jedes Fahrbahndreieck abziehen; die Reste bleiben konvex.
        lo = np.floor(d[:, [0, 2]].min(axis=0) / raster.zelle).astype(int)
        hi = np.floor(d[:, [0, 2]].max(axis=0) / raster.zelle).astype(int)
        nummern = {k for i in range(lo[0], hi[0] + 1) for j in range(lo[1], hi[1] + 1)
                   for k in raster.raster.get((i, j), ())}
        reste = [d]
        for k in nummern:
            a, b, c = (np.asarray(v, float) for v in raster.tris[k])
            flaeche = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
            if abs(flaeche) < 1e-4:
                continue
            if flaeche < 0:
                b, c = c, b
            offen = []
            for rest in reste:
                innen = rest
                stuecke = []
                for p, q in ((a, b), (b, c), (c, a)):
                    s = (q[0] - p[0]) * (innen[:, 2] - p[1]) - (q[1] - p[1]) * (innen[:, 0] - p[0])
                    drin, draussen = [], []
                    for i in range(len(innen)):
                        j = (i + 1) % len(innen)
                        (drin if s[i] >= 0 else draussen).append(innen[i])
                        if (s[i] >= 0) != (s[j] >= 0):
                            schnitt = innen[i] + (innen[j] - innen[i]) * (s[i] / (s[i] - s[j]))
                            drin.append(schnitt)
                            draussen.append(schnitt)
                    if len(draussen) > 2:
                        stuecke.append(np.array(draussen))
                    innen = np.array(drin)
                    if len(innen) < 3:
                        break
                # Beruehrt das Fahrbahndreieck den Rest gar nicht, bleibt er ungeteilt.
                offen.extend([rest] if len(innen) < 3 else stuecke)
            reste = offen
        for rest in reste:
            # Splitter schmaler als 25 cm weglassen: sie lagen als helle Striche auf dem Asphalt.
            kanten = np.roll(rest, -1, axis=0)[:, [0, 2]] - rest[:, [0, 2]]
            x, z = rest[:, 0], rest[:, 2]
            inhalt = abs(np.dot(x, np.roll(z, -1)) - np.dot(z, np.roll(x, -1))) / 2
            if inhalt < 0.06 or 2 * inhalt / max(np.linalg.norm(kanten, axis=1).max(), 1e-6) < 0.25:
                continue
            for i in range(1, len(rest) - 1):
                q = np.array([rest[0], rest[i], rest[i + 1]])
                if np.linalg.norm(np.cross(q[1] - q[0], q[2] - q[0])) > 0.01:
                    neu_idx.extend((zahl, zahl + 1, zahl + 2))
                    neu_pos.append(q)
                    zahl += 3
    if neu_pos:
        pos = np.concatenate([pos, np.concatenate(neu_pos).astype(pos.dtype)])
    return pos, np.asarray(neu_idx, dtype=np.int32)


def geglaettetes_feld(karte, farben, nach_karte):
    """Anteil (0..1) der genannten Farben rund um einen Punkt, weich zwischen den Bildpunkten.
    Die Linie 0,5 folgt dem Rand der gemalten Flaeche ohne deren Pixeltreppen."""
    maske = np.zeros(karte.belge.shape[:2], np.float32)
    for f in farben:
        maske[(karte.belge[:, :, :3] == f).all(axis=2)] = 1.0
    for _ in range(3):
        for achse in (0, 1):
            maske = sum(np.roll(maske, v, axis=achse) for v in range(-2, 3)) / 5.0

    def feld(x, z):
        u, v = (nach_karte(np.array([x, z])) - karte.grenzen[:2]) / karte.schritt - 0.5
        i, j = int(np.floor(u)), int(np.floor(v))
        if not (0 <= i < karte.breite - 1 and 0 <= j < karte.hoehe - 1):
            return 0.0
        u, v = u - i, v - j
        return float((maske[j, i] * (1 - u) + maske[j, i + 1] * u) * (1 - v)
                     + (maske[j + 1, i] * (1 - u) + maske[j + 1, i + 1] * u) * v)
    return feld


def gehwege_bereinigen(pos, idx, raster, gemalt, feld):
    """Gehwegdreiecke von Fahrbahnnetz und gemalter Fahrbahn befreien. Frueher fiel ein
    Dreieck ganz oder gar nicht weg; auf Verkehrsinseln blieben davon Zacken."""
    def belegt(x, z):
        return raster.enthaelt(x, z) or gemalt(x, z)

    # Erst am Fahrbahnnetz schneiden: dort fallen Splitter weg, die Dreiecke sind noch gross.
    immer = set()
    for n, t in enumerate(idx.reshape(-1, 3)):
        d = pos[t].astype(float)
        m = d.mean(axis=0)
        ring = [(m[0] + 2.5 * np.cos(w), m[2] + 2.5 * np.sin(w)) for w in np.linspace(0, 2 * np.pi, 8, endpoint=False)]
        if (belegt(m[0], m[2]) or sum(belegt(*r) for r in ring) >= 6
                or sum(belegt(q[0], q[2]) for q in [m] + [m + 0.8 * (e - m) for e in d]) >= 3):
            immer.add(n)
    pos, idx = gehweg_beschneiden(pos, idx, raster, immer)

    # Dann an der gemalten Fahrbahn, fein genug fuer runde Ecken.
    neu_pos, neu_idx = [], []

    def dazu(d):
        neu_idx.append((len(neu_pos), len(neu_pos) + 1, len(neu_pos) + 2))
        neu_pos.extend(d)

    def teile(d):
        k = [np.linalg.norm((d[(i + 1) % 3] - d[i])[[0, 2]]) for i in range(3)]
        i = int(np.argmax(k))
        if k[i] > 0.9:
            m = (d[i] + d[(i + 1) % 3]) / 2
            teile(np.array([d[i], m, d[(i + 2) % 3]]))
            teile(np.array([m, d[(i + 1) % 3], d[(i + 2) % 3]]))
            return
        # Feines Dreieck an der Linie feld = 0,5 schneiden, der freie Teil bleibt.
        w = [feld(q[0], q[2]) - 0.5 for q in d]
        rest = []
        for n in range(3):
            q, r, wq, wr = d[n], d[(n + 1) % 3], w[n], w[(n + 1) % 3]
            if wq <= 0:
                rest.append(q)
            if (wq <= 0) != (wr <= 0):
                rest.append(q + (r - q) * (wq / (wq - wr)))
        for n in range(1, len(rest) - 1):
            dazu(np.array([rest[0], rest[n], rest[n + 1]]))

    for t in np.asarray(idx).reshape(-1, 3):
        d = np.asarray(pos)[t].astype(float)
        # Raster von hoechstens 0,9 m ueber das Dreieck legen: trifft es die gemalte Flaeche?
        n = max(2, int(np.ceil(max(np.linalg.norm(d[0] - d[1]), np.linalg.norm(d[1] - d[2]),
                                   np.linalg.norm(d[2] - d[0])) / 0.9)))
        if any(feld(*((d[0] * i + d[1] * j + d[2] * (n - i - j)) / n)[[0, 2]]) > 0.05
               for i in range(n + 1) for j in range(n + 1 - i)):
            teile(d)
        else:
            dazu(d)
    if not neu_pos:
        return pos, np.zeros(0, np.int32)
    return np.asarray(neu_pos, dtype=np.asarray(pos).dtype), np.asarray(neu_idx, np.int32).reshape(-1)


class Flaechenraster:
    """Schnelle Abfrage, ob ein Punkt (x, z) auf einer der gegebenen Flaechen liegt (2D)."""

    def __init__(self, teile: list, zelle: float = 4.0):
        self.zelle = zelle
        self.tris = []
        self.raster: dict = {}
        for pos, idx in teile:
            for t in idx.reshape(-1, 3):
                a, b, c = pos[t[0]][[0, 2]], pos[t[1]][[0, 2]], pos[t[2]][[0, 2]]
                n = len(self.tris)
                self.tris.append((a, b, c))
                lo = np.floor(np.minimum(np.minimum(a, b), c) / zelle).astype(int)
                hi = np.floor(np.maximum(np.maximum(a, b), c) / zelle).astype(int)
                for i in range(lo[0], hi[0] + 1):
                    for j in range(lo[1], hi[1] + 1):
                        self.raster.setdefault((i, j), []).append(n)

    def enthaelt(self, x: float, z: float) -> bool:
        p = np.array([x, z])
        for n in self.raster.get((int(np.floor(x / self.zelle)), int(np.floor(z / self.zelle))), ()):
            a, b, c = self.tris[n]
            d1 = (p[0] - b[0]) * (a[1] - b[1]) - (a[0] - b[0]) * (p[1] - b[1])
            d2 = (p[0] - c[0]) * (b[1] - c[1]) - (b[0] - c[0]) * (p[1] - c[1])
            d3 = (p[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (p[1] - a[1])
            if not ((d1 < 0 or d2 < 0 or d3 < 0) and (d1 > 0 or d2 > 0 or d3 > 0)):
                return True
        return False


def fahrbahnspalten_schliessen(pos, idx, raster, weit: float = 0.9) -> int:
    """Zwischen benachbarten Fahrbahnstuecken lassen die Quelldaten teils 20-60 cm Spalt, durch
    den das Gelaende als gruener Strich schien. Randecken, hinter denen nach kurzem Abstand eine
    andere Fahrbahn beginnt, ruecken bis knapp in diese hinein. Freie Raender bleiben."""
    tri = idx.reshape(-1, 3)
    zaehler: dict = {}
    for t in tri:
        for i in range(3):
            a, b, c = t[i], t[(i + 1) % 3], t[(i + 2) % 3]
            schluessel = (min(a, b), max(a, b))
            zaehler.setdefault(schluessel, []).append(c)
    richtung = np.zeros((len(pos), 2))
    for (a, b), gegen in zaehler.items():
        if len(gegen) != 1:
            continue
        pa, pb, pc = pos[a][[0, 2]], pos[b][[0, 2]], pos[gegen[0]][[0, 2]]
        kante = pb - pa
        laenge = np.linalg.norm(kante)
        if laenge < 1e-6:
            continue
        n = np.array([kante[1], -kante[0]]) / laenge
        if np.dot(n, pc - pa) > 0:
            n = -n
        richtung[a] += n
        richtung[b] += n
    bewegt = 0
    for v in np.nonzero(np.linalg.norm(richtung, axis=1) > 1e-6)[0]:
        r = richtung[v] / np.linalg.norm(richtung[v])
        x, z = pos[v, 0], pos[v, 2]
        if raster.enthaelt(x + r[0] * 0.03, z + r[1] * 0.03):
            continue   # liegt schon an einer anderen Fahrbahn an
        for d in np.arange(0.1, weit + 1e-6, 0.1):
            if raster.enthaelt(x + r[0] * d, z + r[1] * d):
                pos[v, 0] += r[0] * (d + 0.05)
                pos[v, 2] += r[1] * (d + 0.05)
                bewegt += 1
                break
    return bewegt


def bordsteine(teile: list, grenzen_m, ohne=None, hoehe: float = 0.14, breite: float = 0.22,
               raster=None, gemalt=None):
    """Bordsteine an den Raendern der Strassenflaechen eines Sektors. teile: Liste (pos, idx) der
    Strassenabschnitte (Godot-Achsen, Meter, idx in Quellwicklung). Eine Kante, die nur zu einem
    Strassendreieck gehoert, ist ein Rand; dort entsteht ein Steinstreifen nach aussen (eine
    senkrechte Stirn und eine Oberseite). Kanten auf der Sektorgrenze sind Nahtstellen, keine Raender.
    Liefert (pos, idx) in Godot-Wicklung oder None."""
    if not teile:
        return None
    alle_p = np.concatenate([p for p, _ in teile])
    alle_i = []
    versatz = 0
    for p, i in teile:
        alle_i.append(i.reshape(-1, 3) + versatz)
        versatz += len(p)
    tris = np.concatenate(alle_i)
    # Gleiche Ecken verschiedener Abschnitte zusammenfuehren (auf 1 cm gerundet).
    schluessel = np.round(alle_p[:, [0, 2]] * 100).astype(np.int64)
    _, eindeutig = np.unique(schluessel[:, 0] * 10_000_000 + schluessel[:, 1], return_inverse=True)
    t = eindeutig[tris]
    kanten = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    gegen = np.concatenate([t[:, 2], t[:, 0], t[:, 1]])
    roh = np.concatenate([tris[:, [0, 1]], tris[:, [1, 2]], tris[:, [2, 0]]])
    roh_gegen = np.concatenate([tris[:, 2], tris[:, 0], tris[:, 1]])
    sortiert = np.sort(kanten, axis=1)
    code = sortiert[:, 0] * 10_000_000 + sortiert[:, 1]
    werte, anzahl = np.unique(code, return_counts=True)
    rand = np.isin(code, werte[anzahl == 1])
    x0, z0, x1, z1 = grenzen_m
    ecken, flaechen = [], []
    raender = []
    for (ia, ib), ic in zip(roh[rand], roh_gegen[rand]):
        a, b, c = alle_p[ia], alle_p[ib], alle_p[ic]
        laenge = float(np.linalg.norm((b - a)[[0, 2]]))
        if gemalt is None or laenge < 2.0:
            raender.append((a, b, c))
            continue
        # Lange Kanten, die nur teilweise an gemalter Fahrbahn liegen, dort auftrennen:
        # vorher entschied allein die Kantenmitte, Reste standen auf dem Asphalt.
        n = int(np.ceil(laenge / 1.0))
        quer = np.array([(b - a)[2], -(b - a)[0]]) / laenge
        if np.dot(quer, (c - a)[[0, 2]]) > 0:
            quer = -quer
        voll = []
        for i in range(n):
            m = a + (b - a) * ((i + 0.5) / n)
            voll.append(any(gemalt(m[0] + quer[0] * w, m[2] + quer[1] * w) for w in (0.4, 0.9)))
        if all(voll) or not any(voll):
            raender.append((a, b, c))
            continue
        start = 0
        for i in range(1, n + 1):
            if i == n or voll[i] != voll[start]:
                if not voll[start]:
                    raender.append((a + (b - a) * (start / n), a + (b - a) * (i / n), c))
                start = i
    for a, b, c in raender:
        auf_grenze = any(abs(a[k] - g) < 0.05 and abs(b[k] - g) < 0.05
                         for k, g in ((0, x0), (0, x1), (2, z0), (2, z1)))
        richtung = np.array([b[0] - a[0], b[2] - a[2]])
        laenge = float(np.linalg.norm(richtung))
        # In der Altstadt (ohne: x0, z0, x1, z1) liegen Gassen und Plaetze ebenerdig.
        in_altstadt = ohne is not None and ohne[0] < a[0] < ohne[2] and ohne[1] < a[2] < ohne[3]
        if auf_grenze or laenge < 0.3 or in_altstadt:
            continue
        aussen = np.array([richtung[1], -richtung[0]]) / laenge
        if np.dot(aussen, [c[0] - a[0], c[2] - a[2]]) > 0:
            aussen = -aussen
        # Liegt jenseits der Kante wieder Strasse (Naht zwischen zwei Strassenstuecken), ist das
        # kein Rand: sonst laege ein Bordstein quer ueber der Fahrbahn.
        mitte = (a + b) / 2
        if raster is not None and raster.enthaelt(mitte[0] + aussen[0] * 0.6, mitte[2] + aussen[1] * 0.6):
            continue
        # Liegt jenseits der Kante gemalte Fahrbahn (Belagskarte der Katharinenachse), ist die
        # Strasse dort breiter als das Netz: der Stein stuende mitten auf dem Asphalt.
        if gemalt is not None and any(gemalt(mitte[0] + aussen[0] * d, mitte[2] + aussen[1] * d)
                                      for d in (0.4, 0.9)):
            continue
        n = np.array([aussen[0], 0.0, aussen[1]]) * breite
        h = np.array([0.0, hoehe, 0.0])
        s = len(ecken)
        ecken += [a, b, a + h, b + h, a + h + n, b + h + n]
        flaechen += [[s, s + 1, s + 3], [s, s + 3, s + 2],          # Stirn zur Strasse
                     [s + 2, s + 3, s + 5], [s + 2, s + 5, s + 4]]  # Oberseite
    if not ecken:
        return None
    pos = np.asarray(ecken, dtype=np.float32)
    idx = np.asarray(flaechen, dtype=np.int32)
    # Beide Seiten zeichnen (der Shader kehrt die Normale ohnehin zur Kamera).
    return pos, np.ascontiguousarray(idx[:, [0, 2, 1]]).reshape(-1)


def komponenten(pos: np.ndarray, idx: np.ndarray) -> list:
    """Zusammenhaengende Teile eines Netzes: Liste von Eckenindex-Arrays."""
    eltern = np.arange(len(pos))

    def wurzel(a: int) -> int:
        while eltern[a] != a:
            eltern[a] = eltern[eltern[a]]
            a = eltern[a]
        return a

    for a, b, c in idx.reshape(-1, 3):
        ra, rb = wurzel(a), wurzel(b)
        eltern[ra] = rb
        eltern[wurzel(c)] = rb
    gruppen: dict = {}
    for v in range(len(pos)):
        gruppen.setdefault(wurzel(v), []).append(v)
    return [np.asarray(g) for g in gruppen.values()]


def baeume_aus(abschnitte: list) -> np.ndarray:
    """Jeder Baum der Quelldaten (ein Kronen-Netz plus ein Stamm-Netz) wird zu einer Zeile
    [x, y_fuss, z, krone_mitte_ueber_fuss, krone_radius, krone_halbe_hoehe, r, g, b]
    in Godot-Achsen. Godot setzt daraus Instanzen (Kugelkrone, Stamm) statt der Kegelnetze."""
    staemme = []
    kronen = []
    for name, pos, idx, farbe in abschnitte:
        if art(name) not in ("Tree", "Trunk"):
            continue
        for g in komponenten(pos, idx):
            p = pos[g]
            lo, hi = p.min(axis=0), p.max(axis=0)
            eintrag = ((lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2, lo[1], hi[1],
                       max(hi[0] - lo[0], hi[2] - lo[2]) / 2, farbe)
            (kronen if art(name) == "Tree" else staemme).append(eintrag)
    zeilen = []
    for kx, kz, ky0, ky1, radius, farbe in kronen:
        boden = ky0 - 2.2
        beste = 16.0
        for sx, sz, sy0, _sy1, _r, _f in staemme:
            d = (sx - kx) ** 2 + (sz - kz) ** 2
            if d < beste:
                beste, boden = d, sy0
        zeilen.append([kx, boden, kz, (ky0 + ky1) / 2 - boden, max(radius, 0.6),
                       max((ky1 - ky0) / 2, 0.6), *farbe[:3]])
    return np.asarray(zeilen, dtype=np.float32).reshape(-1, 9)


def giebel_aus(pos: np.ndarray, idx: np.ndarray, altstadt) -> list:
    """Giebel der Satteldaecher in der Altstadt, aus der Dachform: First = hoechste Ecken,
    Traufe = tiefste Ecken; an jedem Firstende liegt ein Giebel, dessen Grundkante die zwei
    Traufecken an diesem Ende bilden. Walmdaecher (First endet weit vor der Traufkante) bleiben
    aus. Je Giebel eine Zeile [x, y_traufe, z, normale_x, normale_z, breite, hoehe]; Godot setzt
    dort einen geschwungenen Barockgiebel (giebel.gd)."""
    if altstadt is None:
        return []
    zeilen = []
    # Die Dachflaechen sind einzelne Vierecke mit eigenen Ecken: erst gleiche Positionen
    # zusammenfuehren (auf 5 cm), dann zusammenhaengende Daecher bilden.
    schluessel = np.round(pos / 0.05).astype(np.int64)
    _, gleich = np.unique(schluessel, axis=0, return_inverse=True)
    gleich = gleich.reshape(-1)
    for g0 in komponenten(np.zeros((gleich.max() + 1, 3)), gleich[idx]):
        g = np.where(np.isin(gleich, g0))[0]
        p = pos[g]
        mitte = p.mean(axis=0)
        if not (altstadt[0] < mitte[0] < altstadt[2] and altstadt[1] < mitte[2] < altstadt[3]):
            continue
        unten_y, oben_y = p[:, 1].min(), p[:, 1].max()
        hoehe = float(oben_y - unten_y)
        if hoehe < 1.8 or hoehe > 12.0:
            continue
        first = p[p[:, 1] > oben_y - 0.25][:, [0, 2]]
        traufe = p[p[:, 1] < unten_y + 0.25][:, [0, 2]]
        if len(first) < 2 or len(traufe) < 4:
            continue
        d = first[:, None, :] - first[None, :, :]
        i, j = np.unravel_index(np.argmax((d ** 2).sum(-1)), (len(first), len(first)))
        a_end, b_end = first[i], first[j]
        achse = b_end - a_end
        flen = float(np.linalg.norm(achse))
        if flen < 2.0:
            continue
        achse /= flen
        quer = np.array([-achse[1], achse[0]])
        lage = (traufe - a_end) @ achse          # Lage der Traufecken entlang des Firsts
        for ende, richtung, grenze in ((a_end, -1.0, lage.min()), (b_end, 1.0, lage.max())):
            am_ende = traufe[np.abs(lage - grenze) < 0.6]
            if len(am_ende) < 2:
                continue
            s_quer = (am_ende - ende) @ quer
            l, r = am_ende[np.argmin(s_quer)], am_ende[np.argmax(s_quer)]
            breite = float(np.linalg.norm(r - l))
            fuss = (l + r) / 2
            # Walmdach: Firstende liegt weit hinter der Traufkante.
            if breite < 3.0 or abs(float((ende - fuss) @ achse)) > 0.9:
                continue
            zeilen.append([fuss[0], unten_y, fuss[1], achse[0] * richtung, achse[1] * richtung,
                           breite, hoehe])
    return zeilen


def dach_details(pos: np.ndarray, idx: np.ndarray) -> list:
    """Dachueberstand und Gauben. pos wird veraendert: die tiefsten Ecken jedes Dachteils
    (die Traufe) ruecken 45 cm nach aussen und 6 cm nach unten, so steht das Dach ueber die
    Wand. Zurueck kommen Gauben als Zeilen [x, y, z, richtung_x, richtung_z]: auf geneigten
    Flaechen (33 bis 52 Grad) hoeher als 1 m ueber der Traufe, mindestens 5 m Abstand,
    hoechstens zwei je Dachteil, nur bei Daechern mit mehr als 40 m2 geneigter Flaeche."""
    gauben = []
    for g in komponenten(pos, idx):
        p = pos[g]
        unten, oben = p[:, 1].min(), p[:, 1].max()
        if oben - unten < 1.5:
            continue
        # Dreiecke dieses Teils: ueber die Ecken zuordnen.
        menge = set(g.tolist())
        tris = [t for t in idx if int(t[0]) in menge]
        tri_pos = pos[np.asarray(tris)]
        n = np.cross(tri_pos[:, 1] - tri_pos[:, 0], tri_pos[:, 2] - tri_pos[:, 0])
        flaeche = np.linalg.norm(n, axis=1) / 2
        n = n / np.maximum(np.linalg.norm(n, axis=1)[:, None], 1e-9)
        n[n[:, 1] < 0] *= -1                       # nach oben zeigen lassen
        neigung = np.degrees(np.arccos(np.clip(n[:, 1], 0, 1)))
        geneigt = (neigung > 33) & (neigung < 52)
        if flaeche[geneigt].sum() < 40.0:
            continue
        mitte = p[:, [0, 2]].mean(axis=0)
        # Gauben vor dem Verschieben der Traufe waehlen.
        gewaehlt = []
        for k in np.argsort(-flaeche):
            if not geneigt[k] or flaeche[k] < 1.5 or len(gewaehlt) >= 2:
                continue
            c = tri_pos[k].mean(axis=0)
            if c[1] < unten + 1.0 or c[1] > oben - 0.8:
                continue
            if any((c[0] - o[0]) ** 2 + (c[2] - o[2]) ** 2 < 25.0 for o in gewaehlt):
                continue
            gewaehlt.append(c)
            richtung = n[k][[0, 2]]
            laenge = float(np.linalg.norm(richtung))
            if laenge < 1e-6:
                gewaehlt.pop()
                continue
            gauben.append([c[0], c[1], c[2], richtung[0] / laenge, richtung[1] / laenge])
        # Traufe: die tiefsten Ecken nach aussen.
        for v in g:
            if pos[v, 1] < unten + 0.2:
                aussen = pos[v, [0, 2]] - mitte
                lg = float(np.linalg.norm(aussen))
                if lg > 1e-6:
                    pos[v, 0] += aussen[0] / lg * 0.45
                    pos[v, 2] += aussen[1] / lg * 0.45
                pos[v, 1] -= 0.06
    return gauben


def main() -> int:
    manifest_pfad = QUELLE / "Sectors" / "manifest.json"
    if not manifest_pfad.exists() or manifest_pfad.stat().st_size < 1000:
        print("manifest.json fehlt oder ist nur ein LFS-Platzhalter: git lfs pull ausfuehren", file=sys.stderr)
        return 1
    manifest = json.loads(manifest_pfad.read_text())
    (ZIEL / "sektoren").mkdir(parents=True, exist_ok=True)
    dachkanten = jva_dachkanten(manifest)
    groesse = manifest["cellSizeCm"] / 100
    # Verschuettete Viertel freilegen (siehe gelaendekorrektur.py). Wege, Autos und Ampeln gehen
    # mit, bevor die Bruecken ihre Hoehen setzen.
    lod = Lod2()
    relief = baue_korrektur(manifest, lod)
    anschluss = brueckenanschluesse(manifest)

    def anschlusshoehe(punkt):
        h = anschluss(punkt)
        return None if h is None else h + float(relief.delta(punkt[0], punkt[1]))

    alle_bruecken = (*BRUECKEN, *kleine_bruecken(anschlusshoehe))
    wehr = karolinenwehr()
    verkehr = json.loads((QUELLE / "Verkehr/verkehr.json").read_text(encoding="utf-8"))
    for weg in verkehr["autos"] + verkehr["passanten"]:
        weg["p"] = verschiebe_flach(relief, weg["p"])
    for ding in verkehr["ampeln"] + verkehr["geparkt"]:
        ding["z"] = int(round(ding["z"] + float(relief.delta(ding["x"] / 100, ding["y"] / 100)) * 100))
    for auto in verkehr["autos"]:
        auto["p"] = verkehr_auf_lechbruecken(verkehr_auf_bruecke(auto["p"]), alle_bruecken)
    for passant in verkehr["passanten"]:
        passant["p"] = verkehr_auf_lechbruecken(verkehr_auf_bruecke(passant["p"], fussweg=True),
                                             alle_bruecken, fussweg=True)
    for bruecke in BRUECKEN:
        if bruecke.bauart in {"corten", "steg"}:
            weg = bruecke.fussweg()
            for laufrichtung in (weg, reversed(weg)):
                verkehr["passanten"].append({"p": [wert for punkt in laufrichtung for wert in punkt]})
    netz = json.loads((QUELLE / "Verkehr/netz.json").read_text(encoding="utf-8"))
    netz["p"] = verkehr_auf_lechbruecken(verkehr_auf_bruecke(verschiebe_flach(relief, netz["p"])), alle_bruecken)
    hartmann, buchung, hartmann_baeume = hartmann_karte()
    katharinen, katharinen_baeume = katharinen_karte()
    breslauer, mittelinseln, strassenbaeume, strassenobjekte = breslauer_karte(
        kreuzungsdecken(manifest, [(strassenpunkt(z), radius) for z, radius in KREUZUNGEN]))
    katharinenachse, platzinseln, uferbaeume, furten = katharinenachse_karte(
        kreuzungsdecken(manifest, KATHARINEN_KREUZUNGEN))
    (ZIEL / "texturen").mkdir(parents=True, exist_ok=True)
    hartmann.speichern(ZIEL / "texturen" / "hartmann_freiflaechen.tga")
    katharinen.speichern(ZIEL / "texturen" / "katharinen_freiflaechen.tga")
    breslauer.speichern(ZIEL / "texturen" / "breslauer_freiflaechen.tga")
    katharinenachse.speichern(ZIEL / "texturen" / "katharinenachse_freiflaechen.tga")
    def gemalte_fahrbahn(x, z):
        ort = katharinenachse_raster(np.array([x, z]))
        return katharinenachse.farbe_an(ort)[:3] in ((30, 32, 34), (24, 26, 28))

    baumdatei = QUELLE / "Geodaten" / "Stadt" / "luftbildbaeume.json"
    luftbildbaeume = json.loads(baumdatei.read_text()) if baumdatei.exists() else []
    luftbild_gesetzt = 0
    fahrbahnfeld = geglaettetes_feld(katharinenachse, ((30, 32, 34), (24, 26, 28)), katharinenachse_raster)

    def ohne_bordstein(x, z):
        # Zur gemalten Fahrbahn kommt der rote Radweg (86, 39, 28): auch dort steht kein Stein.
        return gemalte_fahrbahn(x, z) or katharinenachse.farbe_an(
            katharinenachse_raster(np.array([x, z])))[:3] == (86, 39, 28)

    geparkt = verkehr["geparkt"]
    verkehr["geparkt"] = [a for a in geparkt if hartmann.farbe_an(
        np.array([a["x"], a["y"]]) / 100)[:3] != ASPHALT]
    vor_parker = len(verkehr["geparkt"])
    print("Strassenparker Katharinenvorstadt:", strassenparker(manifest, verkehr))
    print("Spuren an Parkern:", spuren_an_parkern(verkehr))
    # Ohne Ausweichen: ein Wagen vor einem Hindernis weicht in der Simulation nicht aus.
    # Bewusst so gewaehlt; mit Ausweichen fielen rund 70 Parker mehr weg.
    gestrichen, alte = parker_auf_spur_pruefen(verkehr, vor_parker, ausweichen=0.0)
    print(f"Parker auf Fahrlinie geprüft: {gestrichen} neue gestrichen, {alte} alte Kollisionen")
    buchungen,pflanzungen, inseln, objekte, fusswege, platzmarkierungen = {}, {}, {}, {}, {}, {}
    neues_gruen = {tuple(punkt) for punkt, _ in uferbaeume}
    for markierung in furten:
        k = tuple(np.floor(markierung.mean(axis=0) / groesse).astype(int))
        platzmarkierungen.setdefault(k, []).append(markierung)
    for punkt, richtung in buchung:
        k = tuple(np.floor(punkt / groesse).astype(int))
        buchungen.setdefault(k, []).append((punkt, richtung))
    for punkt, baumgroesse in hartmann_baeume + katharinen_baeume + strassenbaeume + uferbaeume:
        k = tuple(np.floor(punkt / groesse).astype(int))
        pflanzungen.setdefault(k, []).append((punkt, baumgroesse))
    for punkt in mittelinseln + platzinseln:
        k = tuple(np.floor(punkt / groesse).astype(int))
        inseln.setdefault(k, []).append(punkt)
    for z, seite, typ in strassenobjekte:
        punkt = strassenpunkt(z, seite)
        richtung = strassenpunkt(z + 0.35, seite) - punkt
        winkel = -np.arctan2(richtung[1], richtung[0]) + (np.pi if seite < 0.0 else 0.0)
        k = tuple(np.floor(punkt / groesse).astype(int))
        objekte.setdefault(k, []).append((punkt, winkel, typ))
    for a, b, seite in [(102, 181, -8.78), (275, 379, 8.53), (430, 486, -8.78),
                        (527, 580, 7.94), (688, 749, -8.53)]:
        weg = [strassenpunkt(z, seite) for z in np.linspace(a, b, 11)]
        k = tuple(np.floor(weg[0] / groesse).astype(int))
        fusswege.setdefault(k, []).append(weg)
    achsen = markierungsachsen(groesse, verkehr)
    ampeln = {}
    for ampel in verkehr["ampeln"]:
        sektor = (int(ampel["x"] // (100 * groesse)), int(ampel["y"] // (100 * groesse)))
        ampeln.setdefault(sektor, []).append(ampel)

    # Echte Haeuser (LoD2) um den Hauptplatz: ein Vorlauf ueber die Sektoren, die
    # sie beruehren, liefert das Gelaende fuer Sockel und Laden und die Putzfarbe
    # der Exporterhaeuser, die sie ersetzen (siehe Tools/lod2_gebaeude.py).
    hecken = heckenplan(manifest, groesse, lod)
    for reihen in hecken.values():
        for h in reihen:
            h[1] = round(h[1] + float(relief.delta(h[0], h[2])), 2)
            h[4] = round(h[4] + float(relief.delta(h[3], h[5])), 2)
    print("Hecken Katharinenvorstadt:", sum(len(v) for v in hecken.values()))
    sg = manifest["cellSizeCm"] / 100
    daecher = []
    for eintrag in manifest["sectors"]:
        daten = json.loads((QUELLE / "Sectors" / eintrag["file"]).read_text())
        daecher += [nach_godot(np.asarray(a["positions"], dtype=np.float64))[np.asarray(a["indices"]).reshape(-1, 3)]
                    for a in daten["sections"] if art(a["name"]) == "Roof"]
    print("Exporterhaeuser:", lod.plane_althaeuser(daecher, wohnzeilen_punkte()))
    boden = []
    for eintrag in manifest["sectors"]:
        b = [v / 100 for v in eintrag["boundsCm"]]
        # Ausdehnung der Grundrissmaske in Metern (RASTER je Pixel). Mit dem alten Faktor 0,25 fehlte
        # den Haeusern oestlich von x = -766 das Gelaende: kein Anheben, Laeden und Fenster ohne Boden.
        if (b[2] < lod.x0 or b[0] > lod.x0 + lod.b * LOD2_RASTER or b[3] < lod.z0
                or b[1] > lod.z0 + lod.h * LOD2_RASTER):
            continue
        daten = json.loads((QUELLE / "Sectors" / eintrag["file"]).read_text())
        for a in daten["sections"]:
            if art(a["name"]) not in ("Ground", "Plaza", "Road", "Sidewalk", "Gehweg", "Wall"):
                continue
            pos = nach_godot(np.asarray(a["positions"], dtype=np.float64))
            idx = np.asarray(a["indices"], dtype=np.int32)
            if art(a["name"]) == "Wall":
                lod.filtere("Wall", [round(float(x), 4) for x in a["color"][:3]], pos, idx)
            else:
                boden.append(pos[idx.reshape(-1, 3)])
    for flaeche in boden:
        flaeche[:, :, 1] += relief.delta(flaeche[:, :, 0], flaeche[:, :, 2])
    echte = baue_lod2(lod, Gelaende(np.concatenate(boden)), sg)
    orte = json.loads((QUELLE / "Orte" / "orte.json").read_text())
    a = orte.get("altstadt")
    altstadt = (min(a[0], a[2]) / 100, min(a[1], a[3]) / 100, max(a[0], a[2]) / 100,
                max(a[1], a[3]) / 100) if a else None

    verzeichnis = []
    summe_msh = summe_col = dreiecke = 0
    ufer = plane_ufer(manifest, alle_bruecken, wehr)
    gruen = stadtgruen_abfrage()
    print("Uferecken geglaettet:", len(ufer))
    for eintrag in manifest["sectors"]:
        daten = json.loads((QUELLE / "Sectors" / eintrag["file"]).read_text())
        daten["sections"] = gruenflaechen_teilen(daten["sections"], gruen, ufer)
        abschnitte = []
        kollision = []
        baeume = []
        bodenstuecke = []
        daten_kronen = []   # Kronen der Datenbaeume: nur als Abstand fuer neue Pflanzungen
        wiesen = []
        hindernisse = []
        kronen, breslauer_objekte = [], []
        strassen = []
        untergrund, gehwege = [], []
        k = tuple(eintrag["index"])
        b = eintrag["boundsCm"]
        grenzen = np.asarray(b) / 100
        # Nur die Decks dieses einen Sektors stehen in den Sektordaten. Alle uebrigen baut
        # das Spiel aus Godot/strecke/bruecken.json (Tools/baue_bruecken.py) samt Rampen und
        # wiederhergestelltem Belag. Hier ausgegeben, staenden sie doppelt.
        bruecken = [p for p in alle_bruecken if p.sektor(groesse) == k == (-1, -1)]
        schnitte = [p for p in alle_bruecken if np.all(p.grenzen[:2] <= grenzen[2:])
                    and np.all(p.grenzen[2:] >= grenzen[:2])]
        baumquellen = []
        strassen_netze = []   # (pos, idx) der Fahrbahnen fuer die Bordsteine
        gauben_zeilen = []
        giebel_zeilen = []
        # Strassenflaechen des Sektors vorab: fuer Bordsteine und um Gehwege auf der Fahrbahn
        # zu entfernen (die Quelldaten legen Gehwegstreifen teils quer ueber die Strasse).
        vorab = []
        for a in daten["sections"]:
            if art(a["name"]) == "Road":
                vp = nach_godot(np.asarray(a["positions"], dtype=np.float64))
                vorab.append((vp, np.asarray(a["indices"], dtype=np.int32)))
        strassenraster = Flaechenraster(vorab)
        # Fahrbahn mit geschlossenen Fugen, wie sie unten gebaut wird: Massstab fuer Gehwege.
        zu = [(p.copy(), i.copy()) for p, i in vorab]
        for p, i in zu:
            fahrbahnspalten_schliessen(p, i, strassenraster)
        geschlossen = Flaechenraster(vorab + zu)
        with open(ZIEL / "sektoren" / f"{eintrag['id']}.msh", "wb") as msh:
            for a in daten["sections"]:
                abschnittsart = art(a["name"])
                pos = a["godot"] if "godot" in a else nach_godot(np.asarray(a["positions"], dtype=np.float64))
                idx = np.asarray(a["indices"], dtype=np.int32)
                if len(idx) % 3 or idx.max(initial=-1) >= len(pos):
                    raise ValueError(f"{eintrag['id']}/{a['name']}: Indizes passen nicht zu den Ecken")
                if art(a["name"]) in ("Gehweg", "Sidewalk") and vorab:
                    pos, idx = gehwege_bereinigen(pos, idx, geschlossen, gemalte_fahrbahn, fahrbahnfeld)
                    if not len(idx):
                        continue
                relief_anwenden(relief, a["name"], pos, idx)
                lod.ebne_dach(abschnittsart, pos)
                if art(a["name"]) == "Roof":
                    # Barockgiebel und Gauben nur auf Exporterhaeusern ausserhalb des LoD2.
                    giebel_zeilen.extend(z for z in giebel_aus(pos, idx.reshape(-1, 3), altstadt)
                                         if not lod.entfaellt(z[0], z[2])[0])
                    gauben_zeilen.extend(z for z in dach_details(pos, idx.reshape(-1, 3))
                                         if not lod.entfaellt(z[0], z[2])[0])
                if art(a["name"]) == "Road":
                    fahrbahnspalten_schliessen(pos, idx, strassenraster)
                    strassen_netze.append((pos.copy(), idx.copy()))
                idx = np.ascontiguousarray(idx.reshape(-1, 3)[:, [0, 2, 1]]).reshape(-1)
                if abschnittsart == "Ground":
                    freie_pflasterkanten(pos)
                    if vorab:
                        # Gelaende unter der Fahrbahn absenken: Es lag stellenweise 3 cm ueber
                        # dem Asphalt und stach als heller, treppiger Streifen hindurch.
                        for v in range(len(pos)):
                            if strassenraster.enthaelt(pos[v, 0], pos[v, 2]) or gemalte_fahrbahn(pos[v, 0], pos[v, 2]):
                                pos[v, 1] -= 0.15
                if eintrag["id"] in {"S_N2_N2", "S_N2_N1", "S_N1_P1"} and abschnittsart in {"Ground", "Rail"}:
                    bahneinschnitte(pos)
                if abschnittsart == "Water" and eintrag["id"] == BRUECKENSEKTOR:
                    wasser_am_brueckenkopf(pos, wehr)
                elif abschnittsart == "Roof" and eintrag["id"] in JVA_DACHSEKTOREN:
                    pos, idx = jva_walmdach(pos, idx, dachkanten)
                elif abschnittsart == "Tree":
                    # Die Datenbaeume stellt moebel.gd als Modelle an ihre Staemme;
                    # die Kronen merken wir uns nur als Abstand fuer neue Pflanzungen.
                    pos, idx, neue_kronen = extrahiere_kronen(pos, idx, a["color"][1] <= a["color"][0])
                    daten_kronen.extend(neue_kronen)
                    if len(idx) == 0:
                        continue
                if eintrag["id"] in PLATANENSCHULE_SEKTOREN and abschnittsart in {
                    "Roof", "Wall", "Gesims", "Kamin", "Sockel", "Tuer"
                }:
                    platanenschule_dachprofil(pos)
                if eintrag["id"] == "S_N4_P0" and abschnittsart in {
                    "Roof", "Wall", "Gesims", "Sockel", "Kamin", "Tuer"
                }:
                    idx = pflege_altbau_entfernen(pos, idx)
                    if not len(idx):
                        continue
                if eintrag["id"] == "S_N2_P2" and abschnittsart in {"Roof", "Kamin", "Sockel", "Tuer"}:
                    idx = katharinenschule_altes_dach_entfernen(pos, idx)
                    if not len(idx):
                        continue
                if eintrag["id"] in {"S_N3_P0", "S_N4_P0"} and abschnittsart in {
                    "Roof", "Wall", "Kamin", "Sockel", "Tuer", "Gesims"
                }:
                    hartmann_flachdaecher(pos)
                if abschnittsart in {"Road", "Gehweg", "Sidewalk"}:
                    if eintrag["id"] == BRUECKENSEKTOR:
                        idx = entferne_versunkene_fahrbahn(pos, idx)
                    for bruecke in schnitte:
                        idx = bruecke.entferne_flaechen(pos, idx)
                    if not len(idx):
                        continue
                farbe_c = [round(float(x), 4) for x in a["color"][:3]]
                # Echte Haeuser (LoD2) ersetzen hier die Kastenhaeuser des Exporters.
                idx = lod.filtere(abschnittsart, farbe_c, pos, idx)
                if not len(idx):
                    continue
                if abschnittsart == "Wall":
                    farbe_c = naturputz(farbe_c, f"{eintrag['id']}{a['name']}", False)
                uvs = None
                if abschnittsart == "Wall" and "uvs" in a:
                    uvs = np.asarray(a["uvs"], dtype=np.float32)
                    if uvs.size != len(pos) * 2:
                        raise ValueError(f"{eintrag['id']}/{a['name']}: UVs passen nicht zu den Ecken")
                elif abschnittsart == "Laden":
                    uvs = laden_uvs(pos, idx)
                for teil_art, teil_idx in teile_nach_art(a["name"], pos, idx):
                    msh.write(pos.tobytes())
                    msh.write(teil_idx.tobytes())
                    meta = {"n": a["name"], "a": teil_art, "c": farbe_c, "v": len(pos), "i": len(teil_idx)}
                    if uvs is not None:
                        msh.write(uvs.tobytes())
                        meta["uv"] = True
                    abschnitte.append(meta)
                dreiecke += len(idx) // 3
                if abschnittsart == "Trunk":
                    baeume += baeume_aus_staemmen(pos, idx.reshape(-1, 3)[:, [0, 2, 1]].reshape(-1))
                if abschnittsart in KOLLISION:  # Giebel stecken im Sockel-Namen
                    kollision.append(pos[idx])
                if abschnittsart == "Ground":
                    bodenstuecke.append(pos[idx].reshape(-1, 3, 3))
                if abschnittsart == "Ground" and a["color"][1] > a["color"][2]:
                    wiesen.append(pos[idx].reshape(-1, 3, 3))
                elif abschnittsart in FREIHALTEN:
                    hindernisse.append(pos[idx].reshape(-1, 3, 3))
                if abschnittsart == "Road":
                    strassen.append(hindernisse[-1])
                if (k in ampeln or k in buchungen or k in pflanzungen or k in inseln
                        or k in objekte or k in fusswege or k in platzmarkierungen) and abschnittsart in {
                    "Ground", "Road", "Plaza", "Sidewalk", "Gehweg"
                }:
                    flaeche = kollision[-1].reshape(-1, 3, 3)
                    untergrund.append(flaeche)
                    if abschnittsart in {"Sidewalk", "Gehweg"}:
                        gehwege.append(flaeche)
            for teil_art, farbe_c, pos, idx in echte.get(tuple(eintrag["index"]), []):
                msh.write(pos.tobytes())
                msh.write(idx.tobytes())
                abschnitte.append({"n": "LoD2_" + teil_art, "a": teil_art, "c": farbe_c,
                                   "v": len(pos), "i": len(idx)})
                dreiecke += len(idx) // 3
                if teil_art in KOLLISION:
                    kollision.append(pos[idx])
                    hindernisse.append(pos[idx].reshape(-1, 3, 3))
            brueckendecks = [(bruecke.name, bruecke.streifen()) for bruecke in bruecken]
            if eintrag["id"] == BRUECKENSEKTOR:
                brueckendecks.append(("Karolinenbruecke", fahrbahnstreifen()))
            for brueckenname, streifen in brueckendecks:
                for name, pos, idx, farbe in streifen:
                    msh.write(pos.tobytes())
                    msh.write(idx.tobytes())
                    abschnitte.append({"n": brueckenname + "_" + name, "a": name, "c": farbe,
                                        "v": len(pos), "i": len(idx)})
                    kollision.append(pos[idx])
                    flaeche = kollision[-1].reshape(-1, 3, 3)
                    hindernisse.append(flaeche)
                    untergrund.append(flaeche)
                    if name == "Road":
                        strassen.append(flaeche)
                    elif name in {"Gehweg", "Stegdeck", "Holzsteg"}:
                        gehwege.append(flaeche)
                    dreiecke += len(idx) // 3
            fahrbahn = hoehenabfrage(strassen) if k in achsen or k in ampeln or k in pflanzungen else None
            bodenhoehe = hoehenabfrage(untergrund)
            if k in ampeln:
                positioniere_ampeln(ampeln[k], fahrbahn, bodenhoehe, hoehenabfrage(gehwege))
            if k in buchungen:
                stelle_parkautos(verkehr, hartmann, buchungen[k], bodenhoehe)
            for punkt, baumgroesse in pflanzungen.get(k, []):
                if tuple(punkt) in neues_gruen and (fahrbahn(punkt) is not None or
                        katharinenachse.farbe_an(katharinenachse_raster(punkt))[:3] in {FAHRBAHN, FLICKEN}):
                    continue
                h = bodenhoehe(punkt)
                if h is None or any(np.linalg.norm(punkt - np.array([krone[0], krone[2]])) < 3.5
                                    for krone in kronen + daten_kronen):
                    continue
                kronen.append([round(punkt[0], 3), round(h + baumgroesse * 0.44, 3),
                               round(punkt[1], 3), baumgroesse * 0.86, baumgroesse, baumgroesse, False])
            for punkt, winkel, typ in objekte.get(k, []):
                h = bodenhoehe(punkt)
                if h is not None:
                    breslauer_objekte.append([round(punkt[0], 3), round(h, 3),
                                              round(punkt[1], 3), round(winkel, 5), typ])
            for weg in fusswege.get(k, []):
                hoehen = [bodenhoehe(p) for p in weg]
                if all(h is not None for h in hoehen):
                    punkte = [[round(p[0] * 100), round(p[1] * 100), round(h * 100)]
                              for p, h in zip(weg, hoehen)]
                    for strecke in (punkte, reversed(punkte)):
                        verkehr["passanten"].append({"p": [wert for p in strecke for wert in p]})
            for name, (pos, idx) in (
                ("Leitlinien", zeichne_markierungen(achsen.get(k, []), fahrbahn)),
                ("FurtenUndSpuren", zeichne_furten(platzmarkierungen.get(k, []), bodenhoehe)),
            ):
                if idx.size:
                    msh.write(pos.tobytes())
                    msh.write(idx.tobytes())
                    abschnitte.append({"n": name, "a": "Markierung", "c": [1, 1, 1],
                                        "v": len(pos), "i": len(idx)})
                    dreiecke += len(idx) // 3
            b = eintrag["boundsCm"]
            kanten = bordsteine(strassen_netze, (b[0] / 100, b[1] / 100, b[2] / 100, b[3] / 100), altstadt,
                                raster=strassenraster, gemalt=ohne_bordstein)
            if kanten is not None:
                bpos, bidx = kanten
                msh.write(bpos.tobytes())
                msh.write(bidx.tobytes())
                abschnitte.append({"n": "Bordstein_0", "a": "Bordstein", "c": [0.42, 0.42, 0.40],
                                   "v": len(bpos), "i": len(bidx)})
                dreiecke += len(bidx) // 3
        gauben = np.asarray(gauben_zeilen, dtype=np.float32).reshape(-1, 5)
        (ZIEL / "sektoren" / f"{eintrag['id']}.gauben").write_bytes(gauben.tobytes())
        giebel = np.asarray(giebel_zeilen, dtype=np.float32).reshape(-1, 7)
        (ZIEL / "sektoren" / f"{eintrag['id']}.giebel").write_bytes(giebel.tobytes())
        baumreihen = baeume_aus(baumquellen)   # leer: die Datenbaeume stellt moebel.gd
        (ZIEL / "sektoren" / f"{eintrag['id']}.baeume").write_bytes(baumreihen.tobytes())
        flaechen = np.concatenate(kollision) if kollision else np.zeros((0, 3), np.float32)
        (ZIEL / "sektoren" / f"{eintrag['id']}.col").write_bytes(flaechen.tobytes())
        summe_msh += (ZIEL / "sektoren" / f"{eintrag['id']}.msh").stat().st_size
        summe_col += flaechen.nbytes
        wiesenstreuung = []
        for punkt in wiesenpunkte(wiesen, hindernisse, eintrag):
            ort = np.asarray(punkt)[[0, 2]]
            farbe = katharinenachse.farbe_an(katharinenachse_raster(ort))
            if not farbe[3]:
                farbe = hartmann.farbe_an(ort)
            if not farbe[3]:
                farbe = katharinen.farbe_an(ort)
            if not farbe[3]:
                farbe = breslauer.farbe_an(breslauer_raster(ort))
            if not farbe[3] or farbe[:3] in {RASEN, ACKER, INSEL}:
                wiesenstreuung.append(punkt)
        for punkt in inseln.get(k, []):
            h = bodenhoehe(punkt)
            if h is not None:
                wiesenstreuung.append([round(punkt[0], 3), round(h, 3), round(punkt[1], 3)])
        # Baeume aus dem Luftbild, wo die Daten keine haben: nur auf freiem, unbemaltem Boden.
        b = eintrag["boundsCm"]
        kandidaten = [q for q in luftbildbaeume if b[0] <= q[0] * 100 < b[2] and b[1] <= q[1] * 100 < b[3]]
        if kandidaten and bodenstuecke:
            boden_an, sperre = hoehenabfrage(bodenstuecke), hoehenabfrage(hindernisse)
            stehend = [(q[0], q[2]) for q in baeume] + [(q[0], q[2]) for q in kronen]
            for x, z, wuchs, t in kandidaten:
                if any((x - sx) ** 2 + (z - sz) ** 2 < 36.0 for sx, sz in stehend):
                    continue
                ort = np.array([x, z])
                farben = [karte.farbe_an(o) for karte, o in (
                    (katharinenachse, katharinenachse_raster(ort)), (hartmann, ort), (katharinen, ort),
                    (breslauer, breslauer_raster(ort)))]
                if any(f[3] and f[:3] not in {RASEN, INSEL} for f in farben):
                    continue
                if any(sperre(ort + np.array(d)) is not None for d in
                       ((0, 0), (1.9, 0), (-1.9, 0), (0, 1.9), (0, -1.9), (1.3, 1.3), (-1.3, 1.3), (1.3, -1.3), (-1.3, -1.3))):
                    continue
                h = boden_an(ort)
                if h is None:
                    continue
                stehend.append((x, z))
                baeume.append([x, round(float(h) + 0.15, 2), z, wuchs, t])
                luftbild_gesetzt += 1
        sektor_info = {"id": eintrag["id"], "index": eintrag["index"],
                       "grenzen": [b[0] / 100, b[1] / 100, b[2] / 100, b[3] / 100],
                       "kollision_ecken": int(len(flaechen)), "abschnitte": abschnitte,
                       "wiese": wiesenstreuung, "kronen": kronen, "baeume": baeume,
                       "baumreihen": int(len(baumreihen)), "gauben": int(len(gauben)),
                       "giebel": int(len(giebel))}
        if breslauer_objekte:
            sektor_info["breslauer_objekte"] = breslauer_objekte
        if k in hecken:
            sektor_info["hecken"] = hecken[k]
        if bruecken:
            sektor_info["lechbruecken"] = [bruecke.profil() for bruecke in bruecken]
        if eintrag["id"] == BRUECKENSEKTOR:
            sektor_info["karolinenbruecke"] = brueckenprofil()
            sektor_info["karolinenbruecke"]["ufer"] = np.round(uferkante_ost(), 2).tolist()
            sektor_info["karolinenbruecke"]["wehr"] = wehr.round(2).tolist()
        verzeichnis.append(sektor_info)

    spawn = manifest["spawn"]
    (ZIEL / "sektoren.json").write_text(json.dumps({
        "sektorgroesse": manifest["cellSizeCm"] / 100,
        "spawn": {"name": spawn["name"], "x": spawn["x"] / 100,
                  "y": spawn["z"] / 100 + (float(relief.delta(spawn["x"] / 100, spawn["y"] / 100))
                                           if relief is not None else 0.0),
                  "z": spawn["y"] / 100, "blick": spawn.get("blick", 0)},
        "sektoren": verzeichnis}, separators=(",", ":")))

    # Erst die fertigen, bereits verbreiterten Asphaltflächen prüfen.
    # Die Korrektur behält die Indizes der übrigen Importwerkzeuge bei.
    import bordsteine as bordpruefung
    bordpruefung.speichern(bordpruefung.pruefe(ZIEL), ZIEL.parent / "strecke" / "bordsteine.json")
    import gehwegwangen
    bordpruefung.speichern(gehwegwangen.pruefe(ZIEL), ZIEL.parent / "strecke" / "gehwegwangen.json")

    # Der Gleiseinschnitt zaehlt Abschnitte und Dreiecke der Sektoren ab: nach jeder
    # Umwandlung neu erzeugen, sonst schneidet er in Hauswaende statt ins Gelaende.
    import baue_bahneinschnitt
    (ZIEL.parent / "strecke" / "einschnitt.json").write_text(
        json.dumps(baue_bahneinschnitt.erstelle(WURZEL), separators=(",", ":")), encoding="utf8")
    print("Bahneinschnitt neu erzeugt")
    print("Baeume aus dem Luftbild:", luftbild_gesetzt, "von", len(luftbildbaeume))

    # Kleine Datensaetze unveraendert mitnehmen; die Skripte lesen sie aus res://daten.
    for datei in ("Orte/orte.json", "Fahrzeug/wagen.json",
                  "Story/drehbuch.json", "Story/missionen.json"):
        shutil.copy(QUELLE / datei, ZIEL / Path(datei).name)
    (ZIEL / "verkehr.json").write_text(json.dumps(verkehr, separators=(",", ":")), encoding="utf-8")
    (ZIEL / "netz.json").write_text(json.dumps(netz, separators=(",", ":")), encoding="utf-8")

    # Karte: die kleine Vorlage (3 m je Pixel) reicht fuer Mini- und Vollkarte.
    karte = QUELLE / "Karte" / "karte-klein.png"
    if karte.stat().st_size > 1000:
        shutil.copy(karte, ZIEL / "karte.png")
        shutil.copy(QUELLE / "Karte" / "karte.json", ZIEL / "karte.json")
    else:
        print("Karte fehlt (git lfs pull --include='Content/SourceData/Karte/**')")

    texturen = ZIEL / "texturen"
    texturen.mkdir(parents=True, exist_ok=True)
    dateien = [f"T_{name}_D.png" for name in STADTTEXTUREN]
    dateien.extend(f"T_{name}_N.png" for name in ("Asphalt_Real", "Gehweg", "Ziegel"))
    for datei in dateien:
        shutil.copy(WURZEL / "Tools" / "Texturen" / datei, texturen / datei)

    # Klaenge (Schuesse, Motor, Sirene ...): gerechnet bzw. aus Tools/Sounds.
    (ZIEL / "ton").mkdir(parents=True, exist_ok=True)
    for wav in sorted((WURZEL / "Tools" / "Sounds").glob("*.wav")):
        shutil.copy(wav, ZIEL / "ton" / wav.name)

    # Modelle (Panzer, Hubschrauber, Insasse): Godot importiert FBX selbst. Liegt nur
    # der LFS-Platzhalter da (git lfs pull fehlt), wird die Datei uebersprungen.
    (ZIEL / "modelle").mkdir(parents=True, exist_ok=True)
    fehlend = []
    # Baeume aus Tools/baue_baeume.py (Blender): GLB mit eingebetteter Blatttextur.
    # ... und Wahrzeichen wie der Marienbrunnen (Tools/baue_brunnen.py).
    for glb in sorted(list((WURZEL / "Tools" / "Modelle").glob("Baum_*.glb"))
                      + list((WURZEL / "Tools" / "Modelle").glob("Brunnen_*.glb"))
                      + list((WURZEL / "Tools" / "Modelle").glob("Platz_*.glb"))
                      + list((WURZEL / "Tools" / "Modelle").glob("Rollstuhl*.glb"))
                      + list((WURZEL / "Tools" / "Modelle").glob("Strauch*.glb"))
                      + list((WURZEL / "Tools" / "Modelle").glob("Heli_*.glb"))):
        shutil.copy(glb, ZIEL / "modelle" / glb.name)
    # Menschen aus Tools/baue_menschen.py (MPFB) und ihre Bewegungen (uebertrage_animationen.py).
    (ZIEL / "modelle" / "Menschen").mkdir(parents=True, exist_ok=True)
    for glb in sorted((WURZEL / "Tools" / "Modelle" / "Menschen").glob("*.glb")):
        menschenform.modell(glb, ZIEL / "modelle" / "Menschen" / glb.name)
    for fbx in sorted((WURZEL / "Tools" / "Modelle").glob("*.fbx")):
        if fbx.stat().st_size < 1000:
            fehlend.append(fbx.name)
            continue
        shutil.copy(fbx, ZIEL / "modelle" / fbx.name)
    # Umrisse des neuen Autos (aus der Konstruktionszeichnung, Tools/baue_auto_profil.py).
    # Mit OpenRouter erzeugter Ton (Sprache, Musik, Radio, Atmosphaere; Tools/erzeuge_*.py),
    # im Repository unter Content/SourceData/Generiert, damit er nicht noch einmal bezahlt wird.
    generiert = QUELLE / "Generiert"
    if generiert.exists():
        for ordner in sorted(p for p in generiert.iterdir() if p.is_dir()):
            ziel_ordner = ZIEL / ordner.name
            ziel_ordner.mkdir(parents=True, exist_ok=True)
            for datei in ordner.iterdir():
                if datei.is_file() and datei.stat().st_size > 1000:
                    shutil.copy(datei, ziel_ordner / datei.name)
    # Dazu die weiteren Modelle (Tools/baue_auto_modelle.py): auto_profil_<modell>.json.
    for profil in sorted((WURZEL / "Tools" / "Modelle").glob("auto_profil*.json")):
        shutil.copy(profil, ZIEL / profil.name)

    # Menschenfiguren (Quaternius, CC0) mit allen Animationen im Rig.
    for rel in ("People/Casual/Casual.fbx", "People/Worker/Worker.fbx", "Waffen/Pistol.glb",
                "Waffen/Smg.glb", "Waffen/Shotgun.glb", "Waffen/RocketLauncher.glb"):
        quelle = QUELLE / rel
        if quelle.stat().st_size > 1000:
            shutil.copy(quelle, ZIEL / "modelle" / quelle.name)
        else:
            fehlend.append(quelle.name)
    if fehlend:
        print("Modelle fehlen (git lfs pull --include='Tools/Modelle/**'): " + ", ".join(fehlend))

    print(f"{len(verzeichnis)} Sektoren, {dreiecke} Dreiecke, "
          f"Netze {summe_msh / 1e6:.1f} MB, Kollision {summe_col / 1e6:.1f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
