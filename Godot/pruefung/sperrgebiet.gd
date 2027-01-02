extends RefCounted
const Hof := preload("res://scripts/westhof.gd")
const Alarm := preload("res://scripts/sperrgebiet.gd")
const Feld := preload("res://scripts/vorfeld.gd")
const Staffel := preload("res://scripts/staffel.gd")


static func pruefe(welt: Node3D) -> Dictionary:
	var p := {}
	var flaeche := 0.0
	for r: Rect2 in Hof.FELDER: flaeche += r.get_area()
	p.westhof_flaeche = flaeche>Hof.HOF.get_area()*2.0
	p.westhof_grenze = Alarm.innen(Vector3(15.99,0,2)) and not Alarm.innen(Vector3(16,0,2)) \
			and not Alarm.innen(Vector3(26,0,2)) and not Alarm.innen(Vector3(11,0,-85)) \
			and Alarm.innen(Feld.START) and not Alarm.innen(Feld.START+Vector3.UP*25)
	var raum := welt.get_world_3d().direct_space_state
	p.westhof_werft = _gang(raum,Vector3(-102,2.1,7),Vector3(-120,2.1,7))
	p.westhof_ausgabe = _gang(raum,Vector3(-66,1.3,3),Alarm.LAGER+Vector3.UP*1.3)
	p.westhof_panzer = true
	for i in 2:
		var wagen := welt.get_node_or_null("Kette%d"%(i+1)) as Sonderfahrzeug
		p.westhof_panzer = p.westhof_panzer and wagen!=null and wagen.art==Sonderfahrzeug.Art.PANZER \
				and not wagen.gesperrt_fuer_spieler() and wagen.position_jetzt().distance_to(Hof.ORT+Feld.PANZER[i])<0.08
	var namen := {}
	for i in 9:
		var f := welt.get_node_or_null("Staffel%d"%i) as Staffel
		var schluessel := "staffel_start_%d"%i
		p[schluessel] = false
		if f==null: continue
		var gross := i==Staffel.GROSS
		namen[f.bezeichnung()] = true
		var start := f.position_jetzt()
		var soll: Vector3 = Feld.START if gross else Feld.STAND[i if i<6 else i-1]
		var platz := f.einstiegsabstand(f.ausstiegspunkt())<9.0 and f.einstiegsabstand(start+Vector3.UP*14)>9.0
		if gross:
			var zelle := f._koerper.get_node("Zelle") as MeshInstance3D
			var masse := zelle.get_aabb().size
			p.b52_abmessungen = absf(masse.z-56.4)<0.2 and absf(masse.x-48.5)<0.5
			p.b52_motoren = f._koerper.find_children("Turbine*","MeshInstance3D",false,false).size()==8
			p.b52_bug = f.einstiegsabstand(start+f.vorwaerts()*17.4+f.rechts()*2.7)<0.1
			print("B52 Rumpf mit Tragflächen ",masse," Fläche Westhof ",flaeche)
		# Mit dem echten Kollisionskörper durch die Startgasse bis zum Abheben.
		var lauf: float = Staffel.FLUG[i].x*Staffel.FLUG[i].x/(2.0*Staffel.FLUG[i].y)+0.55
		var frei := not f.test_move(f.global_transform,f.vorwaerts()*lauf,null,0.005,true)
		p[schluessel] = frei and platz and start.distance_to(Hof.ORT+soll)<0.05 and not f.gesperrt_fuer_spieler() and not f.feuern()
	p.staffel_vielfalt = namen.size()==9
	var z := welt.get_node_or_null("Zeppelin") as Sonderfahrzeug
	p.zeppelin_frei = z!=null and z.is_in_group("luftschiff") and not z.gesperrt_fuer_spieler() \
			and not z.test_move(z.global_transform,Vector3.UP*18,null,0.005,true)
	p.westhof_sport = Alarm.innen(Vector3(-198,0.9,162)) and _gang(raum,Vector3(-169,2,162),Vector3(-226,2,162))
	p.westhof_bunker = _gang(raum,Vector3(-150,2.1,116),Vector3(-116,2.1,116)) \
			and _gang(raum,Vector3(-150,2.1,151.5),Vector3(-112,2.1,151.5))
	p.westhof_wohnweg = _gang(raum,Vector3(-156,2.1,59),Vector3(-214,2.1,59))
	p.westhof_ellighofen = Hof.ORT.distance_to(Karte.ORTE.Ellighofen)<720.0 and Hof.ORT.z<Karte.ORTE.Ellighofen.z \
			and not Alarm.innen(Vector3(-1683,28.5,230)-Hof.ORT)
	_torprobe(welt,p)
	return p


## Eigene Leitstelle und eigener Fokus. Der laufende Spielstand und die
## bereits im Einsatz befindlichen Beamten dürfen sich nicht ändern.
static func _torprobe(welt: Node3D,p: Dictionary) -> void:
	var probe := Node3D.new()
	welt.add_child(probe)
	var l := Polizei.new()
	l.fokus = probe
	var bereich := Alarm.new()
	bereich.leitstelle = l
	probe.add_child(bereich)
	probe.global_position = Hof.ORT+Vector3(24,0.4,2)
	bereich._physics_process(1.0/60)
	p.westhof_posten = l.sterne==0 and bereich._wachen.size()==2
	var erste := bereich._wachen.duplicate()
	# Nur das Ziel versetzen, nicht die Posten.
	var ziel := Node3D.new()
	welt.add_child(ziel)
	l.fokus = ziel
	ziel.global_position = Hof.ORT+Vector3(15.8,0.3,2)
	bereich._physics_process(1.0/60)
	p.westhof_alarm = l.sterne==5 and bereich._wachen.size()==4 and erste.all(func(w): return w in bereich._wachen)
	ziel.global_position.x += 3.0
	bereich._physics_process(1.0/60)
	ziel.global_position.x -= 3.0
	bereich._physics_process(1.0/60)
	p.westhof_keine_dopplung = bereich._wachen.size()==4 and bereich._wachen.all(func(w): return w.militaer and w.is_physics_processing())
	probe.free()
	ziel.free()
	l.free()


static func _gang(raum: PhysicsDirectSpaceState3D,a:Vector3,b:Vector3) -> bool:
	return raum.intersect_ray(PhysicsRayQueryParameters3D.create(Hof.ORT+a,Hof.ORT+b,1)).is_empty()
