# Geodaten Hauptplatz bis Karolinenbrücke

Quelle: Bayerische Vermessungsverwaltung – CC BY 4.0; Daten für GTA LaLaBerg bearbeitet.

- `lod2-buildings-game.json`: LoD2-Gebäude (CityGML-Kacheln 638_5322, 640_5322),
  517 Gebäude mit Dach-, Wand- und Grundflächen in Spielmetern
  (x Ost, y absolute Höhe DHHN2016, z Süd).
- `orthophoto-game.png` / `.json`: DOP40 RGB, 0,4 m je Pixel, auf das Spielraster gelegt.

Verwendet von `Tools/lod2_gebaeude.py` (über `Tools/konvertiere_sektoren.py`):
echte Dachformen und Wände statt der Kastenhäuser, Dachfarbe je Haus aus dem Orthofoto.
