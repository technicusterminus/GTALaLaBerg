class_name Passantenstimme
extends RefCounted
## Gesprochene Saetze der Passanten: zu jedem Satz, den eine Figur sagt (Passant.sage,
## Passant.begegne), spielt die passende Aufnahme als Raumklang am Sprecher. Welche Stimme,
## entscheidet das Grundmodell der Figur (Mann, Frau, Senior, Seniorin, Kind, Jugendliche),
## bei Mann und Frau dazu zwei Stimmen nach der Instanz. Die Dateien entstehen mit
## Tools/erzeuge_passantensprache.py: daten/passanten_sprache/<stimme>_<sha1(text)[0:6]>.ogg.
## Fehlt eine Aufnahme, bleibt es bei der Sprechblase.

const ORDNER := "res://daten/passanten_sprache"
const REICHWEITE := 28.0       ## weiter weg hoert man niemanden reden (m)
## Die Sprachmodelle kennen kein Alter: Kinder klingen hoeher und schneller, Alte tiefer
## und langsamer (pitch_scale verschiebt beides).
const TONLAGE := {"kind": 1.2, "jung": 1.05, "senior": 0.9, "seniorin": 0.93}
## Eigene Ausgabe fuer Stimmen: die Aufnahmen sind studiotrocken und klingen dadurch vorgelesen.
## Ohne Nahbesprechungsbass, mit etwas weniger Glanz und einer kurzen Reflexion von den
## Hauswaenden, danach in den Gassenhall der Strasse (Ton.STRASSE), wenn es ihn gibt.
const BUS := &"LaLaBerg_Stimmen"

static var _cache := {}
static var _vorhanden := {}   ## Dateiname -> true (einmal eingelesen)
static var _eingelesen := false


## Die Stimmkategorie einer Figur (siehe Tools/erzeuge_passantensprache.py, STIMMEN).
static func kategorie(figur: Figur, samen: int) -> String:
	if figur == null:
		return "mann_a"
	var g := clampi(figur.grundmodell, 0, Figur.GRUNDMODELLE.size() - 1)
	var m: Dictionary = Figur.GRUNDMODELLE[g]
	var name := String(m.get("name", ""))
	if name.begins_with("Kind"):
		return "kind"
	if name.begins_with("Jugend"):
		return "jung"
	var frau = m.get("frau", false)
	var ist_frau: bool = frau == true or (frau is String and samen % 2 == 1)
	if bool(m.get("grau", false)):
		return "seniorin" if ist_frau else "senior"
	return ("frau_" if ist_frau else "mann_") + ("a" if samen % 2 == 0 else "b")


static func datei(stimme: String, text: String) -> String:
	return "%s_%s.ogg" % [stimme, text.sha1_text().substr(0, 6)]


## Spielt den Satz am Sprecher, wenn es eine Aufnahme gibt und die Kamera nah genug ist.
## Liefert die Laenge in Sekunden (0 ohne Aufnahme).
static func spiele(sprecher: Node3D, figur: Figur, samen: int, text: String) -> float:
	if text.strip_edges().is_empty() or not sprecher.is_inside_tree():
		return 0.0
	var kamera := sprecher.get_viewport().get_camera_3d()
	if kamera == null or kamera.global_position.distance_to(sprecher.global_position) > REICHWEITE:
		return 0.0
	var stimme := kategorie(figur, samen)
	var klang := _lade(datei(stimme, text))
	if klang == null:
		return 0.0
	var p := AudioStreamPlayer3D.new()
	p.stream = klang
	p.unit_size = 6.0
	p.max_distance = REICHWEITE + 6.0
	p.volume_db = -2.0
	p.pitch_scale = float(TONLAGE.get(stimme, 1.0)) * randf_range(0.97, 1.03)
	p.bus = _bus()
	# Mit dem Abstand verliert die Stimme die Hoehen, wie draussen.
	p.attenuation_filter_cutoff_hz = 5200.0
	p.attenuation_filter_db = -14.0
	sprecher.add_child(p)
	p.position = Vector3(0, 1.6, 0)
	p.finished.connect(p.queue_free)
	p.play()
	return klang.get_length() / p.pitch_scale


static func _bus() -> StringName:
	if AudioServer.get_bus_index(BUS) >= 0:
		return BUS
	var bus := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, BUS)
	var tief := AudioEffectHighPassFilter.new()
	tief.cutoff_hz = 140.0
	AudioServer.add_bus_effect(bus, tief)
	var glanz := AudioEffectHighShelfFilter.new()
	glanz.cutoff_hz = 7000.0
	glanz.gain = 0.7
	AudioServer.add_bus_effect(bus, glanz)
	var wand := AudioEffectReverb.new()
	wand.room_size = 0.22
	wand.damping = 0.7
	wand.predelay_msec = 12.0
	wand.wet = 0.07
	wand.dry = 1.0
	AudioServer.add_bus_effect(bus, wand)
	if AudioServer.get_bus_index(Ton.STRASSE) >= 0:
		AudioServer.set_bus_send(bus, Ton.STRASSE)
	return BUS


static func _lade(name: String) -> AudioStream:
	if _cache.has(name):
		return _cache[name]
	if not _eingelesen:
		_eingelesen = true
		var ordner := ProjectSettings.globalize_path(ORDNER)
		if DirAccess.dir_exists_absolute(ordner):
			for n in DirAccess.get_files_at(ordner):
				if n.ends_with(".ogg"):
					_vorhanden[n] = true
	var klang: AudioStream = null
	if _vorhanden.has(name):
		klang = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(ORDNER) + "/" + name)
	_cache[name] = klang
	return klang
