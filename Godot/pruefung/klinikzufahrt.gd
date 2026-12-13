extends SceneTree
## Zwei benachbarte Pflanzkandidaten an der Klinikzufahrt, einer auf Asphalt,
## der andere auf der Grüninsel. Kollision allein erkennt diesen Unterschied nicht.
const SPUR := Vector3(-1669.509, 28.73, 138.785)
const GRUENINSEL := Vector3(-1669.166, 28.59, 128.926)

func _initialize() -> void:
	_pruefe.call_deferred()


func _pruefe() -> void:
	var kamera := Camera3D.new()
	root.add_child(kamera)
	kamera.position = SPUR + Vector3.UP * 2.0
	var stadt := Stadt.new()
	stadt.fokus = kamera
	root.add_child(stadt)
	var gras := Gras.new()
	gras.stadt = stadt
	root.add_child(gras)
	var id: String = stadt.eintrag_fuer(SPUR).id
	var ende := Time.get_ticks_msec() + 30000
	while not stadt.ist_geladen(id) and Time.get_ticks_msec() < ende:
		await process_frame
	var sektor := stadt.wurzel_von(id)
	var ok := sektor != null and Gras.auf_fahrbahn(sektor, SPUR) \
			and not Gras.auf_fahrbahn(sektor, GRUENINSEL) \
			and not Gras.auf_fahrbahn(sektor, SPUR + Vector3.UP * 5.0)
	print("KLINIKZUFAHRT Asphalt, Grüninsel und Höhe ok=", ok)
	# Keine neuen Aufträge starten, solange die letzte Grasfläche und die
	# benachbarten Sektoren noch auf ihren nächsten Frame warten.
	gras.set_process(false)
	stadt.fokus = null
	var frist := Time.get_ticks_msec() + 15000
	while gras._zelle_im_aufbau or not stadt._in_arbeit.is_empty():
		if Time.get_ticks_msec() >= frist:
			printerr("KLINIKZUFAHRT Ladeaufträge noch aktiv")
			ok = false
			break
		await process_frame
	gras.queue_free()
	stadt.queue_free()
	kamera.queue_free()
	await process_frame
	quit(0 if ok else 1)
