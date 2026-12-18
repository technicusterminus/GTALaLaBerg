"""Fensterfelder, die nicht ganz auf die Wand passen, bekommen blinden Putz.

Die Fenster malt der Stadtshader in ein Weltraster (Achse 2,4 m in der Altstadt, 2,7 m draussen,
Geschoss 3,25 m ab 0,4 m). Von Dachschraegen, Hausecken, Gelaende und Ladenband weiss er nichts und
schnitt Fenster dort mittendurch. Hier wird jede Wand an den betroffenen Feldern geteilt: ganze
Fenster bleiben "Wall", angeschnittene Felder werden "WandBlind" (gleicher Putz, kein Fenster).
"""
import math

import numpy as np

ALTSTADT = np.array([110.0, -40.0])
GESCHOSS, SOCKEL = 3.25, 0.4
SCHRITT = 0.0087266              # auf 0,5 Grad rastet der Shader die Wandrichtung ein
# Wahrzeichen mit eigener Fassade im Shader oder als Modell: x, z, Radius.
EIGEN = ((-49.8, -30.6, 26.0), (49.5, -18.5, 16.0), (376.0, 111.0, 30.0))
HALB, RAND = 0.475, 0.12        # halbe Fensterbreite, Mindestabstand der Fasche zum Wandende
_PROBE = np.array([[a, b] for a in np.linspace(-1, 1, 5) for b in np.linspace(0, 1, 5)])


ALTSTADT_R = 330.0              # harte Rastergrenze im Shader


def achse_an(x: float, z: float, x1=None, z1=None):
    """Achsmass wie im Shader; None, wenn die Wand (x,z)-(x1,z1) ueber die Rastergrenze reicht."""
    if any(math.hypot(x - ex, z - ez) < r for ex, ez, r in EIGEN):
        return None
    enden = [(x, z)] + ([(x1, z1)] if x1 is not None else [])
    innen = {math.hypot(a - ALTSTADT[0], b - ALTSTADT[1]) < ALTSTADT_R for a, b in enden}
    if len(innen) > 1:
        return None
    return 2.4 if innen.pop() else 2.7


def raste_wand(pkt: np.ndarray, n: np.ndarray) -> tuple:
    """Dreht eine Wand, deren Richtung knapp auf der Rundungsgrenze des Shaders liegt, um Millimeter
    davon weg: sonst rundet jedes Dreieck anders und das Fensterraster springt mitten in der Wand.
    Liefert (Punkte, Rastschritt); alle Wandstuecke mit gleichem Schritt teilen ein Raster."""
    w = math.atan2(n[0], -n[2]) / SCHRITT
    fern = w - round(w)
    ziel = round(w) + max(-0.42, min(0.42, fern))
    nn = np.array([math.sin(ziel * SCHRITT), 0.0, -math.cos(ziel * SCHRITT)])
    m = pkt.mean(axis=0)
    pkt = pkt - ((pkt - m) @ nn)[:, None] * nn
    return pkt, round(w) % 360


def _drin(tri: np.ndarray, p: np.ndarray) -> np.ndarray:
    """tri (n, 3, 2), p (m, 2) -> Maske (m): Punkt in irgendeinem Dreieck."""
    a, b, c = tri[:, 0], tri[:, 1], tri[:, 2]

    def seite(u, v):
        return (v[:, 0] - u[:, 0]) * (p[:, None, 1] - u[:, 1]) - (v[:, 1] - u[:, 1]) * (p[:, None, 0] - u[:, 0])
    s = np.stack([seite(a, b), seite(b, c), seite(c, a)])
    return ((s >= -1e-3).all(axis=0) | (s <= 1e-3).all(axis=0)).any(axis=1)


