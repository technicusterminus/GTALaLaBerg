"""Schreibt Godot/strecke/b17_stadt.json: die B 17 an der westlichen Stadtkante als Bundesstraße.

    python -X utf8 Tools/baue_b17stadt.py            # rund 20 Sekunden

Der Stadtexport führt dieses Stück als 6 m breite Wohnstraße mit Bordsteinen und ohne Markierung. Hier bekommt es
denselben Querschnitt wie die Strecke davor und dahinter. Die neue Fahrbahn liegt ein paar Zentimeter über dem alten
Belag und dem Gelände, Lage aus OpenStreetMap (Tools/nordwest_quellen/b17_stadt.json), Höhe aus den Stadtdreiecken.
Unter der Erpftinger Straße liegt sie im Einschnitt (baue_b17einschnitt.py). Die Überbauten der Straße und des Radwegs
stehen als eigene Züge dahinter.
"""
import json

import numpy as np

import baue_b17einschnitt as einschnitt
from baue_b17 import STRECKE, WURZEL, glaette, laenge, naechste, quer, stadthoehe

UEBER = 0.04            # so viel mindestens über altem Belag und Gelände
HALB = 4.25
SEKTOREN = ((-6, -5, -4, -3), range(0, 6))


def weich(a, sigma):
    n = int(3 * sigma)
    k = np.exp(-.5 * (np.arange(-n, n + 1) / sigma) ** 2)
    return np.convolve(np.pad(a, n, "edge"), k / k.sum(), "valid")


def zug(name):
    for datei in ("b17.json", "nordwest/plan.json"):
        for z in json.loads((STRECKE / datei).read_text("utf8"))["zuege"]:
            if z["name"] == name:
                return np.array(z["p"]).reshape(-1, 2) / 100, np.array(z["y"]).reshape(-1, 2) / 100
    raise SystemExit("Zug fehlt: " + name)


def brueckenhoehe(p, mitte, fall, bauten):
    """Kleinster Abstand zwischen Fahrbahn und Unterkante der Überbauten."""
    frei = []
    for _, o, hoehen, halb, kappe in bauten:
        for c, r, (li, re) in zip(o, quer(o), hoehen):
            for v in np.linspace(-1, 1, 7):
                w = v * (halb + kappe)
                e = c + r * w
                d, lage = naechste(e[None], p)
                if d[0] < HALB + .2:
                    k = int(round(lage[0]))
                    neben = ((e - p[k]) * quer(p)[k]).sum()
                    bahn = np.interp(lage[0], np.arange(len(p)), mitte) + fall[k] * neben / HALB
                    frei.append((li + re) / 2 + (re - li) / 2 * w / halb - einschnitt.DICKE - bahn)
    return min(frei)


def tauche(p, links, rechts):
    """Legt die Fahrbahn in den Einschnitt. Gibt Höhen, Gewicht, Kanten und Überbauten zurück."""
    s, mitte, fall = laenge(p), (links + rechts) / 2, (rechts - links) / 2
    grund, strasse = einschnitt.Flaeche(("Ground",)), einschnitt.Flaeche(("Road",))
    weg = einschnitt.radweg(strasse)
    weg = weg[weg[:, 2] < 2.5, :2]
    bei, tiefste = s[np.hypot(*(p - [-1772.5, 1739.3]).T).argmin()], 28.0
    for _ in range(4):
        neu, gewicht = einschnitt.gradiente(s, mitte, bei, tiefste)
        weite = einschnitt.raender(p, quer(p), neu - fall, neu + fall, gewicht, grund)
        a, b = einschnitt.bereich(gewicht)
        weite = einschnitt.begrenzt(p, quer(p), weite, a, b, (np.array(einschnitt.STRASSE), weg))
        bauten = []
        for name, achse, halb, kappe in (("Erpftinger Straße", einschnitt.STRASSE, 3.0, 1.5), ("Radweg Erpftinger Straße", weg, .95, .35)):
            bauten.append((name, *einschnitt.bauwerk(p, quer(p), weite, a, b, strasse, achse, halb), halb, kappe))
        frei = brueckenhoehe(p, neu, fall, bauten)
        tiefste += frei - einschnitt.HOEHE
    print("Einschnitt: Punkte %d bis %d, tiefste Stelle %.2f, bis %.1f m unter dem Gelände, lichte Höhe %.2f m" % (
        a, b, neu.min(), (mitte - neu).max(), frei))
    for name, o, *_ in bauten:
        print(name, "Überbau %.1f m" % laenge(o)[-1])
    rand = np.array([[einschnitt.hoehe_an(grund, p[i] + quer(p)[i] * v * weite[i, j], mitte[i]) for j, v in enumerate((-1, 1))]
                     for i in range(a, b + 1)])
    return neu - fall, neu + fall, gewicht, (a, b, weite[a:b + 1], rand), bauten


