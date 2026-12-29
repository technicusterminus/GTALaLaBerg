"""Parkende Wagen am Bordstein für alle Straßen außerhalb der Katharinenvorstadt.

Nutzt die Regeln aus konvertiere_sektoren.py (Bordstein läuft durch, keine Einfahrt, keine
Kreuzung, Platz für die Fahrspur), lässt aber mehr Straße frei. Fahrspuren der KI-Routen
neben neuen Parkern stehen mit im Ergebnis, weil daten/verkehr.json nicht versioniert ist.
Aufruf aus dem Projektstamm: python Tools/baue_strassenparker.py  (Godot/strecke/strassenparker.json)
"""
import json
import math
from pathlib import Path

import numpy as np

import bordsteine
import konvertiere_sektoren as k

KARTE = (-2600.0, -1700.0, 700.0, 2300.0)
# Altstadtkern, Klinikvorplatz und andere gestaltete Orte bleiben, wie sie sind.
FREI = [(-150.0, -170.0, 330.0, 330.0)]
ZIEL = Path('Godot/strecke/strassenparker.json')


def fahrbahnen():
    """Fertige Straßenflächen des Spiels, doppelte Ecken verschweißt (Randkanten zählen einmal)."""
    wurzel = Path('Godot/daten')
    ecken, dreiecke = {}, []
    for e in json.loads((wurzel/'sektoren.json').read_text(encoding='utf8'))['sektoren']:
        for art, t in bordsteine.netze(wurzel, e):
            if art == 'strasse':
                for d in np.round(t.astype(float), 2).tolist():
                    nr = [ecken.setdefault((p[0], p[2]), (len(ecken), p[1]))[0] for p in d]
                    if len(set(nr)) == 3:
                        dreiecke.append(nr)
    pos = np.array([(x, y, z) for (x, z), (_, y) in ecken.items()])
    return [(pos, np.array(dreiecke, np.int32))]


def main():
    verkehr = json.loads(Path('Godot/daten/verkehr.json').read_text(encoding='utf8'))
    vorher = len(verkehr['geparkt'])
    alte_spuren = [a.get('sp') for a in verkehr['autos']]
    teile = fahrbahnen()
    k.strassenparker(None, verkehr, KARTE, anteil=0.5, schmal=5.6, beidseitig=8.6, samen=29122026,
                     teile=teile)
    # Schmale Wohnstraßen: mit zwei Rädern auf dem Gehweg, sonst bliebe keine Fahrspur.
    ab = len(verkehr['geparkt'])
    k.strassenparker(None, verkehr, KARTE, anteil=0.42, schmal=3.6, breit=5.6, beidseitig=9.0, samen=4711,
                     teile=teile, rand=0.1)
    for g in verkehr['geparkt'][ab:]:
        g['kante'] = 1
    marken = [(m['x']/100, m['y']/100) for m in json.loads(Path('Godot/daten/orte.json').read_text(encoding='utf8'))['marken']]
    marken += [tuple(o['ort'][:2]) for o in json.loads(Path('Godot/strecke/besitz.json').read_text(encoding='utf8'))['objekte']]

    def erlaubt(g):
        x, z = g['x']/100, g['y']/100
        p = k.PARKGEBIET
        if p[0] < x < p[2] and p[1] < z < p[3]:
            return False
        if any(a < x < c and b < z < d for a, b, c, d in FREI):
            return False
        return all(math.hypot(x-mx, z-mz) > 9.0 for mx, mz in marken)

    roh = len(verkehr['geparkt'])-vorher
    verkehr['geparkt'] = verkehr['geparkt'][:vorher]+[g for g in verkehr['geparkt'][vorher:] if erlaubt(g)]
    weg, alt = k.parker_auf_spur_pruefen(verkehr, vorher, KARTE)
    k.spuren_an_parkern(verkehr, KARTE)
    weg2, _ = k.parker_auf_spur_pruefen(verkehr, vorher, KARTE)
    neu = verkehr['geparkt'][vorher:]
    spuren = {str(i): {n: a[n] for n in ('sp', 'rr', 'sg', 'rg')}
              for i, a in enumerate(verkehr['autos']) if a.get('sp') and a['sp'] != alte_spuren[i]}
    ZIEL.write_text(json.dumps({'geparkt': neu, 'spuren': spuren}, separators=(',', ':')).replace('},{', '},\n{')+'\n', encoding='utf8')
    print('halb auf dem Gehweg', sum('kante' in g for g in neu))
    print('gefunden', roh, 'gesetzt', len(neu), 'wegen Spur entfernt', weg, weg2, 'alte Berührungen', alt, 'Spuren', len(spuren))


main()
