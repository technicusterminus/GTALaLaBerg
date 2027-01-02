"""Gleis 2 Landsberg – Ellighofen – Unterdießen. Erzeugt die Achse am Schienenkopf.

Voraussetzung ist die konvertierte Stadt. Quellen und Höhenbezug siehe Docs/Fuchstalbahn.md.
"""
from functools import lru_cache
import json
from pathlib import Path
import sys

import numpy as np


GODOT = Path(__file__).resolve().parents[1] / "Godot"
STRECKE = GODOT / "strecke"
ZIEL = STRECKE / "fuchstalbahn.json"
NATUR = Path(__file__).resolve().parent / "bahnflur_quellen/natur.bin"

# Querschnitte der westlichen Rail-Fläche im vorhandenen Bahnhof (Z, X).
BAHNHOF = np.array([
    (193.00, -446.537), (219.08, -429.475), (230, -422.875),
    (245, -413.385), (250, -410.21), (255, -407.04), (260, -403.70),
    (265, -400.03), (270, -395.99),
])

# © OpenStreetMap-Mitwirkende, ODbL 1.0. Lokaler Auszug als (X, Z) in Metern.
# 153521831 bis Z=2346.68, 1595660459 bis Z=2686.619, dann 40636113 v76.
# X=(lon-10.86890)*74560.7-605, Z=(48.04870-lat)*111191.2+100.
OSM = np.array([
    (-1073.06, 2225.66), (-1081.84, 2251.01), (-1083.04, 2254.47),
    (-1089.91, 2283.53), (-1096.67, 2321.83), (-1099.09, 2338.08),
    (-1099.90, 2346.68), (-1100.61, 2354.41), (-1101.99, 2365.4),
    (-1102.83, 2376.62), (-1111.60, 2449.01), (-1124.29, 2553.89),
    (-1132.89, 2620), (-1136.79, 2653.22),
    (-1140.659, 2686.619), (-1166.092, 2927.081), (-1189.287, 3113.393),
    (-1211.686, 3297.714), (-1234.486, 3499.193), (-1256.944, 3695.779),
    (-1287.678, 3970.632), (-1312.879, 4185.076), (-1324.876, 4264.488),
    (-1337.797, 4365.984), (-1351.725, 4475.407), (-1416.377, 5021.801),
    (-1450.675, 5296.576), (-1458.168, 5350.66), (-1465.468, 5405.633),
    (-1486.755, 5573.565), (-1493.89, 5620.087), (-1504.731, 5681.075),
    (-1512.627, 5724.106), (-1526.175, 5770.362), (-1544.435, 5818.697),
    (-1577.562, 5874.07), (-1617.818, 5925.34), (-1665.372, 5982.782),
    (-1715.462, 6038.867), (-1774.06, 6114.176), (-1818.639, 6178.667),
    (-1854.772, 6249.407), (-1897.614, 6362.322), (-1928.594, 6431.683),
    (-1963.511, 6489.413), (-1982.591, 6516.221), (-2014.637, 6562.277),
    (-2042.933, 6603.596), (-2112.908, 6707.326), (-2146.431, 6772.462),
    (-2173.541, 6828.135), (-2198.511, 6880.528), (-2214.683, 6922.447),
    (-2225.823, 6960.986), (-2231.825, 6989.729), (-2236.068, 7029.347),
    (-2239.922, 7098.919), (-2244.918, 7198.335), (-2253.097, 7365.611),
    (-2250.823, 7434.983), (-2247.52, 7483.196), (-2240.198, 7612.322),
    (-2224.421, 7822.473),
])
UNTERDIESSEN = 7690.39  # Z des ehemaligen Halts, OSM-Knoten 495080606
# Spielentwurf: Halt am Segelflugplatz ohne historisches Vorbild, daher ohne Kilometer.
GERATSHOF = 6346.3


def lese(datei):
    return json.loads(datei.read_text(encoding="utf-8"))


def streckenmeter(punkte):
    return np.r_[0., np.linalg.norm(np.diff(punkte, axis=0), axis=1).cumsum()]


def kurve(z, x, abfrage):
    # Kubische Hermite-Interpolation mit gemeinsamer Tangente an jedem OSM-Knoten.
    i = np.clip(np.searchsorted(z, abfrage) - 1, 0, len(z)-2)
    h = z[i+1]-z[i]
    t = (abfrage-z[i])/h
    m = np.gradient(x, z)
    return (x[i] + (x[i+1]-x[i])*t*t*(3-2*t)
            + h*t*(1-t)*((1-t)*m[i]-t*m[i+1]))


def lage():
    stadt = np.array(lese(STRECKE / "gleisachse.json"))[:, 0]
    z = np.arange(270, 2180, 2)
    sued = np.r_[z[-1], OSM[:, 1]]
    # Stützpunkte an jeder Weggrenze sowie am Südbahnhof erhalten.
    grenzen = np.r_[sued[:-1], UNTERDIESSEN, UNTERDIESSEN+30]
    zs = np.concatenate([np.linspace(u, v, int(np.ceil((v-u)/2))+1)[1:]
                         for u, v in zip(grenzen, grenzen[1:])])
    zn = np.r_[np.linspace(193., 219.08, 17), np.linspace(219.08, 270, 29)[1:-1]]
    x = np.r_[kurve(*BAHNHOF.T, zn), stadt, kurve(sued, np.r_[stadt[-1], OSM[:, 0]], zs)]
    return np.column_stack((x, np.r_[zn, z, zs]))


