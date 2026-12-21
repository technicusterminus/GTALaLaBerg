extends RefCounted
## Lokale +Z-Achse zur REWE-Seite. Durch das versetzte Nachbarhaus ist die
## südliche Stirnseite 4 cm länger. Die beiden Brandwände bleiben im Bestand.
const LAGE := Transform3D(Basis(Vector3.UP,1.88843),Vector3(-1605.127,27.54,-46.065))
static var LOKAL := LAGE.affine_inverse()
const KANTEN := [Vector2(1,0),Vector2(-1,0),Vector2(0,1),Vector2(0,-1)]

static func _teilen(rest:PackedVector3Array, achse:Vector2, neu:PackedVector3Array) -> PackedVector3Array:
	var innen:=PackedVector3Array()
	var aussen:=PackedVector3Array()
	var grenze:=2.56 if achse.x!=0 else 5.61
	var a:=rest[-1]
	var da:=Vector2(a.x,a.z).dot(achse)-grenze
	for b in rest:
		var db:=Vector2(b.x,b.z).dot(achse)-grenze
		if (da<0)!=(db<0):
			var punkt:=a.lerp(b,da/(da-db))
			aussen.append(punkt)
			innen.append(punkt)
		if db<0: innen.append(b)
		else: aussen.append(b)
		a=b
		da=db
	for i in range(2,aussen.size()):
		if (aussen[i-1]-aussen[0]).cross(aussen[i]-aussen[0]).length_squared()>0.00000001:
			neu.append(LAGE*aussen[0])
			neu.append(LAGE*aussen[i-1])
			neu.append(LAGE*aussen[i])
	return innen

static func _ersetzen(a:Vector3,b:Vector3,c:Vector3,neu:PackedVector3Array) -> bool:
	# Schnelltest im Weltkoordinatensystem vor der genauen Schnittberechnung.
	var u:=a.min(b).min(c)
	var o:=a.max(b).max(c)
	if o.x< -1612 or u.x> -1598 or o.z< -51 or u.z> -41 or u.y>32.8:return false
	a=LOKAL*a
	b=LOKAL*b
	c=LOKAL*c
	u=a.min(b).min(c)
	o=a.max(b).max(c)
	if u.x>2.75 or o.x< -2.75:return false
	# Nur die zwei zu diesem Haus gehörenden Fassaden samt Sockel austauschen.
	if u.x> -2.76 and o.x<2.76 and o.x-u.x>0.15 and ((u.z>5.69 and o.z<5.91) or (o.z< -5.69 and u.z> -5.91)):
		return true
	if u.x>=2.56 or o.x<= -2.56 or u.z>=5.61 or o.z<= -5.61 or u.y>0.3 or o.y< -1.6:return false
	# Wiese nur innerhalb der Kelleraußenwände ausschneiden. Randdreiecke
	# bleiben bis zum Schnitt erhalten, auch wenn sie ganze Gärten überspannen.
	var rest:=PackedVector3Array([a,b,c])
	for achse in KANTEN:
		rest=_teilen(rest,achse,neu)
		if rest.is_empty():break
	return true

static func schneide(e:Dictionary,teile:Array,physik:PackedVector3Array) -> PackedVector3Array:
	for i in teile.size():
		if e.abschnitte[i].a not in ["Ground","Wall","WandBlind","Sockel"]:continue
		var pos:PackedVector3Array=teile[i].pos
		var idx:PackedInt32Array=teile[i].idx
		var neu:=PackedVector3Array()
		var behalten:=PackedInt32Array()
		for j in range(0,idx.size(),3):
			if not _ersetzen(pos[idx[j]],pos[idx[j+1]],pos[idx[j+2]],neu):
				behalten.append(idx[j])
				behalten.append(idx[j+1])
				behalten.append(idx[j+2])
		for j in neu.size():behalten.append(pos.size()+j)
		pos.append_array(neu)
		teile[i].pos=pos
		teile[i].idx=behalten
	var ergebnis:=PackedVector3Array()
	for i in range(0,physik.size(),3):
		if not _ersetzen(physik[i],physik[i+1],physik[i+2],ergebnis):
			ergebnis.append(physik[i])
			ergebnis.append(physik[i+1])
			ergebnis.append(physik[i+2])
	return ergebnis
