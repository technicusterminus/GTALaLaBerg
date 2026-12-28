# Lech & Leinen

## Ausgangslage am 28.12.2026

Der Modehandel aus `laeden.gd` hatte am Hauptplatz eine Säule. `innenraeume.gd` hat den Verkaufsraum auf Y 155 m getrennt aufgebaut. Der alte Standort bei X −6, Z −12 liegt knapp neben der Bank aus `HauptplatzDaten.BAENKE` und auf mehreren Bummellinien. Für den neuen Marktstand gibt es keinen behaupteten realen Laden an dieser Stelle. Die Architektur, Kleiderauswahl und Ausstattung sind eigene Spielgestaltung.

## Abnahme vor dem Bau

1. Der Grundriss überdeckt weder Brunnenbecken und Sitzbank noch Fahrbahn oder die 58 Gehabschnitte aus `HauptplatzLeben.WEGE`. Mindestens 1,5 m Abstand zu diesen Linien.
2. Von der Platzseite aus führt ein einziger, mindestens 2 m breiter offener Durchgang zum Tresen. Der Weg ist mit der 70 cm breiten Kapsel ohne Interaktion, Sprung oder Ortswechsel in beide Richtungen passierbar.
3. Der Boden liegt über dem höchsten Pflasterpunkt. Die Zugangsschräge verbindet die Holzschwelle bündig mit dem vorhandenen Pflaster. Am Fuß der Rampe darf keine Stufe über 3 cm verbleiben.
4. Beide Schaufenster haben reale Tiefen von mindestens 75 cm, getrennte Auslagen und seitliche Sichtflächen. Ladenschrift, verglaste Wand und offene Tür sind von der Sonnenseite unterscheidbar.
5. Mindestens drei unterschiedliche Arten von Modeartikeln sind modelliert. Die Kleiderfarben stammen aus dem kaufbaren Sortiment im Spiel.
6. Zwei Figuren aus der vorhandenen Personenbibliothek stehen hinter der Theke, ihre Köpfe bleiben unter den Lampen. Die erste Figur ist als `verkauf` an die Kassenaktion anschließbar.
7. Die Thekenoberfläche liegt auf Y 1,13 m und umfasst den Kassenpunkt (−0,65 / 1,13 / −5,48). Bei (−0,65 / 0 / −4,32) sind Entfernung und Richtung innerhalb der Grenzen aus `ladenraub.gd`.
8. Fenster, Rückwand, Verkaufsinseln, Boden, Theke und Dach sind fest. Kollisionen dürfen nicht in den Mittelgang oder die offene Tür ragen.
9. Materialien und Netze werden nach Funktion zusammengefasst. Kein ständiges Neuberechnen der Auslagen, keine doppelte Erzeugung beim zweiten Aufbau.

## Wahl des Ortes

Die Tür liegt bei (−13 / 8,69 / −10,65), Blick zum Eintreten entlang −Z. Das Haus misst 6,30 × 7,40 m. Der Punkt (−13 / 8,575 / −8,80) liegt auf freiem Pflaster vor der Rampe. `S_N1_N1.col` liefert über dem Grundriss an 208 Stützstellen maximal Y 8,659 m und am Rampenfuß von links nach rechts Y 8,544 / 8,575 / 8,606 m. Die Fahrbahndreiecke aus `S_N1_N1.msh` verlaufen westlich oder östlich der Grundfläche. Die 58 Abschnitte der Gehwege im Skript wurden mit je 1001 Zwischenpunkten gegen Stand und Rampe geprüft. Ihr kleinster Abstand beträgt 2,026 und 4,466 m. Der Vorplatz bleibt eigenständiger Teil des Hauptplatzes. Die eigentliche Waren- und Kassenlogik bleibt beim Ladensystem.
