extends RefCounted
## Westhof an der nördlichen Zufahrt nach Ellighofen.
const HOF := preload("res://scripts/westhof.gd")
const ORT := HOF.ORT
const POSTEN := Vector3(12,0,2)
const HALLE := Vector3(-32,0,2)


static func stelle(welt: Node3D) -> Sonderfahrzeug:
	var platz := HOF.new()
	platz.name = "Westhof"
	platz.position = ORT
	welt.add_child(platz)
	platz.baue()
	var heli := Sonderfahrzeug.new()
	heli.name = "Milan"
	heli.art = Sonderfahrzeug.Art.KAMPFHELI
	welt.add_child(heli)
	heli.setze_lage(ORT + Vector3.UP*0.02, -0.55)
	_rollfeld(welt)
	_dienstweg(platz)
	return heli


static func _rollfeld(welt: Node3D) -> void:
	const Feld := preload("res://scripts/vorfeld.gd")
	for i in Feld.STAND.size()+1:
		var flieger := preload("res://scripts/staffel.gd").new()
		flieger.typ = i
		flieger.name = "Staffel%d" % i
		welt.add_child(flieger)
		var gross := i==flieger.GROSS
		var p: Vector3 = Feld.START if gross else Feld.STAND[i if i<6 else i-1]
		flieger.setze_lage(ORT+p+Vector3.UP*0.03,-PI/2 if gross else PI/2)
	var schiff := preload("res://scripts/luftschiff.gd").new()
	schiff.name = "Zeppelin"
	welt.add_child(schiff)
	schiff.setze_lage(ORT+schiff.LIEGEPLATZ,PI/2)
	var jet := preload("res://scripts/duese.gd").new()
	jet.name = "Weihe"
	welt.add_child(jet)
	jet.setze_lage(ORT+Feld.JET+Vector3.UP*0.03,0.0)
	for i in Feld.PANZER.size():
		var wagen := Sonderfahrzeug.new()
		wagen.art = Sonderfahrzeug.Art.PANZER
		wagen.dienstwagen = true
		wagen.name = "Kette%d" % (i+1)
		welt.add_child(wagen)
		wagen.setze_lage(ORT+Feld.PANZER[i]+Vector3.UP*0.03,0.0)


static func _ecken(feld: Rect2) -> PackedVector3Array:
	var a := feld.position
	var b := feld.end
	return PackedVector3Array([Vector3(a.x,0,a.y),Vector3(b.x,0,a.y),Vector3(b.x,0,b.y),Vector3(a.x,0,b.y)])


## Recast rechnet einmal aus den Kollisionsmaßen der Kaserne. Der Weg bleibt
## gültig, wenn der Heli startet. Der Rotorkreis bleibt für die Rückkehr frei.
static func _dienstweg(platz: Node3D) -> void:
	var daten := NavigationMeshSourceGeometryData3D.new()
	var p := _ecken(HOF.HOF)
	daten.add_faces(PackedVector3Array([p[0],p[1],p[2],p[0],p[2],p[3]]),Transform3D.IDENTITY)
	for sperre: AABB in platz.sperren:
		var r := Rect2(sperre.position.x,sperre.position.z,sperre.size.x,sperre.size.z)
		if not r.intersects(HOF.HOF): continue
		daten.add_projected_obstruction(_ecken(r),-1.0,4.0,false)
	var kreis := PackedVector3Array()
	for i in 32:
		var winkel := TAU*i/32
		kreis.append(Vector3(cos(winkel),0,sin(winkel))*9.8)
	daten.add_projected_obstruction(kreis,-1.0,4.0,false)
	var netz := NavigationMesh.new()
	netz.agent_radius = 0.75
	netz.agent_height = 2.0
	netz.agent_max_climb = 0.25
	NavigationServer3D.bake_from_source_geometry_data(netz,daten)
	if netz.get_polygon_count() == 0:
		push_error("Westhof ohne begehbare Flächen")
		return
	var karte := NavigationServer3D.map_create()
	var bezirk := NavigationServer3D.region_create()
	NavigationServer3D.map_set_use_async_iterations(karte,false)
	NavigationServer3D.region_set_map(bezirk,karte)
	NavigationServer3D.region_set_navigation_layers(bezirk,1)
	NavigationServer3D.region_set_enabled(bezirk,true)
	NavigationServer3D.region_set_navigation_mesh(bezirk,netz)
	NavigationServer3D.map_set_active(karte,true)
	var baum := platz.get_tree()
	for i in 24:
		await baum.physics_frame
		if NavigationServer3D.map_get_iteration_id(karte) > 0 and NavigationServer3D.map_get_closest_point_owner(karte,POSTEN) == bezirk:
			break
	var weg := NavigationServer3D.map_get_path(karte,POSTEN,HALLE,true)
	NavigationServer3D.free_rid(bezirk)
	NavigationServer3D.free_rid(karte)
	if not is_instance_valid(platz) or not platz.is_inside_tree():
		return
	if weg.size() < 3 or Vector2(weg[-1].x,weg[-1].z).distance_to(Vector2(HALLE.x,HALLE.z)) > 0.1:
		push_error("Westhof ohne Verbindung zwischen Tor und Halle")
		return
	for i in weg.size():
		weg[i] = platz.to_global(Vector3(weg[i].x,0.015,weg[i].z))
	var dienst := Passant.new()
	dienst.name = "Hofdienst"
	dienst.farbe = 3
	dienst.tempo_ms = 1.24
	dienst.weg.setze(weg,false)
	platz.get_parent().add_child(dienst)
	print("WESTHOF Polygone=",netz.get_polygon_count()," Wegpunkte=",weg.size())
