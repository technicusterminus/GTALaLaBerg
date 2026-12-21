extends RefCounted
## Süd- und Ostseite des Schulflügels, jeweils Wand und 10 cm vorstehender Sockel.
## Jeder Eckpunkt muss zur selben Seite gehören. Das Dach bleibt im Stadtmodell.
const LAGE:=Transform3D(Basis(Vector3.UP,0.0058845),Vector3(-1145.92102,20.28,-534.44397))

static func _seite(p:Vector3) -> int:
	if p.x< -1145.94 or p.x> -1129.81 or p.z< -562.52 or p.z> -534.32:return 0
	var hof:=p.z> -534.56 and p.x< -1129.91
	var sport:=p.x> -1130.13 and p.z< -534.51
	return int(hof)+2*int(sport)

static func _entfaellt(a:Vector3,b:Vector3,c:Vector3) -> bool:
	var maske:=_seite(a)
	return maske!=0 and (maske & _seite(b) & _seite(c))!=0

static func oeffne(e:Dictionary,teile:Array,boden:PackedVector3Array) -> PackedVector3Array:
	for i in teile.size():
		if e.abschnitte[i].a not in ["WandModern","Sockel"]:continue
		var p:PackedVector3Array=teile[i].pos
		var idx:PackedInt32Array=teile[i].idx
		var neu:=PackedInt32Array()
		var start:=0
		for j in range(0,idx.size(),3):
			if _entfaellt(p[idx[j]],p[idx[j+1]],p[idx[j+2]]):
				neu.append_array(idx.slice(start,j))
				start=j+3
		if start>0:
			neu.append_array(idx.slice(start))
			teile[i].idx=neu
	var frei:=PackedVector3Array()
	var von:=0
	for j in range(0,boden.size(),3):
		if _entfaellt(boden[j],boden[j+1],boden[j+2]):
			frei.append_array(boden.slice(von,j))
			von=j+3
	frei.append_array(boden.slice(von))
	return frei
