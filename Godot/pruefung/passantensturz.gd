extends RefCounted
## Eigene Prüffläche. Der Kontakt wird ohne Meldung an die Fahndung
## ausgewertet, damit der laufende Einsatz der Spielwelt unverändert bleibt.

class Messwagen extends VehicleBody3D:
	var halbe_huelle := Vector3(0.9,0.45,2.1)


static func pruefe(welt: Node3D) -> Dictionary:
	var baum := welt.get_tree()
	var plan := {}
	var bahn := StaticBody3D.new()
	bahn.top_level = true
	bahn.position = Vector3(160,750,50)
	welt.add_child(bahn)
	var form := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(22,0.5,62)
	form.position = Vector3(0,-0.25,0)
	form.shape = box
	bahn.add_child(form)
	var wagen := Messwagen.new()
	wagen.position = Vector3(0,0.33,2.46)
	wagen.gravity_scale = 0.0
	bahn.add_child(wagen)
	var start := bahn.global_position
	await baum.physics_frame
	wagen.linear_velocity = Vector3.FORWARD*16.0
	var impuls := Passant.stoss(wagen,start)
	plan.anprall_frontal = impuls.is_equal_approx(Vector3.FORWARD*16.0)
	plan.anprall_seitlich_frei = Passant.stoss(wagen,start+Vector3.RIGHT*1.3).is_zero_approx()
	plan.anprall_hoehe = Passant.stoss(wagen,start+Vector3.UP*2.7).is_zero_approx()
	wagen.linear_velocity *= -1.0
	plan.anprall_entfernung = Passant.stoss(wagen,start).is_zero_approx()
	plan.anprall_rueckwaerts = Passant.stoss(wagen,start+Vector3.BACK*4.92).z>15.9
	wagen.linear_velocity = Vector3.FORWARD*5.0
	var leicht := Passant.stoss(wagen,start)
	wagen.linear_velocity = Vector3.ZERO
	if impuls.is_zero_approx() or leicht.is_zero_approx():
		bahn.queue_free()
		plan.anprall_kontakt = false
		return plan
	var p := Passant.new()
	bahn.add_child(p)
	p.set_physics_process(false)
	var f := Figur.mensch(0)
	if f == null or not f.echt:
		if f!=null: f.free()
		plan.anprall_modell = false
		bahn.queue_free()
		return plan
	p._figur = f
	p.add_child(f)
	p._instanz.hide()
	f.passe_an()
	var gast := Passant.new()
	gast.position = Vector3.RIGHT*4.0
	bahn.add_child(gast)
	gast.set_physics_process(false)
	await baum.physics_frame
	gast._angefahren(wagen,leicht)
	plan.anprall_leicht = gast.leben>0 and gast.leben<100 and not gast.tot
	var leben := gast.leben
	gast.pruefe_anprall(wagen)
	plan.anprall_einmal = gast.leben==leben
	p._angefahren(wagen,impuls)
	plan.anprall_knochen = f.liegt() and f._becken!=null and p.collision_layer==0
	var hoch := 0.0
	var vor := 0.0
	var landung := INF
	if plan.anprall_knochen:
		for i in 102:
			await baum.physics_frame
			var pos := f._becken.global_position-start
			hoch = maxf(hoch,pos.y)
			vor = maxf(vor,-pos.z)
			landung = pos.y
	plan.anprall_flug = hoch>1.10 and hoch<4.2 and vor>2.0 and vor<22.0
	plan.anprall_boden = landung>-0.05 and landung<0.92
	# Das Prüfmodell stammt nicht aus der gemeinsamen Figurenverwaltung.
	p._figur = null
	p._liegt_bis = 0.0
	p._wurfrest = 0.0
	p._physics_process(1.0/60)
	plan.anprall_tod = p.leben==0.0 and p.tot
	print("ANPRALL Passant Höhe ",hoch," Strecke ",vor," Landung ",landung)
	bahn.queue_free()
	return plan
