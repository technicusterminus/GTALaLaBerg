# Streetball auf dem Klinikplatz

Stand vom 28.12.2026. Im vorgefundenen Stand e9f4666 gibt es keine Spielregel für Basketball. Die neue Simulation arbeitet getrennt von Darstellung, lokaler Geräteverteilung, Tonwiedergabe und Stadt. Zunächst wird das Einzelduell geprüft, dann das Teamspiel.

## Abnahme vor dem Einbau

1. Zwei Körbe mit eigenem Brett auf ±8,60 m, Höhe 3,05 m. Der Ball trifft jeden der beiden Ringe von oben genau einmal. Das Durchqueren von unten zählt nicht.
2. Ringkontakt verändert Flugrichtung und löst den Ringklang aus. Brettkontakt kehrt die entsprechende Geschwindigkeitskomponente um. Am Boden gibt es einen gedämpften Abpraller.
3. Der Ball folgt bei Besitz nur einer Person. Regelmäßige Dribbelbewegung zum Boden. Freie Bälle können ohne direkte Neuzuteilung erspielt werden.
4. Tastendruck beginnt den Wurf. Erst Loslassen setzt den Ball in Bewegung. Gleiche Position und gleicher Zufallsstart ergeben bei ungünstigem Zeitpunkt eine höhere Streuung. Bewegung, Distanz und Abwehrdruck wirken auf die Streuung.
5. Richtungswechsel, Dribbeltrick, Finte, Absprung, Block und Steal besitzen je einen eigenen zeitlichen Verlauf. Die Verteidigung reagiert sichtbar auf Finten.
6. Bei einem Steal oder Block kann der Ball frei werden. Der bisherige Besitzer greift ihn nicht im selben Schritt wieder.
7. Keine gegnerische Übernahme von menschlichen Eingaben. KI bewegt sich nur über Beschleunigung und dieselben Tempogrenzen wie Menschen. Reaktion und Wurfgenauigkeit unterscheiden sich zwischen drei Stufen.
8. Nach dem Korb erhält die andere Seite den Ball. Nach mindestens elf Punkten endet die Partie. Ein vollständiges Match lässt sich ohne direkte Änderung der Punkte abschließen. Neustart setzt Uhr, Ergebnis und Ballbesitz zurück.
9. Gleiche Steuerung bei 30 und 60 Bildern je Sekunde ergibt bei identischer Simulationszeit dieselbe Bewegung. Keine Änderung der offenen Welt durch den reinen Logiktest.
10. Beim Ausbau auf zwei Personen je Mannschaft gehen Zuspiele an die Person aus demselben Team. Ein Gegner kann den Ball auf dem Flug abfangen. Im Bruder-Koop erhalten nur die beiden menschlichen Spieler Eingaben. KI sucht freie Positionen und hilft in der Verteidigung.

## Matchregeln und Schnittstelle

Die Simulation rechnet mit festen Schritten von 1/120 Sekunde unabhängig von der Bildrate. Das Feld ist 10 × 19 m groß. Team 0 spielt auf den Korb bei −8,60 m, Team 1 auf den bei +8,60 m. Jeder Ball ist genau einem Akteur zugeordnet oder im Flug. Eine Bodenberührung dämpft den Aufprall. Ein Wurf muss den Ring von oben vollständig durchqueren. Ein eigener Korb zählt für das andere Team. Ab dem tatsächlich auf dem Feld markierten 4,43-m-Bogen zählen zwei Punkte. Die erste Seite mit mindestens elf Punkten gewinnt.

Zum Laden des Wurfs die Taste gedrückt halten und möglichst nach 0,68 Sekunden loslassen. Die Bewegung in dieser Phase, Richtung, Abstand, Zeitfehler und die Nähe der Verteidiger bestimmen die Zielabweichung. Die geworfene Kugel folgt der Flugbahn mit Schwerkraft und kann an Ring, Brett und Boden abprallen. Nach einem Korb ist der Ball zunächst 0,52 Sekunden im Netzbereich. Der Einwurf fliegt dann zur näheren Person der anderen Seite. Eine verfehlte Annahme wird wieder frei.

