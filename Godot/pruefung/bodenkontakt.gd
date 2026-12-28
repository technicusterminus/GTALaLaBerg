extends "res://pruefung/alltagstest.gd"
## Kontrollfahrt mit den echten Verkehrsobjekten. Schreibt nur Protokoll und
## Bilder, versetzt keine Fahrzeuge und löst die Parkausrichtung nie selbst aus.

const ORTE := [
	["Klinikum", Vector3(-1672.1, 28.55, 145.3)],
	["Nordhang", Vector3(-432.5, 22.24, 1014.95)],
	["Arnold", Vector3(-721.868, 18.99, 626.843)],
	["Bruecke", Vector3(-151.7, 7.0, 232.0)],
	["Osthang", Vector3(139.673,47.78,-389.041)],
	["Nordfahrt", Vector3(-571.51, 16.60, -834.90)],
	["Fassade", Vector3(-432.889, 10.38, -381.445)],
]
const SOCKEL := {
	"Osthang":"Wand/S_P0_N1/114/113/0",
	"Arnold":"Wand/S_N2_P1/198/0/1",
	"Fassade":"Wand/S_N1_N1/101/0/1",
}
var _ids := {}
var _kamera := Camera3D.new()
var _ort := ""
var _zeilen: Array[Dictionary] = []
var _fahrten := {}
var _parker := 0
var _fahrproben := 0
var _bewegte := 0
var _gefaelle := 0


func _lauf() -> void:
	var args := OS.get_cmdline_user_args()
	if not ("--testkonto" in args and "--kein-mausfang" in args):
		quit(1)
		return
	create_timer(220.0, true, false, true).timeout.connect(func():
		print("BODEN Zeitgrenze ok=false")
		quit(1))
	var daten = JSON.parse_string(FileAccess.get_file_as_string("res://daten/verkehr.json"))
	for i in daten.geparkt.size():
		var p = daten.geparkt[i]
		_ids[Vector2i(p.x,p.y)] = "Park/" + str(i)
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	welt = current_scene
	welt.drehbuch.automatisch = false
	while welt.auto == null: await physics_frame
	welt.add_child(_kamera)
	welt.hud.hide()
	welt.karte.hide()
	for eintrag in ORTE:
		await _halt(eintrag[0],eintrag[1])
	# Falls zufällig gerade niemand an den sechs Orten vorbeifuhr,
	# der ersten fahrenden Linie folgen. Das Auto selbst bleibt auf der Route.
	if _bewegte == 0:
		for auto in welt.verkehr.autos:
			if is_instance_valid(auto) and auto._geschwindigkeit.length() > 2.0 and auto._raeder.size() >= 4:
				var voraus: Vector3 = auto.global_position + auto._geschwindigkeit*2.0
				await _halt("Verkehr",voraus)
				break
	_pruefe("Bewegte_Raeder", _bewegte > 0, _bewegte)
	_pruefe("Radproben_Park", _parker > 0, _parker)
	_pruefe("Radproben_Fahrt", _fahrproben > 0, _fahrproben)
	_pruefe("Gefaelle", _gefaelle > 0, _gefaelle)
	_pruefe("Maus", Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, Input.mouse_mode)
	if not bild.is_empty():
		var datei := FileAccess.open(bild+"Bodenkontakt.json",FileAccess.WRITE)
		_pruefe("Bericht",datei != null,bild)
		if datei != null:
			datei.store_string(JSON.stringify(_zeilen,"  "))
			datei.close()
	for i in 450:
		await physics_frame
		if i >= 20 and welt.stadt._in_arbeit.is_empty(): break
	print("BODEN_ENDE zeilen=",_zeilen.size()," fehler=",fehler)
	quit(0 if fehler == 0 else 1)


