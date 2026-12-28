# Bodenanschlüsse in LaLaBerg

## Ausgangslage am 28.12.2026

Die Karte im Datenverzeichnis enthält 90 Sektoren mit Dreiecksnetzen und separaten Kollisionsflächen. `Stadt._lese` verarbeitet auch fertig gebackene Pakete und Sonderbauten. Eine Messung auf dem Ausgangsnetz ist deshalb ein Suchlauf. Die tatsächlich geladene Szene entscheidet über Korrekturen. `Verkehr._stelle_geparkte` setzt Wagen anhand von Zentimeterkoordinaten, filtert Parkreihen und versetzt einzelne Werkstattplätze. `_parker_erden` passt sie nach dem Laden an. `Verkehrsauto._taste_boden` gleicht kurze Bodenunebenheiten über den Federweg aus. Vorbild ist ein durchgängiger Bodenkontakt auch an Rampen und Brückenköpfen.

## Abnahme vor Umsetzung

1. Alle vorhandenen Sektoren einlesen. Bytezahl, Indexgrenzen und Koordinaten prüfen. Fehlende Daten dürfen keinen grünen Befund ergeben.
2. Untere Wandkanten mehrerer Häuser gegen passende sichtbare Bodenflächen prüfen. Den Abstand mit Vorzeichen in Metern dokumentieren.
3. Dauerhafte Kennungen aus Sektor und Geometrie, Stellplatz oder Route ableiten. Fundstellen mit Weltkoordinaten und möglicher Ursache ausgeben.
4. Überlagerte Fahrbahn- und Geländeebenen erkennen. Fehlende, unklare oder steile Treffer separat ausweisen. Keine automatische Absenkung.
5. Parkdaten und KI-Routen auf der Karte getrennt prüfen. Fahrbahn auf Brücken hat Vorrang vor Ufer und Wasser.
6. Im Spiel echte Radpositionen der Nahmodelle und statische Kollisionen prüfen. Bereitstellung der Parkhülle von der späteren Höhenausrichtung unterscheiden.
7. Bewegte Fahrzeuge im Spiel über mehrere Physikschritte prüfen. Einzelne Federbewegungen getrennt von wiederkehrenden Abweichungen behandeln.
8. Stichproben auf mehreren Kartenabschnitten einschließlich Brücke und Gefälle. Pro Ort Sektorladen, Messumstände und Zahl brauchbarer Proben nachweisen.
9. Sollwerte mit synthetischen Kontrollen für ebene, geneigte und übereinanderliegende Flächen sowie fehlenden Boden prüfen.
10. Verdeckter Test mit Testkonto und freier Maus, ohne Änderungen am normalen Spielbetrieb. Bilder und Messdaten zum Nachvollziehen. Bestätigte Fälle erst nach Prüfung der Ursache verändern.

## Messung und Wiederholung

Im Projektstamm mit Python und NumPy ausführen. Die Fundliste liegt anschließend im gewählten Ausgabeverzeichnis. Die Kartendaten bleiben unverändert.

```powershell
python Tools/pruefe_bodenkontakt.py --bericht "$env:TEMP/LaLaBerg-Bodenkontakt-28.json"
python Tools/teste_godot_verdeckt.py $env:GODOT --audio-driver Dummy --path Godot --fixed-fps 30 --script res://pruefung/bodenkontakt.gd -- --spielbeginn=frei "--bild=$env:TEMP/LaLaBerg-"
```

Die Kennung einer Wand nennt Sektor, Abschnitt, Sockelband und Probe (0/1/2 bei 10/50/90 %). Die Kennungen der Parkplätze und KI-Wege sind die nullbasierten Einträge in `verkehr.json`. Bei der Fahrt folgt darauf der Wegpunkt, im Spiel die Radnummer. Hinzugekommene Liefertouren stehen hinter den regulären Routen. Positionen verwenden Godots x, y, z in Metern mit y als Höhe. Höhenunterschiede sind positiv, wenn die Probe über dem Belag liegt. Der Suchlauf verwendet 20 cm an Sockeln und 25 cm bei Verkehrsdaten vor Anpassung. Der Spieltest meldet Radabstände über 15 cm und unterscheidet drei aufeinanderfolgende Messungen von einem einzelnen Ausschlag. Der Rückgabewert prüft die Messbarkeit. Ein erfolgreicher Suchlauf ist keine Freigabe sämtlicher Fundstellen.

