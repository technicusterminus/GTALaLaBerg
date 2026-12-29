"""Findet senkrechte Gehwegwangen, die quer auf der Fahrbahn stehen.

An Einmündungen ist die Gehwegfläche ausgeschnitten, ihre Seitenwand blieb als dünne Platte
auf dem Asphalt. Wangen, an denen noch eine Gehwegfläche liegt, bleiben unberührt. Der Plan nennt je Dreieck
Nummer, Enden, Höhenunterschied und den Teil, der neben der Fahrbahn bestehen bleibt.
Prüfen aus dem Projektstamm; mit --ausgabe schreiben (Godot/strecke/gehwegwangen.json).
"""
import argparse
import json
from pathlib import Path

import numpy as np

import bordsteine


def wege(root, eintrag):
    with (root / 'sektoren' / (eintrag['id'] + '.msh')).open('rb') as f:
        for nr, m in enumerate(eintrag['abschnitte']):
            p = np.fromfile(f, '<f4', m['v'] * 3).reshape(-1, 3)
            idx = np.fromfile(f, '<i4', m['i']).reshape(-1, 3)
            if m.get('uv'):
                f.seek(m['v'] * 8, 1)
            if m['a'] in ('Gehweg', 'Sidewalk') and len(idx):
                yield nr, p[idx].astype(float)


def wangen(t):
    """Senkrechte Dreiecke: Nummer und Grundkante (zwei verschiedene Orte in der Ebene)."""
    n = np.cross(t[:, 1]-t[:, 0], t[:, 2]-t[:, 0])
    lang = np.linalg.norm(n, axis=1)
    nr = np.flatnonzero((lang > 1e-6) & (abs(n[:, 1]) < 0.02*lang))
    a = t[nr, 0].copy()
    weit = np.linalg.norm((t[nr]-a[:, None])[:, :, [0, 2]], axis=2)
    b = t[nr, weit.argmax(axis=1)].copy()
    return nr, a, b


def freie_teile(schnitt):
    """Abschnitte zwischen 0 und 1, die kein Intervall aus schnitt bedeckt."""
    frei, ende = [], 0.0
    for l, r in sorted(schnitt):
        if l > ende:
            frei.append((ende, l))
        ende = max(ende, r)
    if ende < 1:
        frei.append((ende, 1.0))
    return frei


def pruefe(root):
    daten = json.loads((root/'sektoren.json').read_text(encoding='utf8'))
    strassen = {tuple(e['index']): [p for art, p in bordsteine.netze(root, e) if art == 'strasse']
                for e in daten['sektoren']}
    plan, gesamt, betroffen, meter = {}, 0, 0, 0.0
    for e in daten['sektoren']:
        nahe = [p for dx in (-1, 0, 1) for dz in (-1, 0, 1)
                for p in strassen.get((e['index'][0]+dx, e['index'][1]+dz), ())]
        if not nahe:
            continue
        asphalt = np.concatenate(nahe).astype(float)
        for abschnitt, t in wege(root, e):
            nr, a, b = wangen(t)
            gesamt += len(nr)
            if not len(nr):
                continue
            # Nur Asphalt im Rechteck der Wangen, sonst dauert das Raster Minuten.
            lo, hi = np.minimum(a, b).min(axis=0)[[0, 2]]-1, np.maximum(a, b).max(axis=0)[[0, 2]]+1
            unten, oben = asphalt.min(axis=1)[:, [0, 2]], asphalt.max(axis=1)[:, [0, 2]]
            dicht = asphalt[((oben >= lo) & (unten <= hi)).all(axis=1)]
            if not len(dicht):
                continue
            # Als Bordstein ohne Breite schneiden: beide Prüfkanten liegen auf der Wange.
            stein = np.zeros((len(nr), 6, 3))
            stein[:, 0::2], stein[:, 1::2] = a[:, None], b[:, None]
            # Gehwegflächen, die von einer der beiden Seiten an die Wange stossen.
            n = np.cross(t[:, 1]-t[:, 0], t[:, 2]-t[:, 0])
            decke = t[abs(n[:, 1]) > 0.5*np.maximum(np.linalg.norm(n, axis=1), 1e-9)]
            quer = (b-a)[:, [2, 1, 0]]*[-1, 0, 1]
            quer *= 0.08/np.maximum(np.linalg.norm(quer, axis=1), 1e-9)[:, None]
            getragen = {}
            for seite in (-1, 1):
                rand = stein.copy()
                rand[:, 4:6] += seite*quer[:, None]
                if len(decke):
                    for i, schnitt in bordsteine.schnitte(rand, decke).items():
                        getragen.setdefault(i, []).extend(schnitt)
            # Höhenunterschied der Oberkante: aus beiden Dreiecken der Wand, sonst sind Ober- und
            # Unterkante im Gefälle verwechselbar.
            oben_an = {}
            for i in range(len(nr)):
                enden = (a[i, 0], a[i, 2]), (b[i, 0], b[i, 2])
                wand = oben_an.setdefault(frozenset(np.round(np.ravel(sorted(enden)), 2).tolist()), {})
                for q in t[nr[i]]:
                    naeher = min(enden, key=lambda o: (o[0]-q[0])**2+(o[1]-q[2])**2)
                    ort = tuple(np.round(naeher, 2).tolist())
                    wand[ort] = max(wand.get(ort, -1e9), q[1])
            zeilen = []
            for i, schnitt in bordsteine.schnitte(stein, dicht).items():
                laenge = float(np.linalg.norm((b[i]-a[i])[[0, 2]]))
                # Bestehen bleibt, was neben dem Asphalt steht oder eine Fläche trägt.
                bleibt = freie_teile(schnitt) + getragen.get(i, [])
                weg = freie_teile(bleibt)
                belegt = laenge*sum(r-l for l, r in weg)
                if belegt < 0.25:
                    continue
                l, r = max(freie_teile(weg), key=lambda f: f[1]-f[0], default=(0.0, 0.0))
                rest = [round(l, 5), round(r, 5)] if (r-l)*laenge > 0.3 else []
                wand = oben_an[frozenset(np.round(np.ravel(sorted(((a[i, 0], a[i, 2]), (b[i, 0], b[i, 2])))), 2).tolist())]
                steigt = wand[tuple(np.round(b[i, [0, 2]], 2).tolist())]-wand[tuple(np.round(a[i, [0, 2]], 2).tolist())]
                zeilen.append([int(nr[i]), *[round(float(x), 3) for x in (a[i, 0], a[i, 2], b[i, 0], b[i, 2])],
                               round(float(steigt), 3), *rest])
                meter += belegt/2
            if zeilen:
                plan.setdefault(e['id'], {})[str(abschnitt)] = sorted(zeilen)
                betroffen += len(zeilen)
    print('Wangendreiecke', gesamt, 'auf der Fahrbahn', betroffen, 'rund', round(meter), 'm, Sektoren', len(plan))
    return plan


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--ausgabe', type=Path)
    args = parser.parse_args()
    ergebnis = pruefe(Path('Godot/daten'))
    if args.ausgabe:
        bordsteine.speichern(ergebnis, args.ausgabe)
