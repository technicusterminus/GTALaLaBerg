"""Lechufer auf den Originalnetzen belegen. Aufruf nach dem Sektorkonverter."""
from collections import Counter, defaultdict
from math import ceil, cos, floor, hypot, sin, tau
from pathlib import Path
from random import Random
import json
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

BASIS = Path(__file__).resolve().parents[1] / "Godot"
GESPERRT = {"Road", "Sidewalk", "Gehweg", "Plaza", "Rail", "Brueckenradweg", "Wall",
            "Stegdeck", "Holzsteg", "Bordstein", "Stone", "Roof", "Echtdach"}


def netze():
    daten = BASIS / "daten"
    sektoren = json.loads((daten / "sektoren.json").read_text("utf-8-sig"))["sektoren"]
    for s in sektoren:
        if not any(t["a"] == "Water" for t in s["abschnitte"]):
            continue
        with (daten / "sektoren" / (s["id"] + ".msh")).open("rb") as f:
            for t in s["abschnitte"]:
                v, i = int(t["v"]), int(t["i"])
                if t["a"] in GESPERRT or t["a"] in ("Water", "Ground"):
                    pos = np.fromfile(f, "<f4", 3*v).reshape(-1, 3)
                    ind = np.fromfile(f, "<u4", i)
                    yield t["a"], pos[ind].reshape(-1, 3, 3)
                    f.seek(v*(8 if t.get("uv") else 0), 1)
                else:
                    f.seek(v*(20 if t.get("uv") else 12)+4*i, 1)


class Hoehen:
    """Dreiecke räumlich sortieren und Höhe baryzentrisch interpolieren."""

    def __init__(self):
        self.zellen = defaultdict(list)

    def erfasse(self, tri):
        x, y, z = tri[0]
        u, v, w = (b-a for a, b in zip(tri[0], tri[1]))
        r, s, t = (b-a for a, b in zip(tri[0], tri[2]))
        det = u*t-w*r
        if abs(det) < 1e-6:
            return
        eintrag = x, y, z, t/det, -r/det, -w/det, u/det, v, s
        xs, _, zs = zip(*tri)
        for i in range(floor(min(xs)/8), floor(max(xs)/8)+1):
            for j in range(floor(min(zs)/8), floor(max(zs)/8)+1):
                self.zellen[i,j].append(eintrag)

    def bei(self, x, z):
        wert = -999
        for a, b, c, u, v, w, r, s, t in self.zellen.get((floor(x/8),floor(z/8)), ()):
            h = (x-a)*u+(z-c)*v
            k = (x-a)*w+(z-c)*r
            if h >= -1e-6 and k >= -1e-6 and h+k <= 1.000001:
                wert = max(wert, b+s*h+t*k)
        return wert


def grundlagen():
    land, fluss = Hoehen(), Hoehen()
    sperre = Image.new("L", (2048, 6680))
    stift = ImageDraw.Draw(sperre)
    kanten = {}
    anzahl = Counter()
    for art, netz in netze():
        if art in GESPERRT:
            pos = np.rint((netz[:, :, ::2]+[800,1160])*2).astype(int)
            for p in pos.tolist():
                stift.polygon(list(map(tuple, p)), fill=255)
            continue
        for tri in netz.tolist():
            if art == "Ground":
                land.erfasse(tri)
                continue
            fluss.erfasse(tri)
            for i, a in enumerate(tri):
                b, c = tri[(i+1)%3], tri[(i+2)%3]
                key = tuple(sorted((round(x*100), round(z*100)) for x, _, z in (a,b)))
                kanten[key] = a, b, c
                anzahl[key] += 1
    # Sicherheitssaum um Straßen, Wege, Gleise, Gebäudeflächen und Brücken.
    sperre = sperre.filter(ImageFilter.MaxFilter(7))
    return land, fluss, sperre, [kanten[k] for k,n in anzahl.items() if n == 1]