## Automatisierte Ergebnisse vom 28.12.2026

Der Python-Lauf mit NumPy 2.5.5 endete mit Exit 0. Die synthetische Kontrolle umfasste Rastergrenze, 25 % Gefälle, zwei Ebenen und einen Punkt außerhalb des Dreiecks. Über 90 Sektoren wurden 1.007.305 Belagsdreiecke und 149.591 Punkte geprüft. Bei allen Auffälligkeiten wurden die Höhen der Ausgangskollision separat bestimmt.

| Probe | Zahl | Befund im Ausgangsnetz |
|---|---:|---|
| LoD2-Sockel | 128.292 | 110.261 unauffällig, 268 über dem Belag, 25 nahe Zusatzsockeln, 40 mehrdeutig, 20 zu steil, 17.678 ohne gemessenen Belag |
| Parkmarkierungen | 1.316 | 1.259 unauffällig, 42 erhöht, 15 ohne Belag |
| Wegpunkte auf 70 Routen | 19.983 | 19.873 unauffällig, 11 über dem Straßenbelag, 36 über anderen Flächen, 46 ohne Belag, 17 mehrdeutig |

| Kennung | x / y / z in m | Befund und Prüfgrund |
|---|---|---|
| Park/1084 | −429,48 / 22,12 / 1008,04 | 4,582 m über der Ausgangskollision. Bodenausrichtung im Spiel abwarten. |
| Park/1085 | −432,50 / 22,24 / 1014,95 | 4,417 m über der Straße. Nach der Radprüfung erneut messen. |
| Park/1086 | −444,90 / 22,35 / 1042,42 | 2,354 m über der Straße am Gefälle. |
| Wand/S_N1_N1/101/0/1 | −432,889 / 10,380 / −381,445 | Sockel 0,446 m über dem Grund. Zusatzgeometrie prüfen. |
| Wand/S_N2_P1/198/0/1 | −721,868 / 18,99 / 626,843 | 4,669 m zum Rohboden. Schon vorhandene Ergänzung in `hangsockel.gd` beachten. |
| Wand/S_P0_N1/114/113/0 | 139,673 / 47,780 / −389,041 | 21,603 m über dem Straßenbelag. Erhöhte Bauwerke und separate Tragwerke prüfen. |
| Route/13/409 | −571,51 / 16,60 / −834,90 | Untere und obere Kollision bei 11,881 und 17,513 m. Eine Absenkung auf den Grund wäre unzulässig. |

Die Karolinenbrücke dient als Kontrollort mit einer gemessenen Ausgangskollision von 6,710 m. Der Kontrolllauf prüft das geladene Deck separat. Er schreibt Bilder je Ort und `Bodenkontakt.json` unter dem Bildpräfix. Messungen am Sockel betreffen die Netzunterkante. Die sichtbare Wirkung von Erweiterungen wie Stützmauern erfordert zusätzlich die Bildkontrolle.

## Fahrprobe in Godot 4.7.2

Die verdeckten Testläufe `boden1` und `boden2` endeten jeweils mit null
Prüffehlern. Prüfung bedeutet hier, dass die Messungen in der geladenen Welt
möglich waren. Die inhaltlichen Fundstellen bleiben separat zu beurteilen.

