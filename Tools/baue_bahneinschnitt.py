"""Erzeugt den Gleiseinschnitt für die in rueckweg.json modellierte Zugstrecke.

Aufruf im Checkout: python Tools/baue_bahneinschnitt.py
Benötigt NumPy. Die beiden Eingabesektoren werden nur gelesen.
"""
import argparse
import json
from pathlib import Path

import numpy as np


def lese_netz(ordner, eintrag):
    abschnitte = []
    with (ordner / (eintrag["id"] + ".msh")).open("rb") as datei:
        for teil in eintrag["abschnitte"]:
            punkte = np.fromfile(datei, "<f4", teil["v"] * 3).reshape(-1, 3)
            indizes = np.fromfile(datei, "<i4", teil["i"]).reshape(-1, 3)
            if teil.get("uv"):
                datei.seek(teil["v"] * 8, 1)
            abschnitte.append((teil, punkte[indizes]))
    return abschnitte


def gelandehoehe(grund, x, z, ersatz):
    tri, unten, oben = grund
    p = np.array([x, z])
    t = tri[((unten <= p) & (oben >= p)).all(1)]
    if not len(t):
        return ersatz
    a, b = t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
    det = a[:, 0] * b[:, 2] - a[:, 2] * b[:, 0]
    gueltig = abs(det) > 1.e-8
    det[~gueltig] = 1
    dx, dz = x - t[:, 0, 0], z - t[:, 0, 2]
    u = (dx * b[:, 2] - dz * b[:, 0]) / det
    v = (dz * a[:, 0] - dx * a[:, 2]) / det
    drin = gueltig & (u >= -0.0001) & (v >= -0.0001) & (u + v <= 1.0001)
    return round(float(np.max((t[:, 0, 1] + a[:, 1] * u + b[:, 1] * v)[drin])), 3) if drin.any() else ersatz


def bahnsteig(z):
    return np.clip(min((-410 - z) / 3, (z + 469.2) / 3), 0, 1)


def querschnitt(p, grund):
    x, y, z = p
    f = bahnsteig(z)
    rand = 4.6 + 5.2 * f
    profil = []
    for j, abstand in enumerate([-4.6, -1.78, 1.78, 1.82, 2.05, 2.34, 2.55 + 3 * f, rand]):
        h = y - 0.06
        if j in (0, 7):
            h = gelandehoehe(grund, x + abstand, z, y)
        elif j in (3, 4, 5, 6):
            h += 0.64 * f
        profil.append([round(x + abstand, 4), round(h, 4), round(z, 4)])
    return profil


def schneide_halbebene(polygon, normale, ursprung, seite):
    ergebnis = []
    for a, b in zip(polygon, polygon[1:] + polygon[:1]):
        sa = float((a[[0, 2]] - ursprung) @ normale) * seite
        sb = float((b[[0, 2]] - ursprung) @ normale) * seite
        if sa >= 0:
            ergebnis.append(a)
        if sa * sb < 0:
            ergebnis.append(a + (b - a) * sa / (sa - sb))
    return ergebnis


def ohne_gleisbett(polygon, ebenen):
    innen = polygon
    reste = []
    for ursprung, normale in ebenen:
        aussen = schneide_halbebene(innen, normale, ursprung, -1)
        if len(aussen) > 2:
            reste.append(aussen)
        innen = schneide_halbebene(innen, normale, ursprung, 1)
        if len(innen) < 3:
            return [polygon]
    return reste


def schluessel(dreieck):
    return tuple(sorted(tuple(p) for p in np.rint(dreieck * 1000).astype(int)))


def schnitt(tri, bereiche, ebenen, original=None):
    grenzen_min, grenzen_max = bereiche
    xz = tri[:, :, [0, 2]]
    lo, hi = xz.min(1), xz.max(1)
    kandidaten = np.flatnonzero(((lo <= grenzen_max.max(0)) & (hi >= grenzen_min.min(0))).all(1))
    entfernen, anfuegen, formen = [], [], {}
    for i in kandidaten:
        key = schluessel(tri[i])
        if original is not None:
            if key not in original:
                continue
            neu = original[key]
        else:
            zonen = np.flatnonzero(((lo[i] <= grenzen_max) & (hi[i] >= grenzen_min)).all(1))
            teile = [list(tri[i].astype(float))]
            for j in zonen:
                teile = [rest for teil in teile for rest in ohne_gleisbett(teil, ebenen[j])]
            if len(teile) == 1 and len(teile[0]) == 3 and np.allclose(tri[i], teile[0]):
                continue
            neu = []
            for teil in teile:
                for j in range(1, len(teil) - 1):
                    a, b, c = teil[0], teil[j], teil[j + 1]
                    if np.linalg.norm(np.cross(b-a, c-a)) > .0001:
                        neu.extend(np.round([a, b, c], 4).tolist())
            formen[key] = neu
        entfernen.append(int(i))
        anfuegen.extend(neu)
    return {"weg": entfernen, "neu": anfuegen}, formen


