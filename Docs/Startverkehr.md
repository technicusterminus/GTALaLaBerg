# Bewegter Verkehr beim Betreten der Stadt

## Ausgangslage

Im freien Spiel und auf dem Testkonto zeigen bini3.log und huNeu1.log beim
Weltaufbau 108 fahrfähige Wagen, 1.303 Parker und 711 Passanten. Die 70
regulären Routen starten jeweils am ersten Wegpunkt. Die 38 weiteren Wagen
beginnen bei einer Besorgung im Halt. Aus den Punkten in verkehr.json hat
keine der regulären Routen ihren Anfang innerhalb 65 m um den Klinikstart
(−1672,1 / 145,3), den Danziger Platz (−1010 / 801), die Karolinenbrücke
(−151,7 / 232) oder den Hauptplatz (−6 / −12). Am Klinikum liegt der erste
erreichbare Abschnitt im Umkreis rund 165 Wegmeter nach Fahrtbeginn.
Als Maßstab für die Spielwirkung dient die bereits beim Spielbeginn
sichtbare Bewegung im Straßenraum von GTA V.

## Abnahme vor dem Eingriff

1. An allen vier genannten Messpunkten beginnen mindestens zwei Verkehrsteilnehmer auf regulären Fahrspuren innerhalb von 65 m.
2. Je Ort bewegt sich mindestens ein Auto mit mehr als zwei Rädern. Die sichtbaren Fahrzeugknoten und ihre Wegfolger legen jeweils mindestens einen Meter zurück.
3. Am Klinikum und auf der Karolinenbrücke fahren die ersten beiden Teilnehmer in Gegenrichtungen (Skalarprodukt kleiner −0,9).
4. Neue Starts liegen mindestens 10 m von erfassten Kreuzungen und 16 m von Ampelhaltepunkten entfernt.
5. Mindestens 8 m Abstand von tatsächlichen Parkpositionen und 15 m von anderen fahrfähigen Fahrzeugen einschließlich Besorgungen.
6. Mindestens 13 m Abstand sowohl von der Startfigur als auch von deren erstem Wagen.
7. Keine freie Platzierung. Fahrbahn mindestens 5 m breit, Fahrtrichtung parallel zum nächsten Abschnitt, rechter Spurversatz gemäß Fahrzeug und Routendaten. Die Höhe folgt dem Wegpunkt oder der linearen Interpolation des Abschnitts.
8. Jede versetzte Linie wird genau einmal verwendet. Wegpunktfolgen, Wendepunkte, Fahrzeugzahl und Sonderfahrten bleiben erhalten.
9. Ist ein vorgesehener Punkt nicht mehr sicher oder fehlt er, bleibt die betroffene Linie auf ihrem ursprünglichen Start. Ein belegter Testpunkt wird verworfen.
10. Nur beim Start aufstellen. Während des Spiels findet keine erneute Verteilung statt. Keine Änderung der Weltzeit, der KI-Bremsen oder der Physikfrequenz.
11. Der separate Prüflauf startet die echte Welt auf dem Testkonto im freien Spiel. Die gemeinsame Rauchprobe prüft die tatsächliche Bewegung. Beide müssen ohne Skriptfehler mit Exitcode 0 enden.

## Ergebnis der Kartenprüfung

| Ort | Vorher innerhalb 65 m | Linien und Abschnittsanfänge | Neue Abstände zum Ort |
| --- | ---: | --- | --- |
| Klinikum | 0 | 31 ab Mitte 319–320, 9 ab 240, 58 ab 265 | 61,7 / 51,0 / 19,1 m |
| Danziger Platz | 0 | 24 ab 267, 48 ab 182 | 36,0 / 42,3 m |
| Karolinenbrücke | 0 | 54 ab 310, 63 ab 21 | 31,6 / 23,6 m |
| Hauptplatz | 0 | 1 ab 213, 6 ab 229 | 52,5 / 27,1 m |

Die Nummern beginnen bei null. Alle neun Linien sind Rundkurse mit passenden
Straßenbreiten und Klassen. Die kleinsten horizontalen Abstände im Export
betragen 11,6 m zu Kreuzungen, 20,2 m zu Ampeln, 17,6 m zu Parkern und 19,1 m
zur Figur oder zum ersten Wagen. Das Spiel prüft beim Aufbau zusätzlich die
tatsächlichen Haltepositionen der Besorgungen und die korrigierten Parkplätze.
Die neun Fahrer warten während des Ladevorlaufs auf die Freigabe der Figur.
Anschließend übernimmt die vorhandene Verkehrssimulation. Wer erst später
auf der Brücke ankommt, trifft die Wagen entsprechend ihrer Fahrt an.