def schotter():
    # Die nördliche Achse enthält nur Lage und Tangente, Höhen kommen
    # direkt aus dem Dreiecksnetz des Gleisbetts, auch auf Brücken.
    daten = GODOT / "daten"
    for sektor in lese(daten / "sektoren.json")["sektoren"]:
        sx, sz = sektor["index"]
        if not (-3 <= sx <= -1 and 0 <= sz <= 8):
            continue
        roh = (daten / "sektoren" / (sektor["id"]+".msh")).read_bytes()
        offset = 0
        for mat in sektor["abschnitte"]:
            nv, ni = mat["v"], mat["i"]
            if mat.get("a") == "Rail":
                v = np.frombuffer(roh, "<f4", 3*nv, offset).reshape(-1, 3)
                idx = np.frombuffer(roh, "<i4", ni, offset+12*nv)
                yield v[idx].reshape(-1, 3, 3).astype(float)
            offset += 12*nv+4*ni+(8*nv if mat.get("uv") else 0)


def stadtprofil(punkte):
    netz = np.concatenate(list(schotter()))
    p, q, r = netz.transpose(1, 2, 0)
    a, b = q-p, r-p
    det = a[0]*b[2]-a[2]*b[0]
    gueltig = np.abs(det) > 1e-8
    det[~gueltig] = 1.
    for x, z in punkte:
        dx, dz = x-p[0], z-p[2]
        u = (dx*b[2]-dz*b[0])/det
        v = (dz*a[0]-dx*a[2])/det
        innen = gueltig & (u >= -1e-6) & (v >= -1e-6) & (u+v <= 1.000001)
        yield np.max((p[1]+u*a[1]+v*b[1])[innen], initial=-np.inf)


@lru_cache(maxsize=None)
def kachel(ex, ez):
    pfad = STRECKE / "fuchstal" / f"{ex}_{ez}.bin"
    return np.fromfile(pfad, "<f4", 2601).astype(float) if pfad.exists() else None


