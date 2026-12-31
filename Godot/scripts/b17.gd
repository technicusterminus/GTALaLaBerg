extends RefCounted
## Daten der B 17 (Tools/baue_b17.py), einmal gelesen und von Gelände, Fahrbahn und Verkehr geteilt.
static var _plan := {}
static var _kurs := {}


static func _lies(datei: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://strecke/"+datei))
	if d is Dictionary:
		return d
	push_error(datei+" fehlt. Bitte Tools/baue_bahnflur.py und Tools/baue_b17.py ausführen.")
	return {}


static func plan() -> Dictionary:
	if _plan.is_empty():
		_plan = _lies("b17.json")
	return _plan


static func kurs() -> Dictionary:
	if _kurs.is_empty():
		_kurs = _lies("b17_kurs.json")
	return _kurs


## Fahrbahnbett in eine Flurkachel eintragen. Nachbarkacheln erhalten an der Kante gleiche Werte.
static func anschliessen(e: Vector2i, hoehen: PackedFloat32Array) -> void:
	var flur: Dictionary = plan().get("flur",{})
	var punkte: Array = flur.get("%d_%d" % [e.x,e.y],[])
	for i in range(0,punkte.size(),2):
		hoehen[int(punkte[i])] = punkte[i+1]*0.001