* `neu(menschen, teamgroesse, schwierig, startwert)` startet oder setzt zurück. Die Personennummern 0 und 2 gehören zu Team 0, Nummern 1 und 3 zu Team 1. Mit Teamgröße 1 ist `[0]` das Einzelspiel und `[0, 1]` das Duell. Mit Teamgröße 2 ist `[0]` die Partie mit einem KI-Partner und `[0, 2]` der Bruder-Koop.
* `lenken(i, bewegung, ziel)` erhält die bereits in die Platzebene umgerechneten Richtungen für genau einen menschlichen Platz. `aktion(i, name, an)` übernimmt Drücken und Loslassen entsprechend [Minispielgeräte](Minispielgeraete.md).
* `schritt(delta)` bewegt alle Figuren und den Ball. `abbrechen()` verwirft angefangene Würfe bei Fokusverlust. Spielzeit, aktiver Ballbesitz, laufende Posen und Gewinner sind unabhängig von der Darstellung abrufbar.
* Leicht, Mittel und Schwer lassen die KI alle 0,36, 0,23 oder 0,13 Sekunden neu entscheiden. Zusätzlich ändern sich der Zeitfehler beim Wurf, die Chance auf einen Block oder Steal und die Reaktion auf Finten. Alle haben dieselben Bewegungsgrenzen.
* `ton(name, ort)` meldet Ball, Schuh, Ring, Brett und Netz an die Darstellung. `korb(team, wert)` meldet nur vollständig erzielte Körbe.
* Für die Simulation reicht der Befehl aus dem Projektordner mit dem Pfad zur Engine in `$exe`. Das verdeckte Werkzeug ergänzt den Testaccount und lässt den Mauszeiger frei.

```powershell
python Tools/teste_godot_verdeckt.py "$exe" --audio-driver Dummy --path Godot --script res://pruefung/ballspiel.gd
```

## Prüfrunden vom 28.12.2026

1. Das Duell bestand vor dem Team-Ausbau 39 von 39 Einzelprüfungen in `ballspiel2`. Beide Ringe trafen je einmal, anschließend kam der Einwurf bei der Gegenseite an. Die automatisierten Partien auf drei Stufen endeten 11 zu 1, 11 zu 4 und 11 zu 7.
2. Die erste Teamfassung bestand 47 von 47 Proben in `ballspiel3`. Der Tastaturplatz spielte zum Pad und erhielt den Rückpass. Eine Figur auf der Passlinie fing einen weiteren Pass ab. Die vollständige Partie mit vier KI-Figuren endete 9 zu 11 nach 199,59 Spielsekunden.
3. Im abschließenden Lauf `ballspiel4` waren alle 53 Proben mit Godot 4.7.2 erfolgreich. Die Markierung errechnet sich jetzt aus der auf dem Platz sichtbaren Distanz. Ein Wurf von 4,42 m zählte einen Punkt, bei 4,44 m waren es zwei. Ein von unten geworfener Ball zählte auch beim Zurückfallen nicht. Tastatur und Pad spielten sich den Ball in beide Richtungen zu. Mit zwei simulierten Pads wechselte er wie vorgesehen von Person 0 zu 2. Die KI-Teamrunde bestätigte 9 zu 11. Zwei simulierte menschliche Plätze gegen die KI beendeten ihre Partie nach 90,53 Spielsekunden mit 11 zu 0. Die Prüfschritte nutzten nach dem Start ausschließlich die Steuereingaben der beiden Plätze. Diese eine Partie beweist die Steuerbarkeit. Die Spielbalance aller Stufen und die Bedienung durch zwei Personen mit echten Controllern bleiben separat zu prüfen.

## Einzelprüfung der Szenenwechsel

`pruefung/streetball.gd` erweitert den vorhandenen Alltagstest. Mit dem freien Spiel und dem Testkonto fahren die Prüfschritte zunächst zum Platz in S_N4_P0. Der Weg zum Zugang wird mit der bestehenden Funktion der Spielprüfung abgekürzt. Danach öffnet derselbe Wechsel wie bei E die Auswahl. Pfeiltasten, Enter, Escape, R und die linke Maustaste gehen als Ereignisse an das laufende Spiel.

```powershell
python Tools/teste_godot_verdeckt.py "$exe" --audio-driver Dummy --path Godot --fixed-fps 30 --script res://pruefung/streetball.gd -- --spielbeginn=frei "--bild=$env:TEMP/Streetball"
```

Der Test prüft Platz und Zugang, die Auswahl vom Feld und aus der Figurenwahl, das Pausieren und Fortsetzen, Neustart, Rückkehr zur richtigen Kamera und das Beibehalten von Geld, Figur, Lebenspunkten, Kleidung, Magazin und Position. Er prüft die Ablehnung eines zweiten Spielers ohne angeschlossenes Pad und eine Teamrunde mit einem KI-Partner. Die anderen Controller werden nur im getrennten Eingabetest simuliert.
