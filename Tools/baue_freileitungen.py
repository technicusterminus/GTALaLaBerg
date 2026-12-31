"""Sucht Trassen für Freileitungen auf Holzmasten entlang ländlicher Straßen und Wege.

Eingang: Content/SourceData/Verkehr/netz.json, dazu Bäume und Dächer aus Godot/daten/sektoren.
Nach konvertiere_sektoren.py erneut ausführen.
Ausgang: Godot/strecke/freileitungen.json mit Masten als [x, z, Höhe der Straße] je Trasse.

Die Straßen und Häuser sind echt, die Leitungen nicht belegt: Sie stehen dort, wo Holzmasten in
der Gegend üblich sind, außerhalb der geschlossenen Bebauung. In der Stadt liegen die Kabel im Boden.
"""
import collections
import json
import math
from pathlib import Path

import numpy as np

WURZEL = Path(__file__).resolve().parent.parent
QUELLE = WURZEL / "Content/SourceData"
ABSTAND = 42.0        # Mastabstand
VERSATZ = (6.0, 7.5, 9.0, 10.5, 12.0)   # Abstände zur Straßenachse, die geprüft werden
KRONE = 3.4           # Kronenhalbmesser eines Baums der Größe 1
BEBAUT = 1800.0       # höchstens so viel Dachfläche im Quadrat von 150 m, in m² (8 %)
DAECHER = {"Roof", "Flachdach", "Echtdach"}
RAND = (-3000.0, -2500.0, 1000.0, 3500.0)
ZELLE = 2.0
SPIELFELD = (-2160.0, -1150.0, 960.0, 2170.0)   # wie STADT in kartenkante.gd
MINDESTENS = 4        # Masten je Trasse


def karte_von(stadt, arten):
    """Raster aller Flächen dieser Arten, wie sie das Spiel baut. Die LoD2-Quelle kennt nicht alle Häuser."""
    karte = np.zeros((int((RAND[2] - RAND[0]) / ZELLE), int((RAND[3] - RAND[1]) / ZELLE)), bool)
    for e in stadt:
        roh = (WURZEL / f"Godot/daten/sektoren/{e['id']}.msh").read_bytes()
        ort = 0
        for a in e["abschnitte"]:
            n, m = int(a["v"]), int(a["i"])
            nach = ort + n * (20 if a.get("uv") else 12)
            if a["a"] in arten:
                p = np.frombuffer(roh, np.float32, n * 3, ort).reshape(-1, 3)
                d = p[np.frombuffer(roh, np.uint32, m, nach)].reshape(-1, 3, 3)[:, :, (0, 2)]
                # Punkte dicht genug über jedes Dreieck streuen.
                kante = max(1, int(np.ceil(np.abs(d - np.roll(d, 1, 1)).max() / ZELLE * 1.5)))
                for teil in range(1, min(kante, 60) + 1):
                    for unter in range(teil + 1):
                        u, w = teil / min(kante, 60), unter / min(kante, 60)
                        q = d[:, 0] + (d[:, 1] - d[:, 0]) * (u - w) + (d[:, 2] - d[:, 0]) * w
                        i = ((q[:, 0] - RAND[0]) / ZELLE).astype(int)
                        j = ((q[:, 1] - RAND[1]) / ZELLE).astype(int)
                        gut = (i >= 0) & (j >= 0) & (i < karte.shape[0]) & (j < karte.shape[1])
                        karte[i[gut], j[gut]] = True
            ort = nach + m * 4
    return karte


