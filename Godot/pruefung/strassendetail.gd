extends RefCounted
## Kleinkram am Straßenrand: frei von Fahrbahn und Türen, auf dem Boden, umwerfbar.
const Detail := preload("res://scripts/strassendetail.gd")


static func pruefe(welt) -> Dictionary:
	var baum: SceneTree = welt.get_tree()
	var d = welt.strassendetail
	for i in 3600:
		if d.auftraege_aktiv == 0:
			break
		await baum.physics_frame
	var werte := {}
	var raum: PhysicsDirectSpaceState3D = welt.get_world_3d().direct_space_state
	var zahl := 0
	var auf_strasse := 0
	var vor_tuer := 0
	var ohne_boden := 0
	var wahl := {}
	for wurzel in welt.stadt.get_children():
		if not wurzel.has_node("Strassendetailkoerper"):
			continue
		var tueren: PackedVector3Array = d._tueren(wurzel)
		for form in wurzel.get_node("Strassendetailkoerper").get_children():
			var t: Transform3D = form.global_transform
			var halb: Vector3 = form.shape.size*0.5
			var unten: float = t.origin.y-halb.y
			zahl += 1
			for ecke: Vector2 in [Vector2(-1,1),Vector2(1,1),Vector2(-1,-1),Vector2(1,-1)]:
				var p := t*Vector3(ecke.x*halb.x,-halb.y,ecke.y*halb.z)
				if Gras.auf_fahrbahn(wurzel,p):
					auf_strasse += 1
					break
			for q in tueren:
				if absf(q.y-unten) < 3.5 and Vector2(q.x-t.origin.x,q.z-t.origin.z).length() < 0.8:
					vor_tuer += 1
					break
			var strahl := PhysicsRayQueryParameters3D.create(t.origin,Vector3(t.origin.x,unten-0.35,t.origin.z),1)
			strahl.exclude = [wurzel.get_node("Strassendetailkoerper").get_rid()]
			# Gestapelte Kisten ruhen auf der Kiste darunter.
			if raum.intersect_ray(strahl).is_empty() and unten < t.origin.y and not _gestuetzt(wurzel,t.origin,unten):
				ohne_boden += 1
	for feld: Dictionary in d.felder.values():
		for id in feld:
			if feld[id].art == "Tonne" and is_instance_valid(feld[id].inst):
				wahl = {"feld":feld,"id":id,"daten":feld[id]}
	print("STRASSENDETAIL Teile=%d wartend=%d Fahrbahn=%d Tür=%d ohneBoden=%d gestellt=%s" % [zahl,d.auftraege_aktiv,auf_strasse,vor_tuer,ohne_boden,d.gestellt])
	werte.vorhanden = zahl > 40
	werte.fahrbahn_frei = auf_strasse == 0
	werte.tueren_frei = vor_tuer == 0
	werte.boden = ohne_boden == 0
	werte.umwerfen = false
	if not wahl.is_empty():
		var teil: Dictionary = wahl.daten
		var start: Vector3 = teil.t.origin
		wahl.feld.erase(wahl.id)
		var vor: Vector3 = teil.t.basis.z.normalized()
		d._wirf(teil,wahl.id,vor*11.0)
		for i in 60:
			await baum.physics_frame
		await baum.create_timer(0.5).timeout
		var liegt: Node3D = teil.inst.get_child(-1)
		var weg: Vector3 = liegt.global_position-start
		var grund := raum.intersect_ray(PhysicsRayQueryParameters3D.create(liegt.global_position+Vector3.UP,liegt.global_position+Vector3.DOWN*2.0,1))
		werte.umwerfen = weg.slide(Vector3.UP).length() > 0.5 and absf(liegt.global_basis.y.normalized().y) < 0.2 and teil.form.disabled \
				and d.umgeworfen.has(wahl.id) and not grund.is_empty() and absf(liegt.global_position.y-grund.position.y) < 0.5
		print("STRASSENDETAIL geworfen ",weg)
	return werte


static func _gestuetzt(wurzel: Node3D, ort: Vector3, unten: float) -> bool:
	for form in wurzel.get_node("Strassendetailkoerper").get_children():
		var o: Vector3 = form.global_position
		if o.y < ort.y-0.05 and Vector2(o.x-ort.x,o.z-ort.z).length() < 0.2 and absf(o.y+form.shape.size.y*0.5-unten) < 0.12:
			return true
	return false
