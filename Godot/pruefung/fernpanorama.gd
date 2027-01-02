extends RefCounted
## Den tatsächlich sichtbaren Aufbau prüfen, ohne die Kamera umzusetzen.
const Panorama := preload("res://scripts/fernpanorama.gd")
const Kante := preload("res://scripts/kartenkante.gd")
const N := Panorama.TEILUNG


static func pruefe(welt: Node3D) -> Dictionary:
	var p := {}
	var flur: Node = welt.sued
	var bild := flur.get_node_or_null("Voralpenland") as MeshInstance3D
	p.horizont_ein_netz = bild != null and bild.is_visible_in_tree() and bild.mesh != null \
			and bild.mesh.get_surface_count()==1
	if not p.horizont_ein_netz: return p
	var felder := bild.mesh.surface_get_arrays(0)
	var orte: PackedVector3Array = felder[Mesh.ARRAY_VERTEX]
	var indizes: PackedInt32Array = felder[Mesh.ARRAY_INDEX]
	var reihen := Panorama.PROFIL.size()
	p.horizont_aufwand = orte.size()==N*reihen and indizes.size()==N*6*(reihen-1) \
			and indizes.size()<=150000 and bild.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF \
			and bild.gi_mode==GeometryInstance3D.GI_MODE_DISABLED
	if not p.horizont_aufwand: return p
	p.horizont_ortsfest = bild.global_transform.is_equal_approx(Transform3D.IDENTITY) \
			and bild.get_child_count()==0 and not bild.is_physics_processing() and not bild.is_processing()
	var stoff := bild.material_override as ShaderMaterial
	p.horizont_material = stoff!=null and stoff.shader==preload("res://shader/fernpanorama.gdshader") \
			and stoff.get_shader_parameter("struktur")!=null
	# Die Naht muss dieselben Knoten nutzen, die auch das erste Segment bilden.
	# Die Blickseite aller Flächen weist von oben nach unten auf das Tal.
	var geschlossen := true
	var fehler := 0
	for r in range(1,reihen):
		var a := r*N
		var b := (a-1)*6
		geschlossen = geschlossen and indizes[b]==a-1 and indizes[b+1]==a-N \
				and indizes[b+2]==a+N-1 and indizes[b+3]==a+N-1 and indizes[b+4]==a-N and indizes[b+5]==a
	for j in range(0,indizes.size(),3):
		var a := orte[indizes[j]]
		var b := orte[indizes[j+1]]
		var c := orte[indizes[j+2]]
		if not a.is_finite() or (c-a).cross(b-a).y<=0.0: fehler+=1
	p.horizont_rundum = geschlossen and fehler==0
	var innen := INF
	var aussen := 0.0
	var oben := -INF
	var nord := 0.0
	var sued := 0.0
	var wellen := 0
	for i in N:
		var radius := Panorama.MITTE.distance_to(Vector2(orte[i].x,orte[i].z))
		innen = minf(innen,radius)
		aussen = maxf(aussen,radius)
		oben = maxf(oben,orte[i].y)
		var kamm := 0
		var gipfel := 0.0
		for r in range(1,reihen-1):
			var j := r*N+i
			gipfel = maxf(gipfel,orte[j].y)
			if orte[j].y>maxf(orte[j-N].y,orte[j+N].y)+10.0: kamm+=1
		if kamm>=3: wellen+=1
		if i<N/8 or i>7*N/8: sued = maxf(sued,gipfel)
		if i>3*N/8 and i<5*N/8: nord = maxf(nord,gipfel)
	p.horizont_voralpen = sued>1500 and sued>nord*2.7 and nord>200.0
	p.horizont_staffelung = wellen>=0.85*N
	var rand := 0.0
	for ort: Vector2 in Kante.AUSSEN:
		rand = maxf(rand,Panorama.MITTE.distance_to(ort))
	p.horizont_hinter_karte = innen-rand>3000.0
	# Auch vom höchsten Flugpunkt aus reicht die Unterkante tiefer als
	# der Blick zum Ende des Bodenrasters in drei Kilometern Entfernung.
	p.horizont_flug = (320.0-oben)/(aussen+rand) > 350.0/3000.0
	print("FERNPANORAMA Flächen=",indizes.size()/3," Fehlstellen=",fehler," gestaffelt=",wellen,"/",N,
			" Nord=",roundi(nord)," Süd=",roundi(sued)," Mindestabstand=",roundi(innen-rand))
	return p
