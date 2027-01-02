# Fuchstalbahn von Landsberg nach Unterdießen

## Abnahmekriterien für die Gleisachse

1. Durchgehender Verlauf von Nord nach Süd mit strikt wachsenden Z-Werten und maximal 3 m zwischen zwei Stützpunkten.
2. Die vier Haltepunkte liegen auf explizit markierten, aufsteigenden Achsindizes. An beiden Enden bleiben mindestens 28 m Gleis frei.
3. In Landsberg liegen die Wagen über mindestens 48 m auf dem parallelen Bahnhofsgleis mit mehr als 4 m Achsabstand zur RB 69.
4. Ab dem Zusammenlauf folgt die Achse dem bestehenden Stadtgleis bis Z = 2 178 m mit höchstens 5 cm seitlicher Abweichung an den 2-m-Stützen.
5. Die beiden OSM-Verbindungswege schließen bis zum Anfang der Fuchstalbahn bei Z = 2 686,62 m an. Abweichung an den Stützstellen höchstens 5 cm.
6. Der Halt Ellighofen liegt bei Streckenkilometer 5,3 mit maximal 2 m Abweichung zur im Spiel gemessenen Distanz.
7. Unterdießen hält am Bahnhof außerhalb des Dorfes auf Höhe des früheren Bahnhofsgebäudes und südlich des Bahnübergangs.
8. Die Steigung bleibt unter 45 ‰. Die Höhenangaben unterscheiden eingemessene Oberflächen und ersetzte Profilstützen.
9. Das erzeugte Höhenprofil hält die Strecke über der gesampelten Geländeoberfläche an den Achspunkten. Die Prüfung umfasst sämtliche verfügbaren südlichen Geländekacheln entlang der Achse.
10. Ein erneuter Lauf mit derselben Datengrundlage erzeugt eine bytegleiche Datei. Ursprung und Lizenz der Geodaten sind im Export nachvollziehbar.

## Abnahmekriterien für die spielbare Sonderfahrt

1. Zwei unabhängige Triebzüge mit je zwei Wagen. Die RB 69 bedient weiterhin Schule und Bahnhof mit rechts und links gegeneinander gedrehten Triebköpfen und östlichen Türen.
2. Der Sonderzug steht ohne minutenlange Wartezeit am Gleis 2 in Landsberg bereit. Beim Annähern an einen anderen Halt darf er nur außerhalb der Sichtweite neu bereitgestellt werden.
3. Alle vier Bahnsteige sind begehbar, mit abgesenkten Enden, Stationsschildern und freier Fläche für jede der vier westlichen Einstiegstüren.
4. Im Halt öffnen genau vier westliche Türen samt Kollision. Die vier östlichen bleiben geschlossen. Von dort aus ist kein Einstieg möglich.
5. Mit der normalen Einsteigetaste sitzt die Spielfigur am Fenster des richtigen Zugs. HUD und Zuganzeigen nennen das Fahrtziel.
6. Während der Fahrt bleibt die Figur beim erneuten Drücken im Wagen, sämtliche acht Türsperren sind geschlossen.
7. Ohne Positionssprung bewegt sich der Zug bis Ellighofen, hält dort und am Geratshof, fährt auf derselben Achse nach Unterdießen und fährt dann in umgekehrter Richtung zurück.
8. An allen vier Halten setzt das Aussteigen die aktive Figur auf den westlichen Bahnsteig. Erneutes Einsteigen führt zur nächsten Fahrt.
9. Fahrgäste wechseln an allen vier Stationen die Plätze. Eine erneute Bereitstellung lässt niemanden am früheren Ort in der Luft zurück.
10. Ein Aufruf der eigenständigen Spielprüfung belegt die Reise mit Ausgaben und optionalen Fotos ohne Änderung der vorhandenen RB-69-Prüfungen.
11. Neun Übergänge sind nach OpenStreetMap gesichert. Vor dem Zug schließen die Schranken, wartende Wagen halten davor, danach öffnen sie wieder.
12. Mit der Leertaste lässt sich die Fahrt bis kurz vor den nächsten Halt verkürzen. Nach dem Aufblenden liegt dort Boden und der Ausstieg klappt.

## Bedienung und Strecke

