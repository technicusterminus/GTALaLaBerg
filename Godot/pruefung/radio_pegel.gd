extends SceneTree
## Godot --headless --path Godot -s res://pruefung/radio_pegel.gd [-- --schreibe]
## Lädt alle Radioclips und Titel, misst Länge und mittlere Lautstärke (nur hörbare Stellen) und
## prüft die Angleichung in audio/radio_pegel.json. --schreibe legt sie neu an.
const TABELLE := "res://audio/radio_pegel.json"
const ZIEL := -18.0          ## mittlere Lautstärke, auf die alles gebracht wird (dB)
const SPITZE_HOECHSTENS := 5.0 ## der Spieler senkt um 6 dB, darüber würde es übersteuern
const STREUUNG := 4.0


func _initialize() -> void:
	var fehler := 0
	var schreibe := "--schreibe" in OS.get_cmdline_user_args()
	var pegel: Dictionary = {} if schreibe else JSON.parse_string(FileAccess.get_file_as_string(TABELLE))
	for ordner: String in ["daten/radio", "daten/radio_sprache", "audio"]:
		var pfad := ProjectSettings.globalize_path("res://" + ordner)
		for n in DirAccess.get_files_at(pfad):
			if ordner == "audio" and n != "lech_bei_nacht.ogg": continue
			var s: AudioStream = null
			if n.ends_with(".mp3"): s = AudioStreamMP3.load_from_file(pfad + "/" + n)
			elif n.ends_with(".ogg"): s = AudioStreamOggVorbis.load_from_file(pfad + "/" + n)
			else: continue
			if s == null or s.get_length() < 1.0:
				fehler += 1
				print("RADIOPEGEL FEHLER ", n)
				continue
			var m := _pegel(s)
			if schreibe:
				pegel[n] = snappedf(minf(ZIEL - m.x, SPITZE_HOECHSTENS - m.y), 0.1)
			var laut: float = m.x + pegel.get(n, 99.0)
			if absf(laut - ZIEL) > STREUUNG or m.y + pegel.get(n, 99.0) > SPITZE_HOECHSTENS + 0.1:
				fehler += 1
				print("RADIOPEGEL UNPASSEND ", n)
			print("RADIOPEGEL %s %.1f s  %.1f dB, Spitze %.1f, angeglichen %.1f" % [n, s.get_length(), m.x, m.y, laut])
	if schreibe:
		FileAccess.open(TABELLE, FileAccess.WRITE).store_string(JSON.stringify(pegel, "\t") + "\n")
	print("RADIOPEGEL_TEST ok=%s fehler=%d" % [fehler == 0, fehler])
	quit(0 if fehler == 0 else 1)


## (Mittel, Spitze) in dB
func _pegel(s: AudioStream) -> Vector2:
	var p := s.instantiate_playback()
	p.start(0.0)
	var summe := 0.0
	var n := 0
	var spitze := 0.0001
	for block in int(minf(s.get_length(), 20.0) * AudioServer.get_mix_rate() / 4096.0):
		var werte := p.mix_audio(1.0, 4096)
		var q := 0.0
		var m := 0
		for i in range(0, werte.size(), 8):
			spitze = maxf(spitze, maxf(absf(werte[i].x), absf(werte[i].y)))
			q += werte[i].length_squared() * 0.5
			m += 1
		if m > 0 and q / m > 0.0001:
			summe += q / m
			n += 1
	return Vector2(-99.0 if n == 0 else 10.0 * log(summe / n) / log(10.0), linear_to_db(spitze))
