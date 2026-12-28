# Freie Sicht in der Altstadt

## Ausgangslage

Am Hauptplatz wurden in den vier angrenzenden Sektoren die Kollisionsdreiecke
an 34 Adressen aus HauptplatzDaten.FRONTEN sowie Rathaus und Haus 151 geprüft.
Aus 1,72 m Abstand trafen alle 180 waagerechten Strahlen 1,50 m über dem
Boden die jeweilige Rohfassade. Die fünf Proben lagen bei 10, 30, 50, 70
und 90 Prozent der Fassadenbreite. Am Südzeilengiebel steht die tatsächliche
Wand bis 40 cm weiter vor. Die Prüfung deckt keine später aufgesetzten Portale
ab. Eine eigene Ladenfront hat Kollisionskörper. Bei Wohnung und Tor endet
HauptplatzFronten._schaufenster vor deren Aufbau. Der Türgriff ragt bis
knapp 59 cm vor. Der Kapselradius der erwachsenen Spielfigur beträgt 35 cm.

Die Kamera dreht zwischen Physikschritten. Der Federarm liefert seine letzte
getestete Länge, die Kameraführung versetzt die Schulter im selben Bild und
setzt danach die Kameraposition. Bei schnellen Drehungen kann die neue
Blickachse schon vor der nächsten Physikabfrage eine Wand schneiden. Die
vorderste sichtbare Ebene liegt unabhängig vom Abstand bei 50 cm. Nahe
Wände können daher auch bei korrektem Kameramittelpunkt angeschnitten werden.
Ziel wie in GTA V ist eine Kamera, die vor Hindernissen sofort einzieht, die
Figur in der Nahsicht ausblendet und danach weich in die freie Ansicht zurückkehrt.

## Abnahme vor dem Eingriff

1. Prüfung in der laufenden Stadt an mindestens 20 verschiedenen Fronten des Hauptplatzes. Keine Testwände an den Prüfstellen einfügen.
2. An jeder Prüfstelle die Spielfigur an der realen Bodenhöhe positionieren und mindestens zwei entgegengesetzte Kamerarichtungen noch im selben Bild prüfen.
3. Kein Strahltreffer zwischen Augenposition und Kameramitte bei Rückblick zur Wand, auch direkt nach einer Drehung um 180 Grad.
4. Eine tatsächlich geschlossene Fassade darf bei Kameraschwenks in Wandnähe die vier Ecken der vorderen Bildebene nicht abschneiden.
5. Wenn der Schulterversatz in eine Wand reicht, muss die Kamera noch vor dem Hindernis bleiben. Die Schulterposition im freien Raum bleibt erhalten.
6. Bei versetzter Spielfigur über mehr als eine volle Armlänge folgt der Drehpunkt sofort. Die Figur selbst wird von der Kamera nie versetzt.
7. Keine Änderung der normalen vorderen Bildebene von 0,50 m auf freier Fläche. Nur an einem gemessenen Hindernis darf sie näher rücken.
8. Das Wiederausfahren nach einer Wand bleibt begrenzt. Keine sprunghafte Rückkehr auf 4,5 m im nächsten Bild.
9. Die Kamera im Wagen, Kameras für Filme, die Nullstellung des Federarms und der Vergrößerungsfaktor des Fernrohrs bleiben unberührt.
10. Der Test läuft ausschließlich auf dem Testkonto mit ausgeschaltetem Mausfang. Kein Wechsel in den Fangmodus. Vorher und nachher dieselben Blickachsen.
11. Der separate Prüflauf und der gemeinsame Rauchtest müssen ohne Skriptfehler mit Exitcode 0 enden. Bildrate separat vergleichen.

## Vorher im Spiel

Godot 4.7.2 prüfte mit `--script res://pruefung/altstadtkamera.gd` auf dem
Testkonto bei freiem Start und `--kein-mausfang` in `altkamera1.log` 33
geeignete Fassaden. Die Charakterkapsel stieß in allen 33 Fällen an.
Nach der 180°-Wende direkt zwischen Physik und Darstellung stand die Kamera
in allen 33 Fällen hinter der Wand. Die seitliche Probe ergab weitere 66
abgeschnittene Bildecken. Die Kamera blieb am alten Ort nach einer großen
Versetzung 25,25 m vom Soll entfernt. Nullstellung und freie Bildebene
funktionierten bereits. Bilder `altkamera1_wende.png` und `altkamera1_seite.png`.

## Nachher im Spiel

Bei derselben Drehung überprüft die Kamera nach dem Schulterversatz den
Drehpunkt, die Strecke zurück zum Auge und die vorderen Bildecken neu.
Verkürzt wird nur der tatsächlich verdeckte Bereich. Die bisherige
Kameraführung übernimmt das weiche Ausfahren.

| Messung | altkamera1.log | altkamera2.log |
| --- | ---: | ---: |
| geprüfte Hausfronten | 33 | 33 |
| Kapsel stoppt an Wand | 33 | 33 |
| Kamera nach 180° hinter der Wand | 33 | 0 |
| seitlicher Kameradurchtritt | 0 | 0 |
| abgeschnittene Bildecken | 66 | 0 |
| Kamera beim Wenden näher als 60 cm | 0 | 33 |
| Abstand Drehpunkt nach großer Versetzung | 25,25 m | 0 m |

Die Spielfigur blieb bei allen Proben auf dem Prüfort. Die erste
Ausfahrgeschwindigkeit lag nach der Korrektur bei höchstens 0,63 m/s.
Der normale Nahabstand auf freier Fläche betrug 0,50 m, beim Blick entlang
des Schaufensters rund 0,175 m. Die Federarm-Nullstellung und der freie
Mauszeiger blieben erhalten. Der Lauf endete mit
`ALTSTADTKAMERA_ENDE fehler=0`. Das Bild `altkamera2_wende.png` zeigt
anstelle der verdeckenden Wand den Hauptplatz, `altkamera2_seite.png` die
Ansicht entlang des Schaufensters. Der getrennte Bahntest `bahn1.log`
bestätigt die mitfahrende Kamera am Fensterplatz.

Eine Front an der Südzeile Turmecke erfüllte die Voraussetzungen für einen
freien Kameraschwenk im Prüflauf nicht. Die 33 geprüften Stellen belegen
den wirksamen Schutz an geschlossenen Fassaden. Reine Zierteile ohne
Kollisionskörper sind nicht erfasst. Der gemeinsame Rauchtest und die
Leistungsmessung werden getrennt protokolliert.
