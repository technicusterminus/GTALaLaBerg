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
const LECH_BEI_NACHT := preload("res://audio/lech_bei_nacht.ogg")

var nummer := 0
var im_wagen := false

var _player := AudioStreamPlayer.new()
var _titel := {}        ## Sender -> Array[AudioStream]
var _laeuft: Array = [] ## die Titel des laufenden Senders
var _index := 0
var _zwischen := false          ## gerade laeuft Moderation, Werbung oder Nachricht
var _sprache := {}              ## "Lech_an" / "alle_werbung" / "ereignis_panzer" -> Array
var _sprache_geladen := false
var _ereignis := ""             ## die naechste Eilmeldung (Art), leer = keine
var _ereignis_zeit := -1000.0
var _gemeldet := {}             ## Art -> Zeitpunkt der letzten Meldung (nicht staendig dasselbe)
var _sterne_vorher := 0
var _reviere_vorher := -1
var _pruef_in := 1.0
const EREIGNIS_GILT := 180.0    ## so lange nach der Tat ist sie noch eine Meldung wert (s)


func _ready() -> void:
	add_to_group("radio")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player.volume_db = -6.0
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


func weiter() -> void:
	nummer = FOLGE[(FOLGE.find(nummer) + 1) % FOLGE.size()]
	Konto.setze_sender(nummer)
	_aktualisiere()
	if im_wagen:
		Schaden.rueckmeldung(get_tree(), "Radio: " + sender_name())


func _unhandled_input(event: InputEvent) -> void:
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
	# Wie im echten Radio: beim Einschalten oft mitten in die Moderation.
	if randf() < 0.4:
		var stueck := waehle_zwischen()
		if stueck.size() == 2:
			_zwischen = true
			_player.stream = stueck[1]
			_player.play()
			return
	_spiele()


## Eine Tat (Schaden.melde) wird zur Eilmeldung im naechsten Zwischenstueck.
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
	_ereignis = art
	_ereignis_zeit = jetzt


## Was im Spiel passiert, ohne dass es gemeldet wird: Fahndung ab drei Sternen, ein neues
## Revier, ein Panzer mit Fahrer.
func _process(delta: float) -> void:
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


func _fertig() -> void:
	if not im_wagen or nummer == 0:
		return
	# Nach einem Titel meist ein Zwischenstueck, danach wieder Musik.
	if not _zwischen and randf() < 0.85:
		var stueck := waehle_zwischen()
		if stueck.size() == 2:
			_zwischen = true
			_player.stream = stueck[1]
			_player.play()
			return
	_zwischen = false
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
			_gemeldet[art] = jetzt
			return ["ereignis_" + art, liste.pick_random()]
	var sender := (SENDER[nummer - 1] as String).replace(" ", "-")
	var wahl := randf()
	var reihe := [sender + "_an", "alle_werbung", "alle_nachrichten"]
	if wahl >= 0.5:
		reihe = ["alle_werbung", "alle_nachrichten", sender + "_an"] if wahl < 0.75 \
				else ["alle_nachrichten", "alle_werbung", sender + "_an"]
	for gruppe in reihe:
		var liste: Array = _sprache.get(gruppe, [])
		if not liste.is_empty():
			return [gruppe, liste.pick_random()]
	return []


func _lade_sprache() -> void:
	if _sprache_geladen:
		return
	_sprache_geladen = true
	var ordner := ProjectSettings.globalize_path("res://daten/radio_sprache")
	if not DirAccess.dir_exists_absolute(ordner):
		return
	for n in DirAccess.get_files_at(ordner):
		if not n.ends_with(".ogg"):
			continue
		# Gruppe = alles vor der letzten Kennung: Lech_an_3f2a.ogg -> Lech_an
		var gruppe := n.get_basename().rsplit("_", true, 1)[0]
		var klang := AudioStreamOggVorbis.load_from_file(ordner + "/" + n)
		if klang == null:
			continue
		if not _sprache.has(gruppe):
			_sprache[gruppe] = []
		_sprache[gruppe].append(klang)


func _naechster_titel() -> void:
	if not im_wagen or nummer == 0 or _laeuft.is_empty():
		return
	_index = (_index + 1) % _laeuft.size()
	_spiele()


func _spiele() -> void:
	_player.stream = _laeuft[_index]
	_player.play()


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
					liste.append(mp3)
	if liste.is_empty():
		var schleife := Ton.strom("SFX_Radio_" + sender, true)
		if schleife != null:
			liste.append(schleife)
	_titel[sender] = liste
	return liste
