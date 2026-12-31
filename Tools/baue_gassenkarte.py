#!/usr/bin/env python3
"""Belagsplan der Alten Bergstrasse aus den Hausfluchten (nicht aus dem breiteren Strassenimport).

Aufruf:  python Tools/baue_gassenkarte.py [Planbild.png]

Schreibt Godot/strecke/gassenkarte.bin, 16-Bit-Gleitkomma RGBA, eine Zelle je RASTER Meter:
  R  Lauflaenge entlang der Gasse in m, vom Schmalzturm bergauf
  G  Abstand zur Fahrbahnmitte in m, rechts positiv
  B  Abstand zur Fahrbahnkante in m, Fahrbahn negativ; AUSSEN ausserhalb des Belags
  A  Abstand zur Hauswand in m
und Godot/strecke/gassenachse.json (Mitte, Quer, Kante, Wandabstaende je Meter) fuer die Ausstattung.
"""
import json
import sys
from pathlib import Path

import numpy as np

DATEN = Path(__file__).resolve().parent.parent / "Godot" / "daten"
ZIEL = DATEN.parent / "strecke"
ECKE, GROESSE, RASTER = (66.0, -18.0), (272.0, 156.0), 0.4
AUSSEN = 60.0
WAENDE = {"Wall", "Sockel", "Giebel", "WandModern", "WandBlind", "WandBeton", "Tor", "Tuer"}
START, SCHRITT = 15.0, 0.5
GEHWEG_MAX = 3.2


def dreiecke():
    waende, boden = [], []
    for e in json.loads((DATEN / "sektoren.json").read_text(encoding="utf-8"))["sektoren"]:
        if e["id"] not in ("S_P0_N1", "S_P0_P0"):
            continue
        roh, o = (DATEN / "sektoren" / (e["id"] + ".msh")).read_bytes(), 0
        for a in e["abschnitte"]:
            v = np.frombuffer(roh, "<f4", a["v"] * 3, o).reshape(-1, 3)
            i = np.frombuffer(roh, "<i4", a["i"], o + a["v"] * 12)
            o += a["v"] * 12 + a["i"] * 4 + (a["v"] * 8 if a.get("uv") else 0)
            if a["a"] in WAENDE:
                waende.append(v[i].reshape(-1, 3, 3))
            elif a["a"] in ("Road", "Plaza"):
                boden.append(v[i].reshape(-1, 3, 3))
    return np.concatenate(waende), np.concatenate(boden)


def glatt(werte, sigma):
    n = int(sigma * 3)
    kern = np.exp(-0.5 * (np.arange(-n, n + 1) / sigma) ** 2)
    return np.convolve(np.pad(werte, n, mode="edge"), kern / kern.sum(), "valid")


