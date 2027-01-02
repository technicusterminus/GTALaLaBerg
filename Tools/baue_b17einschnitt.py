"""Die B 17 im Einschnitt unter der Erpftinger Straße. Rechnet für baue_b17stadt.py und baue_bruecken.py, schreibt selbst nichts.

In echt liegt die Bundesstraße hier rund 6 m tiefer als die Straßen der Stadt, der Stadtexport kennt nur flaches Gelände.
Die Erpftinger Straße und der Radweg daneben behalten ihre Höhe und bekommen Brücken, die B 17 taucht darunter durch:

  gradiente()    Längsprofil: Wanne unter der Brücke, an beiden Enden zurück auf das alte Gelände
  raender()      wie weit die Böschung auf jeder Seite reicht, bis sie das Gelände trifft
  ueberbauten()  Fahrbahnen der beiden Brücken als Züge für bundesstrasse.gd
  sektorplan()   Ausschnitte und neue Bodendreiecke je Stadtsektor für bruecken.json
"""
import json

import numpy as np

from baue_b17 import WURZEL, laenge, naechste, quer

SEKTOREN = ("S_N5_P2", "S_N4_P2", "S_N4_P3", "S_N4_P4")
HALB, BANKETT = 4.25, 1.1          # wie bundesstrasse.gd
HOEHE = 4.6                        # lichte Höhe unter dem Überbau, Regelmaß der Bundesstraßen sind 4,5 m
DICKE = 1.1                        # wie brueckenbau.gd
STEIGUNG, RUNDUNG = .045, 180.0    # größte Neigung und Länge der Ausrundung in Metern
NEIGUNG = 1.6                      # Böschung 1 : 1,6
FUSS = HALB + BANKETT + .6         # ab hier steigt die Böschung
MINDEST = FUSS + .9
JE = 3                             # ein Ausschnitt reicht über drei Stützpunkte (12 m)
STRASSE = [(-1821.9, 1772.9), (-1810.2, 1765.1), (-1798.3, 1757.1), (-1786.4, 1749.0), (-1774.6, 1740.9), (-1764.7, 1733.5),
           (-1754.9, 1726.0), (-1746.0, 1717.9), (-1737.1, 1709.7)]      # Mitte der Erpftinger Straße aus dem Stadtnetz


class Flaeche:
    """Dreiecke der Stadtsektoren, nach Art gefiltert, mit Höhe und Abschnitt an einem Punkt."""
    def __init__(self, arten, kasten=(-2200, 1250, -1500, 2250)):
        from baue_bahneinschnitt import lese_netz
        d = WURZEL / "Godot/daten"
        tri, namen = [], []
        for s in json.loads((d / "sektoren.json").read_text("utf8"))["sektoren"]:
            if s["id"] in SEKTOREN:
                for a, t in lese_netz(d / "sektoren", s):
                    if a["a"] in arten and len(t):
                        tri.append(t)
                        namen += [(s["id"], a["n"])] * len(t)
        t = np.concatenate(tri).astype(float)
        x, z = t[:, :, 0], t[:, :, 2]
        k = (x.max(1) > kasten[0]) & (x.min(1) < kasten[2]) & (z.max(1) > kasten[1]) & (z.min(1) < kasten[3])
        self.t, self.namen = t[k], [n for n, j in zip(namen, k) if j]
        self.unten, self.oben = self.t[:, :, [0, 2]].min(1) - 1e-3, self.t[:, :, [0, 2]].max(1) + 1e-3

    def _treffer(self, x, z):
        k = np.flatnonzero((self.unten[:, 0] <= x) & (self.oben[:, 0] >= x) & (self.unten[:, 1] <= z) & (self.oben[:, 1] >= z))
        a, b, c = (self.t[k, i] for i in range(3))
        u, v, wx, wz = b - a, c - a, x - a[:, 0], z - a[:, 2]
        det = u[:, 0] * v[:, 2] - u[:, 2] * v[:, 0]
        gut = abs(det) > 1e-6
        det = np.where(gut, det, 1)
        p, q = (wx * v[:, 2] - wz * v[:, 0]) / det, (wz * u[:, 0] - wx * u[:, 2]) / det
        gut &= (p >= -1e-3) & (q >= -1e-3) & (p + q <= 1.001)
        return k[gut], (a[:, 1] + p * u[:, 1] + q * v[:, 1])[gut]

    def hoehe(self, x, z, nahe, spiel=1.6):
        """Oberste Fläche höchstens 'spiel' neben der erwarteten Höhe, sonst None."""
        _, y = self._treffer(x, z)
        y = y[abs(y - nahe) < spiel]
        return float(y.max()) if len(y) else None

    def name(self, x, z):
        k, y = self._treffer(x, z)
        if len(k):
            return self.namen[k[y.argmax()]]
        m = self.t[:, :, [0, 2]].mean(1)
        return self.namen[int(np.hypot(m[:, 0] - x, m[:, 1] - z).argmin())]


