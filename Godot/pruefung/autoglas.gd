extends RefCounted
## Die Prüfung benutzt dieselben Netze, Strahlen und Treffer wie das Spiel.
const Glas := preload("res://scripts/autoglas.gd")


static func _von_links(wagen: Verkehrsauto, p: Vector3) -> Dictionary:
	var ort := wagen._netz.to_local(p)
	ort.z = -4.5
	var start := wagen._netz.to_global(ort)
	ort.z = 4.5
	var q := PhysicsRayQueryParameters3D.create(start,wagen._netz.to_global(ort),17)
	return Glas.strahl(wagen.get_world_3d().direct_space_state,q)


static func pruefe(eltern: Node) -> Dictionary:
	var baum := eltern.get_tree()
	var platz := Node3D.new()
	eltern.add_child(platz)
	platz.top_level = true
	var plan := {}
	plan["parker"] = await _parker(platz)
	var ort := Vector3(80,810,-20)
	plan["modelle"] = _modelle()
	var test := Verkehrsauto.new()
	test.modell = "klein"
	test.weg.setze(PackedVector3Array([ort,ort+Vector3.RIGHT*100]),false)
	platz.add_child(test)
	test.set_physics_process(false)
	var leer := Verkehrsauto.new()
	leer.modell = test.modell
	platz.add_child(leer)
	leer.setze_lage(ort+Vector3.RIGHT*9,Vector3.RIGHT)
	leer.set_physics_process(false)
	for i in 2: await baum.physics_frame
	var wand := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	wand.add_child(box)
	platz.add_child(wand)
	wand.global_position = test.insassenkopf(0)-test._netz.global_basis.z*2.0
	for i in 3: await baum.physics_frame
	var kopf := test.insassenkopf(0)
	var hit := _von_links(test,kopf)
	plan["wand_vor_glas"] = hit.get("collider") == wand
	wand.free()
	await baum.physics_frame
	var waffe := Waffe.new()
	platz.add_child(waffe)
	var kamera := PhysicsRayQueryParameters3D.create(kopf-Vector3.BACK*3.1,kopf+Vector3.BACK*8,17)
	var raum := test.get_world_3d().direct_space_state
	hit = _von_links(test,kopf)
	plan["erst_glas"] = hit.get("scheibe",0)==4 and hit.collider==test
	if not plan.erst_glas:
		platz.free()
		return plan
	plan["fadenkreuz_glas"] = waffe.zielpunkt(raum,kamera,true).distance_to(hit.position)<0.002
	Glas.zerbrich(test,hit,Vector3.BACK)
	plan["einzeln"] = Glas.maske(test)==16 and Glas.maske(leer)==0 and test._netz.mesh==leer._netz.mesh and test.insassenleben[0]==100.0
	var person := _von_links(test,kopf)
	plan["insasse"] = person.get("insasse",-1)==0
	plan["fadenkreuz_insasse"] = plan.insasse and waffe.zielpunkt(raum,kamera,true).distance_to(person.position)<0.002
	var luecke := test._netz.to_global(Vector3(0.5,1.20,0))
	var rechts := _von_links(test,luecke)
	plan["gegenueber"] = rechts.get("scheibe",0)==9
	if plan.gegenueber:
		Glas.zerbrich(test,rechts,Vector3.BACK)
		plan["durchgang"] = _von_links(test,luecke).is_empty()
	plan["blech"] = _von_links(test,test._netz.to_global(Vector3(0,0.65,0))).get("collider")==test
	var auto := Auto.new()
	auto.freeze = true
	auto.position = ort+Vector3.RIGHT*18
	platz.add_child(auto)
	Glas.uebertrage(test,auto)
	auto.setze_lack(Color.BLACK)
	plan["uebernahme"] = Glas.maske(auto)==Glas.maske(test) and auto._karosserie.get_instance_shader_parameter("glasbruch")==Glas.maske(test)
	var tuer := Auto.Technik.tuer(auto._karosserie,Vector3(0.71,0,-0.89),-1)
	plan["tuer"] = tuer.get_child(0).get_instance_shader_parameter("glasbruch")==Glas.maske(test)
	plan["austausch"] = Glas.ersetze(auto) and Glas.maske(auto)==0 and not Glas.ersetze(auto)
	plan["glas_aus_tuer"] = tuer.get_child(0).get_instance_shader_parameter("glasbruch")==0
	if plan.insasse:
		test.insassentreffer(0,52.0)
		plan["fahrer_verletzt"] = test.insassenleben[0]==48.0 and test.leben==100.0 and not test.fahrer_ausgefallen
		test._geschwindigkeit = Vector3.RIGHT*2.7
		test.insassentreffer(0,52.0)
		var vorher := test.position_jetzt()
		await baum.create_timer(0.95).timeout
		var strecke := test.position_jetzt().distance_to(vorher)
		print("SCHEIBE Ausrollen ",strecke," m")
		plan["ausrollen"] = strecke > 0.3 and strecke < 1.6
		plan["fahrer_ausfall"] = test.fahrer_ausgefallen and test.leben==100.0 and test.motorzustand==100.0 and test.geschwindigkeit_ms()==Vector3.ZERO
		test.parke()
		plan["neuer_einsatz"] = not test.fahrer_ausgefallen and Glas.maske(test)==0 and test.insassenleben[0]==100.0
	platz.free()
	return plan


