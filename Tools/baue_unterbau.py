"""Findet Hauswände, die über dem Gelände hängen, und plant darunter einen gemauerten Unterbau.

Eingang: Wände, Dächer und Böden aus Godot/daten/sektoren. Nach konvertiere_sektoren.py erneut ausführen.
Ausgang: Godot/strecke/unterbau.json, je Sektor eine flache Liste aus
x1, z1, x2, z2, Oberkante, Unterkante 1, Unterkante 2, Art (0 = Mauer mit Strebepfeilern,
1 = Sturz über einer Durchfahrt, 2 = Mauer an einer Fahrbahn, ohne Pfeiler).

Am Hang reicht das Gebäudemodell nur bis zu einer einheitlichen Höhe, das Gelände fällt darunter weg.
"""
import collections
import json
import math
from pathlib import Path

import numpy as np

from baue_hallendetail import BODEN, DAECHER, SPIELFELD, Raster

WURZEL = Path(__file__).resolve().parent.parent
WAENDE = {"Wall", "WandBlind", "WandModern", "WandHalle", "WandSchuppen", "WandBeton", "Sockel", "Tor", "Laden"}
LUFT = 0.35           # so viel Abstand zum Boden fällt noch nicht auf
DURCHFAHRT = 4.8     # lichte Höhe über Fahrbahnen
KURZ = 8.0           # kürzere Wandzüge in der Höhe sind Erker, Gauben oder Vordächer
TIEF = 0.6            # so weit reicht der Unterbau in den Boden


