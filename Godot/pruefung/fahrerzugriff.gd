extends RefCounted
## Eine eigene Fläche über der Stadt hält Verkehr, Spielerkonto und laufende
## Fahndung aus dieser Probe heraus. Die Szene verwendet die echten Fahrzeuge,
## Figuren, Türnetze und Kollisionsformen.


static func _wand(ort: Vector3, groesse: Vector3) -> StaticBody3D:
	var wand := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var kasten := BoxShape3D.new()
	kasten.size = groesse
	form.shape = kasten
	wand.add_child(form)
	wand.position = ort
	return wand


static func pruefe(welt: Node) -> Dictionary:
	var ergebnis := {}
	var feld := Node3D.new()
	feld.position = Vector3(0, 320, 0)
	welt.add_child(feld)
	feld.add_child(_wand(Vector3.DOWN*0.25, Vector3(30, 0.5, 30)))
	var pol := Polizei.new()
	pol.sterne = 1
	var griff := pol.fahrerzugriff
	var fahrer := Spieler.new()
	feld.add_child(fahrer)
	fahrer.aktiv(false)
	var p := Polizist.new()
	p.polizei = pol
	feld.add_child(p)
	var baum := welt.get_tree()
	for modell: String in ["klein", "motorrad", "fahrrad"]:
		var a := Auto.new()
		a.modell = modell
		a.freeze = true
		feld.add_child(a)
		a.set_physics_process(false)
		a.position = Vector3.UP*a._radius
		a.rotation.y = 0.73
		a.fahrer = fahrer
		pol.fokus = a
		var halt := griff.halteort(a)
		p.global_position = halt + Vector3.UP*0.02
		p.velocity = Vector3.ZERO
		p.set_physics_process(false)
		var original := a._karosserie.mesh
		await baum.physics_frame
		p.velocity.y = -4.0
		p.move_and_slide()
		if modell == "klein":
			var lokal := a.to_local(halt)
			lokal.x *= -1.0
			p.global_position = a.to_global(lokal)
			ergebnis["beifahrerseite"] = not griff.beginne(p, a)
			p.global_position = halt
			var wand := _wand(a.position+a.basis*Vector3(-a.halbe_huelle.x-0.45, 0.62, 0.15), Vector3(0.20, 1.2, 0.35))
			feld.add_child(wand)
			await baum.physics_frame
			ergebnis["hindernis"] = not griff.beginne(p, a)
			wand.queue_free()
			await baum.physics_frame
			var begonnen := griff.beginne(p, a)
			griff.weiter(0.59, a)
			ergebnis["tuer_offen"] = begonnen and is_instance_valid(griff.fluegel) and griff.fluegel.rotation.y < -1.0 \
					and (griff.fluegel.get_child(0) as MeshInstance3D).mesh.get_surface_count() > 0 and not a.gesperrt
			a.global_position += a.global_basis.z*1.1
			ergebnis["flucht"] = not griff.weiter(0.1, a) and griff.beamter == null and a._karosserie.mesh == original and not a.gesperrt
			a.position = Vector3.UP*a._radius
			begonnen = griff.beginne(p, a)
			p.global_position = halt + a.global_basis.z*2.0
			ergebnis["entfernt"] = begonnen and not griff.weiter(0.3, a) and griff.beamter == null and a._karosserie.mesh == original
			p.global_position = halt
			begonnen = griff.beginne(p, a)
			griff.weiter(0.51, a)
			a.verletze(7.0, Vector3.FORWARD, Schaden.Art.ANPRALL)
			ergebnis["anprall"] = begonnen and griff.beamter == null and a._karosserie.mesh != original \
					and a._karosserie.mesh.get_faces().size() == original.get_faces().size()
			original = a._karosserie.mesh
			p.global_position = halt - a.global_basis.x*2.6
		# Der Beamte geht selbst zur Fahrerseite und hält am Griff an.
		p.set_physics_process(true)
		for i in 90:
			await baum.physics_frame
			if griff.beamter == p:
				break
		p.set_physics_process(false)
		ergebnis[modell+"_kontakt"] = griff.beamter == p and p.global_position.distance_to(halt) < 0.35
		if modell != "klein":
			ergebnis[modell+"_ohne_tuer"] = griff.fluegel == null
		var vor := p.kontakte
		griff.weiter(1.40, a)
		ergebnis[modell+"_ausstieg"] = a.gesperrt and fahrer.visible and not fahrer.waffe.visible \
				and a.to_local(fahrer.global_position).x < -a.halbe_huelle.x-0.40 and p.kontakte == vor
		ergebnis[modell+"_abschluss"] = griff.weiter(0.55, a) and p.kontakte == vor+1 and not a.gesperrt \
				and griff.beamter == null and not fahrer.visible and a._karosserie.mesh == original
		griff.abbrechen()
		a.fahrer = null
		a.queue_free()
		await baum.physics_frame
	feld.queue_free()
	await baum.physics_frame
	pol.free()
	return ergebnis
