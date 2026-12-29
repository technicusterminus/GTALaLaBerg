extends Node3D
## Kurze Fahrt mit Abfahrt am Klinikum und Ankunft am Vorfeld.
## Während der Reiseblende bleibt die Spielwelt dieselbe.
const STAND := Vector3(-1669.479,28.587,151.206)
const RICHTUNG := Vector3(0.324765,0,0.945795)
const WEG := [STAND,Vector3(-1668.992,28.569,152.624),Vector3(-1668.093,28.542,153.902),
		Vector3(-1667.195,28.59,155.179),Vector3(-1665.997,28.644,156.882),
		Vector3(-1664.218,28.642,159.444),Vector3(-1663.637,28.658,162.35),
		Vector3(-1663.529,28.666,164.348)]
const ZIEL := "Flugplatz Geratshof"
var welt
var wagen: Verkehrsauto
var unterwegs := false
var abgesetzt := false
var _licht: StandardMaterial3D
var _weg := Curve3D.new()


func _ready() -> void:
	welt = get_parent()
	name = "Flugplatztaxi"
	for i in WEG.size():
		var tangente: Vector3 = (WEG[mini(i+1,WEG.size()-1)]-WEG[maxi(0,i-1)]).normalized()*0.49
		_weg.add_point(WEG[i],-tangente,tangente)
	_warten()


func _warten() -> void:
	abgesetzt = false
	wagen = Verkehrsauto.new()
	wagen.name = "Taxi"
	wagen.modell = "city"
	wagen.lack = Color("f5e1b4")
	add_child(wagen)
	wagen.set_physics_process(false)
	wagen.setze_lage(STAND,RICHTUNG)
	wagen._bewege_teile(1.0/60)
	var dach := wagen._aufbau
	const Bau := preload("res://scripts/besorgungen.gd")
	Bau._box(dach,Vector3(-0.15,1.54,0),Vector3(0.27,0.055,0.47),Color("202223"))
	var lampe := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.21,0.19,0.54)
	lampe.mesh = box
	lampe.position = Vector3(-0.15,1.655,0)
	_licht = StandardMaterial3D.new()
	_licht.albedo_color = Color("ffbf23")
	_licht.emission_enabled = true
	_licht.emission = Color("ffad16")
	_licht.emission_energy_multiplier = 0.6
	lampe.material_override = _licht
	dach.add_child(lampe)
	for seite: float in [-1,1]:
		var schild := Label3D.new()
		schild.text = "TAXI"
		schild.font_size = 75
		schild.pixel_size = 0.00225
		schild.outline_size = 0
		schild.modulate = Color("171516")
		schild.position = lampe.position + Vector3.RIGHT*seite*0.108
		schild.rotation.y = seite*PI/2
		dach.add_child(schild)
		for j in 12:
			Bau._box(dach,Vector3(0.99-j*0.18,0.81+(j%2)*0.064,seite*0.828),
					Vector3(0.18,0.062,0.016),Color("28241e"))


func nah() -> bool:
	return not abgesetzt and not unterwegs and is_instance_valid(wagen) and not wagen.ist_ausgeschaltet() \
			and welt.spieler.kann_interagieren() and welt.spieler.global_position.distance_squared_to(STAND)<4.2*4.2


func _process(_delta: float) -> void:
	# Erst außerhalb der Sichtweite wieder für eine zweite Fahrt bereitstellen.
	if abgesetzt and not unterwegs and welt.spieler.global_position.distance_squared_to(STAND)<300.0*300.0:
		wagen.queue_free()
		_warten()


func _fahrt(dauer: float, ankunft: bool) -> void:
	var zeit := 0.0
	var vor := wagen.position_jetzt()
	while zeit < dauer:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		zeit = minf(dauer,zeit+dt)
		var t := zeit/dauer
		var ziel: Vector3
		var blick: Vector3
		if ankunft:
			ziel = welt.sued.piste(18.5*t*(2.0-t),29.0)
			blick = welt.sued._richtung
		else:
			var s := _weg.get_baked_length()*t*t
			ziel = _weg.sample_baked(s,true)
			blick = _weg.sample_baked(s+0.15,true)-_weg.sample_baked(maxf(0,s-0.15),true)
		wagen.setze_lage(ziel,blick)
		wagen._geschwindigkeit = (ziel-vor)/dt
		wagen._bewege_teile(dt)
		vor = ziel
	wagen._geschwindigkeit = Vector3.ZERO


func fahren() -> void:
	if not nah():
		return
	unterwegs = true
	var s: Spieler = welt.spieler
	var f = welt.sued
	var k: Kamera = welt.kamera
	var start: Vector3 = s.global_position
	s.gesperrt = true
	s.aktiv(false)
	_licht.emission_enabled = false
	k.ziel = wagen
	k.ausnehmen(wagen)
	k.abstand_setzen(7.5)
	k.hoehe = 1.7
	k.pitch = -0.19
	k.yaw = -2.35
	k.folge_yaw = -2.81
	var ebene := CanvasLayer.new()
	ebene.layer = 50
	add_child(ebene)
	var blende := ColorRect.new()
	blende.color = Color(0.025,0.034,0.05,0.0)
	blende.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ebene.add_child(blende)
	blende.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _fahrt(3.35,false)
	await create_tween().tween_property(blende,"color:a",1.0,0.31).finished
	f.laeuft = true
	f._lade(f._ecke(f.START))
	await get_tree().physics_frame
	f.aufbauen()
	f.bereit = true
	var ziel: Vector3 = f.piste(18.5,26.8)
	var hort: Vector3 = f.piste(0,29)
	wagen.setze_lage(hort,f._richtung)
	s.global_position = hort
	k.global_position = hort+Vector3.UP*1.7
	k.yaw = f.GIER-PI/2+0.55
	k.folge_yaw = f.GIER-PI/2
	f.laeuft = false
	for i in 12:
		await get_tree().physics_frame
	var q := PhysicsRayQueryParameters3D.create(ziel+Vector3.UP*1.5,ziel-Vector3.UP*1.5,1,[wagen.get_rid()])
	var boden := get_world_3d().direct_space_state.intersect_ray(q)
	if not boden.is_empty():
		create_tween().tween_property(blende,"color:a",0.0,0.42)
		await _fahrt(4.0,true)
		abgesetzt = true
		s.global_position = boden.position+Vector3.UP*0.08
	else:
		wagen.setze_lage(STAND,RICHTUNG)
		s.global_position = start
		_licht.emission_enabled = true
	s.gesperrt = false
	s.aktiv(true)
	k.ziel = s
	k.ausnehmen(s)
	k.hoehe = s.augenhoehe
	k.abstand_setzen(4.5)
	k.folge_yaw = NAN
	k.yaw = -0.87 if abgesetzt else 0.0
	k.pitch = -0.15
	k.global_position = s.global_position+Vector3.UP*k.hoehe
	ebene.queue_free()
	unterwegs = false
	Schaden.rueckmeldung(get_tree(),"Flugplatz Geratshof · F zur roten Schulmaschine" if abgesetzt else "Vorfeld nicht befahrbar · zurück am Klinikum")
