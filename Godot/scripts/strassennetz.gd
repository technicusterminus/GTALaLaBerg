extends RefCounted
## Straßengraph für Streifen, Laternen, Schilder und Kleinteile: der Export (daten/netz.json) und die
## Ergänzung im Osten (Tools/netz_osten.py). Knoten p als x, z, y in cm, Kanten e als von, nach, Klasse.
## alt ist die Knotenzahl des Exports. Leer, wenn die Daten fehlen.


static func lade() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://daten/netz.json"))
	if d == null:
		push_warning("daten/netz.json fehlt: python3 Tools/konvertiere_sektoren.py ausfuehren")
		return {}
	d.alt = d.p.size() / 3
	var osten = JSON.parse_string(FileAccess.get_file_as_string("res://strecke/netz_osten.json"))
	if osten == null or int(osten.alt) != d.alt:
		push_warning("strecke/netz_osten.json passt nicht zu daten/netz.json: Tools/netz_osten.py ausführen")
		return d
	d.p.append_array(osten.p)
	d.e.append_array(osten.e)
	return d
