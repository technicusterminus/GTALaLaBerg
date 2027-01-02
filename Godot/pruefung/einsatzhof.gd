extends RefCounted
const Hof := preload("res://scripts/einsatzhof.gd")


class Ziel extends StaticBody3D:
	var schaden := 0.0

	func verletze(wert: float, _richtung: Vector3, _art: Schaden.Art) -> void:
		schaden += wert


static func pruefe(welt: Node3D) -> Dictionary:
	var heli := welt.get_node_or_null("Milan") as Sonderfahrzeug
	var platz := welt.get_node_or_null("Westhof")
	var post := welt.get_node_or_null("Hofdienst") as Passant
	var plan := {"milan_vorhanden":heli!=null and platz!=null, "westhof_dienst":post!=null}
	if not plan.milan_vorhanden:
		return plan
	var raum := welt.get_world_3d().direct_space_state
	var start := heli.position_jetzt()
	var boden := raum.intersect_ray(PhysicsRayQueryParameters3D.create(start+Vector3.UP,start-Vector3.UP,1,[heli.get_rid()]))
	plan.milan_stand = start.distance_to(Hof.ORT) < 0.05 and not boden.is_empty() and absf(boden.position.y-start.y) < 0.04
	plan.milan_frei = heli.art == Sonderfahrzeug.Art.KAMPFHELI and not heli.gesperrt_fuer_spieler() and not heli.feuern()
	plan.milan_modell = heli._modelle.size()==3 and heli._dreher.get_child_count()==1 and heli._heck.get_child_count()==1
	plan.milan_tor_zu_eng = heli.rotor_frei(start) and not heli.rotor_frei(Hof.ORT+Vector3(16,0,2))
	plan.milan_halle_frei = heli.rotor_frei(Hof.ORT+Vector3(-26,0,2))
	var tor := Hof.ORT+Vector3(26,1.3,2)
	var weg := PhysicsRayQueryParameters3D.create(tor,Hof.ORT+Vector3(4,1.3,2),1)
	if post != null:
		weg.exclude = [post.get_rid()]
		var route := post.weg.route
		var abstand := INF
		for i in range(1,route.size()):
			var nah := Geometry3D.get_closest_point_to_segment(Hof.ORT,route[i-1],route[i])
			abstand = minf(abstand,nah.distance_to(Hof.ORT))
		plan.westhof_umweg = route.size()>2 and abstand>9.8 and route[0].distance_to(Hof.ORT+Hof.POSTEN)<0.05 and route[-1].distance_to(Hof.ORT+Hof.HALLE)<0.05
		print("WESTHOF Rotorkreis Abstand ", abstand)
	plan.westhof_tor = raum.intersect_ray(weg).is_empty()
	var sprung := 0.0
	var alt := Hof.ORT.y
	for i in 49:
		var ort := Hof.ORT+Vector3(16+i*0.25,1.3,2)
		var pfad := PhysicsRayQueryParameters3D.create(ort,ort-Vector3.UP*2.0,1)
		pfad.exclude = weg.exclude
		var rand := raum.intersect_ray(pfad)
		if rand.is_empty():
			sprung = INF
			break
		sprung = maxf(sprung,absf(rand.position.y-alt))
		alt = rand.position.y
	plan.westhof_rampe = sprung < 0.03 and absf(alt-Hof.ORT.y-0.466)<0.02
	var gruen := {}
	for sorte: String in ["gras","blume","decker","unkraut","laub"]:
		for punkt: Vector2 in [Vector2(0,0),Vector2(-45,16),Vector2(16,-2),Vector2(27.9,5.9),Vector2(22,2),Vector2(25,-3),Vector2(25,7)]:
			var ort := Hof.ORT+Vector3(punkt.x,0,punkt.y)
			Gras._lege(gruen,sorte,Transform3D(Basis.IDENTITY,ort),Color.WHITE)
	plan.westhof_gruen = gruen.size()==5
	for sorte: String in gruen:
		var stellen: Array = gruen[sorte][0]
		plan.westhof_gruen = plan.westhof_gruen and stellen.size()==2 and stellen[0].origin.z==Hof.ORT.z-3 and stellen[1].origin.z==Hof.ORT.z+7
	var baum := welt.get_tree()
	var blick := welt.get_viewport().get_camera_3d()
	var pruefstand := Node3D.new()
	welt.add_child(pruefstand)
	var pilot := Node3D.new()
	pruefstand.add_child(pilot)
	var kamera := Kamera.new()
	pruefstand.add_child(kamera)
	kamera.set_process(false)
	kamera.yaw = -PI/2
	kamera.pitch = 0.0
	if blick:
		blick.make_current()
	var sockel := StaticBody3D.new()
	pruefstand.add_child(sockel)
	var punkt := Vector3(0,825,0)
	_quader(sockel,punkt-Vector3.UP,Vector3(50,2,20))
	var scheibe := Ziel.new()
	pruefstand.add_child(scheibe)
	_quader(scheibe,punkt+Vector3(20,6,0),Vector3(0.5,2,2))
	scheibe.add_to_group("verletzbar")
	var test := Sonderfahrzeug.new()
	test.art = Sonderfahrzeug.Art.KAMPFHELI
	pruefstand.add_child(test)
	test.setze_lage(punkt,0.0)
	test.kamera = kamera
	test.setze_fahrer(pilot)
	test.test_steuerung(0,0,0)
	for i in 4:
		await baum.physics_frame
	plan.milan_bodensperre = not test.feuern() and test._flughoehe < 0.05
	var rotor := test._dreher.rotation.y
	var heck := test._heck.rotation.z
	test.test_steuerung(0,0,1.0)
	for i in 49:
		await baum.physics_frame
	plan.milan_start = test._flughoehe>3.0 and not test.aussteigen_hinweis().is_empty()
	plan.milan_rotoren = not is_equal_approx(rotor,test._dreher.rotation.y) and not is_equal_approx(heck,test._heck.rotation.z)
	kamera._kamera.look_at_from_position(punkt+Vector3(-10,6,0),scheibe.global_position)
	test.gesperrt = true
	plan.milan_filmsperre = not test.feuern()
	test.gesperrt = false
	plan.milan_salven = test.feuern() and not test.feuern() and test.schuesse==1
	test.test_steuerung(0,0,-1.0)
	for i in 175:
		await baum.physics_frame
		if test._flughoehe < 0.01:
			break
	plan.milan_treffer = scheibe.schaden > 0.0 and test.leben == test.voll
	plan.milan_landung = test._flughoehe<0.03 and test.aussteigen_hinweis().is_empty()
	test.setze_fahrer(null)
	test.verletze(300.0,Vector3.RIGHT,Schaden.Art.SPRENGUNG)
	plan.milan_ausfall = test.kaputt and not test.feuern()
	pruefstand.free()
	return plan


static func _quader(teil: StaticBody3D,ort: Vector3,masse: Vector3) -> void:
	var form := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = masse
	form.shape = box
	teil.add_child(form)
	teil.global_position = ort
