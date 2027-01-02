extends RefCounted
## Schilder neben der Fahrbahn und auf dem Boden, Gullys und Deckel auf der Fahrbahn, Umfahren.


static func pruefe(welt) -> Dictionary:
	var baum: SceneTree = welt.get_tree()
	var d = welt.strassenschilder
	# Die Wandtafeln warten auf Fassaden und Läden. Auf einem ausgelasteten Rechner dauert das
	# viele Bilder, deshalb zählt hier die echte Zeit.
	var frist := Time.get_ticks_msec()+120000
	while d.auftraege_aktiv > 0 and Time.get_ticks_msec() < frist:
		await baum.physics_frame
	var raum: PhysicsDirectSpaceState3D = welt.get_world_3d().direct_space_state
	var zahl := 0
	var auf_strasse := 0
	var ohne_boden := 0
	var verdeckt := 0
	var deckel := 0
	var deckel_daneben := 0
	var wahl := {}
	for feld: Dictionary in d.pfosten.values():
		for id in feld:
			var e: Dictionary = feld[id]
			if not is_instance_valid(e.inst):
				continue
			zahl += 1
			var wurzel: Node3D = e.inst.get_parent()
			if Gras.auf_fahrbahn(wurzel,e.fuss):
				auf_strasse += 1
			var halt: StaticBody3D = wurzel.get_node("Schilderkoerper")
			var strahl := PhysicsRayQueryParameters3D.create(e.fuss+Vector3.UP*0.5,e.fuss-Vector3.UP*0.3,1)
			strahl.exclude = [halt.get_rid()]
			var grund := raum.intersect_ray(strahl)
			if grund.is_empty() or absf(grund.position.y-e.fuss.y) > 0.05:
				print("SCHILDPFOSTEN Fuß=",e.fuss," Boden=",grund.get("position")," Körper=",grund.get("collider"))
				ohne_boden += 1
			# Verkehrszeichen müssen aus 6 m vor dem Schild zu sehen sein.
			if e.teile[0][0] == "zeichen":
				var mitte: Vector3 = e.fuss+Vector3.UP*e.teile[0][3]
				var blick := PhysicsRayQueryParameters3D.create(mitte+e.teile[0][2]*6.0,mitte+e.teile[0][2]*0.1,1)
				blick.exclude = [halt.get_rid()]
				if not raum.intersect_ray(blick).is_empty():
					verdeckt += 1
			wahl = e
	for wurzel in welt.stadt.get_children():
		for inst in wurzel.get_children():
			if not inst is MeshInstance3D or not inst.name.begins_with("Kanaldeckel_"):
				continue
			var punkte: PackedVector3Array = inst.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for p in punkte:
				deckel += 1
				if not Gras.auf_fahrbahn(wurzel,inst.global_position+p):
					deckel_daneben += 1
	# In der Altstadt steht kein Pfosten frei auf dem Pflaster.
	var im_weg := 0
	var ohne_wand := 0
	for feld: Dictionary in d.pfosten.values():
		for id in feld:
			var e: Dictionary = feld[id]
			if not is_instance_valid(e.inst) or not d._altstadt(e.fuss.x,e.fuss.z):
				continue
			var nah := false
			var brust: Vector3 = e.fuss+Vector3.UP*1.4
			for w in 16:
				var blick := PhysicsRayQueryParameters3D.create(brust,brust+Vector3(cos(w*TAU/16.0),0,sin(w*TAU/16.0))*1.7,1)
				blick.exclude = [e.inst.get_parent().get_node("Schilderkoerper").get_rid()]
				nah = nah or not raum.intersect_ray(blick).is_empty()
			im_weg += 0 if nah else 1
			var fest: bool = d._gassenrand(e.inst.get_parent(),raum,e.fuss)
			if not fest:
				ohne_wand += 1
			if not nah or not fest:
				print("SCHILDPFOSTEN ort=",e.fuss," art=",e.teile[0][1]," nah=",nah," feste_wand=",fest)
	print("STRASSENSCHILDER wartend=%d imWeg=%d Pfosten=%d Fahrbahn=%d ohneBoden=%d verdeckt=%d Deckelecken=%d daneben=%d gestellt=%s" % [
			d.auftraege_aktiv,im_weg,zahl,auf_strasse,ohne_boden,verdeckt,deckel,deckel_daneben,d.gestellt])
	var werte := {}
	werte.vorhanden = zahl > 10 and d.gestellt.Name > 5 and d.gestellt.Wandname > 5 and d.gestellt.Zeichen > 5
	werte.fahrbahn_frei = auf_strasse == 0
	werte.gassen_frei = im_weg == 0
	werte.gassen_dauerhaft = ohne_wand == 0
	werte.boden = ohne_boden == 0
	werte.sichtbar = verdeckt == 0
	werte.gullys = d.gestellt.Gully > 20 and d.gestellt.Deckel > 5
	werte.deckel_auf_fahrbahn = deckel_daneben <= deckel/50
	werte.umfahren = false
	if not wahl.is_empty():
		var rest: int = wahl.gruppe.size()
		var liegt: Node3D = d._faelle(wahl,Vector3(9,0,4))
		await baum.create_timer(0.9).timeout
		werte.umfahren = wahl.gruppe.size() == rest-1 and wahl.form.disabled and d.umgefallen.has(wahl.id) \
				and liegt.global_basis.y.y < 0.75 and liegt.mesh.get_faces().size() > 0
		print("STRASSENSCHILDER umgefahren neigung=%.2f" % liegt.global_basis.y.y)
	await _pruefe_gassenrand(welt,werte)
	return werte