def _schneide(poly: list, k: int, wert: float, unten: bool) -> list:
    aus = []
    for i, p in enumerate(poly):
        q = poly[(i + 1) % len(poly)]
        dp, dq = (p[k] - wert, q[k] - wert) if not unten else (wert - p[k], wert - q[k])
        if dp >= 0:
            aus.append(p)
        if (dp > 0) != (dq > 0) and dp != dq and dp * dq < 0:
            aus.append(p + (q - p) * (dp / (dp - dq)))
    return aus


JOCH, PFEILER = 3.4, 0.12         # Ladenzone im Shader: Joch in m, Anteil des Pfeilers am Jochanfang


def ladenjoche(a: np.ndarray, b: np.ndarray, aussen: np.ndarray) -> tuple:
    """Teilt eine Ladenkante a-b (xz) in den Pfeilern der gemalten Schaufenster. Liefert
    (a, b, schnitte, von, bis): die Kante auf das Shaderraster gedreht, Laengen ab a fuer Stufen im
    Band, und den Abschnitt mit Schaufenstern. Ein Randfeld, von dem weniger als ein halbes Joch Glas
    uebrig ist, bleibt Putz."""
    w = math.atan2(aussen[0], -aussen[1]) / SCHRITT
    ziel = round(w) + max(-0.42, min(0.42, w - round(w)))
    m, halb = (a + b) / 2, float(np.linalg.norm(b - a)) / 2
    d = np.array([math.cos(ziel * SCHRITT), math.sin(ziel * SCHRITT)])
    if np.dot(d, b - a) < 0:
        d = -d
    a, b, laenge = m - d * halb, m + d * halb, 2 * halb
    t = np.array([math.cos(round(w) * SCHRITT), math.sin(round(w) * SCHRITT)])
    u0, u1 = float(a @ t), float(b @ t)
    # Die Bildschirmableitung liefert dem Shader die Normale nach innen: sein Raster laeuft gegen t,
    # der Pfeiler liegt deshalb vor der Jochgrenze.
    mitte = -PFEILER / 2 * JOCH
    k0, k1 = sorted((u0, u1))
    schnitte = sorted((k * JOCH + mitte - u0) / (u1 - u0) * laenge
                      for k in range(math.ceil((k0 - mitte) / JOCH), math.floor((k1 - mitte) / JOCH) + 1))
    if not schnitte:
        return a, b, [], 0.0, laenge
    von = schnitte[0] if schnitte[0] + mitte < JOCH / 2 else 0.0
    bis = schnitte[-1] if laenge - schnitte[-1] + mitte < JOCH / 2 else laenge
    if bis - von < 0.5:
        von, bis = 0.0, laenge
    # Stufen nicht knapp vor der Hausecke: das Reststueck laeuft mit dem Nachbarjoch.
    return a, b, [s for s in schnitte if 1.0 <= s <= laenge - 1.0], von, bis


