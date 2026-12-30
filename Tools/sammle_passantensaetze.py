#!/usr/bin/env python3
"""Sammelt alle Saetze, die Passanten sagen koennen, aus den Godot-Skripten: die String-Literale
in den Konstanten fuer Dialoge und Sprueche, dazu die direkt im Code stehenden Saetze in
begegne(x, "...") und sage("..."). Ergebnis: Tools/passanten_saetze.json fuer
Tools/erzeuge_passantensprache.py."""
import json
import re
from pathlib import Path

WURZEL = Path(__file__).resolve().parent.parent
NAMEN = re.compile(r"^const ([A-Z_]*(?:GESPRAECH|SPRUECH|DIALOG|THEMEN|SZENEN|PLAUSCH|ANTWORT|SAETZE|RUFE)[A-Z_]*)\s*:?=", re.M)
LITERAL = re.compile(r'"((?:[^"\\]|\\.)*)"')
CODE = re.compile(r'(?:begegne\([^,()]+,\s*|\.sage\(|^\s*sage\()"((?:[^"\\]|\\.)+)"', re.M)
# Sprechchoere der Buergerinitiative rufen Figuren ohne Passantenstimme.
AUSGENOMMEN = {"protestchor"}


def ist_satz(s: str) -> bool:
    return 2 <= len(s) <= 140 and not s.startswith(("#", "res://")) and not s.isupper() \
        and (" " in s or s[-1] in "!?.…")


def main() -> None:
    gefunden = {}
    for datei in sorted((WURZEL / "Godot" / "scripts").glob("*.gd")):
        if datei.stem in AUSGENOMMEN:
            continue
        text = datei.read_text(encoding="utf-8")
        for m in NAMEN.finditer(text):
            # Der Block reicht bis zur naechsten Zeile, die wieder in Spalte 0 beginnt.
            ende = re.compile(r"^\S", re.M).search(text, m.end() + 1)
            block = text[m.end(): ende.start() if ende else len(text)]
            for s in LITERAL.findall(block):
                if ist_satz(s):
                    gefunden.setdefault(s, "%s.%s" % (datei.stem, m.group(1)))
        for s in CODE.findall(text):
            if ist_satz(s):
                gefunden.setdefault(s, datei.stem + ".code")
    aus = [{"text": s, "quelle": q} for s, q in gefunden.items()]
    (WURZEL / "Tools" / "passanten_saetze.json").write_text(
        json.dumps(aus, ensure_ascii=False, indent=1), encoding="utf-8")
    print("SAETZE", len(aus))


if __name__ == "__main__":
    main()