def zuege(stuecke):
    """Nur zusammenhängende Wandzüge behalten. Kurze Züge bleiben, wenn sie knapp über dem Boden enden."""
    eltern = {}

    def wurzel(k):
        while eltern.setdefault(k, k) != k:
            k = eltern[k]
        return k

    for a, b in stuecke:
        eltern[wurzel(a)] = wurzel(b)
    # Ecken verschiedener Wände treffen sich nur auf etwa 30 cm genau.
    ecken = list(eltern)
    felder = collections.defaultdict(list)
    for k in ecken:
        felder[int(k[0] // 1), int(k[1] // 1)].append(k)
    for k in ecken:
        for i in (-1, 0, 1):
            for j in (-1, 0, 1):
                for q in felder.get((int(k[0] // 1) + i, int(k[1] // 1) + j), ()):
                    if math.dist(k, q) < 0.35:
                        eltern[wurzel(k)] = wurzel(q)
    lang, hoch = collections.Counter(), collections.defaultdict(float)
    for (a, b), s in stuecke.items():
        w = wurzel(a)
        lang[w] += math.dist(a, b)
        hoch[w] = max(hoch[w], s[4] - min(s[5:7]) - TIEF)
    gut = {k: s for k, s in stuecke.items() if lang[wurzel(k[0])] >= KURZ or hoch[wurzel(k[0])] < 2.2}
    return gut, len(stuecke) - len(gut)


def main(ziel=None):
    stadt = json.loads((WURZEL / "Godot/daten/sektoren.json").read_text(encoding="utf-8"))["sektoren"]
    boden, dach, kanten, punkte = Raster(), Raster(), collections.defaultdict(list), []
    for e in stadt:
        roh = (WURZEL / f"Godot/daten/sektoren/{e['id']}.msh").read_bytes()
        ort = 0
        for a in e["abschnitte"]:
            n, m = int(a["v"]), int(a["i"])
            nach = ort + n * (20 if a.get("uv") else 12)
            wand = a["n"].startswith("LoD2_") and a["a"] in WAENDE
            if a["a"] in BODEN or a["a"] in DAECHER or wand:
                p = np.frombuffer(roh, np.float32, n * 3, ort).reshape(-1, 3).astype(float)
                d = p[np.frombuffer(roh, np.uint32, m, nach)].reshape(-1, 3, 3)
                if not wand:
                    (boden if a["a"] in BODEN else dach).dazu(d, a["a"])
                    ort = nach + m * 4
                    continue
                q, r = d.reshape(-1, 3), np.roll(d, -1, axis=1).reshape(-1, 3)
                drin = ((q[:, 0] > SPIELFELD[0] - 60) & (q[:, 0] < SPIELFELD[2] + 60)
                        & (q[:, 2] > SPIELFELD[1] - 60) & (q[:, 2] < SPIELFELD[3] + 60))
                weit = np.hypot(q[:, 0] - r[:, 0], q[:, 2] - r[:, 2])
                teile = weit.astype(int) + 1
                for zahl in np.unique(teile[drin]):
                    g = drin & (teile == zahl)
                    for k in range(zahl + 1):
                        punkte.append(q[g] + (r[g] - q[g]) * k / zahl)
                # Nur waagerechte Unterkanten tragen einen Unterbau.
                oben = np.repeat(d[:, :, 1].max(1), 3)
                g = drin & (weit > 0.15) & (abs(q[:, 1] - r[:, 1]) < 0.05) & (oben > q[:, 1] + 0.2)
                kanten[e["id"]] += np.column_stack(
                    [q[g, 0], q[g, 2], r[g, 0], r[g, 2], np.minimum(q[g, 1], r[g, 1])]).tolist()
            ort = nach + m * 4
    # Tiefste Wandstelle je Quadratmeter.
    w = np.concatenate(punkte)
    w = w[np.argsort(-w[:, 1], kind="stable")]
    tiefste = dict(zip(zip(np.round(w[:, 0]).astype(int).tolist(), np.round(w[:, 2]).astype(int).tolist()), w[:, 1].tolist()))
    plan, laenge, hoch, strasse, erker = {}, 0.0, 0.0, 0, 0
    for sektor, liste in sorted(kanten.items()):
        stuecke = {}
        for x1, z1, x2, z2, y in liste:
            if not (SPIELFELD[0] < x1 < SPIELFELD[2] and SPIELFELD[1] < z1 < SPIELFELD[3]):
                continue
            weit = math.hypot(x2 - x1, z2 - z1)
            teile = max(1, math.ceil(weit / 2.5))
            for k in range(teile):
                a = (x1 + (x2 - x1) * k / teile, z1 + (z2 - z1) * k / teile)
                b = (x1 + (x2 - x1) * (k + 1) / teile, z1 + (z2 - z1) * (k + 1) / teile)
                mitte = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
                s = (round(mitte[0]), round(mitte[1]))
                # Darunter setzt sich das Haus fort, oder die Wand steht auf einem Dach.
                if min(tiefste.get((s[0] + i, s[1] + j), 1e9) for i in range(-1, 2) for j in range(-1, 2)) < y - 0.3:
                    continue
                funde = [max((f for f in boden.hoehen(*q) if f[0] < y + 0.5), default=None) for q in (a, mitte, b)]
                grund = [f and f[0] for f in funde]
                if None in grund or y - min(grund) < LUFT:
                    continue
                if any(max(grund) < h < y + 0.3 for h, _ in dach.hoehen(*mitte)):
                    continue
                unten = [min(grund[0], grund[1]) - TIEF, min(grund[2], grund[1]) - TIEF]
                # Über einer Fahrbahn bleibt eine Durchfahrt, die Mauer endet als waagerechter Sturz.
                sturz = 0
                nx, nz = (b[1] - a[1]) / math.dist(a, b) * 1.8, (a[0] - b[0]) / math.dist(a, b) * 1.8
                if y - min(grund) > 5 and any(h[1] == "Road" for q in (a, mitte, b) for v in (-1, 1)
                                              for h in boden.hoehen(q[0] + nx * v, q[1] + nz * v)):
                    sturz = 2
                if any(f[1] == "Road" for f in funde):
                    sturz = 1
                    unten = [math.ceil((max(grund) + DURCHFAHRT) * 2) / 2] * 2
                    if unten[0] > y - 0.5:
                        strasse += 1
                        continue
                schluessel = tuple(sorted(((round(a[0], 1), round(a[1], 1)), (round(b[0], 1), round(b[1], 1)))))
                stuecke[schluessel] = [round(v, 2) for v in (*a, *b, y, *unten, sturz)]
        # Doppelte Wände liegen etwa 10 cm nebeneinander. Hat nur eine die Fahrbahn getroffen, entfällt die andere,
        # sonst mauert sie die Durchfahrt zu.
        def mitte_von(s):
            return (s[0] + s[2]) / 2, (s[1] + s[3]) / 2
        stuerze = [mitte_von(s) for s in stuecke.values() if s[7] == 1]
        stuecke = {k: s for k, s in stuecke.items()
                   if s[7] == 1 or all(math.dist(mitte_von(s), m) > 0.35 for m in stuerze)}
        # Auch sonst genügt eine von beiden, wenn sich ihre Enden decken.
        einzeln = {}
        for k, s in stuecke.items():
            a, b = s[:2], s[2:4]
            if not any(q[7] == s[7] and (math.dist(a, q[:2]) < 0.3 and math.dist(b, q[2:4]) < 0.3
                                        or math.dist(a, q[2:4]) < 0.3 and math.dist(b, q[:2]) < 0.3)
                       for q in einzeln.values()):
                einzeln[k] = s
        stuecke = einzeln
        stuecke, weg = zuege(stuecke)
        erker += weg
        if stuecke:
            plan[sektor] = [v for s in stuecke.values() for v in s]
            laenge += sum(math.hypot(s[2] - s[0], s[3] - s[1]) for s in stuecke.values())
            hoch = max(hoch, max(s[4] - min(s[5:7]) - TIEF for s in stuecke.values()))
    text = json.dumps(plan, separators=(",", ":"))
    Path(ziel or WURZEL / "Godot/strecke/unterbau.json").write_text(text + "\n", encoding="utf-8", newline="\n")
    print("Unterbau: %d Stücke, %.0f m, höchstens %.1f m hoch, %d Sektoren, %d kB; offen über Straßen %d, als Erker %d" % (
        sum(len(v) for v in plan.values()) // 8, laenge, hoch, len(plan), len(text) // 1000, strasse, erker))
    return plan


if __name__ == "__main__":
    import sys
    main(*sys.argv[1:2])