def main():
    (pv, yv), (pb, yb) = zug("B 17 Süd"), zug("B 17")
    netz = json.loads((WURZEL / "Tools/nordwest_quellen/b17_stadt.json").read_text("utf8"))["p"]
    p = glaette(np.r_[[pv[-1]], np.array(netz, float), [pb[0]]], 8)
    s = laenge(p)
    n = int(round(s[-1] / 4))
    p = np.stack([np.interp(np.linspace(0, s[-1], n + 1), s, p[:, i]) for i in (0, 1)], 1)
    q = quer(p)

    oben, belag = stadthoehe(*SEKTOREN), stadthoehe(*SEKTOREN, arten=("Road",))
    u = np.arange(-HALB, HALB + .01, .5)
    # Alle zwei Meter ein Querprofil, damit auch zwischen den Stützpunkten nichts durchstößt.
    fein = np.linspace(0, n, 2 * n + 1)
    pf = np.stack([np.interp(fein, np.arange(n + 1), p[:, i]) for i in (0, 1)], 1)
    qf = np.stack([np.interp(fein, np.arange(n + 1), q[:, i]) for i in (0, 1)], 1)
    profil, alt = [], yv[-1].mean()
    for a, b in zip(pf, qf):
        alt = oben(*a, alt)
        profil.append([oben(*(a + b * w), alt) for w in u])
    profil = np.array(profil)
    innen = abs(u) < 2.8
    fall = np.array([np.polyfit(u[innen], z[innen], 1)[0] for z in profil])
    fall = np.clip(weich(fall, 5), -.07, .07)
    noetig = (profil - fall[:, None] * u).max(1) + UEBER
    # Glätten, ohne irgendwo unter das Nötige zu sinken: Ausreißer über dem ruhigen Verlauf werden zu flachen Kuppen.
    ruhig = weich(noetig, 8)
    rest = np.pad(noetig - ruhig, 9, "edge")
    kuppe = np.array([rest[i:i + 19].max() for i in range(len(noetig))])
    k = np.exp(-.5 * (np.arange(-9, 10) / 3.5) ** 2)
    mitte = ruhig + np.convolve(np.pad(kuppe, 9, "edge"), k / k.sum(), "valid")
    links, rechts = (mitte - fall * HALB)[::2], (mitte + fall * HALB)[::2]

    # Die letzten 24 m laufen auf die Höhe der Nachbarzüge ein.
    for y, seite in ((links, 0), (rechts, 1)):
        for i, ziel in ((np.arange(7), yv[-1, seite]), (n - np.arange(7), yb[0, seite])):
            t = 1 - np.arange(7) / 6
            y[i] += (ziel - y[i[0]]) * t * t * (3 - 2 * t)

    alt_l, alt_r = links, rechts
    links, rechts, gewicht, graben, bauten = tauche(p, links, rechts)

    # Randlinie offen, wo eine Stadtstraße einmündet. In engen Bögen durchgezogene Mittellinie.
    art = np.zeros(n + 1, int)
    for i in range(3, n - 2):
        if gewicht[i] > .5:
            continue
        y = (links[i] + rechts[i]) / 2
        for bit, seite in ((1, -1), (2, 1)):
            if all(belag(*(p[i] + q[i] * seite * w), y) != y for w in (6.0, 8.0)):
                art[i - 1:i + 2] |= bit | 256      # 256: Bankett asphaltiert
    r = np.unwrap(np.arctan2(*np.gradient(p, axis=0).T[::-1]))
    bogen = abs(np.convolve(np.pad(np.gradient(r), 4, "edge"), np.ones(9) / 9, "valid")) / 4
    art[bogen > 1 / 320] |= 4

    # An beiden Enden ein Stück weiter, knapp unter dem Nachbarzug: Die Querschnitte stehen dort leicht verdreht.
    p = np.r_[[pv[-2]], p, [pb[1]]]
    links, rechts = (np.r_[yv[-2, k] - .015, v, yb[1, k] - .015] for k, v in ((0, links), (1, rechts)))
    art = np.r_[0, art, 0] | 512       # 512: Stadtwiese neben dem Bankett

    cm = lambda a: np.rint(np.asarray(a) * 100).astype(int).tolist()
    zuege = [{"name": "B 17 Stadt", "p": cm(p.ravel()), "y": cm(np.stack([links, rechts], 1).ravel()),
              "h": [int(HALB * 100)] * len(p), "m": art.tolist()}]
    bruecken, planken = [], []
    for k, (name, o, hoehen, halb, kappe) in enumerate(bauten, 1):
        # Zwei Zentimeter über dem alten Belag. Ohne Markierung wie die Straße davor und dahinter.
        zuege.append({"name": name, "p": cm(o.ravel()), "y": cm(hoehen.ravel() + .02), "h": [int(round(halb * 100))] * len(o),
                      "m": [1024] * len(o)})
        bruecken.append([k, 0, len(o) - 1, int(round(kappe * 100)), 1])
        if halb > 2:
            planken += [[k, seite, 0, len(o) - 1, 42] for seite in (0, 1)]
    a, b, weite, rand = graben
    aus = {"quelle": "Tools/baue_b17stadt.py, Lage: OpenStreetMap-Mitwirkende (ODbL)", "zuege": zuege, "bruecken": bruecken,
           "planken": planken, "einschnitt": {"von": a + 1, "bis": b + 1, "weite": cm(weite.ravel()), "rand": cm(rand.ravel())}}
    (STRECKE / "b17_stadt.json").write_text(json.dumps(aus, ensure_ascii=False, separators=(",", ":")), encoding="utf8", newline="\n")
    # Abstand über die ganze Breite, gemessen an der fertigen Fahrbahn samt Übergängen.
    li, re = (np.interp(fein, np.arange(n + 1), v) for v in (alt_l, alt_r))      # ohne den Einschnitt
    ueber = ((li + re) / 2)[:, None] + ((re - li) / 2 / HALB)[:, None] * u - profil
    ueber, pf = ueber[1:-1], pf[1:-1]      # an den Enden selbst hört das Stadtnetz auf
    tief = np.argsort(ueber.min(1))[:3]
    print("geringster Abstand bei", [(pf[i].round(0).tolist(), round(float(ueber[i].min()), 3)) for i in tief])
    steig = np.diff((links[1:-1] + rechts[1:-1]) / 2) / 4
    print("B 17 Stadt: %.0f m, %d Punkte, über dem Bestand %.2f bis %.2f m (Mittel %.2f), Steigung bis %.1f %%, Querneigung bis %.1f %%" % (
        s[-1], n + 1, ueber.min(), ueber.max(), ueber.mean(), abs(steig).max() * 100, abs(fall).max() * 100))
    print("Knick in der Gradiente bis %.2f %%, Einmündungen links %d, rechts %d Punkte, Mittellinie durchgezogen %d" % (
        abs(np.diff(steig)).max() * 100, (art & 1 > 0).sum(), (art & 2 > 0).sum(), (art & 4 > 0).sum()))


if __name__ == "__main__":
    main()
