# Autobahnkreisel, St 2054 und A 96

Nordwestlich der Stadt (X −3355 bis −2165, Z −220 bis 1780) liegt jetzt echtes Gelände mit der Anschlussstelle Landsberg West. Die Breslauer
Straße führt als St 2054 hinaus zum großen Kreisel, von dort geht es auf die A 96, die B 17 nach Augsburg, die LL 9 und die B 17 nach Süden.
Damit ist die Runde Stadt – Kreisel – B 17 – Unterführung – Unterdießen ohne Unterbrechung befahrbar.

## Aufbau

| Teil | Datei |
|---|---|
| Quellen: Straßen und Flächen (OpenStreetMap), Höhen (Terrarium-Kacheln) | `Tools/nordwest_quellen/` |
| Erzeuger: 19 Straßenzüge, Dämme, Einschnitte, Brücken, Felder, Wald, 12 Häuser | `Tools/baue_nordwest.py` → `Godot/strecke/nordwest/` |
| Gelände am Horizont mit echten Höhen im Westen | `Tools/baue_randgelaende.py` → `strecke/randgelaende.bin`, `randkarte.bin` |
| Fahrbahn und Markierung | `Godot/scripts/bundesstrasse.gd` |
| Brücken, Geländer, Schutzplanken | `Godot/scripts/brueckenbau.gd` |
| Kacheln, Fernbild, Außenkante | `fuchstal.gd`, `flurferne.gd`, `kartenkante.gd`, `landschaftssaum.gd` |
| Fahrlinien über mehrere Züge | `b17.gd`, `kette()` |
| Prüfung | `Godot/pruefung/kreisel.gd` |

Die Züge hängen in `B17.plan()` hinter denen der B 17, `B17.sued()` nennt die Grenze. Bits in `m`: 8 Einbahn, 16 zweispurige Einbahn,
32 Autobahn mit Standstreifen, 64 Feldweg. `ohnekappe` nennt Brückenseiten, an denen gleich die nächste Fahrbahn liegt.

## Verkehr

Die Randfahrt „West“ wendete früher auf der Straße an der Kartenkante. Jetzt fährt sie mit 19 m/s hinaus, einmal um den Ring und zurück.

## Vereinfacht

- Die A 96 endet im Norden bei Z −220 an der Kartenkante. Das Stück bis zur Lechbrücke (rund 1 km) ist nur am Horizont gemalt und nicht befahrbar.
- Wegweiser, Sperrflächen und Pfeile fehlen noch, ebenso Verkehr auf der A 96 und durch die Unterführung.
- Karte und Navi zeigen die neuen Straßen noch nicht.
- Die Umbauten, die 2023 am Kreisel liefen, sind nicht berücksichtigt. Der Verlauf folgt OpenStreetMap.

## Bildrate

Westlicher Stadtrand (−1527, 104), alter Stand `3814335b` gegen neuen `326ea75f`, acht Läufe im Wechsel mit Lastprotokoll. Median je Lauf:

| | ungestörte Läufe | GPU |
|---|---|---|
| alt | 50, 49, 51, 51 B/s | 15 bis 16 ms |
| neu | 51, 51, 49 B/s | 16 ms |

Ein vierter neuer Lauf fiel auf 27 B/s, während ein fremdes Godot mitlief. Er zählt nicht. Frühere Messungen mit nur 14 bis 26 B/s im
neuen Stand hatten kein Lastprotokoll und lassen sich nicht zuordnen. Gefunden wurde dabei eine Dateisuche nach fehlenden Flurkacheln in
`fuchstal.gd` (1,4 ms je Durchlauf), die jetzt einmal je Kachel läuft. Am Kreisel selbst und an der Unterführung ist die Bildrate nicht gemessen.

## Prüfen

`-s res://pruefung/kreisel.gd -- --testkonto --kein-mausfang --spielbeginn=frei` mit `--teil=netz [--zuege=von,bis]`, `--teil=naht`,
`--teil=randfahrt` oder `--teil=fahrt --weg=0` bis `6`. Die Teile laufen ohne Grafikausgabe und lassen sich nebeneinander starten.
