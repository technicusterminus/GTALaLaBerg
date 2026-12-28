"""Bodenabstand im konvertierten Stadtmodell suchen. Keine Änderungen an der Karte.

Die Datei enthält die Herkunft jeder Probe. Spätere Schnitte, eigene Bauteile,
Fahrspuren und Radfederung sind Gegenstand der ergänzenden Spielprüfung.
"""
import argparse
from collections import Counter
import json
from pathlib import Path

import numpy as np


DATEN = Path(__file__).resolve().parents[1] / "Godot/daten"
BELAG = ("Ground", "Road", "Plaza", "Gehweg", "Sidewalk", "Brueckenradweg", "Stegdeck")



def netze(e):
    name = DATEN / "sektoren" / e["id"]
    raw = name.with_suffix(".msh").read_bytes()
    offset = 0
    for nr, a in enumerate(e["abschnitte"]):
        v, i = a["v"], a["i"]
        pos = np.frombuffer(raw, "<f4", 3*v, offset).reshape(-1, 3)
        idx = np.frombuffer(raw, "<i4", i, offset + 12*v)
        offset += 12*v + 4*i + (8*v if a.get("uv") else 0)
        if i % 3 or not np.isfinite(pos).all() or (i and (idx.min() < 0 or idx.max() >= v)):
            raise ValueError(f"{name}, Abschnitt {nr} ungültig")
        if a["n"] == "LoD2_Sockel":
            # quader_band erzeugt 8 Punkte und 6 Dreiecke pro Sockelband.
            # Die sechs anders aufgebauten Abschnitte sind Turmzier, z.B.
            # am Kirchturm in der Altstadt. Sie haben keinen Bodenkontakt.
            if v % 8 == 0 and i == v//8*18:
                yield nr, "Sockel", pos.reshape(-1, 8, 3)
            elif v % 11 or i != v//11*27:
                raise ValueError(f"{name}, unerwartetes Sockelband {nr}")
        if i and a["a"] in BELAG:
            yield nr, a["a"], pos[idx].reshape(-1, 3, 3)
    if offset != len(raw):
        raise ValueError(f"Falsche Netzlänge {name}")
    n = e["kollision_ecken"]
    if n:
        fl = np.fromfile(name.with_suffix(".col"), "<f4")
        if fl.size != 3*n or n % 3 or not np.isfinite(fl).all():
            raise ValueError(f"Ungültige Kollision {name}")


def proben(sektoren, verkehr):
    ids, punkte, boden, typen = [], [], [], []
    for e in sektoren:
        for nr, art, d in netze(e):
            if art in BELAG:
                boden.append(d)
                typen.extend([BELAG.index(art)]*len(d))
            else:
                # quader_band in lod2_gebaeude.py. Die Punkte 0 und 1
                # bilden die echte Unterkante. Fenster, Giebel und obere
                # Geschosse gehen nicht als schwebende Fundamente ein.
                # Nur die 10 cm vorspringenden Fundamente. Vordach
                # (2,20 m) und Schallöffnungen (2 cm) heißen auch Sockel.
                tiefe = np.linalg.norm(d[:, 0]-d[:, 6], axis=1)
                for i in np.flatnonzero(np.abs(tiefe-.1)<.001):
                    band = d[i]
                    for j, t in enumerate((.1, .5, .9)):
                        ids.append(f"Wand/{e['id']}/{nr}/{i}/{j}")
                        punkte.append(band[0]*(1-t) + band[1]*t)
    for i, p in enumerate(verkehr["geparkt"]):
        ids.append(f"Park/{i}")
        punkte.append([p[k]/100 for k in ("x", "z", "y")])
    for i, a in enumerate(verkehr["autos"]):
        for j, p in enumerate(np.array(a["p"]).reshape(-1, 3)):
            ids.append(f"Route/{i}/{j}")
            punkte.append(p[[0, 2, 1]]/100)
    return ids, np.asarray(punkte, float), np.concatenate(boden), np.array(typen)


