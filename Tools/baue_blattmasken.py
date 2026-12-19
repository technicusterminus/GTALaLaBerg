"""Erzeuge die Blattmasken für kronenlaub.gdshader (NumPy und Pillow).

Vier Zweige je Baumart, pro Blatt ein eigenes lokales Koordinatensystem.
R = Helligkeit mit Adern, G = Lichtdurchlass (Holz 0), B = Neigung, A = Umriss.
Die Karten enthalten lineare Materialdaten, keine sRGB-Farben.
"""
from pathlib import Path
import math
import random

import numpy as np
from PIL import Image

ZIEL = Path(__file__).resolve().parents[1] / "Godot" / "texturen"
KANTE = 512
Y, X = np.mgrid[0:KANTE, 0:KANTE].astype(np.float32) / KANTE - 0.5


def zweig(art, seed):
    rng = random.Random(seed)
    u = rng.uniform
    maske = np.zeros((KANTE, KANTE, 4), np.uint8)
    winkel = u(-0.42, 0.42)
    x = X * math.cos(winkel) - Y * math.sin(winkel)
    y = Y * math.cos(winkel) + X * math.sin(winkel)
    blaetter = []

    def stiel(a, b, dicke):
        dx, dy = b[0] - a[0], b[1] - a[1]
        t = np.clip(((x-a[0])*dx + (y-a[1])*dy) / max(dx*dx+dy*dy, 1e-8), 0, 1)
        r = (x-a[0]-dx*t)**2 + (y-a[1]-dy*t)**2
        maske[r < (dicke*(1.0-0.48*t))**2] = (86, 0, 123, 255)

    def trieb(a, b, n, stark):
        stiel(a, b, 0.008 if stark else 0.004)
        w = math.atan2(b[1]-a[1], b[0]-a[0])
        for i in range(n):
            t = (i+u(0.25, 0.75)) / n
            if stark and t < 0.27:
                continue
            start = (a[0]+(b[0]-a[0])*t, a[1]+(b[1]-a[1])*t)
            s = (-1 if i % 2 else 1)
            d = w + s*u(0.46, 1.46)*(1.0-0.23*t)
            r = u(0.09, 0.152) if art == "fichte" else u(0.089, 0.152)
            r = min(r, 0.472-math.hypot(*start))
            if r < 0.022:
                continue
            lx, ly = math.cos(d), math.sin(d)
            if art != "fichte":
                stiel(start, (start[0]+lx*r*0.27, start[1]+ly*r*0.27), 0.0026)
            blaetter.append((start, lx, ly, r, t))

    a, b = (u(-0.04,0.04), 0.41), (u(-0.1,0.1), -0.31)
    nadeln = art == "fichte"
    trieb(a, b, 42 if nadeln else 10, True)
    for i in range(8 if nadeln else 6):
        t = 0.14+i*(0.087 if nadeln else 0.108)
        start = (a[0]+(b[0]-a[0])*t, a[1]+(b[1]-a[1])*t)
        ende = ((-1 if i % 2 else 1)*u(0.22,0.315)*(1.12-0.37*t), start[1]-u(0.135,0.238))
        trieb(start, ende, 25 if nadeln else rng.randint(7, 10), False)

    rng.shuffle(blaetter)
    for (cx, cy), lx, ly, r, t in blaetter:
        # Blattspitze, gefaltete Mittelrippe und seitliche Blattadern.
        box = (np.abs(x-cx) < r*1.1) & (np.abs(y-cy) < r*1.1)
        px, py = (x[box]-cx)/r, (y[box]-cy)/r
        h = px*lx + py*ly
        v = py*lx - px*ly + u(-0.12,0.12)*h*h
        if nadeln:
            breite = u(0.016,0.033)*(1.0-0.75*h*h)
        else:
            h = (h-0.15)/0.85
            z = np.clip(h, 0, 1)
            bauch = np.sin(z*math.pi).clip(0)
            if art == "ahorn":
                phi = np.arctan2(v, h-0.1)
                finger = 0.76+0.24*np.cos(7.4*phi)+0.04*np.cos(29*phi)
                breite = bauch**0.65*(1.1-0.74*z)*finger
            elif art == "linde":
                breite = bauch**0.57*(0.69-0.53*z)
                breite -= 0.055*np.exp(-((z-0.87)*10)**2)
            elif art == "birke":
                breite = bauch**0.78*(0.70-0.55*z)
            else:
                breite = bauch**0.79*0.31
            breite *= u(0.50, 0.94)*(1.0+0.043*np.sin(91*h))
        innen = (h>0) & (h<1) & (np.abs(v)<breite)
        q = v / np.maximum(0.005, breite)
        falte = np.tanh(v*42)
        adern = np.maximum(0, 1-np.abs(v)*53)
        if not nadeln:
            adern += 0.48*np.maximum(0,1-np.abs(np.sin((h-0.65*np.abs(v))*19))*4.2)
        hell = u(0.18, 0.80) + 0.12*t + 0.15*h + 0.17*adern - 0.10*q**2
        hell += falte*u(-0.12, 0.12) + 0.034*np.sin(47*h+15*v)
        neigung = u(0.27, 0.73) + 0.19*falte - 0.13*q
        durchlass = u(0.50, 0.80) + 0.21*t - 0.26*adern
        feld = maske[box]
        feld[innen] = np.stack([hell[innen], durchlass[innen], neigung[innen],
                                 np.ones_like(h[innen])], axis=1).clip(0, 1)*255
        maske[box] = feld
    return maske


if __name__ == "__main__":
    for i, art in enumerate(("linde", "ahorn", "birke", "strauch", "fichte")):
        teile = [zweig(art, 3507+10*i+j) for j in range(4)]
        atlas = np.vstack((np.hstack(teile[:2]), np.hstack(teile[2:])))
        print(art, round((atlas[:, :, 3]>0).mean(), 3), flush=True)
        Image.fromarray(atlas).save(ZIEL / f"trieb_{art}.png")
