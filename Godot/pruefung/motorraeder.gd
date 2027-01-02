extends RefCounted
## Drei Maschinen auf parallelen Spuren, derselbe Fahrwunsch für alle.
## Prüft Radkontakt, echte Richtungsänderung und die getrennte optische Neigung.
const TYPEN := ["motorrad","tourer","roller"]

class Messrad extends Auto:
	var pedal := Vector2.ZERO

	func _fahrwunsch() -> Vector2:
		return pedal


static func pruefe(welt: Node) -> Dictionary:
	var baum := welt.get_tree()
	var plan := {}
	var bahn := StaticBody3D.new()
	bahn.position = Vector3(0,830,0)
	bahn.top_level = true
	welt.add_child(bahn)
	var form := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(85,1,100)
	form.position.y = -0.5
	form.shape = box
	bahn.add_child(form)
	var fahrend := {}
	var geparkt := {}
	for i in 1024:
		fahrend[Verkehr.waehle_modell(i,true)] = true
		geparkt[Verkehr.waehle_modell(i,false)] = true
	var maschinen: Array[Messrad] = []
	var radien := {}
	var radstand := {}
	var tempo := {}
	var geometrie := {}
	var min_lot := PackedFloat32Array([1.0,1.0,1.0])
	var schraeg := PackedFloat32Array([0.0,0.0,0.0])
	for i in TYPEN.size():
		var typ: String = TYPEN[i]
		var rad := Messrad.new()
		rad.modell = typ
		rad.uebernommen = true
		rad.position = Vector3((i-1)*23,0.46,0)
		bahn.add_child(rad)
		maschinen.append(rad)
		var lagen := Wagenmesh.radlagen(typ)
		var nah := Wagenmesh.netz(Color.WHITE,true,typ)
		var fern := Wagenmesh.parkferne(typ)
		plan[typ+"_profil"] = Wagenmesh.ist_einspurig(typ) and lagen.size()==2 and rad._raeder.size()==4
		plan[typ+"_verkehr"] = fahrend.has(typ) and geparkt.has(typ)
		plan[typ+"_aufbau"] = nah.get_surface_count()==2 and fern.get_surface_count()==2 \
				and nah.surface_get_array_len(0)>fern.surface_get_array_len(0) and nah.get_aabb().size.y>1.0
		geometrie[nah.surface_get_array_len(0)] = true
		tempo[rad._antrieb[1]] = true
		radien[rad._radius] = true
		radstand[rad._raeder[2].position.z-rad._raeder[0].position.z] = true
	plan.motorraeder_vielfalt = geometrie.size()==3 and tempo.size()==3 and radstand.size()==3 and radien.size()==3
	for t in 36: await baum.physics_frame
	for i in maschinen.size():
		var a := maschinen[i]
		plan[a.modell+"_stand"] = a._auf_boden() and a.global_basis.y.y>0.98 and a._zweirad_fahrer!=null and not a._zweirad_fahrer.visible
		a.fahrer = bahn
		a.sleeping = false
		a.pedal.x = 1.0
	for t in 93:
		await baum.physics_frame
		for i in maschinen.size():
			var a := maschinen[i]
			if t==32: a.pedal.y = 0.62
			if t==67: a.pedal = Vector2.ZERO
			min_lot[i] = minf(min_lot[i],a.global_basis.y.y)
			schraeg[i] = maxf(schraeg[i],absf(a._schraeg))
	for i in maschinen.size():
		var a := maschinen[i]
		var weg := a.global_position.distance_to(bahn.global_position+Vector3((i-1)*23,0.46,0))
		var winkel := absf(a.global_basis.z.x)
		plan[a.modell+"_kurve"] = min_lot[i]>0.90 and a._auf_boden() and weg>1.4 and winkel>0.038
		plan[a.modell+"_neigung"] = schraeg[i]>0.025 and absf(a._schraeg)<schraeg[i]
		plan[a.modell+"_helm"] = a._zweirad_fahrer!=null and a._zweirad_fahrer.visible \
				and a._zweirad_fahrer.find_child("Integralhelm",true,false)!=null
		print("MOTORRAD ",a.modell," Weg ",weg," Winkel ",winkel," Lot ",min_lot[i]," Neigung ",schraeg[i]," danach ",absf(a._schraeg))
		a.fahrer = null
	bahn.queue_free()
	return plan