Am Landsberger Bahnhof fährt die Fuchstalbahn am westlichen Gleis 2. Der Zug trägt grüne Streifen und ockerfarbene Türen. Nahe einer offenen Tür mit F oder der üblichen Einsteigetaste einsteigen. Im Wagen verrät die Innenanzeige den nächsten Halt. Ein erneuter Tastendruck bei offener Tür setzt die Figur auf den Bahnsteig. Diese Sonderfahrt ist ein Spielangebot ohne Bezug zu einem heutigen Fahrplan.

Die Linie wartet nach dem Fahrgastwechsel, bis die Spielfigur einsteigt. Wer sich zuerst einem anderen der vier Halte nähert, findet den unbesetzten Sonderzug dort vor. Die Bereitstellung wechselt nur bei stehendem Zug, wenn der Spieler höchstens 520 m vom Zielhalt entfernt und die Kamera mindestens 650 m vom bisherigen Triebkopf entfernt ist. Ohne Tastendruck werden während der Reise keine Positionen übersprungen.

Unterwegs verkürzt die Leertaste die Fahrt. Das Bild blendet ab, der Zug steht danach 230 m vor dem nächsten Halt und fährt normal ein. Kurz vor einem Halt ist das nicht möglich.

Der Haltepunkt Geratshof liegt am Segelflugplatz. Ein Fußweg führt vom Bahnsteig zum Platz (`Tools/baue_haltweg.py`). An dieser Stelle gab es keinen echten Halt, er ist für das Spiel ergänzt.

Die Schranken und Andreaskreuze baut `bahnuebergang.gd`. Die Art der Sicherung folgt den OSM-Angaben. Vor Übergängen ohne Schranke pfeift der Zug. An den südlichen Übergängen fehlt teils noch der gezeichnete Weg quer über das Gleis.

Die Karte zeigt folgende Achspunkte in Spielmetern. Die Spalte km übernimmt historische Kilometerangaben, die Spielelänge misst den räumlichen Weg ab dem Halt auf Gleis 2.

| Halt | Index | X | Y Schienenkopf | Z | km | Spielelänge |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Landsberg (Lech) | 16 | −429,475 | 8,087 | 219,080 | 0 | 0 m |
| Ellighofen | 2563 | −1448,256 | 39,468 | 5278,656 | 5,3 | 5300,681 m |
| Geratshof | 3106 | −1896 | 56 | 6346 | – | 6487,9 m |
| Unterdießen | 3787 | −2234,688 | 58,110 | 7690,390 | 7,86 | 7922,500 m |

