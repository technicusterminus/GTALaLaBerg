"""Ergänzt das Straßennetz im Osten, wo der alte Export aufhörte: Neue und Alte Bergstraße, Hofgraben,
Bayertor, Schwaighof. Straßen, die das alte Netz abdeckt, bleiben unberührt.

Aufruf: python Tools/netz_osten.py [Ziel]   (nach konvertiere_sektoren.py, wenn sich Straßen ändern)
Eingang: Verläufe der benannten Straßen aus Godot/daten/orte.json, Asphalt aus den Sektordateien.
Ausgang: Godot/strecke/netz_osten.json. strassennetz.gd hängt Knoten und Kanten an Godot/daten/netz.json
an, wenn dessen Knotenzahl zu "alt" passt. Kanten zählen die alten Knoten mit.
Es kommt nur dazu, was im Spiel auf Asphalt liegt und mit dem alten Netz verbunden ist.
"""
import collections
import json
import math
import sys
from pathlib import Path

import numpy as np

WURZEL = Path(__file__).resolve().parent.parent
WEST = -60.0          # ab hier östlich ergänzen
SCHRITT = 12.0        # größter Knotenabstand
SPUR = 1.3            # halbe Fahrspur, die ringsum Asphalt braucht
STEIL = {1: 0.50, 2: 0.50, 3: 0.30}   # Gassen: ab 30 % sind es Treppen. Die Neue Bergstraße hat im Spiel bis 46 %.
KREISEL = [(425.0, 152.5, 14.0)]       # Ringe ohne Straßennamen: Mitte und Halbmesser
UEBER = 12            # cm über der Fahrbahn, wie Brueckenplan.NETZHOEHE
FELD = 8.0


