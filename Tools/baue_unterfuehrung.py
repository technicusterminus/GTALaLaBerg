"""Unterführung der B 17 unter Fuchstalbahn und Schongauer Straße (X -1143, Z 2711).

Wird von baue_b17.strasse() aufgerufen. Gleis und Schongauer Straße behalten ihre Höhe, die B 17 läuft
in einem Einschnitt darunter durch. Nach Ansichten vor Ort: zwei lange Stützwände gleichlaufend mit Gleis
und Straße, blaues Füllstabgeländer, gepflasterte Böschung mit Treppe an den spitzen Ecken.

Das Gelände trägt zwei Ebenen: oben das Land, wie es ohne Einschnitt läge (gilt auf dem Deckel),
unten der Einschnitt. An den beiden Wandlinien wird sauber von einer zur anderen geschnitten.
  strecke/bahnflur/tief.bin   feine Felder (2 m) statt der groben, dazu das Netz je Abschnitt
  strecke/unterfuehrung.bin   Bauwerk: Beton, Pflaster, Geländer und Kollision
"""
import json
import struct
from pathlib import Path

import numpy as np

STRECKE = Path(__file__).resolve().parents[1] / "Godot/strecke"
TIEFER = .15
SPALTEN, REIHEN, X0, Z0 = 87, 705, -1355., 2180.
FX, FZ = 5, 4                          # feine Felder je grobem Feld (10 x 8 m): 2 m in beiden Richtungen
KREUZ = np.array([-1143.3, 2711.6])    # Achse der B 17 auf dem Gleis, Nullpunkt der Strecke s
# Gerade Ausgleichslinien: x = a + m z. Im Bauwerk höchstens 26 cm neben Gleis und Straße.
GLEIS, STRASSE = (-849.185, -.108464), (-811.449, -.119036)
WEST, OST = 8.6, 5.4                   # Wandlinien: westlich des Gleises (mit Feldweg), östlich der Straße
WAND = 1.25                            # Abstand der Tunnelwand vom Fahrbahnrand
DECKE = 1.25                           # Schienenkopf bis Unterkante: Oberbau 55 cm, Platte 70 cm
LICHT = 4.55                           # mindestens frei über der Fahrbahn
BOESCHUNG = .62                        # Steigung der Böschung, rund 1 : 1,6
FUSS = 2.9                             # ebener Streifen neben der Fahrbahn
TIEF = ("B 17", "Abfahrt Landsberg", "Zubringer Landsberg")