Der südliche Halt wurde auf Höhe des [ehemaligen Halts Unterdießen](https://www.openstreetmap.org/node/495080606) gesetzt. Er liegt 78,07 m südlich des [Bahnübergangs](https://www.openstreetmap.org/node/473655699) an der Bahnhofstraße. Die Differenz von 62,5 m zwischen der historischen Kilometrierung und dem im Spiel zurückgelegten Weg bleibt sichtbar. Der Haltepunkt Ellighofen ist auf der Achse nach [Kilometer 5,3](https://vergessenebahnen.de/Ex982_1.htm) angenähert. Der [Streckenartikel](https://de.wikipedia.org/wiki/Bahnstrecke_Landsberg_am_Lech%E2%80%93Schongau) führt Unterdießen bei km 7,86. Das [Dokumentationszentrum für Europäische Eisenbahnforschung](https://www.dokumentationszentrum-eisenbahnforschung.org/fuchstalbahn) nennt die gerundeten Kilometer und den Rückbau der Bahnsteige. Die heute im Spiel benutzbaren Bahnsteige mit Rampen, Mobiliar und Überdachung sind ein eigener Entwurf.

## Quellen, Modellgrenzen und Erzeugung

Die kartierten Streckendaten stammen von [© OpenStreetMap-Mitwirkenden](https://www.openstreetmap.org/copyright). Für den bereitgestellten Ausschnitt und die daraus abgeleiteten Streckendaten gilt die [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Die Wege [153521831](https://www.openstreetmap.org/way/153521831), [1595660459](https://www.openstreetmap.org/way/1595660459) und [40636113](https://www.openstreetmap.org/way/40636113) verbinden die bestehende Stadtachse mit dem Bahnhof Unterdießen. Der südliche Auszug ist auf Version 76 von Weg 40636113 festgelegt. Die lokale Koordinatenumrechnung und die verwendeten Stützstellen sind in [fuchstalgleis.py](../Tools/fuchstalgleis.py) enthalten.

In der Stadt liefert das konvertierte Netz der Materialgruppe Rail die Höhe. Die westliche Gleisachse im Bahnhof folgt Querschnitten der dortigen Oberfläche. Im Süden gilt das [Höhenraster der Süderweiterung](../Godot/strecke/fuchstal/Quellen.md) mit Terrain Tiles von Mapzen, auf Grundlage der Copernicus- und EU-DEM-Daten. Beide Oberflächen werden in Gleismitte und auf beiden Seiten mit 1,36 m Abstand abgetastet. Über den größten Messwert wird ein mit begrenzter Steigung ausgerundetes Profil gelegt.

Zwischen Z = 2178 und etwa 4503 liegen die Schienen östlich des südlichen Rasters. Dort und bis X = −495 liefert [baue_bahnflur.py](../Tools/baue_bahnflur.py) das Gelände aus denselben Terrain Tiles, an der Stadt- und Flurkante auf die vorhandenen Randpunkte gezogen. Das Gleis folgt dem über etwa 90 m gemittelten Verlauf, flache Dämme und Einschnitte gleichen den Rest aus. Es liegen keine gemessenen Schienenhöhen vor. Wege, Wald, Wasser und Häuser stammen aus OpenStreetMap, die Aufteilung der Felder und die Haushöhen sind erfunden.

Reihenfolge nach neuen Höhendaten, weil Gleis und Gelände voneinander abhängen:

1. `python Tools/baue_bahnflur.py ORDNER_MIT_TERRARIUM_KACHELN` (Zoomstufe 14, Dateinamen `x_y.png`)
2. `python Tools/fuchstalgleis.py`
3. `python Tools/baue_bahnflur.py`

Ohne neue Höhendaten genügt Schritt 3. Nach `erzeuge_flurkarte.py` ist er ebenfalls nötig, weil er die Wege an den südlichen Übergängen in die Feldkarte einträgt.

Der [Bahndamm](Bahndamm.md) schließt zwischen Gelände und Fahrkurve an. Die geglättete Linie liegt bei Z = 962 und Z = 5772 lokal bis rund 5,5 m über dem abgetasteten Boden. Die Ausführung an diesen Stellen erfordert eine gesonderte Sichtprüfung.

Zum Erzeugen mit konvertierter Stadt und NumPy genügt `python Tools/fuchstalgleis.py`. Mit `python Tools/fuchstalgleis.py --pruefen` erfolgt die Prüfung gegen den Export, ohne die Datei zu verändern.

## Messergebnisse der Achse

- 3803 Punkte, von Nord nach Süd, 7983,79 m Gesamtlänge. Größter räumlicher Abstand 2,620 m, kleinster Z-Schritt 1,63 m.
- An den Enden verbleiben 31,17 m und 30,09 m. Gegenüber der verlängerten Tangente der RB 69 beträgt der Achsabstand über 50 m mindestens 4,373 m.
- Sämtliche 955 X-Werte der Stadtachse und alle verwendeten OSM-Stützpunkte bis zum südlichen Bahnübergang sind innerhalb der Datenpräzision erhalten. Abweichung im Zahlenvergleich jeweils 0 m.
- Alle 999 nördlichen Messpositionen und alle 1625 Positionen südlich von Z = 4510 besitzen Geländewerte. Maximal 38,05 ‰ Steigung und mindestens 0,184 m Abstand vom höchsten Abtastwert.
- Zwei Erzeugungsläufe und eine zusätzliche Prüfung ergaben identische Bytes. Stand vor dem Halt Geratshof: SHA-256 `9DA8E450DA3BDA5422A3D07ACBF99FEB09529C812F885CA37B42BED406AEEDF6`.

## Spielprüfung

Windows-Aufruf aus dem Projektordner mit dem Pfad zur Godot-Datei in `$env:GODOT` und vorhandenem temporären Verzeichnis.

```powershell
python Tools/teste_godot_verdeckt.py $env:GODOT --path Godot --script res://pruefung/fuchstalbahn.gd -- --spielbeginn=frei "--bild=$env:TEMP\Bahn_"
```

Das Testprogramm verwendet das Testkonto und freien Spielstart. Die Taste F wird über reale Eingabeereignisse eingespeist. Ausschließlich der Zug erhält zwischen den Prüfpunkten zusätzliche Simulationsschritte von 100 ms. Der Test setzt den Spieler am Anfang auf den Bahnsteig. Danach gibt es auf der vollständigen Hin- und Rückfahrt keine Positionsvorgaben. Der optional angegebene Bildpräfix erzeugt die Motive Landsberg, Fahrt, Fensterplatz, Ellighofen und Unterdiessen.

- Erster Lauf in Godot 4.7.2 mit Vulkan. `FUCHSTAL_ENDE proben=40 fehler=0`.
- Zwei Linien mit je zwei Triebköpfen. Die Halte liegen auf der gebackenen Kurve bei 31,168 / 5331,842 / 7953,648 m. Vier westliche Ausstiege von vier erreichbar, vier östliche Türen verriegelt. Beide Fahrgastgruppen haben an jedem der fünf geprüften Aufenthalte gewechselt.
- Vier Einstiege per F, vier gesperrte Ausstiege während der Fahrt, vier Ausstiege mit Bodenkontakt und sofortiger Fußsteuerung. Die Rundfahrt führte über Ellighofen und Unterdießen nach Landsberg zurück. Höchsttempo 15 m/s, kein Wegsprung größer 1,52 m pro 100 ms.
- Sichtkontrolle des ersten Laufs ergab eine Überdeckung durch die bisherige Horizontfläche am Fensterplatz und eine im Dach platzierte externe Prüfkamera in Unterdießen. Der zweite Stand nimmt die Horizontfläche im neuen Geländestreifen nur innerhalb von 910 m um die Kamera zurück und zeigt den Bahnhof von Osten.
- Der Abgleich mit den südlichen Kacheln fand unter 45 289 Baumorten und 161 445 Gebäudevertices keinen X-Abstand unter 5 m zum Gleis bei gleichem Z. In den separat berechneten Flurgehölzen saßen dagegen 15 Instanzen zu nahe an der Strecke und eine an der Bahnsteigkante. Diese werden im zweiten Stand vor dem Laden in den Grafikspeicher ausgefiltert.
- Im zweiten automatisierten Lauf meldete Godot 4.7.2 `FUCHSTAL_ENDE proben=42 fehler=0`. Nach dem vollständigen Umlauf wurde die Anreise aus dem Süden separat geprüft. Der Zug stand am Halt Unterdießen bereit und die Figur erreichte den Einstieg bei (−2237,209 / 58,606 / 7694,815). Von 19 647 Instanzen der Flurgehölze blieben 19 631, im geprüften Korridor kein Konflikt. Die Sichtprüfung der Bilder Fahrt und Fensterplatz zeigt nun den Zug zwischen den Feldern und den Himmel über dem Fenster. Die Außensicht in Unterdießen zeigt den Triebwagen am Empfangsgebäude.

- Nach dem Zusammenführen mit Geratshof, Schranken und Vorspulen (31.12.2026): `FUCHSTAL_ENDE proben=63 fehler=0`. Sechs Ein- und Ausstiege über alle vier Halte, alle neun Übergänge bei jeder Durchfahrt gesichert und danach wieder offen. Bilder aller Übergänge legt `pruefung/segelflug.gd --nur=uebergang --bild=ORDNER/` ab.

- Echtes Gelände (31.12.2026): `pruefung/bahnflur.gd` prüft die Nähte zu Stadt und Fuchstal (unter 2 mm), Kollision gegen Höhenabfrage, Schotter über dem Boden und alle vier Wegrampen ohne Lücke oder Stufe über 9 cm. Mit `--bild=ORDNER/` entstehen Bilder, mit `--tempo` eine Bildratenmessung.

### Grenzen der Prüfung

Die Fahrt im Zeitraffer misst keine reguläre Bildrate und untersucht keine lückenlose Sicht aus jedem Fenster. Die Vegetation am Halt Ellighofen ist vergleichsweise karg. Im ersten Lauf standen dort die Bahnsteige ohne gestalteten Vorplatz auf einer weitgehend leeren Wiese. Im Bild Fahrt ist am linken Horizont noch eine helle Kante erkennbar. Vom Osten blickt man in Unterdießen über ein großes Dach, das einen Teil des abgestellten Zuges verdeckt. Die Sitzhaltung einzelner Fahrgäste, sämtliche Zugänge aus der Umgebung und Fahrten unter allen Wetterbedingungen sind noch nicht abschließend geprüft. Die vorliegenden Messungen sind automatisierte Prüfungen mit nachträglicher Sichtkontrolle der Bilder. Eine manuelle Echtzeitfahrt über die Gesamtstrecke fand dabei nicht statt.
