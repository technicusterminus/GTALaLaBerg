extends RefCounted
## Im Rauchtest fahren alle Wagen gleichzeitig auf getrennten Bahnen über der Stadt.

class Messwagen extends Auto:
	var pedal := Vector2.ZERO
	var gesperrte_takte := 0
	var antrieb_frei := false

	func _fahrwunsch() -> Vector2:
		return pedal

	func _physics_process(dt: float) -> void:
		super._physics_process(dt)
		if (_wand_vorn and pedal.x > 0) or (_wand_hinten and pedal.x < 0):
			if is_zero_approx(engine_force):
				gesperrte_takte += 1
		elif absf(engine_force) > 10:
			antrieb_frei = true


static func _quader(eltern: Node3D, ort: Vector3, masse: Vector3) -> void:
	var koerper := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = masse
	form.shape = box
	koerper.add_child(form)
	koerper.position = ort
	eltern.add_child(koerper)


static func pruefe(eltern: Node) -> Dictionary:
	var baum := eltern.get_tree()
	var ohne_stadt := not InputMap.has_action("handbremse")
	if ohne_stadt:
		InputMap.add_action("handbremse")
	var platz := Node3D.new()
	platz.top_level = true
	platz.position = Vector3(0,700,0)
	eltern.add_child(platz)
	var wagen: Array[Messwagen] = []
	var faelle := ["frontal","schraeg","heck","anstieg","bordstein","sprung"]
	var start := PackedVector3Array()
	var hoch := PackedFloat32Array()
	var spitze := PackedFloat32Array()
	var ergebnis := {}
	for i in faelle.size():
		var bahn := Node3D.new()
		bahn.position = Vector3(i*90,0,0)
		if i == 1: bahn.rotation.y = PI*0.5
		if i == 3: bahn.rotation.x = atan(0.15)
		platz.add_child(bahn)
		_quader(bahn,Vector3(0,-1,0),Vector3(44,2,100))
		if i < 3: _quader(bahn,Vector3(0,3,-6),Vector3(44,6,1))
		if i == 4: _quader(bahn,Vector3(0,0.07,-27),Vector3(44,0.14,44))
		var a := Messwagen.new()
		a.position = Vector3.UP*0.52
		if i == 1: a.rotation.y = deg_to_rad(24.0)
		if i == 2: a.rotation.y = PI
		bahn.add_child(a)
		a.fahrer = bahn
		wagen.append(a)
	for t in 45: await baum.physics_frame
	var boden := true
	for i in wagen.size():
		var a := wagen[i]
		boden = boden and a._auf_boden()
		start.append(a.global_position)
		hoch.append(0.0)
		spitze.append(0.0)
		a.sleeping = false
		a.pedal.x = -1.0 if i == 2 else 1.0
		a.linear_velocity = -a.global_basis.z*a.pedal.x*(9.0 if i == 0 else 4.0)
		if i == 5: a.linear_velocity.y = 5.0
	ergebnis["start_auf_boden"] = boden
	for takt in 135:
		await baum.physics_frame
		for i in wagen.size():
			var a := wagen[i]
			hoch[i] = maxf(hoch[i],a.global_position.y-start[i].y)
			spitze[i] = maxf(spitze[i],a.linear_velocity.length())
	var an_wand := PackedVector3Array()
	for i in wagen.size():
		var a := wagen[i]
		var weg := (a.global_position-start[i]).dot(-(a.get_parent() as Node3D).global_basis.z)
		var anstieg := a.global_position.y-start[i].y
		print("WAND %s Strecke=%.2f m Tempo=%.2f m/s Anstieg=%.3f m Spitze=%.3f m Rad=%.3f m gesperrte Takte=%d" % [
			faelle[i],weg,spitze[i],anstieg,hoch[i],a._radius,a.gesperrte_takte])
		if i < 3:
			ergebnis[faelle[i]] = a.antrieb_frei and a.gesperrte_takte > 0 and weg > 2.0 and weg < 5.5 and hoch[i] < a._radius
			an_wand.append(a.global_position)
			a.antrieb_frei = false
			a.pedal = Vector2(-a.pedal.x,0.15)
		else:
			var frei := a.antrieb_frei and a.gesperrte_takte == 0
			match i:
				3: ergebnis["anstieg"] = frei and weg > 6.0 and anstieg > 0.8
				4: ergebnis["bordstein"] = frei and weg > 8.0 and absf(anstieg-0.14) < 0.05
				5: ergebnis["sprung"] = frei and hoch[i] > 0.9 and a._auf_boden()
			a.pedal = Vector2.ZERO
	for t in 90: await baum.physics_frame
	for i in 3:
		var a := wagen[i]
		var abstand := (a.global_position-an_wand[i]).dot((a.get_parent() as Node3D).global_basis.z)
		print("WAND Rückzug %s Abstand=%.2f m Lenkung=%.3f" % [faelle[i],abstand,a.steering])
		ergebnis["weg_"+faelle[i]] = a.antrieb_frei and abstand > 1.0 and absf(a.steering) > 0.03
	platz.free()
	if ohne_stadt:
		InputMap.erase_action("handbremse")
	return ergebnis
