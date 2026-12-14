# LoD2 ganz Landsberg

Quelle: Bayerische Vermessungsverwaltung – CC BY 4.0; Daten für GTA LaLaBerg bearbeitet.

3D-Gebäudemodelle LoD2 (CityGML), Kacheln 636_5318 … 640_5324 (2 km, ETRS89/UTM32,
DHHN2016), geladen von https://download1.bayernwolke.de/a/lod2/citygml/<kachel>.gml.
Umgerechnet mit `Tools/lod2_stadt.py` (13 727 Gebäude bzw. Gebäudeteile), verbaut von
`Tools/lod2_gebaeude.py` über `Tools/konvertiere_sektoren.py`.

Dachfarben je Haus (`dachfarben.json`): Mittelwerte aus dem DOP40 der Bayerischen Vermessungsverwaltung,
CC BY 4.0, abgeleitet mit `Tools/dachfarben.py`. Es sind keine Fotodaten enthalten.

Baumstandorte (`luftbildbaeume.json`): Kronen aus demselben DOP40, abgeleitet mit `Tools/luftbildbaeume.py`.