static func _modelle() -> bool:
	var ok := true
	for modell: String in Wagenmesh.MODELLE+Wagenmesh.Flotte.TYPEN.keys():
		var netz := Wagenmesh.netz(Color.WHITE,false,modell,false)
		var d := Glas._flaechen(netz)
		if d.is_empty(): return false
		var ind: PackedInt32Array = d.ind
		var v: PackedVector3Array = d.punkte
		var nummern := {}
		for i in range(0,ind.size(),3):
			var a := ind[i]
			var b := ind[i+1]
			var c := ind[i+2]
			var nr := Glas._nummer(d,(v[a]+v[b]+v[c])/3.0,a,b,c)
			if nr>0: nummern[nr] = true
		var kopf := Verkehrsauto.Kabine.kopfpunkt(modell)
		var treffer := []
		Glas._schnitte(netz,Transform3D.IDENTITY,kopf+Vector3.FORWARD*5,kopf,treffer)
		print("GLAS ",modell," Fenster ",nummern.keys()," Fahrer ",treffer.map(func(h):return [h.scheibe,h.aussen]))
		ok = ok and nummern.has(1) and nummern.size()>=3 and not treffer.is_empty() and treffer[0].aussen and treffer[0].scheibe>0
	return ok

## Nur ein Parkstand, ohne beim Test die Stadt nochmals zu bevölkern.
class Parkstand extends Verkehr:
	func _ready() -> void:
		set_physics_process(false)


static func _parker(platz: Node3D) -> bool:
	var v := Parkstand.new()
	platz.add_child(v)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Wagenmesh.netz(Color.WHITE,true,"klein")
	mm.instance_count = 1
	var ort := Vector3(130,815,30)
	var lage := Transform3D(Basis(Vector3.UP,0.68),ort)
	mm.set_instance_transform(0,lage)
	var p := {"nah":mm,"fern":null,"id":0,"lage":lage,"modell":"klein","lack":Color.RED,"frei":false}
	v.geparkt = 1
	v._parkhuelle(p)
	for i in 2: await platz.get_tree().physics_frame
	var q := PhysicsRayQueryParameters3D.create(lage*Vector3(0.1,1.31,-4),lage*Vector3(0.1,1.31,4),17)
	var hit := Glas.strahl(platz.get_world_3d().direct_space_state,q)
	if hit.get("scheibe",0)!=4 or hit.collider!=p.ziel: return false
	var a := v.uebernehme_parker(p,false)
	a.freeze = true
	Glas.zerbrich(a,hit,q.from.direction_to(q.to))
	var einmal: bool = p.frei and v.geparkt==0 and v.uebernehme_parker(p,false)==a
	await platz.get_tree().physics_frame
	var hinten := Glas.strahl(platz.get_world_3d().direct_space_state,q)
	return einmal and hinten.get("scheibe",0)==9 and hinten.collider==a and Glas.maske(a)==16