def erstelle(projekt):
    daten = projekt / "Godot/daten"
    ordner = daten / "sektoren"
    strecke = projekt / "Godot/strecke"
    sektoren = {tuple(s["index"]): s for s in json.loads((daten / "sektoren.json").read_bytes())["sektoren"]}
    gleis = np.array(json.loads((strecke / "rueckweg.json").read_bytes())["gleis"])
    segmente = [(a, b) for a, b in zip(gleis, gleis[1:]) if -990 < (a[2]+b[2]) / 2 < -315]
    zellen = {}
    for a, b in segmente:
        k = tuple(np.floor((a+b)[[0, 2]] / 1000).astype(int))
        zellen.setdefault(k, []).append((a, b))
    netze = {k: lese_netz(ordner, sektoren[k]) for k in zellen}
    grund = np.concatenate([tri for abschnitte in netze.values() for teil, tri in abschnitte if teil["a"] == "Ground"])
    xz = grund[:, :, [0, 2]]
    boden = (grund, xz.min(1), xz.max(1))
    formen, abschnittsprofile, ebenen = [], {}, []
    for k, segmente in zellen.items():
        profile = []
        for a, b in segmente:
            u, v = querschnitt(a, boden), querschnitt(b, boden)
            profile.append([u, v])
            # Für die Schnitte die ungerundete Außenkante verwenden.
            polygon = np.array([[a[0]-4.6,a[2]], [a[0]+4.6+5.2*bahnsteig(a[2]),a[2]],
                                [b[0]+4.6+5.2*bahnsteig(b[2]),b[2]], [b[0]-4.6,b[2]]])
            formen.append(polygon)
            seiten = []
            for l, r in zip(polygon, np.roll(polygon, -1, axis=0)):
                d = r - l
                seiten.append((l, np.array([d[1], -d[0]])))
            ebenen.append(seiten)
        abschnittsprofile[k] = profile
    bereiche = np.asarray(formen).min(1), np.asarray(formen).max(1)
    result = {}
    for k, abschnitte in netze.items():
        sektor_id = sektoren[k]["id"]
        patches, vorher = {}, {}
        for i, (teil, tri) in enumerate(abschnitte):
            art = teil["a"]
            mitte = tri.mean(1)
            if sektor_id == "S_N2_N1" and art in ("WandSchuppen","Flachdach","Garagentor"):
                weg = np.flatnonzero((mitte[:, 0]>-561) & (mitte[:, 0]<-553) & (mitte[:, 2]>-456) & (mitte[:, 2]<-440))
                if len(weg):
                    patches[str(i)] = {"weg": weg.tolist(), "neu": []}
                    vorher.update({schluessel(tri[j]): [] for j in weg})
                continue
            if sektor_id == "S_N2_N1" and art in ("Road","Sidewalk","Gehweg","Bordstein","Markierung"):
                auswahl = np.flatnonzero((mitte[:, 2]>-484) & (mitte[:, 2]<-415) & (mitte[:, 0]>-584) & (mitte[:, 0]<-538))
            elif art in ("Rail","Ground"):
                auswahl = np.arange(len(tri))
            else:
                continue
            if not len(auswahl) or teil.get("uv"):
                continue
            patch, neue_formen = schnitt(tri[auswahl], bereiche, ebenen)
            if patch["weg"]:
                patch["weg"] = auswahl[patch["weg"]].tolist()
                patches[str(i)] = patch
                vorher.update(neue_formen)
        koll = np.fromfile(ordner / (sektor_id+".col"), "<f4").reshape(-1,3,3)
        physik, _ = schnitt(koll, bereiche, ebenen, vorher)
        for i, patch in patches.items():
            patch["art"] = abschnitte[int(i)][0]["a"]   # Gegenprobe beim Laden (rueckweg.gd)
        result[sektor_id] = {"mesh":patches, "kollision":physik, "bett":abschnittsprofile[k]}
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--projekt", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--ausgabe", type=Path)
    args = parser.parse_args()
    ziel = args.ausgabe or args.projekt / "Godot/strecke/einschnitt.json"
    ziel.write_text(json.dumps(erstelle(args.projekt), separators=(",", ":")), encoding="utf8")