def boden(x, z):
    # Exakt dieselbe Dreiecksteilung wie in fuchstal.gd, keine bilineare Näherung.
    ex = int((x+5355)//400)*400-5355
    ez = int((z-1780)//400)*400+1780
    a = kachel(ex, ez)
    if a is None:
        return -np.inf
    u, v = (x-ex)/8, (z-ez)/8
    k = int(u)+51*int(v)
    u, v = u % 1, v % 1
    if u+v <= 1:
        return a[k]*(1-u-v)+a[k+1]*u+a[k+51]*v
    return a[k+52]*(u+v-1)+a[k+51]*(1-u)+a[k+1]*(1-v)


def profil(xz, s):
    z = xz[:, 1]
    nord = z <= 2178
    n = np.gradient(xz, axis=0)[:, ::-1] * [-1, 1]
    n /= np.linalg.norm(n, axis=1)[:, None]
    bodenmax = np.full(len(z), -np.inf)
    for abstand in [-1.36, 0., 1.36]:
        quer = xz+n*abstand
        hoehen = np.r_[list(stadtprofil(quer[nord])),
                       [boden(x, z) for x, z in quer[~nord]]]
        bodenmax = np.maximum(bodenmax, hoehen)
    # Östlich der Flurkacheln trägt Tools/bahnflur_quellen/natur.bin das Gelände (baue_bahnflur.py).
    # Das Gleis folgt dem über 90 m gemittelten Verlauf, Damm und Einschnitt gleichen den Rest aus.
    luecke = np.flatnonzero(~nord & ~np.isfinite(bodenmax))
    a, b = luecke[0]-1, luecke[-1]+1
    while not np.isfinite(bodenmax[a]):
        a -= 1
    natur = np.fromfile(NATUR, "<f4").reshape(705, 87).astype(float)
    strecke = np.arange(s[a], s[b], 2.)
    u = np.clip((np.interp(strecke, s, xz[:, 0])+1355)/10, 0, 85.999)
    v = np.clip((np.interp(strecke, s, z)-2180)/8, 0, 703.999)
    i, j = u.astype(int), v.astype(int)
    u, v = u-i, v-j
    h = ((natur[j, i]*(1-u)+natur[j, i+1]*u)*(1-v)+(natur[j+1, i]*(1-u)+natur[j+1, i+1]*u)*v)
    glocke = np.exp(-.5*(np.arange(-135, 136)/45)**2)
    h = np.convolve(np.pad(h, 135, "edge"), glocke/glocke.sum(), "valid")
    rest = np.interp(strecke, [s[a], s[a]+250, s[b]-250, s[b]], [bodenmax[a]-h[0], 0, 0, bodenmax[b]-h[-1]])
    bodenmax[a+1:b] = np.interp(s[a+1:b], strecke, h+rest)
    gemessen = np.isfinite(bodenmax)
    if not gemessen[z > 4510].all() or gemessen[nord].mean() < .95:
        raise ValueError("Gleisoberflächen unvollständig, Stadt und Fuchstal-Daten prüfen.")
    minimum = np.interp(s, s[gemessen], bodenmax[gemessen]) + .19
    # Zwei gegenläufige Hüllkurven begrenzen die Rampen, dann die Kuppen
    # mit einem Gaußkern auf einem gleichmäßigen Meterraster ausrunden.
    meter = np.arange(np.ceil(s[-1])+1)
    kern = np.exp(-.5 * (np.arange(-30, 31)/9)**2)
    kern /= kern.sum()
    ziel = minimum.copy()
    for _ in range(10):
        rampe = s*.038
        vor = np.maximum.accumulate(ziel+rampe)-rampe
        h = np.maximum.accumulate((vor-rampe)[::-1])[::-1]+rampe
        glatt = np.convolve(np.pad(np.interp(meter, s, h), 30, "edge"), kern, "valid")
        y = np.interp(s, meter, glatt)
        if np.min(y-minimum) >= -.008:
            break
        ziel += np.maximum(minimum-y, 0.)
    return y, bodenmax


def erstelle():
    xz = lage()
    y, daten = profil(xz, streckenmeter(xz))
    achse = np.column_stack((xz[:, 0], y, xz[:, 1])).round(4)
    meter = streckenmeter(achse)
    start = int(np.argmin(abs(achse[:, 2]-219.08)))
    meter -= meter[start]
    mitte = int(np.argmin(abs(meter-5300)))
    platz = int(np.argmin(abs(achse[:, 2]-GERATSHOF)))
    ende = int(np.argmin(abs(achse[:, 2]-UNTERDIESSEN)))
    halte = []
    for name, i, km in [("Landsberg (Lech)", start, 0.), ("Ellighofen", mitte, 5.3),
                        ("Geratshof", platz, None),
                        ("Unterdießen", ende, 7.86)]:
        halte.append(dict(name=name, index=i, km=km, meter=round(float(meter[i]), 3)))
        print(halte[-1], achse[i])
    pruefe(achse, daten, meter, start, mitte, ende)
    return dict(achse=achse.tolist(), halte=halte,
                quelle="© OpenStreetMap-Mitwirkende, ODbL 1.0, https://www.openstreetmap.org/copyright"
                       " · Wege 153521831, 1595660459, 40636113, Knoten 495080606"
                       " · Stadtmodell und Fuchstal-Gelände, siehe Docs/Fuchstalbahn.md")


def pruefe(achse, daten, meter, start, mitte, ende):
    x, y, z = achse.T
    abstand = np.diff(meter)
    steigung = np.abs(np.diff(y)) / np.diff(streckenmeter(achse[:, [0, 2]]))
    stadt = np.array(lese(STRECKE / "gleisachse.json"))[:, 0]
    rb = np.array(lese(STRECKE / "rueckweg.json")["gleis"])
    richtung = rb[0, [0, 2]]-rb[1, [0, 2]]
    normal = np.array([-richtung[1], richtung[0]]) / np.linalg.norm(richtung)
    pruefmeter = np.r_[-25, meter[np.abs(meter) < 25], 25]
    abschnitt = np.column_stack((np.interp(pruefmeter, meter, x), np.interp(pruefmeter, meter, z)))
    ablage = (abschnitt-rb[0, [0, 2]]) @ normal
    print(f"Gesamt {meter[-1]-meter[0]:.2f} m, Rand {-meter[0]:.2f}/{meter[-1]-meter[ende]:.2f} m,"
          f" Schritt max {abstand.max():.4f} m, Steigung max {steigung.max()*1000:.2f} Promille,"
          f" Gleisabstand min {ablage.min():.3f} m, Bodenabstand min {min(y-daten):.3f} m")
    assert np.min(np.diff(z)) > 0 and abstand.max() < 3
    assert start < mitte < ende and -meter[0] >= 28 and meter[-1]-meter[ende] >= 28
    assert ablage.min() > 4
    assert np.max(abs(np.interp(np.arange(270, 2180, 2), z, x) - stadt)) <= .05
    assert np.max(abs(np.interp(OSM[:-1, 1], z, x)-OSM[:-1, 0])) <= .05
    assert abs(meter[mitte]-5300) < 2
    assert abs(z[ende]-UNTERDIESSEN) < .02 and z[ende]-7612.322 > 75
    assert steigung.max() < .045
    assert min(y-daten) >= .18


if __name__ == "__main__":
    ausgabe = (json.dumps(erstelle(), ensure_ascii=False, separators=(",", ":"))+"\n").encode()
    if sys.argv[1:] == ["--pruefen"]:
        if ausgabe != ZIEL.read_bytes():
            raise SystemExit("Abweichende Achse in der gespeicherten Datei.")
        print("Alle Messkriterien erfüllt. Die erzeugte Datei ist bytegleich.")
    elif not sys.argv[1:]:
        ZIEL.write_bytes(ausgabe)
    else:
        raise SystemExit("Aufruf: python Tools/fuchstalgleis.py [--pruefen]")
