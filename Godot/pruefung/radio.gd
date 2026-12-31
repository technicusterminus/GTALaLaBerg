extends SceneTree
## Godot --headless --path Godot -s res://pruefung/radio.gd -- --testkonto
## Radio ohne Stadt: Eilmeldung unterbricht, Titel geht weiter, Dauerfeuer schiebt nichts hinaus.
var _fehler := 0


func _initialize() -> void:
	_los.call_deferred()


func _soll(name: String, ok: bool) -> void:
	print("RADIOTEST %s ok=%s" % [name, ok])
	if not ok: _fehler += 1


func _los() -> void:
	var r: Node = load("res://scripts/radio.gd").new()
	root.add_child(r)
	for i in 4:
		r.nummer = i+1
		r.fahrt(true)
		var datei: String = r._player.stream.get_meta("datei", "") if r._player.stream else ""
		var anfang: String = ["Blasmusik_an_cd07.ogg", "Klassik_an_be22.ogg", "Lech_an_0c0e.ogg", "Elektronische-Nachtfahrt_an_3e02.ogg"][i]
		_soll("Einstieg_%d_%s" % [i+1, datei], datei==anfang and r.laeuft() and r._zwischen)
		r.fahrt(false)
	r.nummer = 3
	r.fahrt(true)
	if r._zwischen: r._fertig()
	await process_frame
	var titel: AudioStream = r._player.stream
	r._player.seek(30.0)
	r.ereignis("panzer")
	_soll("nicht_sofort", not r.unterbrich())
	for i in 3:
		r._ereignis_zeit -= 5.0
		r.ereignis("panzer")
		r.ereignis("schiesserei")
	_soll("unterbricht", r.unterbrich() and r._player.stream != titel and r._zwischen)
	_soll("stelle_gemerkt", r._titel_ab > 29.0)
	_soll("gleiche_meldung_gesperrt", _gesperrt(r))
	r._fertig()
	await process_frame
	_soll("titel_geht_weiter", r._player.stream == titel and r._player.get_playback_position() > 29.0)
	r._ereignis = ""
	r.ereignis("schiesserei")
	r.ereignis("verfolgung")
	_soll("verfolgung_geht_vor", r._ereignis == "verfolgung")
	r._ereignis_zeit -= 200.0
	_soll("verfaellt", not r.unterbrich())
	r._ereignis = ""
	# Hundert Übergänge: nie zweimal dasselbe, nie eine leere Pause, Lautstärke immer angeglichen.
	var vorher: String = ""
	var doppelt := 0
	var stumm := 0
	var ohne := 0
	var gesprochen := 0
	for i in 100:
		r._fertig()
		var n: String = r._player.stream.get_meta("datei", "")
		doppelt += 1 if n == vorher else 0
		stumm += 0 if r._player.playing else 1
		ohne += 0 if r._pegel.has(n) else 1
		gesprochen += 1 if r._zwischen else 0
		vorher = n
	_soll("uebergaenge_doppelt=%d_stumm=%d_ohne_pegel=%d_gesprochen=%d" % [doppelt, stumm, ohne, gesprochen],
			doppelt == 0 and stumm == 0 and ohne == 0 and gesprochen > 30)
	r.fahrt(false)
	_soll("aussteigen_still", not r._player.playing)
	print("RADIOTEST_ENDE ok=%s" % (_fehler == 0))
	quit(_fehler)


func _gesperrt(r: Node) -> bool:
	r.ereignis("panzer")
	return r._ereignis == ""