## Ein kurzes, unsichtbares Prüffeld unter der Karte. Die Kollisionen
## liegen auf gleicher Höhe wie der Suchstrahl und verschwinden sofort wieder.
static func _pruefe_gassenrand(welt, werte: Dictionary) -> void:
	var wurzel := Node3D.new()
	var nachbar := Node3D.new()
	welt.add_child(wurzel)
	wurzel.add_child(nachbar)
	var rand := Vector3(Moebel.ALTSTADT_MITTE.x+Moebel.ALTSTADT_R,-120.0,Moebel.ALTSTADT_MITTE.y)
	var punkte: Array[Vector3] = []
	for i in 6:
		var ort := rand-Vector3.RIGHT*(4.0+i*4.0)
		punkte.append(ort)
		var koerper: StaticBody3D = AnimatableBody3D.new() if i == 1 else StaticBody3D.new()
		koerper.collision_layer = 16 if i == 2 else 1
		koerper.position = ort+Vector3.FORWARD*(1.9 if i == 5 else 1.0)
		var form := CollisionShape3D.new()
		var wand := ConcavePolygonShape3D.new()
		var b := 0.1 if i == 3 else 1.0
		var a := Vector3(-b,0,0)
		var c := Vector3(b,0,0)
		var h := Vector3.UP*3.0
		wand.backface_collision = true
		wand.set_faces(PackedVector3Array([a,a+h,c,c,a+h,c+h]))
		if i == 1:
			var wagen := BoxShape3D.new()
			wagen.size = Vector3(2.0,2.0,0.6)
			form.shape = wagen
			form.position.y = 1.0
		else:
			form.shape = wand
		koerper.add_child(form)
		var sektor := nachbar if i == 4 else wurzel
		sektor.add_child(koerper)
	var baum: SceneTree = welt.get_tree()
	await baum.physics_frame
	await baum.physics_frame
	var raum: PhysicsDirectSpaceState3D = welt.get_world_3d().direct_space_state
	var d = welt.strassenschilder
	werte.gasse_wand = d._gassenrand(wurzel,raum,punkte[0])
	var brust := punkte[1]+Vector3.UP*1.4
	var verkehr := raum.intersect_ray(PhysicsRayQueryParameters3D.create(brust,brust+Vector3.FORWARD*1.5,1))
	werte.gasse_bewegt = verkehr.get("collider") is AnimatableBody3D and not d._gassenrand(wurzel,raum,punkte[1])
	werte.gasse_parkebene = not d._gassenrand(wurzel,raum,punkte[2])
	werte.gasse_schmal = not d._gassenrand(wurzel,raum,punkte[3])
	werte.gasse_nachbar = not d._gassenrand(wurzel,raum,punkte[4])
	werte.gasse_abstand = not d._gassenrand(wurzel,raum,punkte[5])
	werte.gasse_grenze = d._gassenrand(wurzel,raum,rand+Vector3.RIGHT) and not d._gassenrand(wurzel,raum,rand-Vector3.RIGHT)
	wurzel.free()
