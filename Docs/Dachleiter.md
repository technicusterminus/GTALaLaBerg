# Dachleiter am Klinikum

## Befund

Der Hubschrauber steht in `welt.gd` bei X −1590 und Z 156. In der aktuellen Kollision `Godot/daten/sektoren/S_N4_P0.col` liegt dort ein durchgehendes Flachdach auf Y 33,184 m. Die frühere Angabe 43,6 m im Kommentar ist überholt. Die Leiter ist eine spielerische Ergänzung an der Nordwand östlich der Eingangsgalerie. Sie behauptet keinen realen Zugang zum Klinikdach.

## Abnahme vor dem Bau

1. Fußpunkt und Ausstieg treffen die im Spiel geladene Bodenkollision mit weniger als 5 cm Höhenfehler. Keine frei schwebenden Stützen.
2. Rechts der Eingangsgalerie bleiben mindestens 1,2 m freier Zugang. Die Leiter hat zwei Holme, mindestens 15 sichtbare Sprossen und Griffe bis einen Meter über Dachhöhe.
3. Am Boden und auf dem Dach erscheint die passende Aktion. Aus der Wand, aus dem Fahrzeug und mitten in der Luft lässt sich kein Aufstieg auslösen.
4. Eine Interaktion startet den Aufstieg. Die reale Spielerkapsel steigt in unter 6 s aufs Dach. Kein Schritt versetzt sie um mehr als 15 cm bei 30 Physikbildern/s.
5. Die Gegenrichtung führt auf denselben Vorplatz zurück. Wand und Dachkante werden mit der Kapsel umgangen. Bei einer Blockade wird kein Körper durchquert.
6. Im Aufstieg lässt sich die Richtung wechseln. Anschließend funktionieren Laufen und weitere Interaktionen wieder. Die Waffe ist beim Klettern verstaut.
7. Hände und Füße nutzen versetzte Griffe bzw. Tritte. Nach dem Aufstieg läuft das ursprüngliche Figurenskelett wieder mit seiner regulären Animation.
8. Eine Versetzung beim Klettern beendet den Vorgang sofort. Die Figur wird im folgenden Physikbild nicht zurück auf die Leiter gezogen.
9. Vom oberen Ausstieg führt eine zusammenhängende begehbare Dachfläche bis an den Hubschrauber. Der vorhandene Rotorschlüssel bleibt Voraussetzung für die Nutzung.

## Messung am Bestandsmodell

Die Nordwand verläuft zwischen den Punkten (10,2436 | 4,6223) und (33,2356 | 4,6752) im lokalen X/Z-System von `Klinikum.EINGANG`. Die Leiterachse ist X 24 m. Die Basis liegt dort bei Z 4,654 m an der Wand. Der Boden davor liegt mittig bei Y 28,316 m. Am oberen Ende ist die Dachfläche bis zum Abstellort des Hubschraubers in 603 Stichproben auf drei parallelen Bahnen mit je 201 Punkten durchgehend auf 33,184 m. Die äußeren Bahnen liegen je 0,6 m neben der direkten Verbindung. Die Geometrie wurde direkt aus den Dreiecken der lokalen Kollision interpoliert.
