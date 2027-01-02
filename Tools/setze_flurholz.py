#!/usr/bin/env python3
"""Stellt Obstbäume, Feldhecken und Strohballen (strecke/flurholz.bin) auf das fertige Gelände.

Nach baue_bahnflur.py und schliesse_suedkante.py laufen lassen: Beide ändern Geländehöhen, unter denen
die Gehölze schon stehen. Auf der Fahrbahn der B 17 wird nichts gestellt. Beliebig oft wiederholbar.
"""
import json
import struct
from pathlib import Path

import numpy as np

S = Path(__file__).resolve().parents[1] / "Godot/strecke"


def main():
    b17 = json.loads((S / "b17.json").read_text("utf8"))
    achsen = [(np.array(z["p"]).reshape(-1, 2) / 100, np.array(z["h"]) / 100) for z in b17["zuege"]]
    d = (S / "flurholz.bin").read_bytes()
    n, o = struct.unpack_from("<I", d)[0], 4
    aus = bytearray(struct.pack("<I", n))
    for _ in range(n):
        x, z, ende = struct.unpack_from("<iiI", d, o)
        h = np.fromfile(S / f"fuchstal/{x}_{z}.bin", "<f4")[:2601].copy()
        flur = np.array(b17["flur"].get(f"{x}_{z}", [])).reshape(-1, 2)
        h[flur[:, 0].astype(int)] = flur[:, 1] * .001
        q, teil = o + 12, bytearray()
        for art in range(3):
            k = struct.unpack_from("<I", d, q)[0]
            a = np.frombuffer(d, "<f4", k * 16, q + 4).reshape(k, 16).copy()
            q += 4 + k * 64
            if k:
                u, v = np.clip((a[:, 3] - x) / 8, 0, 49.999), np.clip((a[:, 11] - z) / 8, 0, 49.999)
                i, j = u.astype(int), v.astype(int)
                u, v, m = u - i, v - j, i + 51 * j
                g = np.where(u + v <= 1, h[m] * (1 - u - v) + h[m + 1] * u + h[m + 51] * v,
                             h[m + 52] * (u + v - 1) + h[m + 51] * (1 - u) + h[m + 1] * (1 - v))
                # Kleine Abweichungen sind gewollt (Hecken sitzen leicht im Hang).
                lose = abs(a[:, 7] - g) > .5
                a[lose, 7] = g[lose] - .04
                frei = np.ones(k, bool)
                if len(flur):
                    for p, halb in achsen:
                        ab = np.hypot(a[:, 3, None] - p[:, 0], a[:, 11, None] - p[:, 1])
                        frei &= (ab > halb + 1.6).all(1)
                if lose.any() or not frei.all():
                    print(f"{x}_{z} Art {art}: {lose.sum()} auf den Boden gesetzt, {(~frei).sum()} von der Fahrbahn entfernt")
                a = a[frei]
            teil += struct.pack("<I", len(a)) + a.astype("<f4").tobytes()
        assert q == ende
        aus += struct.pack("<iiI", x, z, len(aus) + 12 + len(teil)) + teil
        o = ende
    assert o == len(d)
    (S / "flurholz.bin").write_bytes(aus)


if __name__ == "__main__":
    main()