| Messung | boden1 | boden2 |
| --- | ---: | ---: |
| Messzeilen | 291 | 355 |
| Kontrollorte mit geladenem Sektor | 7 | 7 |
| Parkradmessungen Klinikum / Nordhang | 112 / 108 | 112 / 108 |
| Parkradmessungen über 15 cm absolut | 2 | 0 |
| Messungen an fahrenden Rädern | 64 | 128 |
| Fahrende Radmessungen über 15 cm absolut | 0 | 27 |
| Gefälleproben | 150 | 134 |
| Brückendeck Karolinenbrücke | 6,710 m | 6,710 m |

Die bewegten Wagen werden ohne Versetzen zum jeweiligen Messzeitpunkt
erfasst. Im ersten Lauf fuhren die Linien 63 und 26 durch das Messfeld.
Im zweiten Lauf wurden die drei neuen Anfahrten 31, 9 und 58 am Klinikum
sowie die 26 über dem Bahneinschnitt erfasst. Die zeitlichen Stichproben
messen unterschiedliche Streckenabschnitte. Sie sind kein direkter
Vorher-Nachher-Vergleich für fahrende Autos.

Die als schwebend verdächtigten Parker 1084 bis 1086 standen nach der
vorhandenen Bodenanpassung bereits auf maximal 1,29 cm Abstand. Am Zweirad
Park/1035 war der hintere Aufstandspunkt bei der Neigung über die
Bordsteinkante geraten. Zwei Messungen ergaben 17,84 cm. Eine um 2°
geänderte Gier bei gleicher Position lässt vorne 1,21 und hinten 0,36 cm
Spiel. Die überprüften Parkräder lagen danach zwischen −4,48 und +6,08 cm.
Die Einzelheiten stehen in [Startverkehr](Startverkehr.md).

## Sichtprüfung und offene Fundstellen

- Am Bahneinschnitt der Augsburger Straße zeigt `boden2BodenNordfahrt.png`
  Linie 26 bis zur Windschutzscheibe im Überbau. 27 Radproben überschreiten
  15 cm, 19 davon mindestens im dritten Bild einer Messfolge. Die 4,46 m
  größte Differenz beschreiben den Abstand zum Gleisbett, weil der
  Messstrahl erst 55 cm über dem Rad und damit bereits unter dem Deck
  beginnt. Am Kontrollpunkt beträgt die Fahrweghöhe 16,60 m, die obere
  Kollision 17,513 m. Der Datensatz S_N2_N2 enthält dort statt des
  erwarteten Brückenprofils den Abschnitt 19 LoD2_Flachdach. Die Linien
  13, 26 und 62 queren ihn. Eine Absenkung der Autos würde das Problem
  vergrößern. Belag, Seiten und Kollision des Bauwerks gemeinsam prüfen.
- Die Johann-Arnold-Straße zeigt bei `boden1BodenArnold.png` eine sichtbare
  Sockelergänzung bis zum Boden. Die 4,67 m zum Rohboden sind keine freie
  Lücke. Die gemessene Fassadenecke in `boden1BodenFassade.png` braucht
  noch eine zusätzliche Ansicht von unten. Daneben endet der Gehweg abrupt.
- Die Fundstelle am Osthang gehört zu einem über 230 m langen, rund 70 cm
  schmalen Mauerkörper. Die Abschnitte 94–137 von S_P0_N1/114 beginnen
  starr bei 47,78 m, während der Boden bis auf 26,18 m fällt. Die
  Seitenansicht muss vor einer Anpassung an das Gefälle geprüft werden.
  Das Bild zeigt zusätzlich unterbrochene Gehwegkanten und einen Baum im Weg.
- Am Nordhang reicht im Bild ein dreieckiger Grasstreifen in die Straße.
  Das ist ein eigener Fehler der Bodenflächen, der durch eine Neigung der
  geparkten Fahrzeuge nicht behoben wird.

Die Suche erfasst die Fundamente mit zehn Zentimetern Vorsprung aus
`quader_band`. Hallen ohne dieses Band, eigene Sondermodelle und spätere
Anbauten sind damit nicht vollständig erfasst. Kein Gebäude wurde versetzt.
