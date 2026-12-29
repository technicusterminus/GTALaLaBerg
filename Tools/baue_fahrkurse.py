"""Durchfahrten für den Verkehr in Vierteln, durch die bisher kein Rundkurs führt: offene Wege von
250 bis 1100 m. Rundkurse gibt das Netz dort kaum her, es sind meist Stichstraßen.
Aufruf aus dem Projektordner: python Tools/baue_fahrkurse.py
Ergebnis: Godot/strecke/fahrkurse.json, je Kurs p (x, z, y in cm), bp, kp, kreuzungen.
Danach Tools/baue_strassenparker.py: Parker weichen auch diesen Kursen."""
import heapq
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

import bordsteine
import konvertiere_sektoren as k

KARTE = (-2600, -1700, 700, 2300)
ZIEL = Path('Godot/strecke/fahrkurse.json')
M = 0.4                     # Raster (m)
MINDEST = 3.6               # so breit muss der Asphalt überall sein (m)
LAENGE = (250.0, 1100.0)
ALTSTADT = (-150, -170, 180, 160)


def flaechen():
    wurzel = Path('Godot/daten')
    teile = [t for e in json.loads((wurzel/'sektoren.json').read_text(encoding='utf8'))['sektoren']
             for art, t in bordsteine.netze(wurzel, e) if art == 'strasse']
    return np.concatenate(teile).astype(np.float64)


