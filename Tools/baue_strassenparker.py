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

import baue_gehrouten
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


class Gehrouten:
    """Führt Gehrouten auf dem Gehweg an den Wagen vorbei. Wo kein Platz bleibt, weicht der Wagen."""
    ABSTAND = 1.3       # Wagenmitte bis Gehlinie: halber Wagen, halber Mensch und etwas Luft
    LAENGS = 2.7

    def __init__(self, verkehr):
        self.maske, self.lo, self.groesse = baue_gehrouten.gehwegmaske()
        self.wege = [np.array(r['p'], float).reshape(-1, 2)/100
                     for r in json.loads(Path('Godot/strecke/gehrouten.json').read_text(encoding='utf8'))['routen']]
        self.anzahl = len(self.wege)
        # Die alten Passantenwege lassen sich nicht verschieben, dort steht kein Wagen.
        self.wege += [np.array(p['p'], float).reshape(-1, 3)[:, :2]/100 for p in verkehr['passanten']]
        self.zellen = {}
        for nr, w in enumerate(self.wege):
            s = 0.0
            for a, b in zip(w[:-1], w[1:]):
                l = float(np.hypot(*(b-a)))
                if l < 0.01:
                    continue
                for t in np.arange(0.0, l, 0.6):
                    q = a+(b-a)*t/l
                    self.zellen.setdefault((int(q[0]//4), int(q[1]//4)), []).append((nr, s+t, q, (b-a)/l))
                s += l
        self.ausweichen = {}    # Route -> [(Weglänge, Versatz nach rechts)]

    def gehweg(self, q):
        i, j = ((q-self.lo)/baue_gehrouten.RASTER).astype(int)
        return 0 <= i < self.groesse[0] and 0 <= j < self.groesse[1] and self.maske[j, i] > 0

    def frei(self, g):
        o, w = np.array([g['x'], g['y']])/100, math.radians(g['gier'])
        vor = np.array([math.cos(w), math.sin(w)])
        quer = np.array([-vor[1], vor[0]])
        plan = {}
        for i in range(int(o[0]//4)-1, int(o[0]//4)+2):
            for j in range(int(o[1]//4)-1, int(o[1]//4)+2):
                for nr, s, q, e in self.zellen.get((i, j), ()):
                    d = q-o
                    seite = float(d@quer)
                    if abs(float(d@vor)) > self.LAENGS or abs(seite) > self.ABSTAND:
                        continue
                    if nr >= self.anzahl or abs(float(e@vor)) < 0.9:
                        return False
                    ziel = q+quer*math.copysign(self.ABSTAND-abs(seite), seite)
                    if not self.gehweg(ziel) or not self.gehweg(ziel+quer*math.copysign(0.3, seite)):
                        return False
                    r = np.array([-e[1], e[0]])
                    plan.setdefault(nr, []).append((s, float((ziel-q)@r)))
        for nr, stellen in plan.items():
            self.ausweichen.setdefault(nr, []).append((g['x'], g['y'], min(s for s, _ in stellen), max(s for s, _ in stellen),
                                                      max((v for _, v in stellen), key=abs)))
        return True

    def geaendert(self, geparkt):
        """Verschobene Routen für die Wagen, die am Ende wirklich stehen."""
        da = {(g['x'], g['y']) for g in geparkt}
        aus = {}
        for nr, alle in self.ausweichen.items():
            wagen = [a for a in alle if (a[0], a[1]) in da]
            if not wagen:
                continue
            w = self.wege[nr]
            weg = np.r_[0, np.cumsum(np.hypot(*np.diff(w, axis=0).T))]
            stuetz = set(weg.tolist())
            for _, _, von, bis, _ in wagen:
                stuetz |= {max(0.0, von-1.5), max(0.0, von-0.2), min(weg[-1], bis+0.2), min(weg[-1], bis+1.5)}
            punkte = []
            for s in sorted(stuetz):
                k_ = min(int(np.searchsorted(weg, s, 'right'))-1, len(w)-2)
                e = (w[k_+1]-w[k_])/max(weg[k_+1]-weg[k_], 1e-9)
                versatz = 0.0
                for _, _, von, bis, v in wagen:
                    anteil = max(0.0, min(1.0, (s-von+1.5)/1.3, (bis+1.5-s)/1.3))
                    if abs(v*anteil) > abs(versatz):
                        versatz = v*anteil
                punkte.append(w[k_]+e*(s-weg[k_])+np.array([-e[1], e[0]])*versatz)
            aus[str(nr)] = [int(round(v*100)) for q in punkte for v in q]
        return aus


def main():
    verkehr = json.loads(Path('Godot/daten/verkehr.json').read_text(encoding='utf8'))
    # Die Durchfahrten (Tools/baue_fahrkurse.py) zählen hinter den alten Rundkursen weiter.
    verkehr['autos'] += json.loads(Path('Godot/strecke/fahrkurse.json').read_text(encoding='utf8'))['kurse']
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

    gehrouten = Gehrouten(verkehr)

    def erlaubt(g):
        x, z = g['x']/100, g['y']/100
        p = k.PARKGEBIET
        if p[0] < x < p[2] and p[1] < z < p[3]:
            return False
        if any(a < x < c and b < z < d for a, b, c, d in FREI):
            return False
        return all(math.hypot(x-mx, z-mz) > 9.0 for mx, mz in marken) and gehrouten.frei(g)

    roh = len(verkehr['geparkt'])-vorher
    verkehr['geparkt'] = verkehr['geparkt'][:vorher]+[g for g in verkehr['geparkt'][vorher:] if erlaubt(g)]
    weg, alt = k.parker_auf_spur_pruefen(verkehr, vorher, KARTE)
    k.spuren_an_parkern(verkehr, KARTE)
    weg2, _ = k.parker_auf_spur_pruefen(verkehr, vorher, KARTE)
    neu = verkehr['geparkt'][vorher:]
    # Auch von den ursprünglichen Wagen stehen einige auf einer Fahrlinie: die nimmt verkehr.gd heraus.
    alte = verkehr['geparkt'][:vorher]
    k.parker_auf_spur_pruefen(verkehr, 0, KARTE)
    bleibt = {(g['x'], g['y']) for g in verkehr['geparkt']}
    neu = [g for g in neu if (g['x'], g['y']) in bleibt]
    entfernt = [[g['x'], g['y']] for g in alte if (g['x'], g['y']) not in bleibt]
    spuren = {str(i): {n: a[n] for n in ('sp', 'rr', 'sg', 'rg')}
              for i, a in enumerate(verkehr['autos']) if a.get('sp') and a['sp'] != alte_spuren[i]}
    umwege = gehrouten.geaendert(neu)
    ZIEL.write_text(json.dumps({'geparkt': neu, 'spuren': spuren, 'gehrouten': umwege, 'entfernt': entfernt}, separators=(',', ':')).replace('},{', '},\n{')+'\n', encoding='utf8')
    print('Gehrouten mit Bogen um Wagen', len(umwege), 'halb auf dem Gehweg', sum('kante' in g for g in neu))
    print('alte Wagen von der Fahrlinie genommen', len(entfernt))
    print('gefunden', roh, 'gesetzt', len(neu), 'wegen Spur entfernt', weg, weg2, 'alte Berührungen', alt, 'Spuren', len(spuren))


main()