def teile_wand(pkt: np.ndarray, tris: list, boden_an, laden_bis=None):
    """pkt (n, 3), tris: eine Wandebene eines Hauses. boden_an(x, z) -> Gelaendehoehe vor der Wand.
    Das ist der hoechste Boden im Umkreis: am Hang liegt er talseitig tiefer, dort ragte ein
    scheinbar vergrabenes Fenster hinter der Sockelstufe hervor; auch die werden blind.
    laden_bis: Oberkante des Ladenbands ueber dem Gelaende. Liefert (fenster, blind) als Listen von
    Dreiecken (3, 3) oder None, wenn nichts zu teilen ist."""
    d = pkt[np.asarray(tris)]
    n = np.cross(d[:, 1] - d[:, 0], d[:, 2] - d[:, 0])
    n = n[np.argmax(np.abs(n).sum(axis=1))]
    w = round(math.atan2(n[0], -n[2]) / SCHRITT) * SCHRITT
    t = np.array([math.cos(w), math.sin(w)])
    m = d.reshape(-1, 3).mean(axis=0)
    if abs(n[1]) > 0.1 * np.linalg.norm(n):
        return None
    uy = np.stack([d[:, :, [0, 2]] @ t, d[:, :, 1]], axis=2)      # (k, 3, 2)
    lo, hi = uy.reshape(-1, 2).min(axis=0), uy.reshape(-1, 2).max(axis=0)
    quer = m[[0, 2]] - t * (m[[0, 2]] @ t)
    e0, e1 = quer + t * lo[0], quer + t * hi[0]
    achse = achse_an(e0[0], e0[1], e1[0], e1[1])
    if achse is None or achse_an(m[0], m[2]) is None:
        return None
    i0, i1 = math.floor(lo[0] / achse), math.floor(hi[0] / achse)
    r0, r1 = math.floor((lo[1] - SOCKEL) / GESCHOSS), math.floor((hi[1] - SOCKEL) / GESCHOSS)
    blind = set()
    for i in range(i0, i1 + 1):
        um = (i + 0.5) * achse
        xz = m[[0, 2]] + t * (um - m[[0, 2]] @ t)
        boden = boden_an(xz[0], xz[1])
        for r in range(r0, r1 + 1):
            y = SOCKEL + (r + 0.27) * GESCHOSS
            oben = y + 1.55
            if boden is not None:
                if oben < boden - 4.0:
                    continue                    # tief unter der Erde: sieht niemand
                if y < boden + 0.25 or (laden_bis and y - 0.05 < boden + laden_bis):
                    blind.add((i, r))
                    continue
            p = np.column_stack([um + _PROBE[:, 0] * (HALB + RAND), y - 0.08 + _PROBE[:, 1] * 1.75])
            innen = _drin(uy, p)
            if innen.any() and not innen.all():
                blind.add((i, r))
    if not blind:
        return None
    fenster, zu = [], []
    for k in range(len(d)):
        a, b = uy[k].min(axis=0), uy[k].max(axis=0)
        for art_, teil in _stuecke(d[k], uy[k], a, b, achse, blind):
            ziel = zu if art_ else fenster
            for j in range(1, len(teil) - 1):
                q = np.array([teil[0][2:], teil[j][2:], teil[j + 1][2:]])
                if np.linalg.norm(np.cross(q[1] - q[0], q[2] - q[0])) > 2e-4:
                    ziel.append(q)
    return fenster, zu


def _stuecke(p3, p2, a, b, achse, blind):
    """Zerlegt ein Dreieck in moeglichst wenige konvexe Stuecke gleicher Art."""
    poly = [np.concatenate([p2[j], p3[j]]) for j in range(3)]
    i0, i1 = math.floor(a[0] / achse), math.floor(b[0] / achse)
    r0, r1 = math.floor((a[1] - SOCKEL) / GESCHOSS), math.floor((b[1] - SOCKEL) / GESCHOSS)
    muster = [tuple((i, r) in blind for i in range(i0, i1 + 1)) for r in range(r0, r1 + 1)]
    r = 0
    while r < len(muster):
        s = r
        while s + 1 < len(muster) and muster[s + 1] == muster[r]:
            s += 1
        zeile = poly
        if r > 0:
            zeile = _schneide(zeile, 1, SOCKEL + (r0 + r) * GESCHOSS, False)
        if s < len(muster) - 1:
            zeile = _schneide(zeile, 1, SOCKEL + (r0 + s + 1) * GESCHOSS, True)
        i = 0
        while i < len(muster[r]) and len(zeile) >= 3:
            j = i
            while j + 1 < len(muster[r]) and muster[r][j + 1] == muster[r][i]:
                j += 1
            teil = zeile
            if i > 0:
                teil = _schneide(teil, 0, (i0 + i) * achse, False)
            if j < len(muster[r]) - 1 and len(teil) >= 3:
                teil = _schneide(teil, 0, (i0 + j + 1) * achse, True)
            if len(teil) >= 3:
                yield muster[r][i], teil
            i = j + 1
        r = s + 1
