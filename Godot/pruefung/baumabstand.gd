extends RefCounted
const Abstand := preload("res://scripts/baumabstand.gd")


static func pruefe(welt: Node3D) -> Dictionary:
	var p := {}
	# Die Fahrbahn endet 8 cm vor einer Rastergrenze. Ein dicker Stamm
	# in der Nachbarzelle ragt noch hinein, eine Birke an gleicher Stelle nicht.
	var hart := {}
	Gras._eintragen(hart,Vector3(7,2,1),Vector3(11.92,2.4,1),Vector3(11.92,3.8,9),Vector3.ZERO,true)
	Gras._eintragen(hart,Vector3(12,3,1),Vector3(16,3,1),Vector3(12,3,9),Vector3.ZERO,false,true)
	var mitte := Vector3(10,2.47,2)
	var rand := Vector3(12.1,3.1,5)
	var frei := Vector3(12.2,3.1,5)
	p.baum_fahrbahn = Abstand.schneidet(hart,mitte,0.16)
	p.baum_rand = Abstand.schneidet(hart,rand,0.235) and not Abstand.schneidet(hart,rand,0.16)
	p.baum_nebenstrasse = not Abstand.schneidet(hart,frei,0.235)
	p.baum_ecke = not Abstand.schneidet(hart,Vector3(12.10,3.8,9.17),0.235)
	p.baum_bruecke = not Abstand.schneidet(hart,mitte+Vector3.UP*6,0.235) \
			and not Abstand.schneidet(hart,mitte-Vector3.UP*6,0.235)
	var ort := Node3D.new()
	ort.set_meta(&"harte_bodenflaechen",hart)
	ort.set_meta(&"index",Vector2i.ZERO)
	var lagen := []
	for punkt: Vector3 in [mitte,rand,frei]:
		lagen.append(Transform3D(Basis.IDENTITY,punkt))
	var anzahl := Moebel.stelle_modelle(ort,{"Baum_Linde":lagen})
	var nah := ort.get_node_or_null("Baum_Linde") as MultiMeshInstance3D
	var fern := ort.get_node_or_null("Baum_LindeFerne") as MultiMeshInstance3D
	var stamm := ort.get_node_or_null("Staemme") as StaticBody3D
	var modell := Moebel.modell("Baum_Linde").get_aabb()
	p.baum_wechsel = anzahl==1 and _einzel(nah,frei,modell) and _einzel(fern,frei,modell)
	p.baum_stamm = stamm!=null and stamm.get_shape_owners().size()==1 \
			and stamm.shape_owner_get_transform(stamm.get_shape_owners()[0]).origin.distance_to(frei+Vector3.UP*1.65)<0.001
	var gruen: Dictionary = ort.get_meta(&"baumstandorte",{})
	p.baum_saumpflanzen = gruen.size()==1 and gruen.get(Vector2i(1,0),[]).size()==1
	ort.free()
	# Auch die tatsächlich geladenen Kollisionszylinder prüfen. Namen sind
	# nicht eindeutig, Godot benennt die zweite Baumart automatisch um.
	var geprueft := 0
	var belegt := 0
	for sektor: Node3D in welt.stadt._geladen.values():
		var raster := Abstand.raster(sektor)
		for gruppe in sektor.get_children():
			if not gruppe is StaticBody3D or gruppe.collision_layer!=8: continue
			for i in gruppe.get_shape_owners():
				if gruppe.shape_owner_get_shape_count(i)!=1: continue
				var form := gruppe.shape_owner_get_shape(i,0) as CylinderShape3D
				if form==null or not is_equal_approx(form.height,3.6): continue
				var fuss: Vector3 = gruppe.shape_owner_get_transform(i).origin-Vector3.UP*1.65
				geprueft += 1
				if Abstand.schneidet(raster,fuss,form.radius):
					if belegt<3: print("BAUMABSTAND Fahrbahn ",sektor.name," ",fuss)
					belegt += 1
	print("BAUMABSTAND geprüfte Stämme=",geprueft," auf Fahrbahnen=",belegt)
	p.baum_geladene_sektoren = geprueft>0 and belegt==0
	return p


static func _einzel(knoten: MultiMeshInstance3D,fuss: Vector3,modell: AABB) -> bool:
	if knoten==null or knoten.multimesh.instance_count!=1 or not modell.has_volume(): return false
	var mm := knoten.multimesh
	# Beim einzelnen, ungedrehten Prüfstamm lässt sich der Stammfuß auch aus
	# der Sichtbox zurückrechnen. Ohne Grafiktreiber liefert Godot beim
	# Auslesen aller Instanzen nur die Einheitsmatrix, auch bei korrekter Lage.
	var box := mm.custom_aabb.grow(-0.36)
	if not box.has_volume(): return false
	var ursprung := box.position-modell.position*(box.size/modell.size)
	if ursprung.distance_to(fuss)>=0.001: return false
	if DisplayServer.get_name()=="headless": return true
	return mm.get_instance_transform(0).origin.distance_to(fuss)<0.001
