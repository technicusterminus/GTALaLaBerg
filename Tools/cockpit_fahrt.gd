extends "res://scripts/welt.gd"

var bestanden := true
var fotos := {}

# Die allgemeine Fotofunktion liest alle Meshes zur Dreiecksstatistik aus.
# Hier nur den Frame kopieren und PNG-Kompression bis zum Ende aufschieben.
func _aufnahme(phase: String) -> void:
	if not _bildpfad.is_empty():
		fotos[phase] = get_viewport().get_texture().get_image()


func _foto_ablauf() -> void:
	var ende := Time.get_ticks_msec()+120000
	while auto == null or not stadt.umgebung_geladen():
		if Time.get_ticks_msec()>ende:
			push_error("Startsektoren nicht geladen")
			get_tree().quit(1)
			return
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	_steige_ein(auto)
	var taste := InputEventAction.new()
	taste.action = "cockpit"
	taste.pressed = true
	_unhandled_input(taste)
	if not is_instance_valid(cockpit) or not cockpit.spiegel.is_inside_tree():
		push_error("Cockpit oder Spiegel fehlt")
		get_tree().quit(1)
		return
	karte.schalte_vollkarte(true)
	var klick := InputEventMouseButton.new()
	klick.position = karte._gross.size*0.5
	klick.button_index = MOUSE_BUTTON_LEFT
	klick.pressed = true
	karte._gross.gui_input.emit(klick)
	karte.schalte_vollkarte(false)
	await get_tree().create_timer(2.0).timeout
	await _messen("stand",3000)
	var vorher := cockpit.spiegel.get_texture().get_image()
	_aufnahme("stand")
	await get_tree().create_timer(0.5).timeout
	var start := auto.global_position
	Input.action_press("rueckwaerts",0.65)
	await _messen("zurueck",4600)
	Input.action_release("rueckwaerts")
	var weg := start.distance_to(auto.global_position)
	Input.action_press("handbremse")
	await get_tree().create_timer(1.5).timeout
	Input.action_release("handbremse")
	var nachher := cockpit.spiegel.get_texture().get_image()
	var bewegt := vorher.get_data()!=nachher.get_data()
	_aufnahme("zurueck")
	await get_tree().create_timer(0.5).timeout
	Input.action_press("vorwaerts")
	await _messen("vor",2500)
	Input.action_release("vorwaerts")
	_aufnahme("fahrt")
	var tacho := cockpit.kmh
	var route := cockpit.route.size()
	bestanden = bestanden and bewegt and weg>5 and route>2 and tacho>2 and absf(tacho-auto.tempo_ms*3.6)<4
	_unhandled_input(taste)
	_aussteigen()
	bestanden = bestanden and cockpit==null
	print("COCKPIT weg=",weg," spiegel=",bewegt," kmh=",tacho," route=",route," ok=",bestanden)
	for phase in fotos:
		var bild: Image = fotos[phase]
		if bild.save_png(_bildpfad.replace(".png","_"+phase+".png")) != OK:
			bestanden = false
	get_tree().quit(0 if bestanden else 1)

func _messen(phase: String, ms: int) -> void:
	var port := get_viewport()
	await get_tree().process_frame
	var start := Time.get_ticks_usec()
	var zuletzt := start
	var zeiten := PackedInt64Array()
	var spaet := 0
	var skala := 1.0
	while zuletzt-start < ms*1000:
		await get_tree().process_frame
		var jetzt := Time.get_ticks_usec()
		var dauer := jetzt-zuletzt
		zeiten.append(dauer)
		if dauer*30>1000000:
			spaet += 1
		skala = minf(skala,port.scaling_3d_scale)
		zuletzt = jetzt
	zeiten.sort()
	var n := zeiten.size()
	var fps := n*1e6/(zuletzt-start)
	var p99 := zeiten[ceili(n*0.99)-1]*0.001
	print("COCKPIT ",phase," n=",n," fps=",fps," p99_ms=",p99," max_ms=",zeiten[-1]*0.001," spaet=",spaet," skala=",skala)
	bestanden = bestanden and spaet==0 and is_equal_approx(skala,1.0)
