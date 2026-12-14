"""Hoehenkorrektur fuer Viertel, die im groben Gelaende der Quelldaten verschuettet liegen.

Das Gelaende der Exporterdaten ist am Lechhang verschmiert: Die noerdliche Altstadt und das
Viertel um Heilig Kreuz lagen bis zu 20 m unter dem Boden. Die LoD2-Haeuser kennen ihre
amtliche Fusshoehe (DHHN2016); daraus entsteht ein glattes Verschiebungsfeld. Ausserhalb der
Gebiete und am Wasser bleibt alles, wie es ist.
"""
import numpy as np

# x0, z0, x1, z1 in Metern: noerdliche Altstadt, Viertel Heilig Kreuz, Lechufer Sued.
GEBIETE = ((-230, -660, 190, -70), (110, -150, 470, 260), (-470, 560, -110, 1130))
RAND = 45.0         # Meter, ueber die das Feld am Gebietsrand auslaeuft
TOLERANZ = 1.0      # so viel Abweichung gilt als Rauschen und bleibt
RASTER = 5.0


class Korrektur:
    def __init__(self, haeuser, gelaende, wasser, fest=()):
        """haeuser: LoD2-Haeuser; gelaende: Gelaende (hoehe(x, z)); wasser: (n, 2) Ufer- und Wasserpunkte;
        fest: Punkte, an denen nichts verschoben werden darf (Brueckenkoepfe)."""
        punkte, werte = [], []
        for h in haeuser:
            if not h["grund"] or h["flaeche"] < 25:
                continue
            ecken = np.concatenate([g[:, [0, 2]] for g in h["grund"]])
            m = ecken.mean(axis=0)
            if np.ptp(ecken, axis=0).max() > 70:    # Stadtmauer und Hallen: kein einzelner Standort
                continue
            if not any(x0 - 60 < m[0] < x1 + 60 and z0 - 60 < m[1] < z1 + 60 for x0, z0, x1, z1 in GEBIETE):
                continue
            boden = [gelaende.hoehe(*p) for p in ecken[::max(1, len(ecken) // 8)]]
            boden = [b for b in boden if b is not None]
            if boden:
                punkte.append(m)
                # LoD2-Fuss = tiefster Gelaendepunkt am Haus, also mit dem tiefsten Boden vergleichen.
                werte.append(h["fuss"] - min(boden))
        self.p, v = np.array(punkte), np.array(werte)
        # Ausreisser (Bruecken, Mauern, Kellerhaelse) an den Nachbarn messen.
        d = ((self.p[:, None] - self.p[None]) ** 2).sum(-1)
        nah = np.argsort(d, axis=1)[:, :7]
        v = np.median(v[nah], axis=1) * 0.5 + np.clip(v, np.percentile(v[nah], 20, axis=1), np.percentile(v[nah], 80, axis=1)) * 0.5
        self.v = np.sign(v) * np.maximum(np.abs(v) - TOLERANZ, 0.0)
        self.v = np.minimum(self.v, 2.0)        # nur freilegen, kaum aufschuetten
        if len(wasser):
            w = np.unique(np.round(np.asarray(wasser) / 8).astype(int), axis=0) * 8.0
            w = w[[any(x0 - 60 < q[0] < x1 + 60 and z0 - 60 < q[1] < z1 + 60 for x0, z0, x1, z1 in GEBIETE) for q in w]]
            self.p = np.concatenate([self.p, w])
            self.v = np.concatenate([self.v, np.zeros(len(w))])
        self.felder = []
        fest = np.asarray(fest, float).reshape(-1, 2)
        for x0, z0, x1, z1 in GEBIETE:
            xs, zs = np.arange(x0, x1 + RASTER, RASTER), np.arange(z0, z1 + RASTER, RASTER)
            f = np.array([[self._roh(x, z) for x in xs] for z in zs])
            for _ in range(3):
                g = np.pad(f, 1, mode="edge")
                f = (g[1:-1, 1:-1] * 4 + (g[:-2, 1:-1] + g[2:, 1:-1] + g[1:-1, :-2] + g[1:-1, 2:]) * 2
                     + g[:-2, :-2] + g[:-2, 2:] + g[2:, :-2] + g[2:, 2:]) / 16
            rand = np.minimum(np.minimum(xs - x0, x1 - xs)[None], np.minimum(zs - z0, z1 - zs)[:, None]).clip(0, RAND) / RAND
            f = f * rand * rand * (3 - 2 * rand)
            for p in fest:      # 6 m unveraendert, bis 30 m weich auslaufend
                r = ((np.hypot(xs[None] - p[0], zs[:, None] - p[1]) - 6.0) / 24.0).clip(0, 1)
                f = f * r * r * (3 - 2 * r)
            self.felder.append((x0, z0, x1, z1, f))

    def _roh(self, x, z):
        r2 = ((self.p - (x, z)) ** 2).sum(axis=1)
        w = 1.0 / (r2 + 25.0) ** 2
        return float((w * self.v).sum() / (w.sum() + 1.0 / 45.0 ** 4))

    def delta(self, x, z):
        """Verschiebung in Metern an Godot-x/z, auch fuer Felder."""
        x, z = np.asarray(x, float), np.asarray(z, float)
        aus = np.zeros(np.broadcast(x, z).shape)
        for x0, z0, x1, z1, f in self.felder:
            u, v = (x - x0) / RASTER, (z - z0) / RASTER
            drin = (u >= 0) & (v >= 0) & (u < f.shape[1] - 1) & (v < f.shape[0] - 1)
            i, j = np.where(drin, u, 0).astype(int), np.where(drin, v, 0).astype(int)
            a, b = u - i, v - j
            d = (f[j, i] * (1 - a) + f[j, i + 1] * a) * (1 - b) + (f[j + 1, i] * (1 - a) + f[j + 1, i + 1] * a) * b
            d = np.where(drin, d, 0.0)
            aus = np.where(np.abs(d) > np.abs(aus), d, aus)     # Ueberlappung: das staerkere Feld
        return aus
