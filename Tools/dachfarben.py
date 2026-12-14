"""Dachfarbe je LoD2-Haus aus dem DOP40 (Bayerische Vermessungsverwaltung, CC BY 4.0).

Aufruf: python Tools/dachfarben.py
Schreibt nur Mittelwerte je Haus, kein Foto: Content/SourceData/Geodaten/Stadt/dachfarben.json
"""
import json

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from lod2_gebaeude import Lod2
from stadtgruen import GRENZEN, ROOT, luftbild

KACHELN = 2
VERSATZ = (0.6, 2.4)    # Meter; Foto gegen Grundrisse, per Deckungsprobe bestimmt


def main():
    lod = Lod2()
    x0, z0, x1, z1 = GRENZEN
    breite = (x1 - x0) / KACHELN
    farben = {}
    for i in range(KACHELN):
        for j in range(KACHELN):
            g = (x0 + i * breite, z0 + j * breite, x0 + (i + 1) * breite, z0 + (j + 1) * breite)
            foto = np.asarray(luftbild(ROOT, g), np.float32)
            s = foto.shape[1] / breite
            nummer = Image.new("I", (foto.shape[1], foto.shape[0]), 0)
            stift = ImageDraw.Draw(nummer)
            for k, haus in enumerate(lod.haeuser):
                for f in haus["flaechen"]:
                    if f["typ"] == "RoofSurface":
                        r = f["ringe"][0]
                        if g[0] <= r[:, 0].mean() < g[2] and g[1] <= r[:, 2].mean() < g[3]:
                            stift.polygon([((x + VERSATZ[0] - g[0]) * s, (z + VERSATZ[1] - g[1]) * s)
                                           for x, z in r[:, [0, 2]]], fill=k + 1)
            nr = np.asarray(nummer, np.int32)
            rand = np.asarray(Image.fromarray(nr).filter(ImageFilter.MinFilter(3)), np.int32)
            nr = np.where(rand == nr, nr, 0).ravel()
            ordnung = np.argsort(nr, kind="stable")
            grenzen = np.searchsorted(nr[ordnung], np.arange(len(lod.haeuser) + 2))
            pix = foto.reshape(-1, 3)
            for k, haus in enumerate(lod.haeuser):
                p = pix[ordnung[grenzen[k + 1]:grenzen[k + 2]]]
                # Ueberhaengende Baumkronen gehoeren nicht zum Dach.
                p = p[(2 * p[:, 1] - p[:, 0] - p[:, 2]) / (p.sum(axis=1) + 1) < 0.05]
                if len(p) < 8 or not haus["id"]:
                    continue
                hell = p @ np.array([0.299, 0.587, 0.114])
                lo, hi = np.percentile(hell, [30, 95])
                p = p[(hell >= lo) & (hell <= hi)]
                farben[haus["id"]] = [int(round(v)) for v in p.mean(axis=0)]
    ziel = ROOT / "Content/SourceData/Geodaten/Stadt/dachfarben.json"
    ziel.write_text(json.dumps(farben, separators=(",", ":"), sort_keys=True), encoding="utf-8")
    print(len(farben), "von", len(lod.haeuser), "Haeusern")


if __name__ == "__main__":
    main()