def main():
    netz = json.loads((QUELLE / "Verkehr/netz.json").read_text(encoding="utf-8"))
    stadt = json.loads((WURZEL / "Godot/daten/sektoren.json").read_text(encoding="utf-8"))["sektoren"]
    dach = karte_von(stadt, DAECHER)
    fahrbahn = karte_von(stadt, {"Road"})
    # Summentafel: bebaute Fläche in jedem Rechteck mit vier Zugriffen.
    summe = np.pad(dach.astype(np.int64).cumsum(0).cumsum(1), ((1, 0), (1, 0)))

    def bebaut(p, weit):
        """Dachfläche in m² im Quadrat mit halber Kante weit."""
        i0, i1 = (int(np.clip((p[0] + w - RAND[0]) / ZELLE, 0, dach.shape[0])) for w in (-weit, weit))
        j0, j1 = (int(np.clip((p[1] + w - RAND[1]) / ZELLE, 0, dach.shape[1])) for w in (-weit, weit))
        return int(summe[i1, j1] - summe[i0, j1] - summe[i1, j0] + summe[i0, j0]) * ZELLE * ZELLE

    def laendlich(p):
        if not (SPIELFELD[0] < p[0] < SPIELFELD[2] and SPIELFELD[1] < p[1] < SPIELFELD[3]):
            return False
        i, j = int((p[0] - RAND[0]) / ZELLE), int((p[1] - RAND[1]) / ZELLE)
        if fahrbahn[i - 1:i + 2, j - 1:j + 2].any():
            return False
        return bebaut(p, 6.0) == 0 and bebaut(p, 75.0) < BEBAUT

    p, e = netz["p"], netz["e"]
    punkte = [(p[i] / 100, p[i + 1] / 100, p[i + 2] / 100) for i in range(0, len(p), 3)]
    arme = collections.defaultdict(dict)
    for i in range(0, len(e), 3):
        arme[e[i]][e[i + 1]] = arme[e[i + 1]][e[i]] = e[i + 2]
    # Zellen aller Straßen, damit kein Mast auf einer Nachbarstraße landet.
    linien = collections.defaultdict(list)
    for a in arme:
        for b in arme[a]:
            if a < b:
                n = max(1, int(math.dist(punkte[a][:2], punkte[b][:2]) // 4))
                for s in range(n + 1):
                    q = [punkte[a][k] + (punkte[b][k] - punkte[a][k]) * s / n for k in (0, 1)]
                    linien[int(q[0] // 20), int(q[1] // 20)].append(q)

    def strasse(q):
        i, j = int(q[0] // 20), int(q[1] // 20)
        return min((math.dist(q, r) for a in (-1, 0, 1) for b in (-1, 0, 1) for r in linien[i + a, j + b]), default=99)

    # Straßenzüge: an Verzweigungen geradeaus weiter, jede Kante einmal.
    benutzt, zuege = set(), []
    kanten = sorted(((a, b) for a in arme for b in arme[a] if a < b and arme[a][b] <= 3),
                    key=lambda k: -math.dist(punkte[k[0]][:2], punkte[k[1]][:2]))
    for a, b in kanten:
        if (a, b) in benutzt:
            continue
        benutzt.add((a, b))
        zug = [a, b]
        for _ in range(2):
            while True:
                vor, hier = punkte[zug[-2]], punkte[zug[-1]]
                w0 = math.atan2(hier[1] - vor[1], hier[0] - vor[0])
                wahl = None
                for c, klasse in arme[zug[-1]].items():
                    kante = (min(zug[-1], c), max(zug[-1], c))
                    if klasse > 3 or kante in benutzt or c == zug[-2]:
                        continue
                    knick = abs((math.atan2(punkte[c][1] - hier[1], punkte[c][0] - hier[0]) - w0 + math.pi) % math.tau - math.pi)
                    if knick < 0.6 and (wahl is None or knick < wahl[0]):
                        wahl = (knick, c, kante)
                if wahl is None:
                    break
                benutzt.add(wahl[2])
                zug.append(wahl[1])
            zug.reverse()
        zuege.append(zug)

    # Kronen, in denen keine Leitung hängen darf: [x, z, Halbmesser].
    kronen = collections.defaultdict(list)
    for sektor in stadt:
        for b in sektor.get("baeume", []):
            kronen[int(b[0] // 20), int(b[2] // 20)].append((b[0], b[2], KRONE * b[3]))

    def feld_frei(a, b):
        """Kein Baum und kein Haus unter den Drähten zwischen zwei Masten."""
        for s in range(int(ABSTAND // 3) + 1):
            t = min(1.0, s * 3 / ABSTAND)
            q = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
            i, j = int(q[0] // 20), int(q[1] // 20)
            if any(math.dist(q, k[:2]) < k[2] for x in (-1, 0, 1) for y in (-1, 0, 1) for k in kronen[i + x, j + y]):
                return False
            if bebaut(q, 3.0):
                return False
        return True

    trassen, alle = [], []
    for zug in zuege:
        beste = []
        for versatz in (v * s for v in VERSATZ for s in (1, -1)):
            for anfang in (4.0, 18.0, 32.0):
                lauf, rest, mast = [], anfang, []
                for a, b in zip(zug, zug[1:]):
                    A, B = punkte[a], punkte[b]
                    l = math.dist(A[:2], B[:2])
                    if l < 0.1:
                        continue
                    r = ((B[0] - A[0]) / l, (B[1] - A[1]) / l)
                    s = rest
                    while s < l:
                        q = (A[0] + r[0] * s - r[1] * versatz, A[1] + r[1] * s + r[0] * versatz)
                        frei = (abs(versatz) >= 9 or arme[a][b] >= 2) and laendlich(q) and strasse(q) > abs(versatz) - 1.0 \
                            and all(math.dist(q, x[:2]) > 60 for x in alle)
                        if mast and (not frei or not feld_frei(mast[-1], q)):
                            lauf.append(mast)
                            mast = []
                        if frei:
                            mast.append([round(q[0], 1), round(q[1], 1), round(A[2] + (B[2] - A[2]) * s / l, 2)])
                        s += ABSTAND
                    rest = s - l
                lauf.append(mast)
                laengste = max(lauf, key=len)
                if len(laengste) > len(beste):
                    beste = laengste
        if len(beste) >= MINDESTENS:
            trassen.append(beste)
            alle += beste
    print("Dachfläche gesamt %.0f m²" % (dach.sum() * ZELLE ** 2), "Büros Süd", bebaut((-996, 1853), 75), "Hauptplatz", bebaut((0, 0), 75))
    ziel = WURZEL / "Godot/strecke/freileitungen.json"
    ziel.write_text(json.dumps({"quelle": "Straßennetz © OpenStreetMap-Mitwirkende, ODbL 1.0; "
                                "Lage der Leitungen angenommen", "trassen": trassen},
                               ensure_ascii=False, separators=(",", ":")), encoding="utf-8", newline="\n")
    print("Trassen", len(trassen), "Masten", sum(map(len, trassen)))
    for t in sorted(trassen, key=len, reverse=True):
        print(len(t), t[0], t[-1])


if __name__ == "__main__":
    main()
