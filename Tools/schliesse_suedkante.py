"""Erste Geländereihe (Z 2180) der Flurkacheln -2155 und -1755 auf die Höhe der Stadtkante setzen.

    python Tools/schliesse_suedkante.py

Die Reihe stand durchgehend auf 45,99 m. Zwischen Stadt und Flur lag dadurch auf 800 m Länge ein bis zu
8 m hoher Wall. Braucht Godot/daten (Stadtsektoren). Danach baue_bahnflur.py und erzeuge_flurweite.py starten.
"""
import json
from pathlib import Path

import numpy as np

from baue_bahneinschnitt import lese_netz

WURZEL = Path(__file__).resolve().parents[1]
Z = 2180.0


def stadtkante():
    """Oberkante der Stadtsektoren entlang Z 2180 als Punktfolge X, Höhe."""
    d = WURZEL / "Godot/daten"
    hoch = {}
    for s in json.loads((d / "sektoren.json").read_text("utf8"))["sektoren"]:
        for a, t in lese_netz(d / "sektoren", s):
            if a["a"] in ("Ground", "Road") and len(t):
                p = t.reshape(-1, 3)
                for x, y, _ in p[abs(p[:, 2] - Z) < .01]:
                    k = round(float(x), 2)
                    hoch[k] = max(hoch.get(k, -99.0), float(y))
    x = np.array(sorted(hoch))
    return x, np.array([hoch[k] for k in x])


def main():
    x, y = stadtkante()
    for ecke in (-2155, -1755):
        pfad = WURZEL / f"Godot/strecke/fuchstal/{ecke}_2180.bin"
        a = np.fromfile(pfad, "<f4")
        ort = ecke + 8.0 * np.arange(51)
        neu = np.interp(ort, x, y).astype("<f4")
        print(ecke, "größte Änderung %.2f m, Stufe zur zweiten Reihe vorher %.2f m, nachher %.2f m" % (
            abs(neu - a[:51]).max(), abs(a[:51] - a[51:102]).max(), abs(neu - a[51:102]).max()))
        a[:51] = neu
        a.tofile(pfad)
    unterseite()


def unterseite():
    """Der amtliche Baukörper der Waldwegbrücke über der B 17 ist unten offen: Deckfläche nach unten spiegeln."""
    pfad = WURZEL / "Godot/strecke/fuchstal/-1755_2180.geo"
    v = np.fromfile(pfad, "<f4").reshape(-1, 6)
    unten = v[:, 1].min()
    nur = v.reshape(-1, 3, 6)
    if (nur[:, :, 1] < unten + .01).all(1).any():
        return
    deckel = nur[(nur[:, :, 1] > unten + 1).all(1)][:, ::-1].copy()
    deckel[:, :, 1], deckel[:, :, 4] = unten, 0
    v[:, 5] = deckel[:, :, 5] = v[:, 1].max() - .5      # Der Hausshader malte sonst Fenster auf die Brüstung.
    np.concatenate([v, deckel.reshape(-1, 6)]).astype("<f4").tofile(pfad)
    print("Waldwegbrücke: %d Dreiecke Unterseite" % len(deckel))


if __name__ == "__main__":
    main()