class Asphalt:
    def __init__(self, t):
        self.t = t
        g = Image.new('1', (int((KARTE[2]-KARTE[0])/M), int((KARTE[3]-KARTE[1])/M)))
        zeichne = ImageDraw.Draw(g)
        for d in ((t[:, :, [0, 2]]-[KARTE[0], KARTE[1]])/M).tolist():
            zeichne.polygon([tuple(p) for p in d], fill=1, outline=1)
        self.karte = np.array(g)
        self.zellen = {}
        lo, hi = t.min(1)//6, t.max(1)//6
        for i in range(len(t)):
            for x in range(int(lo[i, 0]), int(hi[i, 0])+1):
                for z in range(int(lo[i, 2]), int(hi[i, 2])+1):
                    self.zellen.setdefault((x, z), []).append(i)

    def drauf(self, x, z):
        i, j = int((x-KARTE[0])/M), int((z-KARTE[1])/M)
        return 0 <= j < self.karte.shape[0] and 0 <= i < self.karte.shape[1] and bool(self.karte[j, i])

    def breite(self, x, z, nx, nz):
        """Asphalt links und rechts der Fahrlinie, höchstens je 5 m."""
        seiten = []
        for s in (-1, 1):
            d = 0.0
            while d < 5.0 and self.drauf(x+nx*s*(d+0.2), z+nz*s*(d+0.2)):
                d += 0.2
            seiten.append(d)
        return seiten

    def hoehe(self, x, z, nahe):
        beste = None
        for i in self.zellen.get((int(x//6), int(z//6)), ()):
            a, b, c = self.t[i]
            n = (b[2]-c[2])*(a[0]-c[0])+(c[0]-b[0])*(a[2]-c[2])
            if abs(n) < 1e-9:
                continue
            u = ((b[2]-c[2])*(x-c[0])+(c[0]-b[0])*(z-c[2]))/n
            v = ((c[2]-a[2])*(x-c[0])+(a[0]-c[0])*(z-c[2]))/n
            if u > -0.01 and v > -0.01 and u+v < 1.01:
                y = u*a[1]+v*b[1]+(1-u-v)*c[1]
                if beste is None or abs(y-nahe) < abs(beste-nahe):
                    beste = y
        return beste


def strecke(start, nachbarn, P, kosten, weite, gesperrt=()):
    """Weitester glatter Weg ab einer Kante, höchstens "weite" Meter; Knotenliste."""
    offen = [(0.0, start, None)]
    vor, ziel = {}, (0.0, start)
    besucht = set()
    while offen:
        w, kante, von = heapq.heappop(offen)
        u, v = kante
        if kante in vor or v in besucht or v in gesperrt:
            continue
        vor[kante] = von
        besucht.add(v)
        if w > ziel[0]:
            ziel = (w, kante)
        e = P[v]-P[u]
        for z in nachbarn.get(v, ()):
            f = P[z]-P[v]
            cos = float(e@f)/(np.hypot(*e)*np.hypot(*f)+1e-9)
            if z == u or cos < -0.2 or w+kosten[(v, z)] > weite:
                continue
            heapq.heappush(offen, (w+kosten[(v, z)], (v, z), kante))
    weg, kante = [], ziel[1]
    while kante is not None:
        weg.append(kante)
        kante = vor.get(kante)
    weg.reverse()
    return [weg[0][0]]+[v for _, v in weg]


def runde(P, weg):
    """Ecken mit bis zu 5 m Anlauf ausrunden, gerade Stücke alle 12 m unterteilen."""
    aus = [P[weg[0]]]
    for i in range(1, len(weg)-1):
        a, b, c = P[weg[i-1]], P[weg[i]], P[weg[i+1]]
        l1, l2 = np.hypot(*(b-a)), np.hypot(*(c-b))
        e, f = (b-a)/l1, (c-b)/l2
        if float(e@f) < 0.94:
            r = min(5.0, l1*0.45, l2*0.45)
            for t in (0.0, 0.33, 0.67, 1.0):
                aus.append((1-t)**2*(b-e*r)+2*t*(1-t)*b+t*t*(b+f*r))
        else:
            aus.append(b)
    aus.append(P[weg[-1]])
    fein = []
    for a, b in zip(aus[:-1], aus[1:]):
        s = max(1, int(np.hypot(*(b-a))//12))
        fein += [a+(b-a)*t/s for t in range(s)]
    return fein+[aus[-1]]


def mittig(punkte, asphalt):
    """Rückt jeden Punkt in die Mitte des Asphalts (höchstens 1,5 m) und glättet den Versatz."""
    quer, versatz = [], []
    for i in range(len(punkte)):
        d = punkte[min(i+1, len(punkte)-1)]-punkte[max(i-1, 0)]
        d = d/(np.hypot(*d)+1e-9)
        r = np.array([-d[1], d[0]])
        li, re = asphalt.breite(*punkte[i], *r)
        quer.append(r)
        # Wo eine Straße abzweigt, reicht der Asphalt weit zur Seite: dort zählen die Nachbarn.
        versatz.append((re-li)/2 if li+re < 7.0 else None)
    aus = []
    for i in range(len(punkte)):
        nah = [v for v in versatz[max(0, i-1):i+2] if v is not None]
        aus.append(punkte[i]+quer[i]*max(-1.5, min(1.5, sum(nah)/len(nah) if nah else 0.0)))
    return aus


def main():
    netz = json.loads(Path('Content/SourceData/Verkehr/netz.json').read_text(encoding='utf8'))
    verkehr = json.loads(Path('Godot/daten/verkehr.json').read_text(encoding='utf8'))
    roh = np.array(netz['p'], float).reshape(-1, 3)/100
    P, H = roh[:, :2], roh[:, 2]
    asphalt = Asphalt(flaechen())
    klasse, nachbarn, kosten = {}, {}, {}
    for a, b, c in np.array(netz['e']).reshape(-1, 3).tolist():
        L = float(np.hypot(*(P[b]-P[a])))
        if c > 3 or L < 0.3:
            continue
        e = (P[b]-P[a])/L
        gut = True
        for t in np.arange(0.0, L+0.01, 2.0):
            q = P[a]+e*min(t, L)
            if ALTSTADT[0] < q[0] < ALTSTADT[2] and ALTSTADT[1] < q[1] < ALTSTADT[3]:
                gut = False
                break
            li, re = asphalt.breite(q[0], q[1], -e[1], e[0])
            if not asphalt.drauf(*q) or li+re < MINDEST-0.4:
                gut = False
                break
        if gut:
            klasse[(a, b)] = c
            nachbarn.setdefault(a, []).append(b)
            kosten[(a, b)] = L
    print('befahrbare Kanten', len(klasse), 'von', len(netz['e'])//3)

    alt = []
    for q in verkehr['autos']:
        p = np.array(q['p'], float).reshape(-1, 3)[:, :2]/100
        for a, b in zip(p[:-1], p[1:]):
            s = max(1, int(np.hypot(*(b-a))//10))
            alt += [a+(b-a)*t/s for t in range(s)]
    belegt = np.array(alt)
    kreuz = np.array([(q['x'], q['y']) for q in verkehr['kreuzungen']])/100
    parker = {'geparkt': verkehr['geparkt']}
    rueck, rkosten = {}, {}
    for (a, b), w in kosten.items():
        rueck.setdefault(b, []).append(a)
        rkosten[(b, a)] = w
    kurse, verworfen = [], {'Länge': 0, 'Parker': 0, 'schmal': 0}
    neu = [np.zeros((0, 2))]

    def nimm(ring):
        punkte = mittig(runde(P, ring), asphalt)
        kn = np.array([P[i] for i in ring])
        # Eine einzelne enge Stelle trennt den Weg nur auf; das längste gute Stück bleibt.
        stuecke, jetzt = [], []
        for i, q in enumerate(punkte):
            n = int(np.hypot(*(kn-q).T).argmin())
            h = asphalt.hoehe(q[0], q[1], H[ring[n]])
            if h is None and asphalt.drauf(*q):
                h = H[ring[n]]
            d = q-punkte[i-1] if i else punkte[1]-punkte[0]
            d = d/(np.hypot(*d)+1e-9)
            li, re = asphalt.breite(q[0], q[1], -d[1], d[0])
            if h is None or abs(h-H[ring[n]]) > 2.5 or min(li, re) < 1.4:
                stuecke.append(jetzt)
                jetzt = []
                continue
            jetzt.append((q, h, round(max(MINDEST, min(9.0, 2*min(li, re)+0.2)), 1),
                          klasse.get((ring[max(0, n-1)], ring[max(1, n)]), 3)))
        stuecke.append(jetzt)

        def meter(stueck):
            return sum(float(np.hypot(*(b[0]-a[0]))) for a, b in zip(stueck[:-1], stueck[1:]))
        gut = max(stuecke, key=meter)
        if meter(gut) < 200.0:
            verworfen['schmal'] += 1
            return
        p = [round(w*100) for q, h, _, _ in gut for w in (q[0], q[1], h)]
        bp, kp = [g[2] for g in gut], [g[3] for g in gut]
        bp = [min(bp[max(0, i-1):i+2]) for i in range(len(bp))]
        linie = np.array(p, float).reshape(-1, 3)[:, :2]/100
        kr = [int(i) for i, q in enumerate(kreuz) if np.hypot(*(linie-q).T).min() < 8.0]
        kurs = {'p': p, 'bp': bp, 'kp': kp, 'klasse': max(set(kp), key=kp.count), 'kreuzungen': kr}
        probe = {'geparkt': list(parker['geparkt']), 'autos': [dict(kurs)], 'kreuzungen': verkehr['kreuzungen']}
        k.spuren_an_parkern(probe, KARTE)
        if k.parker_auf_spur_pruefen(probe, len(probe['geparkt']), KARTE)[1] > 0:
            verworfen['Parker'] += 1
            return
        kurse.append(kurs)
        dicht = [a+(b-a)*t/4 for a, b in zip(linie[:-1], linie[1:]) for t in range(4)]
        neu[0] = np.concatenate([neu[0], np.array(dicht)])

    # Kanten nach Abstand zum vorhandenen Verkehr, die einsamsten zuerst.
    mitten = {e: (P[e[0]]+P[e[1]])/2 for e in klasse}
    fern = {e: float(np.hypot(*(belegt-m).T).min()) for e, m in mitten.items()}
    versuche = 0
    for e in sorted(klasse, key=lambda q: -fern[q]):
        if fern[e] < 45.0 or versuche > 2200:
            break
        if len(neu[0]) and np.hypot(*(neu[0]-mitten[e]).T).min() < 45.0:
            continue
        versuche += 1
        # Von außen hinein und auf der anderen Seite wieder hinaus.
        herein = strecke((e[1], e[0]), rueck, P, rkosten, 550.0)[::-1]
        hinaus = strecke(e, nachbarn, P, kosten, 550.0, set(herein[:-1]))
        weg = herein[:-1]+hinaus[1:] if len(hinaus) > 1 and herein[-1] == e[1] else herein
        laenge = sum(np.hypot(*(P[b]-P[a])) for a, b in zip(weg[:-1], weg[1:]))
        if not LAENGE[0] < laenge < LAENGE[1]:
            verworfen['Länge'] += 1
            continue
        for ring in (weg, weg[::-1]):
            if all(q in klasse for q in zip(ring[:-1], ring[1:])):
                nimm(ring)
    ZIEL.write_text(json.dumps({'kurse': kurse}, separators=(',', ':')).replace('},{', '},\n{')+'\n', encoding='utf8')
    km = sum(np.hypot(*np.diff(np.array(q['p'], float).reshape(-1, 3)[:, :2]/100, axis=0).T).sum() for q in kurse)/1000
    print('Kurse', len(kurse), 'km', round(km, 1), 'Versuche', versuche, 'verworfen', verworfen)
    alles = np.concatenate([belegt, neu[0]])
    for z in Path('../runde.txt').read_text().split() if Path('../runde.txt').exists() else ():
        n, w = z.split(':')
        q = np.array([float(v) for v in w.split(',')[:2]])
        print(n, round(np.hypot(*(belegt-q).T).min()), '->', round(np.hypot(*(alles-q).T).min()), end=' | ')


main()
