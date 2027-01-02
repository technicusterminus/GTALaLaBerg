extends AudioStreamPlayer3D
## Stadtgespräche kommen aus der Richtung der sprechenden Person.
## Ein direkt angesprochener Passant hat Vorrang vor den Gesprächspaaren.
const DATEI := "res://audio/stadtstimmen/katalog.json"
const REICHWEITE := 21.0
const MERKEN := 16
static var _katalog: Dictionary = {}
static var _speicher: Dictionary = {}
static var _vorn: WeakRef
var direkt := false

func _ready() -> void:
	name = "Stadtstimme"
	unit_size = 6.0
	max_distance = REICHWEITE
	max_db = 0.0
	attenuation_filter_cutoff_hz = 10800
	process_mode = Node.PROCESS_MODE_PAUSABLE

static func aufnahme(text: String) -> AudioStreamOggVorbis:
	if _katalog.is_empty():
		var inhalt = JSON.parse_string(FileAccess.get_file_as_string(DATEI))
		if not inhalt is Dictionary: return null
		_katalog = inhalt
	if not _katalog.has(text): return null
	if not _speicher.has(text):
		var pfad: String = _katalog[text]
		# Funktioniert sowohl direkt aus den Quelldateien als auch nach dem Import.
		var ton: AudioStreamOggVorbis
		if ResourceLoader.exists(pfad):
			ton = load(pfad) as AudioStreamOggVorbis
		elif FileAccess.file_exists(pfad):
			ton = AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(pfad))
		if ton == null: return null
		if _speicher.size() >= MERKEN:
			_speicher.erase(_speicher.keys()[0])
		_speicher[text] = ton
	return _speicher[text]

static func nah(wer: Node3D) -> bool:
	var kamera := wer.get_viewport().get_camera_3d()
	return kamera != null and kamera.global_position.distance_squared_to(wer.global_position) < REICHWEITE * REICHWEITE

## eigen: eine zur Figur passende Aufnahme (Passantenstimme) statt der Katalogstimme,
## tonlage: deren Tonhoehe (Kinder hoeher, Alte tiefer).
func sprich(text: String, zum_spieler: bool, hoehe: float, eigen: AudioStream = null, tonlage := 1.0) -> void:
	stop()
	if text.is_empty() or not nah(get_parent()): return
	position.y = hoehe
	var vorher: AudioStreamPlayer3D = _vorn.get_ref() if _vorn else null
	if vorher != null and vorher != self and vorher.playing:
		if not zum_spieler and nah(vorher): return
	var ton: AudioStream = eigen if eigen != null else aufnahme(text)
	if ton == null: return
	pitch_scale = tonlage if eigen != null else 1.0
	bus = Passantenstimme.bus()
	if vorher != null and vorher != self: vorher.stop()
	_vorn = weakref(self)
	direkt = zum_spieler
	volume_db = 1.0 if direkt else -1.5
	stream = ton
	play()
