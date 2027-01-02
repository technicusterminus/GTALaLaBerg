extends RefCounted
## Die Kollisionsbox reicht bei vielen Autos nur bis zur Fensterbrüstung.
## Nur bei einem Schuss prüfen wir deshalb auch die sichtbaren Glasdreiecke.
## Nummern und Dichtungen entsprechen den beiden Glasshadern.
const Bruch := preload("res://scripts/glasbruch.gd")
const FLOTTE := preload("res://shader/flottenglas.gdshader")


static func _teil(wagen: Node3D) -> MeshInstance3D:
	return wagen._karosserie if wagen is Auto else wagen._netz


static func maske(wagen: Node3D) -> int:
	return wagen.get_meta("glasbruch",0)


static func _setze(wagen: Node3D, wert: int) -> void:
	wagen.set_meta("glasbruch",wert)
	var teil := _teil(wagen)
	teil.set_instance_shader_parameter("glasbruch",wert)
	for pivot in teil.get_children():
		for blatt in pivot.get_children():
			if blatt.has_meta("tuerblatt"):
				blatt.set_instance_shader_parameter("glasbruch",wert)


static func uebertrage(vorher: Node3D, neu: Node3D) -> void:
	if maske(vorher) != 0:
		_setze(neu,maske(vorher))


static func ersetze(wagen: Node3D) -> bool:
	if maske(wagen) == 0:
		return false
	_setze(wagen,0)
	return true


static func zerbrich(wagen: Node3D, treffer: Dictionary, richtung: Vector3) -> void:
	var bit := 1 << int(treffer.scheibe)
	if (maske(wagen) & bit) != 0:
		return
	_setze(wagen,maske(wagen) | bit)
	Bruch.neu(wagen,treffer.position,treffer.normal,richtung)


## Aus dem echten Netz, auch bei einer Delle oder beim Öffnen einer Tür.
## Die Referenz lebt mit dem Netz und speichert keine Fahrzeuge.
static func _flaechen(netz: Mesh) -> Dictionary:
	if netz.has_meta("glasdaten"):
		return netz.get_meta("glasdaten")
	var daten := {}
	for i in netz.get_surface_count():
		var mat := netz.surface_get_material(i) as ShaderMaterial
		if mat == null or mat.shader not in [Wagenmesh.GLAS_SHADER,FLOTTE]:
			continue
		var a := netz.surface_get_arrays(i)
		var punkte: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ind: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if ind.is_empty():
			ind.resize(punkte.size())
			for j in ind.size(): ind[j] = j
		daten = {"punkte":punkte,"ind":ind,"uv":a[Mesh.ARRAY_TEX_UV],"flotte":mat.shader==FLOTTE}
		if mat.shader == Wagenmesh.GLAS_SHADER:
			daten.weg = a[Mesh.ARRAY_TEX_UV2]
			for key in ["scheibenweg","laenge","seite_hoehe","fenster","gurt","bus","coupe"]:
				daten[key] = mat.get_shader_parameter(key)
		break
	netz.set_meta("glasdaten",daten)
	return daten


static func _kasten(p: Vector2, links: Vector2, rechts: Vector2, r: float) -> bool:
	var q := (p-(links+rechts)*0.5).abs() - (rechts-links)*0.5 + Vector2.ONE*r
	return q.max(Vector2.ZERO).length_squared() < r*r