class Asphalt:
    """Fahrbahndreiecke der Sektoren, wie sie das Spiel baut."""

    def __init__(self):
        self.d, self.zellen = [], collections.defaultdict(list)
        for e in json.loads((WURZEL / "Godot/daten/sektoren.json").read_text(encoding="utf-8"))["sektoren"]:
            if e["grenzen"][2] <= WEST:
                continue
            roh = (WURZEL / f"Godot/daten/sektoren/{e['id']}.msh").read_bytes()
            ort = 0
            for a in e["abschnitte"]:
                n, m = int(a["v"]), int(a["i"])
                nach = ort + n * (20 if a.get("uv") else 12)
                if a["a"] == "Road":
                    p = np.frombuffer(roh, np.float32, n * 3, ort).reshape(-1, 3)
                    for t in p[np.frombuffer(roh, np.uint32, m, nach)].reshape(-1, 3, 3).tolist():
                        k = len(self.d)
                        self.d.append(t)
                        x, z = [q[0] for q in t], [q[2] for q in t]
                        for i in range(int(min(x) // FELD), int(max(x) // FELD) + 1):
                            for j in range(int(min(z) // FELD), int(max(z) // FELD) + 1):
                                self.zellen[i, j].append(k)
                ort = nach + m * 4

    def hoehen(self, x, z):
        aus = []
        for k in self.zellen.get((int(x // FELD), int(z // FELD)), ()):
            a, b, c = self.d[k]
            n = (b[2] - c[2]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[2] - c[2])
            if abs(n) < 1e-9:
                continue
            u = ((b[2] - c[2]) * (x - c[0]) + (c[0] - b[0]) * (z - c[2])) / n
            v = ((c[2] - a[2]) * (x - c[0]) + (a[0] - c[0]) * (z - c[2])) / n
            if u > -0.01 and v > -0.01 and u + v < 1.01:
                aus.append(u * a[1] + v * b[1] + (1 - u - v) * c[1])
        return aus

    def breite(self, p, quer):
        """Asphaltbreite quer zur Straße, höchstens 14 m."""
        w = 0.0
        for s in (1, -1):
            r = 0.0
            while r < 7 and self.hoehen(p[0] + quer[0] * r * s, p[1] + quer[1] * r * s):
                r += 0.5
            w += r
        return w


def lot(q, a, b):
    l2 = (b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2
    t = max(0.0, min(1.0, ((q[0] - a[0]) * (b[0] - a[0]) + (q[1] - a[1]) * (b[1] - a[1])) / max(l2, 1e-9)))
    f = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
    return math.dist(q, f), f


def main(ziel=None):
    netz = json.loads((WURZEL / "Godot/daten/netz.json").read_text(encoding="utf-8"))
    p, e = netz["p"], netz["e"]
    n0, k0 = len(p) // 3, len(e) // 3
    boden = Asphalt()
    alt = [(p[i] / 100, p[i + 1] / 100) for i in range(0, len(p), 3)]
    altkanten = [(alt[e[i]], alt[e[i + 1]]) for i in range(0, len(e), 3) if max(alt[e[i]][0], alt[e[i + 1]][0]) > WEST - 20]

    linien = []
    for s in json.loads((WURZEL / "Godot/daten/orte.json").read_text(encoding="utf-8"))["strassen"]:
        for t in s["teile"]:
            q = [(t[i] / 100, t[i + 1] / 100) for i in range(0, len(t) - 1, 2)]
            if max(x for x, _ in q) > WEST:
                linien.append([s["n"], q])
    # Enden, die auf oder kurz vor einer anderen Straße liegen, dort anschließen.
    for nr, (_, q) in enumerate(linien):
        for ende in (0, -1):
            beste = (9.0, None)
            for nr2, (_, r) in enumerate(linien):
                if nr2 == nr:
                    continue
                for i in range(len(r) - 1):
                    d, f = lot(q[ende], r[i], r[i + 1])
                    if d < beste[0]:
                        beste = (d, f, r, i)
            if beste[1] is None:
                continue
            d, f, r, i = beste
            nah = min((r[i], r[i + 1]), key=lambda w: math.dist(w, f))
            if math.dist(nah, f) < 1.0:
                f = nah
            else:
                r.insert(i + 1, f)
            if math.dist(q[ende], f) > 0.01:
                q.insert(0 if ende == 0 else len(q), f)

    knoten, orte, neu = {}, list(alt), {}
    for i, a in enumerate(alt):
        knoten[round(a[0] * 100), round(a[1] * 100)] = i

    def nummer(q):
        s = (round(q[0] * 100), round(q[1] * 100))
        if s not in knoten:
            knoten[s] = len(orte)
            orte.append(q)
        return knoten[s]

    ohne = collections.Counter()
    # Eine Klasse je Straße, sonst wechseln Laternen und Abstände alle paar Meter.
    breiten = collections.defaultdict(list)
    kante_von = {}
    for name, q in linien:
        for a, b in zip(q, q[1:]):
            l = math.dist(a, b)
            if l < 0.05 or max(a[0], b[0]) <= WEST:
                continue
            m = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
            if all(min(lot(w, *k)[0] for k in altkanten) < 4.0 for w in (a, m, b)):
                continue
            quer = (-(b[1] - a[1]) / l, (b[0] - a[0]) / l)
            n = max(1, math.ceil(l / SCHRITT))
            punkte = [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n + 1)]
            for c, d in zip(punkte, punkte[1:]):
                proben = [(c[0] + (d[0] - c[0]) * i / 4 + quer[0] * w, c[1] + (d[1] - c[1]) * i / 4 + quer[1] * w)
                          for i in range(5) for w in (-SPUR, 0, SPUR)]
                if sum(bool(boden.hoehen(*w)) for w in proben) < 14:
                    ohne[name] += l / n
                    continue
                breit = boden.breite(((c[0] + d[0]) / 2, (c[1] + d[1]) / 2), quer)
                i, j = nummer(c), nummer(d)
                if i != j:
                    neu[min(i, j), max(i, j)] = 2
                    kante_von[min(i, j), max(i, j)] = name
                    breiten[name].append(breit)
    for k, name in kante_von.items():
        breit = sorted(breiten[name])[len(breiten[name]) // 2]
        neu[k] = 1 if breit >= 7.5 else 2 if breit >= 4.5 else 3

    einbahn = set()
    for x, z, radius in KREISEL:
        ring = [nummer((x + radius * math.cos(w * math.tau / 12), z - radius * math.sin(w * math.tau / 12))) for w in range(12)]
        for a, b in zip(ring, ring[1:] + ring[:1]):
            neu[min(a, b), max(a, b)] = 2
            einbahn.add((a, b))      # gegen den Uhrzeigersinn, z zeigt nach Süden

    # Lose Enden an die nächste Straße anschließen, wenn dazwischen durchgehend Asphalt liegt.
    grad = collections.Counter(k for paar in neu for k in paar)
    benutzt = [i for i in range(len(orte)) if i < n0 or grad[i]]
    for i in [i for i in grad if i >= n0 and grad[i] == 1]:
        nachbar = next(a if b == i else b for a, b in neu if i in (a, b))
        aus = (orte[i][0] - orte[nachbar][0], orte[i][1] - orte[nachbar][1])
        for j in sorted(benutzt, key=lambda j: math.dist(orte[i], orte[j]))[1:12]:
            weg = (orte[j][0] - orte[i][0], orte[j][1] - orte[i][1])
            d = math.hypot(*weg)
            if d > 32:
                break
            if j == nachbar or (min(i, j), max(i, j)) in neu or aus[0] * weg[0] + aus[1] * weg[1] <= 0:
                continue
            if all(boden.hoehen(orte[i][0] + weg[0] * s / 12, orte[i][1] + weg[1] * s / 12) for s in range(13)):
                neu[min(i, j), max(i, j)] = 2
                break

    # Treppen und Stützmauern: was steiler als jede Straße der Stadt ist, fährt niemand.
    def hoehe(i):
        if i < n0:
            return p[i * 3 + 2] / 100
        h = boden.hoehen(*orte[i]) or [w for dx in (-1, 0, 1) for dz in (-1, 0, 1) for w in boden.hoehen(orte[i][0] + dx, orte[i][1] + dz)]
        return max(h) + UEBER / 100

    for i, j in list(neu):
        l = max(math.dist(orte[i], orte[j]), 2.0)
        if abs(hoehe(i) - hoehe(j)) / l > STEIL[neu[i, j]]:
            print("zu steil: %s bei %.0f,%.0f, %.0f %% auf %.1f m" % (kante_von.get((i, j), "Anschluss"), *orte[i], 100 * abs(hoehe(i) - hoehe(j)) / l, l))
            del neu[i, j]

    # Nur was mit dem alten Netz zusammenhängt: Streifen brauchen einen Weg dorthin.
    nachbarn = collections.defaultdict(set)
    for i, j in neu:
        nachbarn[i].add(j)
        nachbarn[j].add(i)
    erreicht = {i for i in nachbarn if i < n0}
    offen = list(erreicht)
    while offen:
        for j in nachbarn[offen.pop()]:
            if j not in erreicht:
                erreicht.add(j)
                offen.append(j)
    lose = sum(math.dist(orte[i], orte[j]) for i, j in neu if i not in erreicht)
    fest = {k: v for k, v in neu.items() if k[0] in erreicht}

    neue_nr = {}
    for i in sorted({k for paar in fest for k in paar if k >= n0}):
        neue_nr[i] = len(p) // 3
        p += [round(orte[i][0] * 100, 1), round(orte[i][1] * 100, 1), round(hoehe(i) * 100, 1)]
    for (i, j), klasse in fest.items():
        for a, b in ((i, j), (j, i)):
            if (b, a) not in einbahn:
                e += [neue_nr.get(a, a), neue_nr.get(b, b), klasse]
    neu = {"quelle": "Straßenverläufe © OpenStreetMap-Mitwirkende, ODbL 1.0", "alt": n0, "p": p[n0 * 3:], "e": e[k0 * 3:]}
    Path(ziel or WURZEL / "Godot/strecke/netz_osten.json").write_text(
        json.dumps(neu, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")

    laenge = collections.Counter()
    steil = 0.0
    for (i, j), klasse in fest.items():
        d = math.dist(orte[i], orte[j])
        laenge[klasse] += d
        steil = max(steil, abs(hoehe(i) - hoehe(j)) / max(d, 2.0))
    print("Netz Osten: %d Knoten, %.0f m verbunden" % (len(p) // 3 - n0, sum(laenge.values())), {k: round(v) for k, v in laenge.items()},
          "unverbunden %.0f m, ohne Asphalt %.0f m, steilste Kante %.0f %%" % (lose, sum(ohne.values()), steil * 100))
    print("ohne Asphalt:", [(k, round(v)) for k, v in ohne.most_common(8)])
    return neu


if __name__ == "__main__":
    main(*sys.argv[1:2])