func _halt(name: String, ort: Vector3) -> void:
	_ort = name
	# Neben dem Messpunkt bleiben, damit die Spielfigur die Probe nicht verdeckt.
	await welt._gehe_zu(ort + Vector3(3.0,0,1.5))
	_kamera.global_position = ort + Vector3(7,4.5,6)
	_kamera.look_at(ort)
	_kamera.make_current()
	for i in 600:
		await physics_frame
		if i >= 100 and welt.stadt._in_arbeit.is_empty(): break
	var sektor: String = welt.stadt.eintrag_fuer(ort).get("id","")
	_pruefe("Geladen_"+name, not sektor.is_empty() and welt.stadt.ist_geladen(sektor), sektor)
	var boden := _strahl(ort, 32.0)
	var id: String = SOCKEL.get(name,"Probe/"+name)
	if name == "Nordfahrt": id = "Route/13/409"
	_melde(id, ort, boden, "Sockelunterkante vor Zusatzbauteilen" if name in SOCKEL else "Bezugspunkt")
	_pruefe("Boden_"+name, not boden.is_empty(), boden.get("position"))
	if name == "Bruecke" and not boden.is_empty():
		_pruefe("Brueckendeck",absf(boden.position.y-6.7)<0.4,boden.position)
	if not boden.is_empty():
		_kamera.look_at(boden.position+Vector3.UP)
	var vor := _parker
	var fahrten := _fahrproben
	_parkprobe(ort)
	_fahrten.clear()
	for i in 8:
		await _warte(10)
		_fahrtprobe(ort)
	_parkprobe(ort)
	if name=="Nordhang":
		_pruefe("Nordhang_Stellplaetze", _parker>vor,_parker-vor)
	print("BODEN ",name," parker=",_parker-vor," fahrproben=",_fahrproben-fahrten)
	if not bild.is_empty():
		await RenderingServer.frame_post_draw
		var rc := root.get_texture().get_image().save_png(bild+"Boden"+name+".png")
		_pruefe("Bild_"+name,rc==OK,rc)


func _strahl(p: Vector3, tiefe := 9.0) -> Dictionary:
	# Die erste tragfähige Oberfläche unter dem Rad zählt, einschließlich
	# höherer Fahrbahnen. Hindernisse und andere Fahrzeuge nicht durchmessen.
	var q := PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.55,p-Vector3.UP*tiefe,1,[welt.spieler.get_rid()])
	var hit := _kamera.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.y<0.7:
		return {}
	return hit


func _melde(id: String, p: Vector3, hit: Dictionary, text: String) -> void:
	var eintrag := {"ort":_ort,"id":id,"xyz":[p.x,p.y,p.z],"befund":text,"bild":Engine.get_physics_frames()}
	if not hit.is_empty():
		eintrag["abstand_m"] = p.y-hit.position.y
		eintrag["normal_y"] = hit.normal.y
		eintrag["koerper"] = str(hit.collider.get_path())
		if hit.normal.y<0.999: _gefaelle+=1
	else:
		eintrag["befund"] = text+" · keine eindeutige tragfähige Fläche"
	_zeilen.append(eintrag)
	if hit.is_empty() or absf(p.y-hit.position.y)>.15:
		print("BODEN_FUND ",JSON.stringify(eintrag))


func _parkprobe(ort: Vector3) -> void:
	for liste: Array in welt.verkehr.parkfelder.values():
		for p: Dictionary in liste:
			if p.frei: continue
			var lage: Transform3D = p.lage
			var mitte := lage.origin
			if mitte.distance_to(ort)>50: continue
			var nr: String = _ids.get(Vector2i(roundi(mitte.x*100),roundi(mitte.z*100)),"Park/"+str(Vector2(mitte.x,mitte.z)))
			var huelle: bool = is_instance_valid(p.ziel) and p.ziel.is_inside_tree() and p.ziel.collision_layer!=0 and p.ziel.global_transform.is_equal_approx(lage)
			if not huelle:
				_pruefe("Huelle_"+nr,false,mitte)
			var raeder := Wagenmesh.radlagen(p.modell)
			for i in raeder.size():
				var rad: Vector4 = raeder[i]
				var fuss := lage * Vector3(rad.x,rad.y-rad.w,rad.z)
				var hit := _strahl(fuss)
				var text := "Parkplatz ausgerichtet" if p.get("geprueft",false) else "Ausrichtung ausstehend"
				_melde(nr+"/Rad/"+str(i),fuss,hit,text)
				if not hit.is_empty(): _parker+=1


func _fahrtprobe(ort: Vector3) -> void:
	for i in welt.verkehr.autos.size():
		var a = welt.verkehr.autos[i]
		if not is_instance_valid(a) or a.global_position.distance_to(ort)>60: continue
		for j in mini(a._raeder.size(),a._lagen.size()):
			var rad: MeshInstance3D = a._raeder[j]
			if not rad.is_visible_in_tree(): continue
			var fuss := rad.global_position-Vector3.UP*float(a._lagen[j].w)
			var hit := _strahl(fuss)
			var nr := "Route/%d/Rad/%d" % [i,j]
			var frei: bool = not hit.is_empty() and fuss.y-hit.position.y>.15
			_fahrten[nr] = int(_fahrten.get(nr,0))+1 if frei else 0
			var text := "Wiederholt über Boden" if _fahrten[nr]>=3 else "Fahrt mit Federweg"
			_melde(nr,fuss,hit,text)
			if not hit.is_empty():
				_fahrproben += 1
				if a._geschwindigkeit.length()>1.0 and a._raeder.size()>=4:
					_bewegte += 1
