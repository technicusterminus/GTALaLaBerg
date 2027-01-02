"""Schreibt Godot/strecke/b17_stadt.json: die B 17 an der westlichen Stadtkante als Bundesstraße.

    python -X utf8 Tools/baue_b17stadt.py            # rund 20 Sekunden

Der Stadtexport führt dieses Stück als 6 m breite Wohnstraße mit Bordsteinen und ohne Markierung. Hier bekommt es
denselben Querschnitt wie die Strecke davor und dahinter. Die neue Fahrbahn liegt ein paar Zentimeter über dem alten
Belag und dem Gelände, Lage aus OpenStreetMap (Tools/nordwest_quellen/b17_stadt.json), Höhe aus den Stadtdreiecken.
"""
import json

import numpy as np

from baue_b17 import STRECKE, WURZEL, glaette, laenge, quer, stadthoehe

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

    # Randlinie offen, wo eine Stadtstraße einmündet. In engen Bögen durchgezogene Mittellinie.
    art = np.zeros(n + 1, int)
    for i in range(3, n - 2):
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
    aus = {"quelle": "Tools/baue_b17stadt.py, Lage: OpenStreetMap-Mitwirkende (ODbL)", "zuege": [{
        "name": "B 17 Stadt", "p": cm(p.ravel()), "y": cm(np.stack([links, rechts], 1).ravel()),
        "h": [int(HALB * 100)] * len(p), "m": art.tolist()}]}
    (STRECKE / "b17_stadt.json").write_text(json.dumps(aus, ensure_ascii=False, separators=(",", ":")), encoding="utf8", newline="\n")
    # Abstand über die ganze Breite, gemessen an der fertigen Fahrbahn samt Übergängen.
    li, re = (np.interp(fein, np.arange(n + 1), v[1:-1]) for v in (links, rechts))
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