def hoehe(boden, x, z):
    a, b, c = boden[:, 0], boden[:, 1], boden[:, 2]
    d = (b[:, 2] - c[:, 2]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 2] - c[:, 2])
    ok = abs(d) > 1e-9
    d = np.where(ok, d, 1)
    u = ((b[:, 2] - c[:, 2]) * (x - c[:, 0]) + (c[:, 0] - b[:, 0]) * (z - c[:, 2])) / d
    v = ((c[:, 2] - a[:, 2]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (z - c[:, 2])) / d
    m = ok & (u > -1e-4) & (v > -1e-4) & (u + v < 1.0001)
    return float((u * a[:, 1] + v * b[:, 1] + (1 - u - v) * c[:, 1])[m].max()) if m.any() else np.nan


def wandabstand(waende, o, d, y):
    w = waende[(waende[:, :, 1].min(1) < y + 2.5) & (waende[:, :, 1].max(1) > y + 0.6)]
    nah = np.inf
    for i, j in ((0, 1), (1, 2), (2, 0)):
        a = w[:, i][:, [0, 2]]
        e = w[:, j][:, [0, 2]] - a
        r = a - o
        n = d[0] * e[:, 1] - d[1] * e[:, 0]
        ok = abs(n) > 1e-9
        n = np.where(ok, n, 1)
        t = (r[:, 0] * e[:, 1] - r[:, 1] * e[:, 0]) / n
        u = (r[:, 0] * d[1] - r[:, 1] * d[0]) / n
        t = t[ok & (t > 0.05) & (u >= 0) & (u <= 1)]
        nah = min(nah, t.min()) if len(t) else nah
    return nah


def main():
    waende, boden = dreiecke()
    orte = json.loads((DATEN / "orte.json").read_text(encoding="utf-8"))
    teile = next(s for s in orte["strassen"] if s["n"] == "Alte Bergstraße")["teile"]
    linie = np.array(max(teile, key=lambda t: t[0] if len(t) == 28 else 0), float).reshape(-1, 2)[::-1] / 100
    lang = np.r_[0, np.cumsum(np.linalg.norm(np.diff(linie, axis=0), axis=1))]
    s = np.arange(START, lang[-1], SCHRITT)
    p = np.stack([glatt(np.interp(s, lang, linie[:, k]), 5) for k in (0, 1)], 1)
    for _ in range(2):   # Achse zweimal zwischen die Hausfluchten ruecken
        t = np.gradient(p, axis=0)
        t /= np.linalg.norm(t, axis=1)[:, None]
        quer = np.stack([-t[:, 1], t[:, 0]], 1)
        y = np.array([hoehe(boden, *q) for q in p])
        y = np.where(np.isnan(y), np.interp(s, s[~np.isnan(y)], y[~np.isnan(y)]), y)
        r = np.array([wandabstand(waende, q, n, h) for q, n, h in zip(p, quer, y)])
        l = np.array([wandabstand(waende, q, -n, h) for q, n, h in zip(p, quer, y)])
        # Quergassen und Hoefe unterbrechen die Flucht, die Kante laeuft durch.
        rk, lk = (np.interp(s, s[w < 7.5], w[w < 7.5]) for w in (r, l))
        p = p + quer * glatt(np.clip((rk - lk) / 2, -1.6, 1.6), 9)[:, None]
    halb = glatt(np.clip((np.minimum(rk, 5.4) + np.minimum(lk, 5.4)) / 2 - 1.45, 1.95, 2.75), 14)
    bogen = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]

    nx, nz = (int(round(g / RASTER)) for g in GROESSE)
    gx = ECKE[0] + (np.arange(nx) + 0.5) * RASTER
    gz = ECKE[1] + (np.arange(nz) + 0.5) * RASTER
    feld = np.zeros((nz, nx, 4), np.float32)
    feld[..., 2] = AUSSEN
    a, b = p[:-1], np.diff(p, axis=0)
    laenge2 = (b ** 2).sum(1)
    for iz, z in enumerate(gz):
        q = np.stack([gx, np.full(nx, z)], 1)
        nah = np.where(((q[:, None] - p[None, ::8]) ** 2).sum(2).min(1) < 12 ** 2)[0]
        if not len(nah):
            continue
        q = q[nah]
        rel = q[:, None] - a[None]
        u = np.clip((rel * b).sum(2) / laenge2, 0, 1)
        dist = np.linalg.norm(rel - u[..., None] * b, axis=2)
        k = dist.argmin(1)
        n = np.arange(len(k))
        # Quer weich zwischen den Stationen, sonst springt der Verband an jedem Knick.
        richtung = quer[k] + (quer[k + 1] - quer[k]) * u[n, k][:, None]
        seite = np.sign((rel[n, k] * richtung).sum(1))
        lauf = bogen[k] + u[n, k] * np.sqrt(laenge2[k])
        breite = np.interp(lauf, bogen, halb)
        wand = np.where(seite > 0, np.interp(lauf, bogen, r.clip(0, 30)), np.interp(lauf, bogen, l.clip(0, 30)))
        kante = dist[n, k] - breite
        innen = (lauf > 0.02) & (lauf < bogen[-1] - 0.02) & (kante < GEHWEG_MAX + 1.2)
        feld[iz, nah[innen]] = np.stack([lauf, seite * dist[n, k], kante, wand - dist[n, k]], 1)[innen]
    (ZIEL / "gassenkarte.bin").write_bytes(feld.astype("<f2").tobytes())
    achse = {"feld": [*ECKE, nx, nz, RASTER], "stationen": [
        [round(float(w), 2) for w in (bogen[i], *p[i], y[i], *quer[i], halb[i], min(r[i], 30), min(l[i], 30))]
        for i in range(0, len(p), 2)]}
    (ZIEL / "gassenachse.json").write_text(json.dumps(achse, separators=(",", ":")), encoding="utf-8", newline="\n")
    print("Laenge %.0f m, halbe Fahrbahn %.2f-%.2f m, Feld %dx%d" % (bogen[-1], halb.min(), halb.max(), nx, nz))
    if len(sys.argv) > 1:
        from PIL import Image
        e, w = feld[..., 2], feld[..., 3]
        bild = np.full((nz, nx, 3), 255, np.uint8)
        bild[e < GEHWEG_MAX] = (170, 90, 70)
        bild[(e < GEHWEG_MAX) & (w < 0)] = (40, 40, 40)
        bild[e < 0.3] = (230, 230, 230)
        bild[e < 0] = (120, 120, 120)
        Image.fromarray(bild).resize((nx * 2, nz * 2), 0).save(sys.argv[1])


if __name__ == "__main__":
    main()
