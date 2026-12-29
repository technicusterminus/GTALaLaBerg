"""Leitet aus Straßennetz und Gehwegflächen Gehrouten für die ganze Karte ab.

Je Straßenzug und Seite wird quer zur Fahrbahn die Mitte des Gehwegs gesucht. Höhen fehlen
absichtlich: belebung.gd misst sie beim Einsetzen am geladenen Boden.
Aufruf aus dem Projektstamm: python Tools/baue_gehrouten.py  (Godot/strecke/gehrouten.json)
"""
import json
import math
from collections import defaultdict
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

WURZEL = Path('Godot/daten')
ZIEL = Path('Godot/strecke/gehrouten.json')
RASTER = 0.25      # m je Bildpunkt
SCHRITT = 2.5      # m zwischen zwei Messungen längs
MINDESTLAENGE = 24.0


def flaechen():
    daten = json.loads((WURZEL/'sektoren.json').read_text(encoding='utf8'))
    geh, sperre = [], []
    for e in daten['sektoren']:
        with (WURZEL/'sektoren'/(e['id']+'.msh')).open('rb') as f:
            for m in e['abschnitte']:
                p = np.fromfile(f, '<f4', m['v']*3).reshape(-1, 3)
                i = np.fromfile(f, '<i4', m['i']).reshape(-1, 3)
                if m.get('uv'):
                    f.seek(m['v']*8, 1)
                if not len(i):
                    continue
                t = p[i].astype(float)
                n = np.cross(t[:, 1]-t[:, 0], t[:, 2]-t[:, 0])
                flach = abs(n[:, 1]) > 0.7*np.maximum(np.linalg.norm(n, axis=1), 1e-9)
                if m['a'] in ('Gehweg', 'Sidewalk'):
                    geh.append(t[flach][:, :, [0, 2]])
                elif m['a'] == 'Road':
                    sperre.append(t[flach][:, :, [0, 2]])
    return np.concatenate(geh), np.concatenate(sperre)


def strassenzuege(netz):
    """Kanten über Knoten mit genau zwei Anschlüssen zu Linienzügen verbinden."""
    p = np.array(netz['p'], float).reshape(-1, 3)[:, :2]/100
    nachbarn = defaultdict(set)
    klasse = {}
    e = netz['e']
    for i in range(0, len(e), 3):
        a, b, k = e[i:i+3]
        nachbarn[a].add(b)
        nachbarn[b].add(a)
        klasse[min(a, b), max(a, b)] = k
    besucht, zuege = set(), []
    for start in sorted(nachbarn):
        if len(nachbarn[start]) == 2:
            continue
        for naechster in sorted(nachbarn[start]):
            if (min(start, naechster), max(start, naechster)) in besucht:
                continue
            zug, vor, hier = [start], start, naechster
            besucht.add((min(vor, hier), max(vor, hier)))
            while True:
                zug.append(hier)
                if len(nachbarn[hier]) != 2 or hier == start:
                    break
                weiter = next(iter(nachbarn[hier]-{vor}), None)
                if weiter is None or (min(hier, weiter), max(hier, weiter)) in besucht:
                    break
                besucht.add((min(hier, weiter), max(hier, weiter)))
                vor, hier = hier, weiter
            zuege.append((p[zug], klasse[min(zug[0], zug[1]), max(zug[0], zug[1])]))
    return zuege


def abtasten(punkte):
    stuecke = np.linalg.norm(np.diff(punkte, axis=0), axis=1)
    weg = np.r_[0, np.cumsum(stuecke)]
    if weg[-1] < MINDESTLAENGE:
        return None, None
    s = np.arange(0, weg[-1], SCHRITT)
    ort = np.c_[np.interp(s, weg, punkte[:, 0]), np.interp(s, weg, punkte[:, 1])]
    glatt = np.r_[ort[:1], ort, ort[-1:]]
    richtung = glatt[2:]-glatt[:-2]
    return ort, richtung/np.maximum(np.linalg.norm(richtung, axis=1), 1e-9)[:, None]


def gehwegmaske():
    """Raster aller Gehwege; Fahrbahnen sind ausgenommen. Liefert Maske, linke obere Ecke, Größe."""
    geh, strasse = flaechen()
    lo = geh.min(axis=(0, 1))-2
    groesse = np.ceil((geh.max(axis=(0, 1))+2-lo)/RASTER).astype(int)
    bild = Image.new('L', tuple(int(v) for v in groesse))
    zeichne = ImageDraw.Draw(bild)
    for t, wert in ((geh, 1), (strasse, 0)):
        for d in ((t-lo)/RASTER).reshape(-1, 6).tolist():
            zeichne.polygon(d, fill=wert)
    return np.asarray(bild), lo, groesse


def main():
    maske, lo, groesse = gehwegmaske()
    routen, laenge = [], 0.0
    abstaende = np.arange(1.5, 10.0, RASTER)
    netz = json.loads((WURZEL/'netz.json').read_text(encoding='utf8'))
    for punkte, klasse in strassenzuege(netz):
        ort, vor = abtasten(punkte)
        if ort is None:
            continue
        for seite in (-1, 1):
            quer = np.c_[-vor[:, 1], vor[:, 0]]*seite
            q = ort[:, None]+quer[:, None]*abstaende[None, :, None]
            z = np.clip(((q-lo)/RASTER).astype(int), 0, groesse-1)
            belegt = maske[z[:, :, 1], z[:, :, 0]] > 0
            mitte = []
            for zeile in belegt:
                k = np.flatnonzero(zeile)
                if not len(k):
                    mitte.append(None)
                    continue
                ende = k[0]
                while ende+1 < len(zeile) and zeile[ende+1]:
                    ende += 1
                breite = (ende-k[0]+1)*RASTER
                # Breite Flächen (Plätze, Einmündungen): höchstens 1,4 m hinter der Kante gehen.
                mitte.append(None if breite < 1.0 else abstaende[k[0]]+min(breite/2, 1.4))
            lauf = []
            for i in range(len(mitte)+1):
                m = mitte[i] if i < len(mitte) else None
                if m is not None and (not lauf or abs(m-lauf[-1][1]) < 0.8):
                    lauf.append((i, m))
                    continue
                if len(lauf)*SCHRITT >= MINDESTLAENGE:
                    index = [a for a, _ in lauf]
                    m2 = np.convolve(np.pad([b for _, b in lauf], 1, mode='edge'), [.25, .5, .25], 'valid')
                    r = ort[index]+quer[index]*m2[:, None]
                    # Gerade Stücke auf Punkte alle 7,5 m ausdünnen.
                    r = np.r_[r[:-1:3], r[-1:]]
                    routen.append({'k': int(klasse), 'p': [int(round(v*100)) for v in r.ravel()]})
                    laenge += (len(index)-1)*SCHRITT
                lauf = [(i, m)] if m is not None else []
    ZIEL.write_text(json.dumps({'routen': routen}, separators=(',', ':')).replace('},{', '},\n{')+'\n', encoding='utf8')
    print('Gehrouten', len(routen), 'zusammen', round(laenge/1000, 1), 'km')


if __name__ == '__main__':
    main()