def weich(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def gradiente(s, mitte, bei, tiefste):
    """Wanne mit 'tiefste' an der Stelle 'bei' (Meter ab Anfang). Gibt neue Höhen und die Gewichte des Umbaus zurück."""
    senke = tiefste - STEIGUNG * RUNDUNG / 4          # die Ausrundung hebt den Scheitel um dieses Maß
    wanne = np.minimum(mitte, senke + STEIGUNG * abs(s - bei))
    fein = np.arange(-RUNDUNG, s[-1] + RUNDUNG, .5)
    rand = np.interp(fein, s, wanne)
    summe = np.r_[0, np.cumsum(rand) * .5]
    rund = np.interp(s, fein, (np.interp(fein + RUNDUNG / 2, np.r_[fein, fein[-1] + .5], summe)
                               - np.interp(fein - RUNDUNG / 2, np.r_[fein, fein[-1] + .5], summe)) / RUNDUNG)
    flach = np.flatnonzero(mitte - rund < .25)       # der Umbau endet beiderseits, wo die Wanne ausläuft
    hier = int(abs(s - bei).argmin())
    a, b = s[flach[flach < hier].max()], s[flach[flach > hier].min()]
    w = weich((s - a + 40) / 40) * weich((b + 40 - s) / 40)
    return mitte + w * (rund - mitte), w


def raender(p, q, links, rechts, gewicht, grund):
    """Je Stützpunkt und Seite: Abstand der Böschungskante und Geländehöhe dort."""
    n = len(p)
    weite = np.full((n, 2), MINDEST)
    for i in np.flatnonzero(gewicht > 0):
        for j, (seite, kante) in enumerate(((-1, links[i]), (1, rechts[i]))):
            fuss, nahe, vorher = kante - .30, None, None
            for w in np.arange(FUSS, 30, .25):
                o = p[i] + q[i] * seite * w
                h = None
                for versuch in ((nahe,) if nahe is not None else np.arange(0, 12, 1.0) + kante):
                    h = grund.hoehe(*o, versuch)
                    if h is not None:
                        break
                if h is None:
                    continue
                nahe = h
                art = np.sign(h - fuss)
                vorher = vorher or art
                if art * (fuss + art * (w - FUSS) / NEIGUNG - h) >= 0 or art != vorher:
                    weite[i, j] = max(MINDEST, w)
                    break
            else:
                raise SystemExit("Böschung trifft kein Gelände bei Punkt %d" % i)
    # Ruhige Kante: erst das Größte der Nachbarschaft, dann glätten.
    for j in (0, 1):
        g = np.pad(weite[:, j], 2, "edge")
        g = np.array([g[k:k + 5].max() for k in range(n)])
        kern = np.exp(-.5 * (np.arange(-4, 5) / 1.6) ** 2)
        weite[:, j] = np.convolve(np.pad(g, 4, "edge"), kern / kern.sum(), "valid")
    return weite


def bereich(gewicht):
    """Erster und letzter Stützpunkt des Umbaus, Länge durch JE teilbar."""
    k = np.flatnonzero(gewicht > 0)
    a, b = int(k[0]) - 1, int(k[-1]) + 1
    return a, b + (-(b - a)) % JE


def bauwerk(p, q, weite, a, b, strasse, achse, halb, versatz=0.0, ueberstand=.8):
    """Achse eines Überbaus zwischen den Böschungskanten samt Höhe links und rechts, alle 3 m ein Punkt."""
    achse = np.array(achse, float)
    s = laenge(achse)
    fein = np.arange(0, s[-1], .25)
    o = np.stack([np.interp(fein, s, achse[:, k]) for k in (0, 1)], 1)
    n = quer(o)
    innen = []
    # Beide Wege kreuzen schräg: Am Rand des Überbaus reicht die Böschung weiter hinaus als in seiner Mitte.
    for w in (-halb - .1, 0, halb + .1):
        r = o + n * w
        d, lage = naechste(r, p)
        seite = np.sign(((r - p[np.rint(lage).astype(int)]) * q[np.rint(lage).astype(int)]).sum(1))
        kante = np.where(seite < 0, np.interp(lage, np.arange(len(p)), weite[:, 0]), np.interp(lage, np.arange(len(p)), weite[:, 1]))
        innen += list(np.flatnonzero(d < kante))
    innen.sort()
    von, bis = fein[innen[0]] - ueberstand, fein[innen[-1]] + ueberstand
    t = np.linspace(von, bis, int(np.ceil((bis - von) / 3)) + 1)
    o = np.stack([np.interp(t, s, achse[:, k]) for k in (0, 1)], 1)
    n = np.stack([np.interp(t, fein, n[:, k]) for k in (0, 1)], 1)
    hoehen, nahe = [], None
    for c, r in zip(o, n):
        reihe = []
        for w in (-.85 * halb, 0, .85 * halb):
            h = None
            for versuch in ((nahe,) if nahe is not None else np.arange(28, 40, 1.0)):
                h = strasse.hoehe(*(c + r * w), versuch, 1.2)
                if h is not None:
                    break
            reihe.append(h)
        gut = [(w, h) for w, h in zip((-.85 * halb, 0, .85 * halb), reihe) if h is not None]
        if not gut:
            raise SystemExit("Kein Belag unter dem Überbau bei %s" % c)
        nahe = float(np.mean([h for _, h in gut]))
        steil = np.polyfit(*np.array(gut).T, 1) if len(gut) > 1 else (0.0, nahe)
        hoehen.append((steil[1] - steil[0] * halb, steil[1] + steil[0] * halb))
    return o, np.array(hoehen)


def radweg(strasse):
    """Mitte des schmalen Wegs südlich neben der Erpftinger Straße, aus dem Belag gelesen."""
    achse = np.array(STRASSE)
    s = laenge(achse)
    n, punkte = quer(achse), []
    for t in np.arange(2, s[-1] - 2, 4):
        o = np.array([np.interp(t, s, achse[:, k]) for k in (0, 1)])
        r = np.array([np.interp(t, s, n[:, k]) for k in (0, 1)])
        da = [w for w in np.arange(4.2, 11, .1) if any(strasse.hoehe(*(o + r * w), h, .6) is not None for h in (32, 33, 34, 35))]
        if da:
            teile = np.split(np.array(da), np.flatnonzero(np.diff(da) > .3) + 1)
            punkte.append(o + r * teile[0].mean())
            punkte[-1] = np.r_[punkte[-1], teile[0][-1] - teile[0][0]]
    return np.array(punkte)


def begrenzt(p, q, weite, a, b, achsen):
    """Böschung vor den schmalen Wegen neben der Bundesstraße enden lassen. Unter den Brücken zählen sie nicht."""
    wege = Flaeche(("Road", "Gehweg"))
    grenze = np.full_like(weite, 99.0)
    for i in range(a, b + 1):
        for j, v in enumerate((-1, 1)):
            for w in np.arange(8.0, 20, .25):
                o = p[i] + q[i] * v * w
                if min(naechste(o[None], k)[0][0] for k in achsen) < 6:
                    break
                if len(wege._treffer(*o)[0]):
                    grenze[i, j] = w - .9
                    break
    aus = weite.copy()
    for j in (0, 1):
        g = np.pad(grenze[:, j], 4, "edge")
        eng = np.minimum(weite[:, j], np.array([g[k:k + 9].min() for k in range(len(p))]))
        kern = np.exp(-.5 * (np.arange(-4, 5) / 1.6) ** 2)
        aus[:, j] = np.minimum(np.convolve(np.pad(eng, 4, "edge"), kern / kern.sum(), "valid"), eng)
    return np.maximum(aus, MINDEST)


class Hang:
    """Querschnitt des neuen Geländes: Sohle unter der Fahrbahn, Böschung, oben auf das alte Gelände ausgerundet."""
    STUFEN = np.array([0, .12, .3, .5, .7, .86, 1.0])

    def __init__(self, zug, einschnitt):
        self.p = np.array(zug["p"]).reshape(-1, 2) / 100
        y = np.array(zug["y"]).reshape(-1, 2) / 100
        self.mitte, self.fall = y.mean(1), (y[:, 1] - y[:, 0]) / 2 / HALB
        self.q = quer(self.p)
        self.a, self.b = einschnitt["von"], einschnitt["bis"]
        self.weite = np.array(einschnitt["weite"]).reshape(-1, 2) / 100       # je Punkt ab a
        self.rand = np.array(einschnitt["rand"]).reshape(-1, 2) / 100         # Geländehöhe an der Kante

    def sohle(self, i, w):
        return self.mitte[i] + self.fall[i] * w - .27

    def hoehe(self, i, seite, w):
        """Höhe w Meter neben der Achse, seite -1 links, 1 rechts."""
        j = int(seite > 0)
        fuss, oben = self.sohle(i, seite * FUSS), self.rand[i - self.a, j]
        u = np.clip((w - FUSS) / (self.weite[i - self.a, j] - FUSS), 0, 1)
        return fuss + (oben - fuss) * (.72 * u + .28 * u * u * (3 - 2 * u))

    def lage(self, i, seite, w):
        return self.p[i] + self.q[i] * seite * w


def _sektor(o):
    i, j = (int(np.floor(v / 500)) for v in o)
    return "S_%s%d_%s%d" % ("NP"[i >= 0], abs(i), "NP"[j >= 0], abs(j))


def sektorplan(hang, grund, baeume, wiese):
    """Je Sektor Ausschnitte und neue Bodendreiecke, dazu neue Fußhöhen für Bäume und Wiesenbüschel."""
    a, b = hang.a, hang.b
    plan = {s: {"ausschnitt": [], "belag": {}} for s in SEKTOREN}
    for i in range(a, b, JE):
        ecken = np.array([hang.lage(k, v, hang.weite[k - a, int(v > 0)]) for k, v in ((i, -1), (i + JE, -1), (i + JE, 1), (i, 1))])
        # Zwei Zentimeter Überlappung: Genau auf der Grenze bliebe sonst ein haarfeiner Steg in der Luft stehen.
        for von, nach in ((0, 1), (1, 0), (2, 3), (3, 2)):
            ecken[nach] += .02 * (ecken[nach] - ecken[von]) / np.hypot(*(ecken[nach] - ecken[von]))
        for s in {_sektor(e) for e in np.r_[ecken, ecken + [1, 1], ecken - [1, 1]]} & set(SEKTOREN):
            plan[s]["ausschnitt"].append({"arten": ["Ground", "Road", "Gehweg"], "ecken": [round(float(w), 3) for e in ecken for w in e]})
    # Zwischen den Ecken der Ausschnitte liegt die Kante auf der Geraden, sonst klafft eine Fuge.
    kante = np.zeros((b - a + 1, 2, 2))
    for i in range(a, b + 1):
        k, t = divmod(i - a, JE)
        k = a + k * JE
        for j, v in enumerate((-1, 1)):
            e = hang.lage(k, v, hang.weite[k - a, j])
            kante[i - a, j] = e if t == 0 else e + (hang.lage(k + JE, v, hang.weite[k + JE - a, j]) - e) * t / JE
    reihen = []
    for i in range(a, b + 1):
        reihe = []
        for j, v in ((0, -1), (1, 1)):
            innen, aussen = hang.lage(i, v, FUSS), kante[i - a, j]
            n = (aussen - innen) / np.hypot(*(aussen - innen))
            oben = hoehe_an(grund, aussen, hang.rand[i - a, j])
            zeile = []
            for u in Hang.STUFEN:
                o = innen + (aussen - innen) * u
                f = .72 * u + .28 * u * u * (3 - 2 * u)
                fuss = hang.sohle(i, v * FUSS)
                h = fuss + (oben - fuss) * f
                if i in (a, b):                       # an den Enden deckt sich der neue Boden mit dem alten
                    h = hoehe_an(grund, o, h) - .01
                zeile.append((*o, h))
            zeile.append((*(aussen + n * .8), oben - .22))       # Lappen unter der alten Wiese
            reihe += zeile[::-1] if j == 0 else zeile
        reihen.append(reihe)
    namen = {s: Ersatz(grund, s) for s in SEKTOREN}
    for i, (r, t) in enumerate(zip(reihen, reihen[1:])):
        for k in range(len(r) - 1):
            for d in ((r[k], t[k], r[k + 1]), (r[k + 1], t[k], t[k + 1])):
                e = np.array(d)
                n = np.cross(e[1][[0, 2, 1]] - e[0][[0, 2, 1]], e[2][[0, 2, 1]] - e[0][[0, 2, 1]])
                if np.hypot(np.hypot(*n[:2]), n[2]) < 1e-4:
                    continue
                m = e[:, :2].mean(0)
                s = _sektor(m)
                aussen = kante[i, int(k >= len(r) // 2)]
                plan[s]["belag"].setdefault(namen[s].name(*aussen), []).extend(round(float(w), 3) for o in d for w in (o[0], o[2], o[1]))
    fuesse = []
    for o in list(baeume) + list(wiese):
        d, lage = naechste(np.array([[o[0], o[2]]]), hang.p)
        i = int(round(lage[0]))
        if a < i < b:
            v = np.sign(((np.array([o[0], o[2]]) - hang.p[i]) * hang.q[i]).sum()) or 1
            if d[0] < hang.weite[i - a, int(v > 0)]:
                fuesse.append([round(float(o[0]), 3), round(float(o[2]), 3), None if d[0] < FUSS + 1 else round(float(hang.hoehe(i, v, d[0])), 3)])
    return plan, fuesse


def flicken(strasse, weg, hang):
    """An den Sektorgrenzen klaffen im Asphalt der Erpftinger Straße und des Radwegs schmale Keile, daneben
    ragt eine Ecke des Gehwegs herein. Ergebnis je Sektor: schließende Dreiecke und das Viereck, in dem kein Gehweg bleibt."""
    plan = {}
    for achse, halb in ((np.array(STRASSE), 2.85), (weg, .8)):
        s, n, loch = laenge(achse), quer(achse), []
        for t in np.arange(1, s[-1] - 1, .04):
            o, r = (np.array([np.interp(t, s, w[:, k]) for k in (0, 1)]) for w in (achse, n))
            loch += [(t, w) for w in np.arange(-halb, halb + .01, .1) if not len(strasse._treffer(*(o + r * w))[0])]
        loch = np.array(loch).reshape(-1, 2)
        for teil in np.split(loch, np.flatnonzero(np.diff(loch[:, 0]) > 1) + 1) if len(loch) else []:
            (t0, w0), (t1, w1) = teil.min(0) - (.15, .1), teil.max(0) + (.15, .1)
            ecken = []
            for t, w in ((t0, w0), (t1, w0), (t1, w1), (t0, w1)):
                x, z = (np.interp(t, s, achse[:, k]) + w * np.interp(t, s, n[:, k]) for k in (0, 1))
                y = strasse._treffer(x, z)[1]
                ecken.append((x, float(y.max()) + .004 if len(y) else None, z))
            x, z = np.mean([(e[0], e[2]) for e in ecken], 0)
            # Über dem Einschnitt liegt der Überbau, und am Ende des Wegs beginnt nur der Rasen.
            if any(e[1] is None for e in ecken) or naechste(np.array([[x, z]]), hang.p)[0][0] < hang.weite.max():
                continue
            print("Keil im Asphalt bei %.1f, %.1f geschlossen, %.1f x %.1f m" % (x, z, t1 - t0, w1 - w0))
            dreiecke = [ecken[i] for i in (0, 1, 2, 0, 2, 3)]
            a, b, c = (np.array(e) for e in dreiecke[:3])
            if np.cross(b - a, c - a)[1] > 0:             # wie die Bodendreiecke: von oben im Uhrzeigersinn
                dreiecke = dreiecke[::-1]
            ort = plan.setdefault(_sektor((x, z)), {"belag": [], "ausschnitt": []})
            ort["belag"] += [round(float(v), 3) for e in dreiecke for v in e]
            weit = [(np.interp(t, s, achse[:, k]) + w * np.interp(t, s, n[:, k])) for t, w in
                    ((t0 - .4, w0), (t1 + .4, w0), (t1 + .4, w1 + .2), (t0 - .4, w1 + .2)) for k in (0, 1)]
            ort["ausschnitt"].append({"arten": ["Gehweg"], "ecken": [round(float(v), 3) for v in weit]})
    return plan


def hoehe_an(grund, o, nahe):
    for spiel in (.6, 1.6, 4.0):
        h = grund.hoehe(*o, nahe, spiel)
        if h is not None:
            return h
    return float(nahe)


class Ersatz:
    """Bodenabschnitt eines Sektors, der einem Punkt am nächsten liegt."""
    def __init__(self, grund, sektor):
        k = [i for i, n in enumerate(grund.namen) if n[0] == sektor]
        self.m, self.n = grund.t[k][:, :, [0, 2]].mean(1), [grund.namen[i][1] for i in k]

    def name(self, x, z):
        return self.n[int(np.hypot(self.m[:, 0] - x, self.m[:, 1] - z).argmin())]


def bewuchs(hang, achsen, samen=17):
    """Büsche und einzelne Bäume auf der oberen Hälfte der Böschungen, unter den Brücken frei."""
    wuerfel = np.random.default_rng(samen)
    buesche, baeume = [], []
    for i in range(hang.a + 2, hang.b - 1):
        for v in (-1, 1):
            j = int(v > 0)
            breit = hang.weite[i - hang.a, j] - FUSS
            if breit < 3.5:
                continue
            # Der Osthang ist in echt dichter bewachsen. Rauschen über rund 30 m lässt Lücken.
            dicht = .55 + .45 * np.sin(i * .21 + v * 1.7) * np.cos(i * .083 + v)
            for _ in range(wuerfel.poisson(max(0, dicht) * (1.5 if v < 0 else .9))):
                w = FUSS + breit * wuerfel.uniform(.5, 1.02)
                o = hang.lage(i, v, w) + wuerfel.uniform(-1.8, 1.8, 2)
                if min(naechste(o[None], k)[0][0] for k in achsen) < 9:
                    continue
                d, l = naechste(o[None], hang.p)
                h = hang.hoehe(i, v, d[0])
                eintrag = [round(float(o[0]), 2), round(float(h) - .08, 2), round(float(o[1]), 2)]
                if wuerfel.random() < .16:
                    baeume.append(eintrag + [round(float(wuerfel.uniform(.55, .95)), 2), round(float(wuerfel.uniform(.05, .6)), 2)])
                else:
                    buesche.append(eintrag + [round(float(wuerfel.uniform(.9, 2.3)), 2)])
    return buesche, baeume
