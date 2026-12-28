# Lokale Eingabegeräte der Minispiele

Stand vom 28.12.2026, ausgehend von e9f4666.

In der Stadt verwaltet `gamepad.gd` das jeweils zuletzt bediente Pad und erzeugt bei einigen Tasten künstliche Tastaturereignisse mit Gerät 77. Eine gemeinsame Belegung aus der städtischen InputMap würde die beiden Personen vermischen. Die Minispiele brauchen getrennte Geräte und Zustände pro Platz.

## Abnahme vor dem Einbau

1. Ein oder zwei Plätze pro Partie. Unbekannte, doppelte und nicht angeschlossene Geräte ablehnen, die vorige Zuteilung bei Fehler erhalten.
2. Tastatur und Maus bewegen und steuern nur ihren Platz. Ein zugewiesenes Pad reagiert unabhängig. Künstliche Tasten der Stadt bleiben wirkungslos.
3. Zwei Pads anhand ihrer Geräte-ID trennen, auch wenn sie nicht fortlaufend nummeriert sind. Tastatur, Maus und fremdes Pad beeinflussen in diesem Modus keine Figur.
4. Links und rechts unabhängige Sticks. Ausschlag 0,12 ergibt null und voller Ausschlag eins. Diagonalbewegung ist höchstens so schnell wie Geradeausbewegung.
5. Mauszielen relativ zur projizierten Figur. Ohne erste Mausposition bleibt das Ziel neutral.
6. Alle acht Aktionen je Gerät einmal beim Drücken und einmal beim Loslassen melden. Halten, Tastaturwiederholung und schwankender Trigger erzeugen keine zusätzlichen Aktionen.
7. Tasten pro Platz änderbar. Änderung und angezeigte Belegung stimmen überein. Kein Überschreiben des zweiten Platzes.
8. Eine Trennung hält die Eingaben beider Plätze an und gibt eine Meldung mit richtiger Spielernummer aus. Keine künstliche Wurffreigabe. Ein fremdes Gerät löst keinen Abbruch aus.
9. Auch wenn dieselbe Nummer erneut vergeben wird, ist eine ausdrückliche Neuzuteilung erforderlich. Kein Platztausch durch Neuanmeldung.
10. Pause oder Fokusverlust kann alle Eingaben löschen. Keine Reste von gehaltenen Aktionen, Bewegungen oder Zielrichtung. Kein globaler Umbau der InputMap.

## Steuerung ab Werk

| Aktion | Tastatur und Maus | Xbox | PlayStation |
|---|---|---|---|
| Bewegen | WASD | linker Stick | linker Stick |
| Ausrichten | Mauszeiger | rechter Stick | rechter Stick |
| Wurf | linke Maustaste | RT | R2 |
| Pass | E | A | Kreuz |
| Sprung | Leertaste | Y | Dreieck |
| Block | Q | RB | R1 |
| Steal | F | X | Quadrat |
| Crossover | C | B | Kreis |
| Wurf-Finte | rechte Maustaste | LT | L2 |
| Dribbeltrick | R | LB | L1 |

## Einbindung

1. Pro Partie ein Objekt mit `preload("res://scripts/minispiele/geraete.gd").new()` erzeugen. Das Objekt legt keine globalen Aktionen an. Es fängt die Maus nicht ein.
2. `zuordnen([-1])` weist die Tastatur mit Maus zu. `zuordnen([-1, 3])` oder `zuordnen([7, 3])` ordnen zwei Personen die gerade im Menü gewählten IDs zu. Die Auswahl muss mit den wirklich verbundenen Pads übereinstimmen. Nur der Test übergibt eine Liste simulierter IDs als zweiten Parameter.
3. Der Host pausiert während des Minispiels alle Eingabeempfänger der Stadt, auch die ständig aktiven Menüs und den direkten Empfänger `Gamepad._verbindung`. Er setzt sie bei Rückkehr in den vorherigen Zustand zurück. Während der Partie ruft nur er `ereignis(e)` aus seiner Eingabe auf. Der Rückgabewert meldet, ob die Komponente das Ereignis verarbeitet hat. Unbelegte Menütasten behandelt der Host selbst.
4. Plätze sind ab 0 nummeriert. `bewegung(i)` und `ziel(i, figur_im_bild)` verwenden Bildschirmkoordinaten, rechts und unten positiv. Für die Maus ist `figur_im_bild` die Position der Figur im selben Viewport. Das Spiel überträgt beide Vektoren entlang der aktuellen Kamerarichtung auf den Boden.
5. Das Signal `aktion(i, name, an)` markiert Druck und Freigabe. `haelt(i, name)` liefert den Zustand dazwischen. Die interne Bezeichnung steht im Schlüssel von `AKTIONEN`. `belegung(i)` liefert die lesbare aktuelle Liste für die Anzeige. Im Konfigurationsmenü ein Ereignis mit `umbelegen(i, name, e)` übernehmen. Dieselbe Taste tauscht mit einer bisherigen Aktion. Eine Bindung gilt bis zum Ende der Instanz oder zum Wechsel der Geräteart.
6. `Input.joy_connection_changed` für die Dauer der Partie mit `verbindung` verbinden. Auf `getrennt(i)` die Partie anhalten und `hinweis()` anzeigen. Die ID beim Wiederanschluss neu bestätigen. Die Komponente löscht alle gehaltenen Eingaben ohne Freigabesignal. Der Host soll damit auch einen laufenden Wurf abbrechen. Bei Pause und Fokusverlust `leeren()` aufrufen.

## Prüfung

Aus dem Projektordner mit dem Pfad zur Godot-4.7.2-Ausgabe in `$exe` starten.

```powershell
python Tools/teste_godot_verdeckt.py "$exe" --audio-driver Dummy --path Godot --script res://pruefung/geraete.gd
```

Der verdeckte Starter ergänzt Testkonto und freien Mauszeiger. Die Prüfung erzeugt Tastatur-, Maus-, Knopf- und Achsereignisse lokal. Testtreiber sind die Plätze mit den simulierten IDs 3 und 7. Die Trennung wird dem Empfänger gemeldet. Die Prüffunktion `preload("res://pruefung/geraete.gd").pruefe()` ist auch ohne weitere Szene im Rauchtest nutzbar.

## Ergebnis am 28.12.2026

Der erste Lauf scheiterte am doppelten Klassennamen Platz. Nach Umbenennung und expliziter Typisierung im zweiten Lauf `geraete2` mit Godot 4.7.2 bestanden alle 46 Prüfungen. Darunter waren getrennte Achsen und unabhängige Pässe, beide Tastenflanken aller acht Aktionen je Gerät, eine Trennung während eines Wurfs und die Neuzuteilung. Kein ERROR im Log. Die Eingaben wurden simuliert. Physische Controller, manuelle Geräteauswahl und der Eingabefokus im vollständigen Spiel sind mit diesem Test noch nicht abgenommen.