## Laufzeitprüfung

Mit dem verdeckten Testwerkzeug die Szene über
`--script res://pruefung/startverkehr.gd` und die Spielargumente
`--testkonto --spielbeginn=frei --kein-mausfang --bild=<Präfix>` laden.
Die Prüfung protokolliert die echten Fahrzeugtypen und die Bewegungsstrecken
in Metern. Die drei Bilder zeigen die Startansicht und zwei Aufnahmen am
Klinikum aus demselben gedrehten Blickwinkel.

Der erste Versuch lud ein Fahrzeugskript vor dem Spielkonto. Der korrigierte
Lauf `anfahrten2.log` mit Godot 4.7.2 endete mit
`STARTVERKEHR_ENDE fehler=0`. 108 Verkehrsteilnehmer einschließlich 38
Besorgungen, 711 Passanten und 1.303 Parker blieben erhalten. Alle neun
Änderungen nutzten die ursprüngliche Wegpunktfolge und wiesen eine zweite
Belegung des eigenen Startpunkts ab. Die Positionsmessungen in der Tabelle
berücksichtigen den rechts außen fahrenden Radfahrer auf Linie 1.

| Ort | Modelle in der Reihenfolge der Tabelle | Bewegung der sichtbaren Knoten |
| --- | --- | --- |
| Klinikum | Limousine, Sportwagen, Kleinwagen | 22,83 / 22,47 / 23,52 m |
| Danziger Platz | Sportwagen, Kombi | 21,00 / 13,88 m |
| Karolinenbrücke | zwei Kombis in Gegenrichtung | 18,90 / 17,39 m |
| Hauptplatz | Fahrrad, Kleinwagen | 8,63 / 22,88 m |

Alle neun Wegfolger und alle neun Fahrzeugknoten legten mehr als einen
Meter zurück. Die zweiteilige Bildfolge von `anfahrten2` wurde durch den
schwarzen Missionstitel verdeckt. Für weitere Fotos unterdrückt der separate
Prüflauf die automatische Titelsequenz. Das Spiel und die Startpositionen
bleiben dabei unverändert. Die gemeinsame Rauchprobe wird getrennt protokolliert.

## Ergänzung zur Bodenprobe am geparkten Zweirad

Beim ersten Spieldurchlauf `boden1` blieben 218 von 220 Parkradmessungen
unter 15 cm absolutem Abstand. Die zwei Ausschläge gehören beide zu
`Park/1035/Rad/1` mit jeweils 17,84 cm. Die geneigte Hinterradposition
liegt seitlich neben der höheren Fläche der ersten Bodenabfrage. Aus den
Dreiecken des Sektors S_N1_P2 ergeben sich bei 2° Korrektur der Gier
1,21 und 0,36 cm Abstand. Vor dem Einbau gelten folgende zusätzliche Kriterien.

1. Nur geparkte Einspurer mit genau zwei bekannten Radpositionen prüfen.
2. Tatsächliche Radaufstandspunkte nach Neigung in Weltkoordinaten verwenden.
3. Nur bei mehr als 15 cm gemessenem Luftspalt korrigieren.
4. Bei fehlender eindeutiger Auflage den bisherigen Stand beibehalten.
5. Parkmittelpunkt einschließlich Höhe und Fahrzeugneigung beibehalten.
6. Gier um höchstens 2° ändern. Kein Absenken.
7. Neue Lage nur mit positivem Bodenkontaktspiel bis 3 cm an beiden Rädern übernehmen.
8. Sichtbare Netze und Kollisionsform erhalten dieselbe Transformation. Park/1035
   muss bei beiden unabhängigen Laufzeitmessungen den Grenzwert einhalten.

Der Nachtest `boden2.log` mit `boden2Bodenkontakt.json` erfasste dieselben
220 Parkradmessungen, alle zwischen −4,48 und +6,08 cm. Park/1035 lag vorne
bei +1,21 und hinten bei +0,36 cm, an beiden Messzeitpunkten. Die Kollisions-
und Darstellungspositionen stimmten an den kontrollierten Parkern überein.
Die 96 fahrenden Radproben am Klinikum betrafen alle drei neu verteilten
Linien. Sie blieben innerhalb der 15-cm-Grenze. Eine beim selben Lauf
sichtbare Fehlhöhe des Decks am Bahneinschnitt der Augsburger Straße
ist in [Bodenkontakt](Bodenkontakt.md) getrennt dokumentiert.
