from pathlib import Path
import numpy as np
import sys
# Die reale Kollision am Spielstandort einschließlich der Zufahrt in 1-m-Schritten abtasten.
pfad = Path(__file__).resolve().parents[2] / "Godot/daten/sektoren/S_N4_P0.col"
flaechen = np.fromfile(pfad, "<f4").reshape(-1, 3, 3).astype(float)
start = np.array([-1760, 170])
ende = start + 127
netz = np.full((128, 128), -np.inf)
xz = flaechen[:, :, ::2]
wahl = np.all((xz.max(1) >= start) & (xz.min(1) <= ende), axis=1)
for d in flaechen[wahl]:
    p = d[:, ::2] - start
    a, b = p[1:] - p[0]
    det = a[0]*b[1] - b[0]*a[1]
    if abs(det) < 1e-8:
        continue
    x, z = np.maximum(0, np.ceil(p.min(0))).astype(int)
    x1, z1 = np.minimum(127, np.floor(p.max(0))).astype(int)
    if x > x1 or z > z1:
        continue
    feld = netz[z:z1+1, x:x1+1]
    u, v = np.meshgrid(np.arange(x, x1+1) - p[0, 0], np.arange(z, z1+1) - p[0, 1])
    s, t = (u*b[1] - v*b[0])/det, (v*a[0] - u*a[1])/det
    h = d[0,1] + s*(d[1,1]-d[0,1]) + t*(d[2,1]-d[0,1])
    np.maximum(feld, h, out=feld, where=(s>=-1e-6)&(t>=-1e-6)&(s+t<=1.000001))
if not np.isfinite(netz).all():
    raise ValueError("Lücke im Prüfraster")
print("Raster Mitte", netz[60,77], "Zufahrt", netz[62,93:106])
netz.astype("<f4").tofile(Path(sys.argv[1]) / "westhof.r32")
