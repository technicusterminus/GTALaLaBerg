class_name Radio
extends Node
## Das Autoradio spielt nur im Wagen. Sendernummern sind Teil des Spielstands.
## Zwischen den Titeln spricht der Moderator des Senders, laeuft Werbung fuer erfundene
## Landsberger Geschaefte oder kommen Nachrichten; was der Spieler gerade angestellt hat
## (Autodiebstahl, Schuesse, Verfolgung, Panzer, ein uebernommenes Revier) kommt als
## Eilmeldung. Texte und Stimmen: Tools/erzeuge_radio_sprache.py, Dateien in
## daten/radio_sprache (<gruppe>_<art>_<kennung>.ogg).
const SENDER := ["Blasmusik", "Klassik", "Lech", "Elektronische Nachtfahrt"]
const NACHTFAHRT := 4
const FOLGE := [0, NACHTFAHRT, 1, 2, 3]
# Sepps „Griaß Gott“, Dr. Lerchs Gruß an den Hauptplatz, Kiki und DJ Nebel.
# Die Textkennungen stammen aus Tools/erzeuge_radio_sprache.py.
const EINSTIEG := ["cd07", "be22", "0c0e", "3e02"]
const LECH_BEI_NACHT := preload("res://audio/lech_bei_nacht.ogg")

var nummer := 0
var im_wagen := false

var _player := AudioStreamPlayer.new()
var _titel := {}        ## Sender -> Array[AudioStream]
var _laeuft: Array = [] ## die Titel des laufenden Senders
var _index := 0
var _zwischen := false          ## gerade laeuft Moderation, Werbung oder Nachricht
var _sprache := {}              ## "Lech_an" / "alle_werbung" / "ereignis_panzer" -> Array[Pfad]
var _zuletzt := {}              ## Gruppe -> zuletzt gespieltes Stück, damit sich nichts sofort wiederholt
var _titel_ab := 0.0            ## hier geht der Titel nach einer Eilmeldung weiter (s)
var _kino: Kino
var _pegel := {}                ## Datei -> dB
var _angleich := 0.0            ## für das laufende Stück
var _grund_db := LAUT_DB
var _sprache_geladen := false
var _begruessung := {}          ## Einmal je Sender und Spielsitzung.
var _ereignis := ""             ## die naechste Eilmeldung (Art), leer = keine
var _ereignis_zeit := -1000.0
var _gemeldet := {}             ## Art -> Zeitpunkt der letzten Meldung (nicht staendig dasselbe)
var _sterne_vorher := 0
var _reviere_vorher := -1
var _pruef_in := 1.0
const EREIGNIS_GILT := 180.0    ## so lange nach der Tat ist sie noch eine Meldung wert (s)
const EREIGNIS_NACH := 14.0     ## so lange braucht die Redaktion, dann unterbricht sie die Musik (s)
const PEGEL := "res://audio/radio_pegel.json"  ## gleicht laute und leise Aufnahmen an (pruefung/radio_pegel.gd)
const LAUT_DB := -6.0
const LEISE_DB := -24.0         ## während einer Filmszene


func _ready() -> void:
	add_to_group("radio")
	LECH_BEI_NACHT.set_meta("datei", "lech_bei_nacht.ogg")
	_pegel = JSON.parse_string(FileAccess.get_file_as_string(PEGEL))
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player.volume_db = LAUT_DB
	_player.finished.connect(_fertig)
	add_child(_player)
	nummer = clampi(Konto.sender(), 0, SENDER.size())


func sender_name() -> String:
	return "Aus" if nummer == 0 else SENDER[nummer - 1]


func laeuft() -> bool:
	return _player.playing


## Ein- und Aussteigen: nur im Wagen spielt das Radio.
func fahrt(an: bool) -> void:
	im_wagen = an
	_aktualisiere()


func weiter(schritt := 1) -> void:
	nummer = FOLGE[(FOLGE.find(nummer) + schritt + FOLGE.size()) % FOLGE.size()]
	Konto.setze_sender(nummer)
	_aktualisiere()
	if im_wagen:
		Schaden.rueckmeldung(get_tree(), "Radio: " + sender_name())