def schnitt(punkte, boden, typen):
    # 8-m-Raster. Ein Dreieck wird in allen berührten Zellen geprüft,
    # auch an Sektorgrenzen. Nur die Höhen selbst sind interpoliert.
    xz = punkte[:, [0, 2]]
    raster = np.floor(xz/8).astype(np.int64)
    schluessel = raster[:, 0]*100000 + raster[:, 1]
    folge = np.argsort(schluessel)
    sortiert = schluessel[folge]
    oben = np.full((len(xz), len(BELAG)), -np.inf)
    unten = np.full_like(oben, np.inf)
    steil = np.zeros(len(xz), bool)
    for start in range(0, len(boden), 12000):
        d = boden[start:start+12000].astype(float)
        fl = d[:, :, [0, 2]]
        lo = np.floor(fl.min(axis=1)/8).astype(np.int64)
        span = np.floor(fl.max(axis=1)/8).astype(np.int64) - lo + 1
        groesse = span.prod(axis=1)
        tri = np.repeat(np.arange(len(d)), groesse)
        k = np.arange(len(tri)) - (groesse.cumsum() - groesse)[tri]
        zellen = (lo[tri, 0] + k//span[tri, 1])*100000 + lo[tri, 1] + k%span[tri, 1]
        l = np.searchsorted(sortiert, zellen)
        n = np.searchsorted(sortiert, zellen, "right")-l
        i = folge[np.arange(n.sum()) + np.repeat(l+n-n.cumsum(), n)]
        j = np.repeat(tri, n)
        a, b, c = d.transpose(1, 0, 2)
        normal = np.cross(b-a, c-a)
        ok = np.abs(normal[j, 1]) > 1e-8
        i, j = i[ok], j[ok]
        x, z = (punkte[i] - a[j])[:, [0, 2]].T
        u = b-a
        v = c-a
        s = (z*v[j, 0]-x*v[j, 2])/normal[j, 1]
        t = (x*u[j, 2]-z*u[j, 0])/normal[j, 1]
        innen = (s >= -1e-6) & (t >= -1e-6) & (s+t <= 1.000001)
        flach = np.abs(normal[:, 1]) >= .7*np.linalg.norm(normal, axis=1)
        steil[i[innen & ~flach[j]]] = True
        maske = innen & flach[j]
        hoehe = (a[j, 1] + s*u[j, 1] + t*v[j, 1])[maske]
        ix = (i[maske], typen[start+j[maske]])
        np.maximum.at(oben, ix, hoehe)
        np.minimum.at(unten, ix, hoehe)
    return oben, unten, steil


def selbsttest():
    basis = np.array([[0, 1, 0], [8, 1, 0], [0, 1, 8]], float)
    dach = basis + [0, 4, 0]
    dach[1, 1] += 2
    punkte = np.array([[2, 6, 2], [8, 8, 0], [7, 1, 7]], float)
    oben, unten, _ = schnitt(punkte, np.array([basis, dach]), np.array([0, 1]))
    np.testing.assert_allclose(oben[:2, 1], [5.5, 7.0])
    np.testing.assert_allclose(unten[:2, 0], [1, 1])
    if np.isfinite(oben[2]).any():
        raise ValueError("Punkt außerhalb des Dreiecks erhielt eine Höhe")


def anbau(p, zusatz):
    # Die Johann-Arnold-Straße hat im Spiel zusätzliche Stützmauern.
    # Wegen des Fassadenversatzes nur als Hinweis, keine automatische Freigabe.
    a = zusatz[:, [0, 2]]
    d = zusatz[:, [3, 5]] - a
    t = ((p[[0, 2]]-a)*d).sum(axis=1)/np.maximum((d*d).sum(axis=1), 1e-8)
    q = a + t.clip(0, 1)[:, None]*d
    return np.any((np.linalg.norm(p[[0, 2]]-q, axis=1) < .25) &
                  (np.abs(zusatz[:, 1]-p[1])<.15))


def pruefen():
    sektoren = json.loads((DATEN/"sektoren.json").read_text("utf8"))["sektoren"]
    if len(sektoren) != 90 or len({e["id"] for e in sektoren}) != 90:
        raise ValueError("Es werden 90 verschiedene Sektoren erwartet")
    verkehr = json.loads((DATEN/"verkehr.json").read_text("utf8"))
    ids, punkte, boden, typen = proben(sektoren, verkehr)
    oben, unten, steil = schnitt(punkte, boden, typen)
    zusatz = np.asarray(json.loads((DATEN.parent/"strecke/arnoldsockel.json").read_text("utf8")))
    anzahl, funde = Counter(), []
    for i, name in enumerate(ids):
        art = name.split("/")[0]
        x, y, z = punkte[i]
        # Fahrspuren auf dem Straßenbelag prüfen. Wo zwei Ebenen
        # existieren, verbietet sich jeder pauschale Höhenversatz.
        j = 1 if art == "Route" and np.isfinite(oben[i, 1]) else int(oben[i].argmax())
        h = oben[i, j]
        if not np.isfinite(h):
            grund = "zu steil" if steil[i] else "Boden fehlt im Ausgangsnetz"
        elif oben[i].max()-unten[i].min() > .65:
            grund = "mehrere Ebenen"
        elif y-h > (.20 if art == "Wand" else .25):
            if art == "Wand":
                grund = "Zusatzsockel prüfen" if anbau(punkte[i], zusatz) else "Unterkante über Belag"
            elif art == "Route" and j != 1:
                grund = "Fahrbahn im Ausgangsnetz fehlt"
            else:
                grund = "Ausgangshöhe über Belag"
        else:
            anzahl[art + " unauffällig"] += 1
            continue
        anzahl[art + " " + grund] += 1
        funde.append(dict(id=name, xyz=np.round([x, y, z], 3).tolist(), grund=grund,
                          belag=BELAG[j] if np.isfinite(h) else None,
                          abstand_m=round(y-h, 3) if np.isfinite(h) else None))
    # Kollision unabhängig vom sichtbaren Belag messen. Ein zweites
    # Niveau kann ein Brückenüberbau oder Dach sein, kein Ersatzboden.
    if funde:
        koll = np.concatenate([
            np.fromfile(DATEN/"sektoren"/(e["id"]+".col"), "<f4").reshape(-1, 3, 3)
            for e in sektoren if e["kollision_ecken"]])
        p = np.array([s["xyz"] for s in funde])
        hoch, tief, _ = schnitt(p, koll, np.zeros(len(koll), dtype=np.int8))
        for s, h, t in zip(funde, hoch[:, 0], tief[:, 0]):
            if np.isfinite(h):
                s["kollision_oben_m"] = round(h, 3)
                s["kollision_unten_m"] = round(t, 3)
                if h-t > .65:
                    s["hinweis"] = "Aufbauten oder mehrere Ebenen in der Kollision"
            else:
                s["hinweis"] = "Keine flache Ausgangskollision"
    return dict(sektoren=len(sektoren), proben=len(ids), dreiecke=len(boden), statistik=dict(anzahl), funde=funde)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bericht", type=Path, help="optionale Fundliste als JSON")
    args = parser.parse_args()
    selbsttest()
    daten = pruefen()
    if args.bericht:
        args.bericht.write_text(json.dumps(daten, ensure_ascii=False, allow_nan=False, indent=2), "utf8")
    print(json.dumps({k:v for k,v in daten.items() if k != "funde"}, ensure_ascii=False, indent=2))