static func _seite(d: Dictionary, p: Vector3) -> int:
	var u: float = 0.5-p.x/d.laenge
	var nr := 4 if p.z < 0 else 9
	if d.bus:
		var b := Vector2(u*d.laenge,p.y)
		var steg := b.x-1.565-0.158*(b.y-1.35)
		if _kasten(b,Vector2(1,1.375),Vector2(2.085,2.055),0.07) and absf(steg)>0.018 and (b-Vector2(1.325,1.375)).dot(Vector2(-0.879,0.477)) < -0.002:
			return nr + int(steg > 0)
		if _kasten(b,Vector2(2.37,1.445),Vector2(3.56,2.025),0.06): return nr+2
		if _kasten(b,Vector2(3.75,1.445),Vector2(4.80,2.025),0.06): return nr+3
		if _kasten(b,Vector2(4.96,1.445),Vector2(5.45,2.025),0.06): return nr+4
		return 0
	var y: float = p.y/d.seite_hoehe
	var unten: float = (d.gurt+0.008)/d.seite_hoehe
	var f: Vector4 = d.fenster
	var links := f.x+0.011
	var vorne := (u-links)/maxf(0.045,f.y-links)
	var hinten := (f.w-0.01-u)/(0.151 if d.coupe else 0.088)
	var dach := 0.911-0.52*(u-0.61)*(u-0.61)
	var oben := minf(dach,unten+(dach-unten)*minf(vorne,hinten))
	var pfosten := 0.62 if d.coupe else 0.55
	var steg := 0.735-0.086*(y-unten)
	if y <= unten+0.007 or y >= oben-0.006 or absf(u-pfosten) <= 0.0125:
		return 0
	if not d.coupe and absf(u-steg) <= 0.009: return 0
	if u < pfosten: return nr
	return nr + (2 if not d.coupe and u > steg else 1)


static func _nummer(d: Dictionary, p: Vector3, a: int, b: int, c: int) -> int:
	var uv: PackedVector2Array = d.uv
	if d.flotte: return roundi(uv[a].x)
	if uv[a].y < 0.5: return _seite(d,p)
	var weg: PackedVector2Array = d.weg
	var w: Vector4 = d.scheibenweg
	var anteil := Geometry3D.get_triangle_barycentric_coords(p,d.punkte[a],d.punkte[b],d.punkte[c])
	var pos := weg[a]*anteil.x + weg[b]*anteil.y + weg[c]*anteil.z
	var front := pos.y < (w.y+w.z)*0.5
	var grenze := Vector2(w.x,w.y) if front else Vector2(w.z,w.w)
	var halb := Vector2(pos.x-0.030,(grenze.y-grenze.x)*0.5-0.012)
	var x := (uv[a].x*anteil.x+uv[b].x*anteil.y+uv[c].x*anteil.z)*pos.x
	var punkt := Vector2(x,pos.y-(grenze.x+grenze.y)*0.5)
	var q := punkt.abs()-halb+Vector2.ONE*0.085
	if q.max(Vector2.ZERO).length()+minf(maxf(q.x,q.y),0.0)-0.085 >= -0.037:
		return 0
	if front: return 1
	if d.bus and absf(p.z)<0.075: return 0
	return 3 if d.bus and p.z>0 else 2


static func _schnitte(netz: Mesh, lage: Transform3D, von: Vector3, bis: Vector3, liste: Array) -> void:
	var inv := lage.affine_inverse()
	var start := inv * von
	var ende := inv * bis
	if netz.get_aabb().intersects_segment(start,ende) == null: return
	var d := _flaechen(netz)
	if d.is_empty(): return
	var ind: PackedInt32Array = d.ind
	var v: PackedVector3Array = d.punkte
	for i in range(0,ind.size(),3):
		var a := ind[i]
		var b := ind[i+1]
		var c := ind[i+2]
		var ort = Geometry3D.segment_intersects_triangle(start,ende,v[a],v[b],v[c])
		if ort == null: continue
		var n := (v[c]-v[a]).cross(v[b]-v[a]).normalized()
		var welt: Vector3 = lage * ort
		var normal := (inv.basis.transposed()*n).normalized()
		liste.append({"position":welt,"normal":normal,"scheibe":_nummer(d,ort,a,b,c),
				"weite":von.distance_to(welt),"aussen":normal.dot(bis-von)<0.0})