func _unhandled_input(event: InputEvent) -> void:
	if im_wagen and event is InputEventMouseButton and event.pressed and not get_tree().paused:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			weiter(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
			get_viewport().set_input_as_handled()
	if im_wagen and event.is_action_pressed("radio"):
		weiter()


func _aktualisiere() -> void:
	_player.stop()
	if not im_wagen or nummer == 0:
		return
	_laeuft = _lade_titel(SENDER[nummer - 1])
	if _laeuft.is_empty():
		return
	_index = randi() % _laeuft.size()
	_zwischen = false
	_titel_ab = 0.0
	# Beim ersten Einschalten meldet sich der jeweilige Moderator. Danach
	# bleibt der Wechsel zwischen Musik, Nachrichten und Reklame erhalten.
	if not _begruessung.has(nummer):
		_lade_sprache()
		var gruppe := String(SENDER[nummer-1]).replace(" ", "-") + "_an"
		var ansage := _waehle(gruppe, EINSTIEG[nummer-1])
		if ansage != null:
			_begruessung[nummer] = true
			_zwischen = true
			_starte(ansage)
			return
	if randf() < 0.4:
		if _spiele_zwischen():
			return
	_spiele()


## Eine Tat (Schaden.melde) wird zur Eilmeldung.
func tat(art: int) -> void:
	var namen := {Schaden.Tat.AUTO_GESTOHLEN: "autodiebstahl",
			Schaden.Tat.PASSANT_BESCHOSSEN: "schiesserei", Schaden.Tat.PASSANT_ANGEFAHREN: "unfall",
			Schaden.Tat.POLIZEI_BESCHOSSEN: "polizei"}
	ereignis(namen.get(art, ""))


## Merkt eine Eilmeldung vor (wenn es dazu Texte gibt und sie nicht gerade erst lief).
func ereignis(art: String) -> void:
	var jetzt := Time.get_ticks_msec() / 1000.0
	if art == "" or jetzt - float(_gemeldet.get(art, -1000.0)) < 240.0:
		return
	# Die erste Tat zählt, sonst schöbe jeder weitere Schuss die Meldung hinaus. Nur Verfolgung und
	# Panzer verdrängen eine wartende Meldung.
	var wartet := _ereignis != "" and jetzt - _ereignis_zeit < EREIGNIS_GILT
	if wartet and (art == _ereignis or art not in ["verfolgung", "panzer"] or _ereignis == "panzer"):
		return
	_ereignis = art
	_ereignis_zeit = jetzt


## Was im Spiel passiert, ohne dass es gemeldet wird: Fahndung ab drei Sternen, ein neues
## Revier, ein Panzer mit Fahrer.
func _process(delta: float) -> void:
	if _player.playing:
		if _kino == null:
			_kino = get_tree().get_first_node_in_group("kino") as Kino
		var soll := LEISE_DB if _kino != null and _kino.laeuft() else LAUT_DB
		_grund_db = move_toward(_grund_db, soll, delta * 40.0)
		_player.volume_db = _grund_db + _angleich
	_pruef_in -= delta
	if _pruef_in > 0.0:
		return
	_pruef_in = 1.0
	var polizei := get_tree().get_first_node_in_group("polizei")
	if polizei != null and polizei.has_method("hole_sterne"):
		var s: int = polizei.hole_sterne()
		if s >= 3 and _sterne_vorher < 3:
			ereignis("verfolgung")
		_sterne_vorher = s
	var reviere := 0
	for i in 8:
		reviere += 1 if Konto.hat_revier(i) else 0
	if _reviere_vorher >= 0 and reviere > _reviere_vorher:
		ereignis("revier")
	_reviere_vorher = reviere
	for f in get_tree().get_nodes_in_group("sonderfahrzeug"):
		if f.get("fahrer") != null and f.get("art") == Sonderfahrzeug.Art.PANZER:
			ereignis("panzer")
	unterbrich()


## Eine frische Eilmeldung unterbricht die Musik; danach läuft der Titel an derselben Stelle weiter.
func unterbrich() -> bool:
	if _ereignis == "" or _zwischen or not _player.playing or (_kino != null and _kino.laeuft()):
		return false
	var alter := Time.get_ticks_msec() / 1000.0 - _ereignis_zeit
	if alter < EREIGNIS_NACH or alter > EREIGNIS_GILT:
		return false
	var stelle := _player.get_playback_position()
	if not _spiele_zwischen():
		return false
	_titel_ab = stelle
	return true


func _spiele_zwischen() -> bool:
	var stueck := waehle_zwischen()
	if stueck.size() != 2:
		return false
	_zwischen = true
	_starte(stueck[1])
	return true


func _fertig() -> void:
	if not im_wagen or nummer == 0:
		return
	# Nach einem Titel meist ein Zwischenstueck, danach wieder Musik.
	if not _zwischen and randf() < 0.85 and _spiele_zwischen():
		return
	_zwischen = false
	if _titel_ab > 0.0:
		_starte(_laeuft[_index], _titel_ab)
		_titel_ab = 0.0
		return
	_naechster_titel()


## [Art, Klang] fuer das naechste Zwischenstueck des laufenden Senders, sonst []:
## eine frische Eilmeldung zuerst, sonst Moderation (50 %), Werbung oder Nachrichten.
func waehle_zwischen() -> Array:
	_lade_sprache()
	if nummer == 0:
		return []
	var jetzt := Time.get_ticks_msec() / 1000.0
	if _ereignis != "" and jetzt - _ereignis_zeit < EREIGNIS_GILT:
		var liste: Array = _sprache.get("ereignis_" + _ereignis, [])
		var art := _ereignis
		_ereignis = ""
		if not liste.is_empty():
			var meldung := _waehle("ereignis_" + art)
			if meldung != null:
				_gemeldet[art] = jetzt
				return ["ereignis_" + art, meldung]
	var sender := (SENDER[nummer - 1] as String).replace(" ", "-")
	var wahl := randf()
	var reihe := [sender + "_an", "alle_werbung", "alle_nachrichten"]
	if wahl >= 0.5:
		reihe = ["alle_werbung", "alle_nachrichten", sender + "_an"] if wahl < 0.75 \
				else ["alle_nachrichten", "alle_werbung", sender + "_an"]
	for gruppe in reihe:
		var klang := _waehle(gruppe)
		if klang != null:
			return [gruppe, klang]
	return []


## Lädt erst das gewählte Stück: alle auf einmal gäbe beim ersten Einsteigen einen Ruckler.
func _waehle(gruppe: String, bevorzugt := "") -> AudioStream:
	var liste: Array = _sprache.get(gruppe, []).duplicate()
	if liste.size() > 1:
		liste.erase(_zuletzt.get(gruppe, ""))
	if liste.is_empty():
		return null
	var pfad: String = liste.pick_random()
	if not bevorzugt.is_empty():
		for datei: String in liste:
			if datei.get_file() == gruppe + "_" + bevorzugt + ".ogg":
				pfad = datei
				break
	_zuletzt[gruppe] = pfad
	var klang := AudioStreamOggVorbis.load_from_file(pfad)
	if klang != null:
		klang.set_meta("datei", pfad.get_file())
	return klang


func _lade_sprache() -> void:
	if _sprache_geladen:
		return
	_sprache_geladen = true
	# Ein teilweise gefülltes Datenverzeichnis darf vollständige Quelldateien
	# nicht verdecken. LFS-Zeiger sind keine Tonaufnahmen.
	var vorhanden := {}
	var basis := ProjectSettings.globalize_path("res://")
	for ordner: String in [basis.path_join("daten/radio_sprache"), basis.path_join("../Content/SourceData/Generiert/radio_sprache").simplify_path()]:
		if not DirAccess.dir_exists_absolute(ordner): continue
		for n in DirAccess.get_files_at(ordner):
			var pfad := ordner.path_join(n)
			if vorhanden.has(n) or not n.ends_with(".ogg") or FileAccess.get_size(pfad) < 1000:
				continue
			vorhanden[n] = true
			var gruppe := n.get_basename().rsplit("_", true, 1)[0]
			if not _sprache.has(gruppe):
				_sprache[gruppe] = []
			_sprache[gruppe].append(pfad)


func _naechster_titel() -> void:
	if not im_wagen or nummer == 0 or _laeuft.is_empty():
		return
	_index = (_index + 1) % _laeuft.size()
	_spiele()


func _spiele() -> void:
	_starte(_laeuft[_index])


func _starte(klang: AudioStream, ab := 0.0) -> void:
	_angleich = _pegel.get(klang.get_meta("datei", ""), 0.0)
	_player.volume_db = _grund_db + _angleich
	_player.stream = klang
	_player.play(ab)


func _lade_titel(sender: String) -> Array:
	if sender == SENDER[NACHTFAHRT-1]:
		return [LECH_BEI_NACHT]
	if _titel.has(sender):
		return _titel[sender]
	var liste: Array = []
	var ordner := "res://daten/radio"
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(ordner)):
		var namen := DirAccess.get_files_at(ProjectSettings.globalize_path(ordner))
		for n in namen:
			if n.begins_with(sender + "_") and n.ends_with(".mp3"):
				var mp3 := AudioStreamMP3.load_from_file(
						ProjectSettings.globalize_path(ordner) + "/" + n)
				if mp3 != null:
					mp3.set_meta("datei", n)
					liste.append(mp3)
	if liste.is_empty():
		var schleife := Ton.strom("SFX_Radio_" + sender, true)
		if schleife != null:
			liste.append(schleife)
	_titel[sender] = liste
	return liste