def weich(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def _linie(a, m, versatz):
    """Gerade x = a + m z, um versatz nach Osten geschoben: (nx, nz, c) mit n·p - c = Abstand nach Osten."""
    n = np.array([1, -m]) / np.hypot(1, m)
    return np.r_[n, a * n[0] + versatz]


NORD, SUED = _linie(*GLEIS, -WEST), _linie(*STRASSE, OST)


def seite(linie, p):
    return p[..., 0] * linie[0] + p[..., 1] * linie[1] - linie[2]


def im_band(p):
    """Auf dem Deckel oder in seiner Verlängerung: östlich der Nord- und westlich der Südwand."""
    return (seite(NORD, p) >= 0) & (seite(SUED, p) <= 0)


def decke(p, gleis):
    return np.interp(p[..., 1], gleis[:, 2], gleis[:, 1]) - DECKE


def profil(s, alt, decken, drin):
    """Gerade Rampen mit ausgerundeten Wannen und Kuppen. Neigung stückweise linear, Höhe ihr Integral."""
    a, b = -292., 256.
    gn, gs = np.interp([a, b], s, np.gradient(alt, s))
    ya, yb = np.interp([a, b], s, alt)
    ecken = np.array([a, -235, -80, 2, 22, 92, 196, b])
    f = np.linspace(a, b, 2193)
    integral = lambda g: np.r_[0, np.cumsum((g[1:] + g[:-1]) / 2 * np.diff(f))]
    norden = lambda g: np.interp(f, ecken, [gn, -g, -g, 0, 0, 0, 0, 0])
    sueden = lambda g: np.interp(f, ecken, [0, 0, 0, 0, 0, g, g, gs])
    tief = (decken - LICHT)[drin].min() - .1
    def loese(teil, ziel):
        u, v = integral(teil(0))[-1], integral(teil(1))[-1]
        return (ziel - u) / (v - u)
    h, i = loese(norden, tief - ya), loese(sueden, yb - tief)
    y = ya + integral(norden(h) + sueden(i))
    print("Unterführung: tiefster Punkt %.2f m, Rampen %.1f %% und %.1f %%" % (y.min(), h * 100, i * 100))
    neu = alt.copy()
    m = (s > a) & (s < b)
    neu[m] = np.interp(s[m], f, y)
    return neu


def senke(zuege, gleis, naechste, laenge):
    """Neue Höhen für die B 17 und die beiden Rampen, die an ihr hängen. Die alten bleiben als y_alt."""
    z = {v["name"]: v for v in zuege}
    for v in zuege:
        v["y_alt"] = v["y"].copy()
    b = z["B 17"]
    s = laenge(b["p"])
    s -= s[np.hypot(*(b["p"] - KREUZ).T).argmin()]
    b["s"] = s
    raender = [b["p"] + b["quer"] * (v * (b["halb"] + WAND))[:, None] for v in (-1, 1)]
    drin = (abs(s) < 90) & (im_band(raender[0]) | im_band(raender[1]))
    b["y"] = profil(s, b["y"], decke(b["p"], gleis), drin)
    b["tunnel"] = drin
    for name in TIEF[1:]:
        v = z[name]
        p, n = v["p"], len(v["p"])
        d, k = naechste(p, b["p"])
        h = np.interp(k, np.arange(len(b["p"])), b["y"])
        ziel, gewicht = v["y_alt"].copy(), np.zeros(n)
        an = d < np.interp(k, np.arange(len(b["p"])), b["halb"]) + v["halb"] + 1.2
        ziel[an], gewicht[an] = h[an] - .02, 1e5
        # Auf der Schongauer Straße und 20 m davor gilt die alte Höhe.
        d2, _ = naechste(p, z["Schongauer Straße"]["p"])
        fest = d2 < 20 if name.startswith("Abfahrt") else d2 < 8
        gewicht[fest & ~an] = 1e5
        D = np.diff(np.eye(n), 2, axis=0)
        v["y"] = np.linalg.solve(np.diag(gewicht) + D.T @ D * 50, gewicht * ziel)
        print("  %s: %.1f bis %.1f m, Steigung bis %.1f %%" % (name, v["y"].min(), v["y"].max(), 100 * abs(np.gradient(v["y"], laenge(p))).max()))
    for name in TIEF:
        v = z[name]
        anders = np.minimum(abs(v["y"] - v["y_alt"]) / .02, 1)[:, None]
        v["yr"] = v["yr"] + (v["y"][:, None] - v["yr"]) * anders
    return z


def sanft_min(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


class Gelaende:
    def __init__(self, grob, zuege, gleis, naechste, dreieck):
        self.grob, self.gleis = grob, gleis
        self.z = {v["name"]: v for v in zuege}
        b = self.z["B 17"]
        q = b["p"][(b["s"] > -310) & (b["s"] < 275)]
        i0, j0 = max(0, int((q[:, 0].min() - 45 - X0) // 10)), int((q[:, 1].min() - 45 - Z0) // 8)
        i1, j1 = int((q[:, 0].max() + 95 - X0) // 10) + 1, int((q[:, 1].max() + 45 - Z0) // 8) + 1
        self.i0, self.j0, self.ni, self.nj = i0, j0, i1 - i0, j1 - j0
        x, z = X0 + 10. * i0 + 2. * np.arange(self.ni * FX + 1), Z0 + 8. * j0 + 2. * np.arange(self.nj * FZ + 1)
        self.p = np.stack(np.meshgrid(x, z), -1)
        flach = self.p.reshape(-1, 2)
        self.oben = dreieck(grob, (flach[:, 0] - X0) / 10, (flach[:, 1] - Z0) / 8).reshape(self.p.shape[:2])
        ober, unter = np.full(len(flach), 1e3), np.full(len(flach), -1e3)
        nah = np.full(len(flach), 1e3)
        for name in TIEF:
            v = self.z[name]
            d, k = naechste(flach, v["p"])
            nr = np.arange(len(v["p"]))
            hoch, halb = np.interp(k, nr, v["y"]), np.interp(k, nr, v["halb"])
            t = weich(np.interp(k, nr, abs(v["y"] - v["y_alt"])) / .6)
            weit = np.clip(d - halb - FUSS, 0, None)
            fern = np.where((d < 75) & (np.interp(k, nr, abs(v["y"] - v["y_alt"])) > .002), 0, 1e3)
            senk = .15 * t * weich((d - halb - 1.5) / 1.2)
            ober = np.minimum(ober, hoch - TIEFER - senk + weit * BOESCHUNG + fern)
            unter = np.maximum(unter, hoch - TIEFER - senk - weit * BOESCHUNG - fern)
            nah = np.minimum(nah, np.where(fern < 1, weit, 1e3))
        h0 = self.oben.ravel()
        k = np.clip(nah * .5, .02, 1.6)          # Am Böschungsfuß scharf, an der Oberkante ausgerundet.
        h = np.maximum(h0, unter)
        h = np.where(ober < h + k, sanft_min(h, ober, k), h)
        self.unten = np.where(nah < 1e3, h, h0).reshape(self.oben.shape)
        self.unten[abs(self.unten - self.oben) < .004] = self.oben[abs(self.unten - self.oben) < .004]
        anders = self.unten != self.oben
        self.feld = np.zeros((self.nj, self.ni), bool)
        for a in range(FZ + 1):
            for c in range(FX + 1):
                self.feld |= anders[a:a + self.nj * FZ:FZ, c:c + self.ni * FX:FX][:self.nj, :self.ni]
        # Am Rand des feinen Gebiets liegen alle Zwischenpunkte auf den Kanten der groben Felder.
        rand = np.zeros_like(anders)
        gross = np.pad(self.feld, 1)
        for j, i in zip(*np.nonzero(self.feld)):
            for dj, di, zeile, spalte in ((-1, 0, slice(0, 1), slice(0, 6)), (1, 0, slice(4, 5), slice(0, 6)), (0, -1, slice(0, 5), slice(0, 1)), (0, 1, slice(0, 5), slice(5, 6))):
                if not gross[j + 1 + dj, i + 1 + di]:
                    rand[j * FZ:j * FZ + 5, i * FX:i * FX + 6][zeile, spalte] = True
        print("  größte Abweichung am Rand %.3f m" % abs(self.unten - self.oben)[rand].max(), " feine Felder", int(self.feld.sum()))
        self.unten[rand] = self.oben[rand]

    def fein(self, raster, p):
        u, v = (p[..., 0] - X0 - 10. * self.i0) / 2, (p[..., 1] - Z0 - 8. * self.j0) / 2
        i, j = np.clip(u.astype(int), 0, raster.shape[1] - 2), np.clip(v.astype(int), 0, raster.shape[0] - 2)
        u, v = u - i, v - j
        return np.where(u + v <= 1, raster[j, i] * (1 - u - v) + raster[j, i + 1] * u + raster[j + 1, i] * v,
                        raster[j + 1, i + 1] * (u + v - 1) + raster[j + 1, i] * (1 - u) + raster[j, i + 1] * (1 - v))

    def hoehe(self, p):
        return np.where(im_band(p), self.fein(self.oben, p), self.fein(self.unten, p))

    def tiefe(self, p):
        """Um so viel liegt der Einschnitt hier unter dem alten Land, 0 auf dem Deckel und außerhalb."""
        u, v = (p[..., 0] - X0) / 10 - self.i0, (p[..., 1] - Z0) / 8 - self.j0
        innen = (u >= 0) & (v >= 0) & (u < self.ni) & (v < self.nj)
        q = np.where(innen[..., None], p, self.p[0, 0])
        return np.where(innen & ~im_band(q), self.fein(self.oben, q) - self.fein(self.unten, q), 0)

    def deckel(self, p):
        b = self.z["B 17"]
        q = b["p"][b["tunnel"]]
        return im_band(p) & (np.hypot(p[:, 0, None] - q[:, 0], p[:, 1, None] - q[:, 1]).min(1) < 12)

    def normalen(self):
        """Weiche Normalen: oben wie das grobe Raster, unten aus dem feinen, dazwischen je nach Tiefe gemischt."""
        gz, gx = np.gradient(self.grob, 8., 10.)
        u, v = (self.p[..., 0] - X0) / 10, (self.p[..., 1] - Z0) / 8
        i, j = np.clip(u.astype(int), 0, SPALTEN - 2), np.clip(v.astype(int), 0, REIHEN - 2)
        u, v = u - i, v - j
        zwei = lambda g: (g[j, i] * (1 - u) + g[j, i + 1] * u) * (1 - v) + (g[j + 1, i] * (1 - u) + g[j + 1, i + 1] * u) * v
        o = np.stack([-zwei(gx), np.ones_like(u), -zwei(gz)], -1)
        fz, fx = np.gradient(self.unten, 2., 2.)
        w = weich(abs(self.unten - self.oben) / .25)[..., None]
        n = o + (np.stack([-fx, np.ones_like(fx), -fz], -1) - o) * w
        return [a / np.linalg.norm(a, axis=-1, keepdims=True) for a in (o, n)]

    def netz(self, pflaster):
        """Dreiecke je Abschnitt von 256 m. Wo pflaster(p) größer als null ist, liegt dünn das Pflaster darüber:
        Jede Ecke trägt den Abstand zum Rand des Pflasters, der Shader schneidet genau dort ab."""
        no, nu = self.normalen()
        ecke = np.concatenate([self.p[..., :1], self.oben[..., None], self.p[..., 1:], no, self.unten[..., None], nu], -1)
        teile, stein = {}, []
        def setze(ziel, poly, oben):
            v = [np.r_[q[0], q[1] if oben else q[6], q[2], q[3:6] if oben else q[7:10]] for q in poly]
            for a in range(1, len(v) - 1):
                if np.linalg.norm(np.cross(v[a][:3] - v[0][:3], v[a + 1][:3] - v[0][:3])) > 1e-5:
                    ziel.extend((v[0], v[a], v[a + 1]))
        def teile_poly(poly, linie):
            """Vieleck an der Geraden teilen: (östlich, westlich)."""
            s = [seite(linie, q[[0, 2]]) for q in poly]
            o, w = [], []
            for a in range(len(poly)):
                b = (a + 1) % len(poly)
                (o if s[a] >= 0 else w).append(poly[a])
                if (s[a] >= 0) != (s[b] >= 0):
                    q = poly[a] + (poly[b] - poly[a]) * (s[a] / (s[a] - s[b]))
                    o.append(q)
                    w.append(q)
            return o, w
        for j, i in zip(*np.nonzero(self.feld)):
            nr = (self.j0 + j) // 32
            ziel = teile.setdefault(nr, [])
            for a in range(FZ):
                for c in range(FX):
                    n, m = j * FZ + a, i * FX + c
                    A, B, C, D = ecke[n, m], ecke[n, m + 1], ecke[n + 1, m], ecke[n + 1, m + 1]
                    for d in ((A, B, C), (B, D, C)):
                        ost, west = teile_poly(d, NORD)
                        mitte, ganz_ost = ([], []) if not ost else teile_poly(ost, SUED)[::-1]
                        for poly, oben in ((mitte, True), (west, False), (ganz_ost, False)):
                            if len(poly) < 3:
                                continue
                            setze(ziel, poly, oben)
                            weit = [-9] if oben or ecke[n, m, 1] - ecke[n, m, 6] < .02 else [pflaster(q[[0, 2]]) for q in poly]
                            if max(weit) > 0:
                                for a_ in range(1, len(poly) - 1):
                                    for k_ in (0, a_, a_ + 1):
                                        q = poly[k_]
                                        stein.append(np.r_[q[0], q[6] + .035, q[2], q[7:10], weit[k_]])
        return teile, stein


class Bauwerk:
    """Sammelt Dreiecke: Ort, Normale, Helligkeit. Ecken von außen gesehen im Uhrzeigersinn (Godot)."""
    def __init__(self):
        self.flaechen = {"beton": [], "pflaster": [], "blau": [], "staebe": []}
        self.fest = []

    def viereck(self, stoff, e, licht=1., fest=True, nach=None):
        e = [np.asarray(v, float) for v in e]
        n = np.cross(e[2] - e[0], e[1] - e[0])
        if np.linalg.norm(n) < 1e-9:
            n = np.cross(e[3] - e[0], e[2] - e[0])
        n /= max(np.linalg.norm(n), 1e-9)
        l = list(licht) if np.ndim(licht) else [licht] * 4
        if nach is not None and n @ np.asarray(nach, float) < 0:
            e, l, n = e[::-1], l[::-1], -n
        for k in (0, 1, 2, 0, 2, 3):
            self.flaechen[stoff].append(np.r_[e[k], n, l[k]])
            if fest:
                self.fest.append(e[k])

    def kasten(self, stoff, a, b, breit, hoch, fest=False, licht=1.):
        """Balken von a nach b, Querschnitt breit x hoch, Oberkante auf a und b."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        v = b - a
        x = np.cross(v, [0, 1, 0]) if abs(v[1]) < .98 * np.linalg.norm(v) else np.array([1., 0, 0])
        x = x / np.linalg.norm(x) * breit / 2
        y = np.cross(x, v)
        y = y / np.linalg.norm(y) * hoch * (1 if y[1] >= 0 or abs(v[1]) > .98 * np.linalg.norm(v) else -1)
        p = [[e - x, e + x, e + x - y, e - x - y] for e in (a, b)]
        m = (a + b - y) / 2
        for k in range(4):
            q = [p[0][k], p[0][(k + 1) % 4], p[1][(k + 1) % 4], p[1][k]]
            self.viereck(stoff, q, licht, fest, np.mean(q, 0) - m)
        for e in p:
            self.viereck(stoff, e, licht, fest, np.mean(e, 0) - m)


def baue(gel, zuege, gleis):
    b = {v["name"]: v for v in zuege}["B 17"]
    w = Bauwerk()
    m = abs(b["s"]) < 110
    p, q, y, halb = b["p"][m], b["quer"][m], b["y"][m], b["halb"][m]
    innen = [p + q * (v * (halb + WAND))[:, None] for v in (-1, 1)]      # links Osten, rechts Westen

    def bis(linie, kurve):
        """Stelle (Kommazahl) auf der Kurve, an der sie die Wandlinie schneidet."""
        s = seite(linie, kurve)
        k = np.flatnonzero((s[:-1] < 0) & (s[1:] >= 0))[0]
        return k + s[k] / (s[k] - s[k + 1])
    lies = lambda a, k: np.stack([np.interp(k, np.arange(len(a)), a[:, i]) for i in range(2)], -1) if a.ndim == 2 else np.interp(k, np.arange(len(a)), a)
    enden = [(bis(NORD, k), bis(SUED, k)) for k in innen]
    je = 48
    ort = [lies(innen[i], np.linspace(*enden[i], je + 1)) for i in (0, 1)]
    boden = [lies(y, np.linspace(*enden[i], je + 1)) for i in (0, 1)]
    rand = [lies(p + q * (v * (halb - .02))[:, None], np.linspace(*enden[i], je + 1)) for i, v in ((0, -1), (1, 1))]
    oben = [decke(o, gleis) for o in ort]
    print("  lichte Höhe %.2f bis %.2f m, Länge %.0f m" % (min((o - u).min() for o, u in zip(oben, boden)), max((o - u).max() for o, u in zip(oben, boden)),
          np.hypot(*(ort[0][0] - ort[1][-1]))))
    v3 = lambda o, h: np.array([o[0], h, o[1]])
    # Tageslicht fällt von beiden Öffnungen herein und verliert sich nach gut zehn Metern.
    lang = [np.r_[0, np.cumsum(np.hypot(*np.diff(o, axis=0).T))] for o in ort]
    hell = [.16 + .84 * np.maximum(np.exp(-l / 8.5), np.exp(-(l[-1] - l) / 8.5)) for l in lang]
    for k in range(je):
        for i, v in ((0, -1), (1, 1)):
            a, c, h = ort[i][k], ort[i][k + 1], hell[i]
            hin = np.r_[q[len(q) // 2][0], 0, q[len(q) // 2][1]] * -v
            sockel = .14
            w.viereck("beton", [v3(a, boden[i][k] + sockel), v3(a, oben[i][k]), v3(c, oben[i][k + 1]), v3(c, boden[i][k + 1] + sockel)],
                      [h[k] * .8, h[k] * .72, h[k + 1] * .72, h[k + 1] * .8], nach=hin)
            ra, rc = rand[i][k], rand[i][k + 1]
            w.viereck("beton", [v3(ra, boden[i][k] + sockel), v3(a, boden[i][k] + sockel), v3(c, boden[i][k + 1] + sockel), v3(rc, boden[i][k + 1] + sockel)],
                      [h[k], h[k] * .7, h[k + 1] * .7, h[k + 1]], nach=(0, 1, 0))
            w.viereck("beton", [v3(ra, boden[i][k] - .1), v3(ra, boden[i][k] + sockel), v3(rc, boden[i][k + 1] + sockel), v3(rc, boden[i][k + 1] - .1)],
                      [h[k] * .8] * 2 + [h[k + 1] * .8] * 2, nach=hin)
        for t in range(4):           # Decke quer in vier Streifen, in der Mitte am dunkelsten
            f = [(1 - u) * ort[0][n] + u * ort[1][n] for n in (k, k + 1) for u in (t / 4, (t + 1) / 4)]
            h = [((1 - u) * hell[0][n] + u * hell[1][n]) * .62 for n in (k, k + 1) for u in (t / 4, (t + 1) / 4)]
            e = [v3(o, float(decke(o, gleis))) for o in f]
            w.viereck("beton", [e[0], e[1], e[3], e[2]], [h[0], h[1], h[3], h[2]], nach=(0, -1, 0))
    for i, v in ((0, -1), (1, 1)):           # Stirnseiten der Randstreifen
        for k, n in ((0, -1), (-1, 1)):
            a, r = ort[i][k], rand[i][k]
            f = b["quer"][np.flatnonzero(m)[len(q) // 2]]
            w.viereck("beton", [v3(r, boden[i][k] - .3), v3(r, boden[i][k] + .14), v3(a, boden[i][k] + .14), v3(a, boden[i][k] - .3)], nach=np.array([f[1], 0, -f[0]]) * n)

    enden_wand = []
    for linie, aussen, kante in ((NORD, -1, 0), (SUED, 1, -1)):
        n2 = linie[:2] * aussen                                     # zeigt ins Freie
        laengs = np.array([-linie[1], linie[0]])                    # nach Süden
        null = (ort[0][kante] + ort[1][kante]) / 2
        t_offen = sorted((o[kante] - null) @ laengs for o in ort)
        t = np.arange(-60, 60.01, .5)
        g = null + laengs * t[:, None]
        hoch, tief = gel.fein(gel.oben, g), gel.fein(gel.unten, g)
        k = np.flatnonzero(hoch - tief > .25)
        ta, tb = t[k[0]] - .5, t[k[-1]] + .5
        t = np.unique(np.r_[np.arange(np.ceil(ta), tb, 1.), ta, tb, t_offen])
        t = t[(t >= ta) & (t <= tb)]
        g = null + laengs * t[:, None]
        hoch, tief = gel.fein(gel.oben, g), gel.fein(gel.unten, g)
        # Mauerkrone: glatt über dem Gelände, nirgends darunter.
        krone = np.convolve(np.pad(hoch, 4, "edge"), np.ones(9) / 9, "valid")
        krone += max(0, (hoch - krone).max()) + .06
        n3, l3 = np.r_[n2[0], 0, n2[1]], np.r_[laengs[0], 0, laengs[1]]
        for a in range(len(t) - 1):
            mitte = (t[a] + t[a + 1]) / 2
            offen = t_offen[0] < mitte < t_offen[1]
            unten = [float(decke(g[i], gleis)) if offen else tief[i] - .7 for i in (a, a + 1)]
            w.viereck("beton", [v3(g[a], unten[0]), v3(g[a], krone[a]), v3(g[a + 1], krone[a + 1]), v3(g[a + 1], unten[1])], [.82, 1, 1, .82], nach=n3)
            # Gesims mit Überstand: Vorderseite, Oberseite, Rückseite, Unterseite.
            vorn, hinten, auf, ab = n3 * .14, n3 * -.5, .22, -.16
            e = [[v3(g[i], krone[i]) + o + np.array([0, h, 0]) for o, h in ((vorn, ab), (vorn, auf), (hinten, auf), (hinten, ab - .3))] for i in (a, a + 1)]
            for c, nach in ((0, n3), (1, (0, 1, 0)), (2, -n3), (3, (0, -1, 0))):
                w.viereck("beton", [e[0][c], e[0][(c + 1) % 4], e[1][(c + 1) % 4], e[1][c]], .78 if c == 3 else 1.06, nach=nach)
            for i, r in ((0, -1), (1, 1)):
                if a + i in (0, len(t) - 1):
                    w.viereck("beton", e[i], nach=l3 * r)
                    w.viereck("beton", [v3(g[a + i], krone[a + i]), v3(g[a + i], tief[a + i] - .7), v3(g[a + i], tief[a + i] - .7) - n3 * .5, v3(g[a + i], krone[a + i]) - n3 * .5], nach=l3 * r)
        # Füllstabgeländer: Pfosten alle 2 m, Handlauf, Gurte und dazwischen Stäbe.
        bei = lambda x: v3(null + laengs * x, float(np.interp(x, t, krone)) + .22) - n3 * .18
        auf = lambda o, h: o + np.array([0, h, 0])
        pf = np.linspace(ta + .15, tb - .15, max(2, round((tb - ta) / 2) + 1))
        for a, c in zip(pf[:-1], pf[1:]):
            o, u = bei(a), bei(c)
            w.kasten("blau", auf(o, 1.06), auf(u, 1.06), .07, .05)
            for h in (.90, .16):
                w.kasten("blau", auf(o, h), auf(u, h), .035, .035)
            # Die Stäbe zeichnet der Shader nach dieser Länge, sonst flimmern sie in der Ferne.
            w.viereck("staebe", [auf(o, .13), auf(o, .88), auf(u, .88), auf(u, .13)], [a - pf[0], a - pf[0], c - pf[0], c - pf[0]], fest=False, nach=n3)
            for r in (n3, -n3):
                w.fest += [auf(o, 0), auf(o, 1.06), auf(u, 1.06), auf(o, 0), auf(u, 1.06), auf(u, 0)]
        for a in pf:
            o = bei(a)
            w.kasten("blau", auf(o, 1.04) - l3 * .03, auf(o, 1.04) + l3 * .03, .06, 1.04)
        enden_wand.append((linie, n2, laengs, null, t_offen, ta, tb))
    return w, enden_wand


def boeschungsenden(enden_wand, zug):
    """Je Wand die Fallinie vom Mauerende hinunter zur Fahrbahn: (Fußpunkt auf der Achse, Richtung, Länge)."""
    aus = []
    for (linie, n2, laengs, null, offen, ta, tb), spitz in zip(enden_wand, (-1, 1)):
        ende = null + laengs * (ta if spitz < 0 else tb) + n2 * .75
        k = np.hypot(*(zug["p"] - ende).T).argmin()
        v = ende - zug["p"][k]
        aus.append((zug["p"][k], v / np.hypot(*v), np.hypot(*v), zug["halb"][k]))
    return aus


def pflasterung(enden_wand, zug):
    """Gepflastert ist der spitze Winkel zwischen Wand und Fahrbahn bis zur Treppe. Abstand zum Rand, innen positiv."""
    grenzen = boeschungsenden(enden_wand, zug)
    def frage(p):
        beste = -9.
        for (linie, n2, laengs, null, offen, ta, tb), (fuss, auf, lang, _), spitz in zip(enden_wand, grenzen, (-1, 1)):
            laengs_zug = np.array([-auf[1], auf[0]])
            laengs_zug *= np.sign(laengs_zug @ laengs) * spitz       # vom Bauwerk weg
            t = (p - null) @ laengs
            if (p - null) @ n2 < -.1 or (t > offen[0] + 3 if spitz < 0 else t < offen[1] - 3) or (p - fuss) @ auf < 0:
                continue
            d = np.hypot(*(zug["p"] - p).T)
            beste = max(beste, min(d.min() - zug["halb"][d.argmin()] - FUSS + .5, -((p - fuss) @ laengs_zug)))
        return beste
    return frage


def treppe(w, gel, enden_wand, zug):
    """Dienststufen am Ende des Pflasters, 80 cm breit, vom Böschungsfuß zum Mauerende."""
    v3 = lambda o, y: np.array([o[0], y, o[1]])
    for fuss, auf, lang, halb in boeschungsenden(enden_wand, zug):
        t = np.arange(halb + FUSS - .7, lang + .3, .1)
        h = gel.fein(gel.unten, fuss + auf * t[:, None])
        n = max(4, round((h[-1] - h[0]) / .17))
        ecke = np.linspace(t[0], t[-1], n + 1)
        l3, n3 = np.r_[auf[0], 0, auf[1]], np.r_[-auf[1], 0, auf[0]]
        for a in range(n):
            o, u = fuss + auf * ecke[a], fuss + auf * ecke[a + 1]
            y, unten = float(np.interp(ecke[a + 1], t, h)) + .08, float(np.interp(ecke[a], t, h)) - .3
            A, B = v3(o, y), v3(u, y)
            for r in (-.42, .42):
                w.viereck("beton", [A + n3 * r, B + n3 * r, v3(u, unten) + n3 * r, v3(o, unten) + n3 * r], .85, nach=n3 * r)
            w.viereck("beton", [A - n3 * .42, A + n3 * .42, B + n3 * .42, B - n3 * .42], nach=(0, 1, 0))
            w.viereck("beton", [A - n3 * .42, A + n3 * .42, v3(o, unten) + n3 * .42, v3(o, unten) - n3 * .42], .8, nach=-l3)


def erzeuge(grob, zuege, gleis, naechste, dreieck, laenge):
    """Schreibt beide Dateien. Gibt das grobe Raster mit eingesetztem Einschnitt und das Gelände zurück."""
    zug = senke(zuege, gleis, naechste, laenge)
    gel = Gelaende(grob, zuege, gleis, naechste, dreieck)
    w, enden = baue(gel, zuege, gleis)
    netze, stein = gel.netz(pflasterung(enden, zug["B 17"]))
    w.flaechen["pflaster"] = stein
    treppe(w, gel, enden, zug["B 17"])
    j, i = np.nonzero(gel.feld)
    block = lambda r: np.stack([r[j * FZ + a, i * FX + c] for a in range(FZ + 1) for c in range(FX + 1)], 1)
    aus = struct.pack("<2i", len(j), REIHEN // 32) + np.r_[NORD, SUED].astype("<f4").tobytes()
    aus += ((gel.j0 + j) * SPALTEN + gel.i0 + i).astype("<i4").tobytes() + block(gel.unten).astype("<f4").tobytes() + block(gel.oben).astype("<f4").tobytes()
    for nr in range(REIHEN // 32):
        aus += packe(netze.get(nr, []), 6)
    (STRECKE / "bahnflur/tief.bin").write_bytes(aus)
    aus = b"".join(packe(w.flaechen[s], 7) for s in ("beton", "pflaster", "blau", "staebe"))
    f = np.array(w.fest, "<f4")
    (STRECKE / "unterfuehrung.bin").write_bytes(aus + struct.pack("<i", len(f)) + f.tobytes())
    print("  Gelände %d Dreiecke, Bauwerk %s, Kollision %d" % (sum(map(len, netze.values())) // 3, {k: len(v) // 3 for k, v in w.flaechen.items()}, len(f) // 3))
    grob = grob.copy()
    hier = gel.hoehe(gel.p[::FZ, ::FX])
    grob[gel.j0:gel.j0 + gel.nj + 1, gel.i0:gel.i0 + gel.ni + 1] = hier
    return grob, gel


def packe(punkte, breite):
    """Gleiche Ecken nur einmal: Anzahl Ecken, Anzahl Nummern, Spalten nacheinander, Nummern."""
    if not len(punkte):
        return struct.pack("<2i", 0, 0)
    a = np.array(punkte, "<f4")
    _, erste, nr = np.unique(np.round(a, 4), axis=0, return_index=True, return_inverse=True)
    a = a[erste]
    aus = struct.pack("<2i", len(a), nr.size) + a[:, :3].tobytes() + a[:, 3:6].tobytes()
    if breite == 7:
        aus += a[:, 6].tobytes()
    return aus + nr.ravel().astype("<i4").tobytes()
