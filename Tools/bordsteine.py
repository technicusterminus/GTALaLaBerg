"""Prüft alle importierten Bordsteine gegen die fertigen Straßenflächen.

Läuft beim Sektorimport oder separat aus dem Projektstamm. Ohne --ausgabe nur
prüfen. Die Schnittliste funktioniert für Rohsektoren und gebackene Szenen.
"""
import argparse
import json
from collections import defaultdict
from pathlib import Path

import numpy as np


def netze(root, eintrag):
    with (root / 'sektoren' / (eintrag['id'] + '.msh')).open('rb') as f:
        for m in eintrag['abschnitte']:
            p = np.fromfile(f, '<f4', m['v'] * 3).reshape(-1, 3)
            idx = np.fromfile(f, '<i4', m['i']).reshape(-1, 3)
            if m.get('uv'):
                f.seek(m['v'] * 8, 1)
            if m['a'] == 'Road':
                yield 'strasse', p[idx]
            if m['n'] == 'Bordstein_0':
                assert len(p) % 6 == 0 and len(idx) * 3 == len(p) * 2
                yield 'stein', p.reshape(-1, 6, 3)


def zellen(p):
    lo = np.floor(p.min(axis=1)[:, [0, 2]] / 6).astype(int)
    hi = np.floor(p.max(axis=1)[:, [0, 2]] / 6).astype(int)
    for i, ((x, z), (u, v)) in enumerate(zip(lo, hi)):
        for a in range(x, u+1):
            for b in range(z, v+1):
                yield (a, b), i


def schnitte(steine, strassen):
    # Alle überlappenden Paare über ein Ortsraster bestimmen.
    felder = defaultdict(list)
    for k, i in zellen(strassen):
        felder[k].append(i)
    paare = {(i, j) for k, i in zellen(steine) for j in felder.get(k, ())}
    if not paare:
        return {}
    ids, dreiecke = np.array(sorted(paare)).T
    a, b, c = strassen[dreiecke].transpose(1, 0, 2)
    e, f = b-a, c-a
    det = e[:, 0]*f[:, 2] - e[:, 2]*f[:, 0]
    gueltig = abs(det) > 1e-7
    det[~gueltig] = 1
    intervalle = defaultdict(list)
    # Der Bordstein besteht aus einer Stirn- und einer Deckfläche.
    # Beide Längskanten knapp innerhalb des Steins gegen Dreiecke schneiden.
    for versatz in (0.18, 0.95):
        punkte = steine[ids, :2] + versatz*(steine[ids, 4:6]-steine[ids, 2:4])
        d = punkte - a[:, None]
        u = (d[:, :, 0]*f[:, 2:3]-d[:, :, 2]*f[:, 0:1])/det[:, None]
        v = (d[:, :, 2]*e[:, 0:1]-d[:, :, 0]*e[:, 2:3])/det[:, None]
        h = d[:, :, 1]-u*e[:, 1:2]-v*f[:, 1:2]
        # Baryzentrische Halbräume plus Höhenband: Brücken und
        # Unterführungen in anderer Höhenlage bleiben unabhängig.
        lo, hi = np.zeros(len(ids)), np.ones(len(ids))
        for werte in (u, v, 1-u-v, 0.30+h, 0.30-h):
            start, ende = werte.T
            delta = ende-start
            t = -start/np.where(abs(delta)>1e-10, delta, 1)
            lo = np.where(delta>1e-10, np.maximum(lo, t), lo)
            hi = np.where(delta< -1e-10, np.minimum(hi, t), hi)
            hi[(start<0) & (ende<0)] = -1
        for j in np.flatnonzero(gueltig & (hi>lo)):
            intervalle[int(ids[j])].append((float(lo[j]), float(hi[j])))
    return intervalle


def pruefe(root):
    plan = {}
    daten = json.loads((root/'sektoren.json').read_text(encoding='utf8'))
    gesamt = geaendert = gekuerzt = 0
    # Eine Strasse endet oft genau an der Sektorgrenze und laeuft im Nachbarsektor weiter.
    # Ohne dessen Flaechen blieb ihr Endstein quer ueber der Fahrbahn liegen.
    alle = {tuple(e['index']): list(netze(root, e)) for e in daten['sektoren']}
    for e in daten['sektoren']:
        netz = alle[tuple(e['index'])]
        bord = [p for art, p in netz if art == 'stein']
        if not bord:
            continue
        steine, = bord
        lo, hi = steine.min(axis=(0, 1)) - 1, steine.max(axis=(0, 1)) + 1
        umfeld = []
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                for art, p in alle.get((e['index'][0]+dx, e['index'][1]+dz), ()):
                    if art == 'strasse':
                        a, b = p.min(axis=1), p.max(axis=1)
                        umfeld.append(p[((b >= lo) & (a <= hi))[:, [0, 2]].all(axis=1)])
        strassen = np.concatenate(umfeld)
        gesamt += len(steine)
        korrektur = []
        for i, schnitt in schnitte(steine.astype(float), strassen.astype(float)).items():
            a, b = steine[i, :2]
            laenge = float(np.linalg.norm((b-a)[[0, 2]]))
            frei = []
            ende = 0.0
            for l, r in sorted(schnitt):
                if l > ende:
                    frei.append((ende, l))
                ende = max(ende, r)
            if ende < 1:
                frei.append((ende, 1.0))
            # Anschlussfugen an normalen Kurven behalten, keine Stummel erzeugen.
            if laenge*(1-sum(r-l for l, r in frei)) < 0.18:
                continue
            # Kurze isolierte Reste zwischen zwei Asphaltflächen sind keine Inseln.
            rest = [round(t, 6) for l, r in frei
                    if (r-l)*laenge >= (0.42 if l == 0 or r == 1 else 1.6)
                    for t in (l, r)]
            korrektur.append([i, *[round(float(x), 3) for x in (*a, *b)], *rest])
            gekuerzt += bool(rest)
        if korrektur:
            plan[e['id']] = sorted(korrektur)
            geaendert += len(korrektur)
    print('Sektoren', len(daten['sektoren']), 'Bordsteine', gesamt, 'geändert', geaendert,
          'gekürzt', gekuerzt, 'betroffene Sektoren', len(plan))
    return plan


def speichern(plan, pfad):
    pfad.parent.mkdir(parents=True, exist_ok=True)
    pfad.write_text(json.dumps(plan, separators=(',', ':')).replace('],[', '],\n[')+'\n', encoding='utf8')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--ausgabe', type=Path)
    args = parser.parse_args()
    plan = pruefe(Path('Godot/daten'))
    if args.ausgabe:
        speichern(plan, args.ausgabe)
