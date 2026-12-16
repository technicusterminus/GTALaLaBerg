"""Glatte Uferlinie und begruente Boeschungen.

Das Wasser der Quelldaten liegt auf einem 10-m-Raster; der Lech bekam dadurch ein gezacktes Ufer.
Hier ruecken die gemeinsamen Randecken von Wasser und Land auf eine geglaettete Linie. Beide
Netze bekommen dieselbe Verschiebung, es entsteht also keine Luecke.

Graues Gelaende, auf dem das Luftbild Bewuchs zeigt (strecke/stadtgruen.png), wird Wiese.
"""
from collections import Counter, defaultdict

import numpy as np

# x0, z0, x1, z1: hier sind Ufer, Wehr und Becken einzeln vermessen (Karolinenwehr, Inselbad).
VERMESSEN = ((-320, 185, -50, 375), (-320, -190, -170, -30))
WIESE = [0.5, 0.5, 0.25]
# Die Quelldaten malen Kiesbaenke fast weiss (0,75 grau) und Rasen in sattem Gruen (0,25/0,5/0,25);
# beides stach in der Sonne grell aus der Landschaft. Flusskies vom Lech und gedaempfter Rasen.
KIESBANK = [0.55, 0.53, 0.48]
RASEN = [0.37, 0.45, 0.24]


def umfaerben(farbe: list) -> list:
    """Neue Farbe fuer Gelaende aus den Quelldaten (nur Ground), sonst die alte."""
    r, g, b = farbe[:3]
    if min(r, g, b) > 0.7 and max(r, g, b) - min(r, g, b) < 0.02:
        return KIESBANK + list(farbe[3:])
    if abs(r - 0.25) < 0.02 and abs(g - 0.5) < 0.02 and abs(b - 0.25) < 0.02:
        return RASEN + list(farbe[3:])
    return farbe
MAX_SCHRITT = 4.2


def _key(x, z):
    return round(float(x) * 10), round(float(z) * 10)


def verschiebungen(wasser: np.ndarray, land: np.ndarray, fest=()) -> dict:
    """wasser, land: (n, 3, 3) Dreiecke. Liefert {(x*10, z*10): (dx, dz)} fuer die Uferecken."""
    kanten = Counter()
    for t in wasser:
        k = [_key(p[0], p[2]) for p in t]
        for i in range(3):
            kanten[tuple(sorted((k[i], k[(i + 1) % 3])))] += 1
    landecken = {_key(p[0], p[2]) for p in land.reshape(-1, 3)}
    nachbarn = defaultdict(set)
    for (a, b), n in kanten.items():
        if n == 1 and a != b:
            nachbarn[a].add(b)
            nachbarn[b].add(a)
    start = {k: np.array(k, float) / 10 for k in nachbarn}
    gewicht = {}
    for k, p in start.items():
        g = 1.0 if len(nachbarn[k]) == 2 and k in landecken else 0.0
        for x0, z0, x1, z1 in VERMESSEN:
            g = min(g, np.hypot(max(x0 - p[0], 0, p[0] - x1), max(z0 - p[1], 0, p[1] - z1)) / 30)
        for q in fest:
            g = min(g, max(np.hypot(*(p - q)) - 12, 0) / 25)
        gewicht[k] = g
    ort = dict(start)
    for _ in range(12):
        neu = {}
        for k, p in ort.items():
            if gewicht[k] <= 0:
                neu[k] = p
                continue
            a, b = (ort[n] for n in nachbarn[k])
            d = p * 0.4 + (a + b) * 0.3 - start[k]
            laenge = np.hypot(*d)
            neu[k] = start[k] + d * min(1.0, MAX_SCHRITT * gewicht[k] / max(laenge, 1e-9))
        ort = neu
    return {k: ort[k] - start[k] for k in ort if np.hypot(*(ort[k] - start[k])) > 0.05}


def verschiebe(pos: np.ndarray, plan: dict) -> np.ndarray:
    """Setzt die Uferecken in pos (n, 3) um; liefert die Maske der bewegten Ecken."""
    bewegt = np.zeros(len(pos), bool)
    for i in range(len(pos)):
        d = plan.get(_key(pos[i, 0], pos[i, 2]))
        if d is not None:
            pos[i, 0] += d[0]
            pos[i, 2] += d[1]
            bewegt[i] = True
    return bewegt


def begruene(pos: np.ndarray, idx: np.ndarray, gruen) -> tuple:
    """Teilt graues Gelaende in (grau, wiese), je (pos, idx). Gemischte Dreiecke werden in 16
    kleinere zerlegt, damit die Grenze dem Bewuchs folgt und nicht dem 10-m-Raster."""
    grau, wiese = [], []
    s = np.array([[i, j] for i in range(5) for j in range(5 - i)], float) / 4
    for t in pos[idx.reshape(-1, 3)]:
        probe = t[0] + s[:, :1] * (t[1] - t[0]) + s[:, 1:] * (t[2] - t[0])
        g = np.array([gruen(p[0], p[2]) for p in probe])
        if g.min() > 0.5 or g.max() <= 0.5:
            (wiese if g.min() > 0.5 else grau).append(t)
            continue
        ecke = {(i, j): probe[n] for n, (i, j) in enumerate((i, j) for i in range(5) for j in range(5 - i))}
        for i in range(4):
            for j in range(4 - i):
                teile = [(ecke[i, j], ecke[i + 1, j], ecke[i, j + 1])]
                if i + j < 3:
                    teile.append((ecke[i + 1, j], ecke[i + 1, j + 1], ecke[i, j + 1]))
                for k in teile:
                    k = np.array(k)
                    m = k.mean(axis=0)
                    (wiese if gruen(m[0], m[2]) > 0.5 else grau).append(k)
    return tuple((np.array(q, np.float32).reshape(-1, 3), np.arange(len(q) * 3, dtype=np.int32)) for q in (grau, wiese))
