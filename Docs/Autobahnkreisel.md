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

Dazu kommt der Durchgangsverkehr: 14 Wagen auf einem geschlossenen Kurs von 17,5 km, vom Kreisel über die B 17 an der Stadtkante und durch
die Unterführung bis Unterdießen und zurück (`b17_nordkurs.json`, `nordkurs()` in `Tools/baue_b17.py`). `b17_verkehr.gd` regelt ihn wie den
Kurs aus der Stadt. Südlich der Schongauer Straße teilen sich beide dieselbe Spur und halten Abstand zueinander. Der Zubringer aus der Stadt
wartet auf die Bundesstraße, die Einfahrt in den Kreisel auf den Ring, auch wenn dort die Figur fährt.

Auf dem Stadtabschnitt der B 17 sind 87 geparkte Wagen entfallen.

## B 17 an der Stadtkante

Zwischen (−2165, 1326) und (−1623, 2180) führte der Stadtexport die Bundesstraße als 6 m breite Wohnstraße mit Bordsteinen. Darüber liegt
jetzt ein eigener Zug, `B 17 Stadt`: 1.049 m lang, 8,5 m Asphalt, Rand- und Leitlinien, Bankett, Leitpfosten. Außerhalb des
Einschnitts liegt er 4 bis 30 cm über dem alten Belag und folgt dessen Querneigung. Die Verengungen auf 6 m an beiden Enden sind entfallen.

- `Tools/baue_b17stadt.py` schreibt `strecke/b17_stadt.json`. `b17.gd` hängt den Zug hinten an den Plan.
- `Tools/baue_bruecken.py --nur-b17` nimmt 688 Bordsteine und den alten Brückenklotz aus den vier Sektoren.
- `bundesstrasse.gd` meldet die Fahrbahn als harte Fläche an, sonst wächst Gras hindurch.

Reihenfolge beim Neurechnen: `baue_bahnflur.py` (ruft `baue_b17.py`), `baue_nordwest.py`, `baue_b17stadt.py`, `baue_b17.py` für die Kurse,
`baue_bruecken.py --nur-b17`.

### Einschnitt und Brücken der Erpftinger Straße

In echt liegt die B 17 hier tief zwischen Grasböschungen, darüber führen eine Straßenbrücke und daneben eine schmale Brücke für den
Radweg. Im Stadtexport ist das Gelände flach. `Tools/baue_b17einschnitt.py` senkt die Bundesstraße auf 732 m ab, an der tiefsten Stelle
7,6 m unter das Gelände, mit höchstens 4,5 % Steigung. Erpftinger Straße und Radweg behalten ihre Höhe.

- Das Gelände schneidet `brueckenplan.gd` beim Laden aus dem Sektor (`ausschnitt`) und setzt Sohle und Böschungen ein (`belag`). Bild und
  Kollision kommen aus denselben Dreiecken. Neben den schmalen Parallelwegen endet die Böschung vor dem Bordstein.
- Die Überbauten sind eigene Züge in `b17_stadt.json`, 35,8 und 36,3 m lang. Eine Brücke nennt jetzt auch die Breite ihrer Kappe und ein blaues
  Füllstabgeländer. Bit 1024 steht für eine Fahrbahn ohne Markierung.
- `fuesse` stellt alte Bäume und Wiesenbüschel auf die Böschung, `hangbaeume` und `hangbuesche` bepflanzen sie neu.
- `Brueckenplan.im_einschnitt()` hält Laternen, Beete und Straßenbäume von den Brücken fern.
- An zwei Sektorgrenzen klaffte ein Keil im Asphalt. `flicken()` schließt ihn.

| Prüfung (`nordverkehr.gd`) | Ergebnis |
| --- | --- |
| `--teil=fahrbahn`, volle Breite, rund 9.000 Strahlen | nichts ragt durch, nichts steht darauf |
| `--teil=fahrbahn "--zug=B 17" --bis=0.05` | ebenso, auch unter der Waldwegbrücke |
| `--teil=linie`, 17,5 km | keine Stufe über 6 cm, vorher drei |
| `--teil=bruecke` | lichte Höhe 4,71 m, Fugen höchstens 4 cm, Böschung geschlossen, oben und unten fährt niemand langsamer |

## Vereinfacht

- Die A 96 endet im Norden bei Z −220 an der Kartenkante. Das Stück bis zur Lechbrücke (rund 1 km) ist nur am Horizont gemalt und nicht befahrbar.
- Wegweiser, Sperrflächen und Pfeile fehlen noch, ebenso Verkehr auf der A 96.
- Bei (−2070, 1386) quert in echt ein Weg die B 17 auf einer zweiten Brücke. Im Spiel ist das Gelände dort flach, der Weg endet am Straßenrand.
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

`-s res://pruefung/nordverkehr.gd` prüft den Durchgangsverkehr: `--teil=linie --von=0.0 --bis=1.0` tastet beide Radspuren alle 25 cm ab,
`--teil=begegnung --ort=x,z` misst den Abstand zwischen den Kursen, `--teil=ring` die Vorfahrt im Kreisel. `stehende_autos.gd --nord` sucht
Wagen, die grundlos stehen.
