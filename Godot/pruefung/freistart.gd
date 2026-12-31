extends "res://pruefung/alltagstest.gd"
## Start wie in LaLaBerg testen.cmd. Nur für die alte Vergleichsfassung
## wird die automatische Geschichte nach dem Erfassen der Vorgabe angehalten.
const FOTOS := [
	["Gehweg",Vector3(-1677.3,31.0,126.0),Vector3(-1683.51,29.03,119.71)],
	["Einmuendung",Vector3(-1661.4,31.2,172.6),Vector3(-1667.70,29.0,167.65)],
	["Klinik",Vector3(-1651.8,31.4,120.2),Vector3(-1646.80,29.1,112.78)]
]


func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	var vorher := "--vorher" in args
	if not "--testkonto" in args or not "--spielbeginn=frei" in args or not "--kein-mausfang" in args:
		quit(1)
		return
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	var konto = root.get_node("Konto")
	_pruefe("Testkonto",konto._pruefung,konto._pruefung)
	var automatisch: bool = welt.drehbuch.automatisch
	_pruefe("Freistart",not automatisch,automatisch)
	if vorher:
		welt.drehbuch.automatisch = false
	var frist := Time.get_ticks_msec()+120000
	while welt.auto == null and Time.get_ticks_msec()<frist:
		await process_frame
	if welt.auto == null:
		_pruefe("Ladezeit",false,"Kein Spielerauto")
		quit(1)
		return
	var frei := true
	for i in 3*Engine.physics_ticks_per_second:
		await physics_frame
		frei = frei and not welt.spieler.gesperrt and welt.drehbuch._aktiv.is_empty() and not welt.drehbuch.kino.nimmt_eingaben()
	for kind in welt.get_children():
		if kind.get_script() != null and kind.get_script().resource_path.ends_with("/figurenwahl.gd"):
			frei = false
	_pruefe("Ohne_Intro",frei and welt.spieler.kann_interagieren(),frei)
	_pruefe("Geschichte_offen",konto.missionen_zahl()==0,konto.missionen_zahl())
	var start: Vector3 = welt.spieler.global_position
	_pruefe("Klinikum",start.distance_to(Vector3(-1672.1,28.6,145.3))<1.0,start)
	var wurzel := welt.stadt.get_node("S_N4_P0") as Node3D
	frist = Time.get_ticks_msec()+90000
	while (not welt.stadt.umgebung_geladen() or welt.strassenmoebel.auftraege_aktiv>0) and Time.get_ticks_msec()<frist:
		await process_frame
	_pruefe("Geladen",welt.stadt.umgebung_geladen() and welt.strassenmoebel.auftraege_aktiv==0,welt.strassenmoebel.auftraege_aktiv)
	_pruefe_zaeune(wurzel)
	await _foto("Start")
	Input.action_press("vorwaerts")
	await _warte(30)
	Input.action_release("vorwaerts")
	await _warte(20)
	var weg := start.distance_to(welt.spieler.global_position)
	_pruefe("Losgehen",weg>0.8,weg)
	Input.action_press("rueckwaerts")
	await _warte(30)
	Input.action_release("rueckwaerts")
	await _warte(20)
	var rest := start.distance_to(welt.spieler.global_position)
	_pruefe("Rueckweg",rest<0.7,rest)
	welt.hud.hide()
	welt.karte.hide()
	welt.wetter.stunde = 13.0
	welt.wetter.minuten_je_sekunde = 0.0
	welt.wetter.regen = 0.0
	welt.wetter._regen_ziel = 0.0
	welt.wetter._regen_uhr = INF
	welt.wetter.naesse = 0.0
	welt.wetter._stelle()
	var blick := Camera3D.new()
	welt.add_child(blick)
	blick.fov = 54.0
	blick.make_current()
	for punkt: Array in FOTOS:
		blick.global_position = punkt[1]
		blick.look_at(punkt[2])
		await _warte(15)
		await _foto(punkt[0])
	_pruefe("Maus_frei",Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,Input.mouse_mode)
	print("FREISTART Ende vorher=",vorher," fehler=",fehler)
	quit(0 if vorher or fehler==0 else 1)


## Unabhängig vom Platzierungsverfahren alle 2 cm an der gebauten Geometrie
## messen. Bit 1 steht für Fahrbahn, Bit 2 für Gehweg oder Pflaster.
func _pruefe_zaeune(wurzel: Node3D) -> void:
	var raster: Dictionary = wurzel.get_meta("harte_bodenflaechen",{})
	_pruefe("Boden",not raster.is_empty(),raster.size())
	var felder := 0
	var asphalt := 0
	var pflaster := 0
	for teil: MultiMeshInstance3D in wurzel.find_children("*","MultiMeshInstance3D",true,false):
		var mm := teil.multimesh
		if mm==null or mm.mesh==null or mm.mesh!=welt.strassenmoebel._zaun or not teil.is_visible_in_tree():
			continue
		for i in mm.instance_count:
			var lage := teil.global_transform*mm.get_instance_transform(i)
			felder += 1
			var belag := 0
			for j in 301:
				var ort := lage*Vector3(j*0.02-3.0,0,0)
				var p := Vector2(ort.x,ort.z)
				var k := Vector2i(floori(p.x/12.0),floori(p.y/12.0))
				for t: Array in raster.get(k,[]):
					if not t[4] and not t[6]:
						continue
					var d: Vector2 = p-t[0]
					var u := d.dot(t[1])
					var v := d.dot(t[2])
					if u<0 or v<0 or u+v>1:
						continue
					var h: Vector3 = t[5]
					if absf(ort.y-h.x-u*h.y-v*h.z)<0.5:
						belag |= 1 if t[4] else 2
			if belag!=0:
				print("FREISTART Überschneidung ",lage.origin," Belag ",belag)
			asphalt += belag & 1
			pflaster += (belag >> 1) & 1
	_pruefe("Zaunfelder",felder>0,felder)
	_pruefe("Asphalt_frei",asphalt==0,asphalt)
	_pruefe("Pflaster_frei",pflaster==0,pflaster)
