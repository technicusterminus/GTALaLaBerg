extends RefCounted
## Zu generierten Stadtmodellen gehört ein Verzeichnis ihrer Eingaben. Bei
## geänderten Quellen baut das Spiel die betroffenen Daten wieder selbst.
const FRONTEN := ["res://scripts/stadtstrecke.gd","res://scripts/rueckweg.gd",
	"res://scripts/wohngarten.gd","res://scripts/brueckenmodell.gd","res://strecke/stadtstrecke.json",
	"res://strecke/rueckweg.json","res://strecke/einschnitt.json"]
const BODEN := ["res://scripts/bodenschnitt.gd","res://scripts/weganschluss.gd","res://scripts/stadt.gd","res://scripts/haeuserblock.gd",
	"res://scripts/katharinenweg.gd",
	"res://scripts/gras.gd","res://scripts/frieda_weber.gd","res://scripts/bayertor.gd",
	"res://scripts/hauptplatz_fronten.gd","res://scripts/inselbad.gd","res://scripts/rueckweg.gd",
	"res://scripts/karolinenbruecke.gd","res://strecke/einschnitt.json"]

const PLATZ := ["res://scripts/hauptplatz_fronten.gd","res://scripts/hauptplatz_daten.gd",
	"res://scripts/brueckenmodell.gd","res://daten/sektoren/S_N1_N1.col","res://daten/sektoren/S_N1_P0.col",
	"res://daten/sektoren/S_P0_N1.col","res://daten/sektoren/S_P0_P0.col"]

static func verzeichnis(ordner: String, quellen: Array) -> Dictionary:
	var pfad := ordner.path_join("bestand.tres")
	if not ResourceLoader.exists(pfad):
		return {}
	var bestand := ResourceLoader.load(pfad)
	if bestand == null:
		return {}
	var abdruecke: Dictionary = bestand.get_meta("quellen",{})
	for quelle: String in quellen:
		if not abdruecke.has(quelle):
			return {}
		# Exportierte Scripte können als Bytecode vorliegen. Im bearbeitbaren
		# Projekt lässt sich die tatsächliche Quelldatei vergleichen.
		if FileAccess.file_exists(quelle) and _abdruck(quelle) != abdruecke[quelle]:
			return {}
	return bestand.get_meta("sektoren",{})

static func verzeichne(ordner: String, quellen: Array, sektoren: Dictionary) -> Error:
	var bestand := Resource.new()
	var abdruecke := {}
	for quelle: String in quellen:
		abdruecke[quelle] = _abdruck(quelle)
	bestand.set_meta("quellen", abdruecke)
	bestand.set_meta("sektoren", sektoren)
	return ResourceSaver.save(bestand,ordner.path_join("bestand.tres"))

## Git stellt Textdateien je nach Rechner mit LF oder CRLF bereit. Der Abdruck darf davon
## nicht abhaengen, sonst gaelten die Pakete nach jedem frischen Klon als veraltet.
static func _abdruck(quelle: String) -> String:
	if quelle.get_extension() in ["gd", "json"]:
		return FileAccess.get_file_as_string(quelle).replace("\r", "").md5_text()
	return FileAccess.get_md5(quelle)