def baue():
    land, fluss, sperre, kanten = grundlagen()
    gruppen = defaultdict(lambda: defaultdict(lambda: [[] for i in range(4)]))
    zufall = Random(41192)
    rand = zufall.uniform
    umfang = 0.0
    for a, b, c in kanten:
        dx, dz = b[0]-a[0], b[2]-a[2]
        laenge = hypot(dx,dz)
        if laenge < 0.08 or abs(a[1]-b[1]) > 0.34*laenge:
            continue
        # Der dritte Eckpunkt liegt wasserseitig. Normale zeigt zum Land.
        nx, nz = dz/laenge, -dx/laenge
        if (c[0]-a[0])*nx+(c[2]-a[2])*nz > 0:
            nx, nz = -nx,-nz
        n = ceil(laenge/0.85)
        for i in range(n):
            t = (i+0.5)/n
            x, y, z = (p+t*(q-p) for p,q in zip(a,b))
            if not (-480 < x < 175 and -1155 < z < 2175):
                continue
            if -345 < x < -85 and 12 < z < 237:
                continue  # Schon separat gebauter Brücken-, Wehr- und Mauerbereich.
            if sperre.getpixel((round((x+800)*2),round((z+1160)*2))):
                continue
            h = land.bei(x+0.55*nx, z+0.55*nz)
            wasser = fluss.bei(x-0.65*nx,z-0.65*nz)
            if not (-0.12 < h-y < 0.55 and abs(wasser-y) < 0.23):
                continue
            if fluss.bei(x-6*nx,z-6*nz) < -100 or fluss.bei(x+0.5*nx,z+0.5*nz) > -100:
                continue
            if land.bei(x-0.28*nx,z-0.28*nz) > y:
                continue
            umfang += laenge/n
            feld = gruppen[floor(x/500),floor(z/500)][floor(x/100),floor(z/100)]
            # Große, zusammenhängende Kiesrücken und feuchte Buchten.
            wuchs = sin(z*0.095+x*0.069)+0.49*sin(x*0.47-z*0.35)+0.35*cos(z*0.83)
            neigung = (h-y)/0.55

            def stelle(art, d, breite, hoehe, tiefe, farbe, winkel, versatz=0):
                px, pz = x+nx*d, z+nz*d
                # Auch seitlich versetzte Einzelpflanzen halten den Sicherheitsabstand.
                if sperre.getpixel((round((px+800)*2),round((pz+1160)*2))):
                    return
                grund = land.bei(px,pz) if d > 0 else fluss.bei(px,pz)
                if abs(grund-y) > 0.55:
                    return
                co, si = cos(winkel), sin(winkel)
                # Godot MultiMesh, drei Matrixzeilen und eine lineare Farbe.
                feld[art].append((co*breite,0,si*tiefe,px, 0,hoehe,0,grund+versatz,
                                  -si*breite,0,co*tiefe,pz, *farbe,1))

            # Lokale Staffelung von großen, dunklen Nasssteinen zu hellem Feinkies.
            if zufall.random() < 0.84 or neigung > 0.18:
                for j in range(2 if wuchs > 0.7 else 4):
                    groesse = rand(0.055,0.22) if j else rand(0.23,0.51)
                    hell = rand(0.085,0.29)
                    stelle(0, rand(-0.19,0.26),groesse,groesse*rand(0.4,0.77),
                           groesse*rand(0.55,0.94),(hell,hell*0.94,hell*0.79),rand(0,tau),-groesse*0.16)
            if wuchs > -0.75:
                hell = rand(0.59,1.04)
                stelle(1,rand(0.1,0.57),rand(0.47,1.04),rand(0.26,0.62),rand(0.43,0.77),
                       (hell,hell,hell*0.81),rand(0,tau),-0.047)
            if wuchs > 0.25 and neigung < 0.4:
                hell = rand(0.53,1.08)
                stelle(2,rand(-0.27,0.11),rand(0.53,1.02),rand(0.64,1.43),rand(0.52,0.94),
                       (hell,hell,hell*0.78),rand(0,tau),-0.074)
            if wuchs > 0.72 and zufall.random() < 0.46:
                hell = rand(0.58,1.05)
                stelle(3,rand(0.49,0.85),rand(0.47,1.04),rand(0.55,1.45),rand(0.59,1.02),
                       (hell,hell,hell*rand(0.6,1.0)),rand(0,tau),-0.075)

    datei = BASIS / "strecke" / "lechrand.bin"
    with datei.open("wb") as f:
        f.write(struct.pack("<I",len(gruppen)))
        for (x,z),zellen in sorted(gruppen.items()):
            start = f.tell()
            f.write(struct.pack("<iiII",x,z,0,len(zellen)))
            for block in zellen.values():
                for daten in block:
                    f.write(struct.pack("<I",len(daten)))
                    f.write(np.asarray(daten,dtype="<f4").tobytes())
            ende = f.tell()
            f.seek(start+8)
            f.write(struct.pack("<I",ende))
            f.seek(ende)
            print(x,z,len(zellen),[sum(len(b[k]) for b in zellen.values()) for k in range(4)])
    print(f"{umfang:.0f} Meter Saum in {len(gruppen)} Sektoren")


if __name__ == "__main__":
    baue()