static func _fenster(ziel: Node3D, von: Vector3, bis: Vector3) -> Dictionary:
	var schnitte := []
	var wagen := ziel
	if ziel.has_meta("parkplatz"):
		var platz: Dictionary = ziel.get_meta("parkplatz")
		if platz.frei:
			wagen = platz.wagen
		else:
			if Wagenmesh.ist_einspurig(platz.modell): return {}
			_schnitte(platz.nah.mesh,platz.lage,von,bis,schnitte)
	if wagen is Verkehrsauto and wagen._einspurig and not wagen.gestuerzt and wagen.is_visible_in_tree():
		return preload("res://scripts/zweiradtreffer.gd").strahl(wagen,von,bis)
	if wagen is Auto or wagen is Verkehrsauto:
		if Wagenmesh.ist_einspurig(wagen.modell) or not wagen.is_visible_in_tree(): return {}
		var teil := _teil(wagen)
		_schnitte(teil.mesh,teil.global_transform,von,bis,schnitte)
		for pivot in teil.get_children():
			for blatt in pivot.get_children():
				if blatt.has_meta("tuerblatt"):
					_schnitte(blatt.mesh,blatt.global_transform,von,bis,schnitte)
	if schnitte.is_empty(): return {}
	schnitte.sort_custom(func(a,b): return a.weite < b.weite)
	var ein: Dictionary = schnitte[0]
	# Ein Austritt allein bedeutet meist, dass die Linie zuerst durch Blech führt.
	if not ein.aussen: return {}
	ein.collider = ziel
	if ein.scheibe == 0 or (maske(wagen) & (1 << int(ein.scheibe))) == 0:
		return ein
	var aus := {}
	for punkt: Dictionary in schnitte:
		if punkt.weite > ein.weite+0.003:
			aus = punkt
			break
	# Hinter der Öffnung reicht der Schuss nur bis zur gegenüberliegenden Scheibe.
	var ende: Vector3 = aus.position if not aus.is_empty() else ein.position + (bis-von).normalized()*minf(2.0,bis.distance_to(ein.position))
	if wagen is Verkehrsauto:
		var person: Dictionary = wagen.insasse_im_strahl(ein.position,ende)
		if not person.is_empty():
			return {"collider":ziel,"position":person.position,"insasse":person.index,"normal":ein.normal}
	if aus.is_empty(): return {}
	if aus.scheibe != 0 and (maske(wagen) & (1 << int(aus.scheibe))) != 0:
		return {"offen":true}
	aus.collider = ziel
	aus.normal = -aus.normal
	return aus

## Der schmale Suchraum reicht bis zur jeweiligen Karosserie hinunter. Er ist
## nur eine Vorauswahl. Ein verdecktes Fenster liegt hinter dem echten Treffer.
static func strahl(raum: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D) -> Dictionary:
	var hit := raum.intersect_ray(q)
	var delta := q.to-q.from
	if delta.length_squared()<0.00001: return hit
	var richtung := delta.normalized()
	var ursprung := q.exclude
	var ohne := ursprung.duplicate()
	var geprueft := {}
	var bestes := {}
	var weit := delta.length()
	# Nach einem Durchschuss erst die nächste belegte Hülle suchen.
	while true:
		var ende := minf(weit,q.from.distance_to(hit.position) if not hit.is_empty() else weit)
		var koerper := BoxShape3D.new()
		koerper.size = Vector3(0.16,3.8,maxf(0.1,ende+0.12))
		var suche := PhysicsShapeQueryParameters3D.new()
		suche.shape = koerper
		suche.collision_mask = q.collision_mask
		suche.exclude = ohne
		var oben := Vector3.UP if absf(richtung.y)<0.99 else Vector3.RIGHT
		suche.transform = Transform3D(Basis.looking_at(richtung,oben),q.from+richtung*ende*0.5-Vector3.UP*0.55)
		var kandidaten := raum.intersect_shape(suche,128)
		if not hit.is_empty(): kandidaten.push_front(hit)
		var weiter := false
		for k: Dictionary in kandidaten:
			var kar: Node3D = k.collider as Node3D
			if not is_instance_valid(kar) or geprueft.has(kar): continue
			if not (kar is Auto or kar is Verkehrsauto or kar.has_meta("parkplatz")): continue
			geprueft[kar] = true
			var fenster := _fenster(kar,q.from,q.to)
			if fenster.is_empty(): continue
			ohne.append(k.rid)
			if not hit.is_empty() and hit.collider == kar: weiter = true
			if not fenster.has("offen"):
				var abstand := q.from.distance_to(fenster.position)
				if abstand < weit:
					weit = abstand
					bestes = fenster
		if not weiter: break
		q.exclude = ohne
		hit = raum.intersect_ray(q)
	q.exclude = ursprung
	if not hit.is_empty() and q.from.distance_to(hit.position) <= weit: return hit
	return bestes
