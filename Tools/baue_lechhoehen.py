"""Rastere die Dachhöhen am Lech aus den konvertierten Sektoren (Meter, x/z)."""
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1] / "Godot"
SIZE = 2048  # 50 cm je Pixel, 1024 m um den Kartenursprung


def raster(z, tri):
    # Baryzentrische Höhe am Pixelzentrum. Je Spalte bleibt der höchste Treffer.
    x, h, y = tri.T.astype(float)
    x, y = x * 2 + SIZE / 2 - .5, y * 2 + SIZE / 2 - .5
    left, right = max(0, int(np.ceil(x.min()))), min(SIZE, int(np.floor(x.max())) + 1)
    top, bottom = max(0, int(np.ceil(y.min()))), min(SIZE, int(np.floor(y.max())) + 1)
    if right <= left or bottom <= top:
        return
    a, b = x[1:] - x[0]
    c, d = y[1:] - y[0]
    det = a * d - b * c
    if abs(det) < 1e-6:
        return
    u = np.arange(left, right) - x[0]
    v = np.arange(top, bottom)[:, None] - y[0]
    s, t = (u*d - v*b)/det, (v*a - u*c)/det
    heights = h[0] + s*(h[1]-h[0]) + t*(h[2]-h[0])
    patch = z[top:bottom, left:right]
    np.maximum(patch, heights, out=patch, where=(s >= 0) & (t >= 0) & (s+t <= 1))


def main():
    data = ROOT / "daten"
    z = np.zeros((SIZE, SIZE), dtype=np.float32)
    gruen = np.zeros_like(z)
    for sector in json.loads((data / "sektoren.json").read_text(encoding="utf8"))["sektoren"]:
        if any(i < -2 or i > 1 for i in sector["index"]):
            continue
        # Die Kronen bleiben getrennt von den harten Dachkanten.
        for x, y, v, size, typ in sector.get("baeume", []):
            scale = size * (.85 + .3 * typ)
            radius = (2.1 if typ > .62 else 3.45) * scale
            ix, iy = x*2 + SIZE/2 - .5, v*2 + SIZE/2 - .5
            r = int(np.ceil(radius * 2))
            i, j = max(0, int(ix)-r), max(0, int(iy)-r)
            a, b = min(SIZE, int(ix)+r+2), min(SIZE, int(iy)+r+2)
            if a <= i or b <= j:
                continue
            d = ((np.arange(i,a)-ix)**2 + (np.arange(j,b)[:,None]-iy)**2)/(radius*2)**2
            h = y + scale*(4.2+5.8*np.sqrt(np.maximum(0,1-d)))
            patch = gruen[j:b,i:a]
            np.maximum(patch,h,out=patch,where=d<1)
        with (data / "sektoren" / (sector["id"] + ".msh")).open("rb") as stream:
            for part in sector["abschnitte"]:
                n, m = part["v"], part["i"]
                if part["a"] in {"Roof", "Echtdach", "Flachdach", "Haube"}:
                    points = np.fromfile(stream, "<f4", 3*n).reshape(-1, 3)
                    indices = np.fromfile(stream, "<i4", m).reshape(-1, 3)
                    for tri in points[indices]:
                        raster(z, tri)
                else:
                    stream.seek(n*12 + m*4, 1)
                if part.get("uv"):
                    stream.seek(n*8, 1)
    print("Dachpixel", np.count_nonzero(z), "Höhe", z.max())
    if np.count_nonzero(z) < 100000 or z.max() > 127.5:
        raise ValueError("Unerwartete Dachhöhen am Lech")
    channels = np.stack([z, gruen, np.zeros_like(z)], axis=-1)
    Image.fromarray(np.clip(np.rint(channels*2),0,255).astype("uint8")).save(ROOT / "texturen" / "lechhoehen.png")


if __name__ == "__main__":
    main()
