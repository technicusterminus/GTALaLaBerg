extends RefCounted
## Der nachgeladene Fassadenschmuck und die Kollisionsflächen dürfen
## eine bereits offene Durchfahrt nicht wieder verschließen.
const Tor := preload("res://scripts/bayertor.gd")


static func pruefe() -> Dictionary:
	var ort := Node3D.new()
	var front := HauptplatzFronten.new()
	front._torturm(ort,func(_p): return Tor.SCHMALZTURM.y)
	var rahmen := front._haus
	var fenster := AABB(Vector3(-1.68,0.12,-1),Vector3(3.36,2.25,2))
	var frei := true
	var steine := 0
	for kind in rahmen.get_children():
		if kind is MeshInstance3D:
			var box: AABB = kind.transform*kind.mesh.get_aabb()
			frei = frei and not fenster.intersects(box)
			steine += 1
	var mitte := rahmen.position-Tor.SCHMALZTURM
	var flucht := absf(mitte.dot(Tor.PLATZQUER))<0.01 and rahmen.basis.x.dot(Tor.PLATZQUER)>0.999
	ort.free()
	return {"turm_steinrahmen":steine>=20 and frei and flucht,
			"turm_sockel":_sockel(true) and _sockel(false)}


static func _sockel(platz: bool) -> bool:
	var ort := Tor.SCHMALZTURM if platz else Tor.MITTE
	var quer := Tor.PLATZQUER if platz else Tor.QUER
	var achse := Tor.PLATZACHSE if platz else Tor.ACHSE
	var p := ort+Vector3.UP*0.52
	var streifen := PackedVector3Array([p-quer*1.65,p+quer*1.65,p+achse*0.12])
	var strasse := PackedVector3Array([ort-quer,ort+quer,ort+achse*2.0])
	var reste := Tor.durchfahrt(streifen,platz)
	var weg := Tor.durchfahrt(strasse,platz)
	return reste.is_empty() and weg==strasse
