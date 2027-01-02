extends RefCounted
## Niedrige Säume an vorhandenen Baumstandorten und auf den drei schmalen
## Grünstreifen der Breslauer Straße. Ein Netz pro Staudentyp für die Stadt.
var _horste: Array[ArrayMesh] = []

func breslauer(stadt: Stadt, plaetze: Dictionary, leer: Callable) -> void:
	var plan := preload("res://daten/texturen/breslauer_freiflaechen.tga").get_image()
	if plan == null or plan.is_empty():
		return
	if plan.is_compressed() and plan.decompress() != OK:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7215
	var entlang := Vector2(0.495259,0.868745)
	var quer := Vector2(entlang.y,-entlang.x)
	var pixel := Vector2(plan.get_size()) / Vector2(103,926)
	# Im selben Koordinatensystem wie breslauer_raster im Bodenshader.
	for i in range(10,914):
		if rng.randf() < 0.12:
			continue
		var s := i+rng.randf_range(-0.36,0.36)
		for j in range(-10,11):
			var q := j+rng.randf_range(-0.25,0.25)
			var mitte := Vector2(q+47,s+7)
			var gruen := true
			for versatz: Vector2 in [Vector2.ZERO,Vector2(0.31,0),Vector2(-0.31,0),Vector2(0,0.37),Vector2(0,-0.37)]:
				var p := Vector2i((mitte+versatz)*pixel)
				var c := plan.get_pixel(p.x,p.y)
				if c.a < 0.70 or c.g < c.r+0.045 or c.g < c.b:
					gruen = false
					break
			if not gruen:
				continue
			var v := Vector2(-1456.30,0.80)+s*entlang+q*quer
			var ort := Vector3(v.x,0,v.y)
			if preload("res://scripts/gleisbau.gd").auf_gleis(ort,0.4):
				continue
			var k := stadt.sektor_an(ort)
			if not plaetze.has(k):
				plaetze[k] = leer.call()
			plaetze[k].saum.append({"ort":ort})


func _horst(art: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 861+art
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ton: Color = [Color("#bdc581"),Color("#f6dc9c"),Color("#c6a2cb")][art]
	# Halmgruppen mit ungleichen Wuchshöhen und lockeren Blütenständen.
	var ziel: float = [0.23,0.34,0.29][art]
	for i in 31:
		var d := Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
		var fuss := d*rng.randf_range(0.02,0.21)-Vector3.UP*0.039
		var hoehe := rng.randf_range(0.095,ziel)
		var bluete := art>0 and i%4==1
		var kopf := fuss+d*0.112+Vector3.UP*(hoehe+0.095 if bluete else hoehe)
		var seite := d.cross(Vector3.UP)*rng.randf_range(0.009,0.022)
		st.set_normal(Vector3.UP)
		st.set_color(Color("#6c793d").srgb_to_linear())
		st.add_vertex(fuss-seite)
		st.add_vertex(fuss+seite)
		st.set_color(Color("#94a658").lerp(Color("#e4cd85"),rng.randf()*0.66).srgb_to_linear())
		st.add_vertex(kopf)
		if bluete:
			st.set_color(ton.srgb_to_linear())
			for j in 3:
				st.add_vertex(kopf+Vector3.UP*0.030)
				st.add_vertex(kopf+Vector3.RIGHT.rotated(Vector3.UP,j*TAU/3)*0.047)
				st.add_vertex(kopf+Vector3.RIGHT.rotated(Vector3.UP,(j+1)*TAU/3)*0.047)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.98
	mat.emission_enabled = true
	mat.emission = Color("#303517")
	st.set_material(mat)
	st.index()
	return st.commit()


func stelle(sektor: Node3D, standorte: Dictionary, arten: Array, budget_us: int) -> void:
	var felder := {}
	var baum := sektor.get_tree()
	var beginn := Time.get_ticks_usec()
	# Der Zufallsgenerator gehört nur diesem Auftrag. Pausen ändern weder
	# Pflanzenart noch Position, auch wenn ein zweiter Sektor hinzukommt.
	var rng := RandomNumberGenerator.new()
	rng.seed = String(sektor.name).hash()
	for art: String in arten:
		for platz: Dictionary in standorte[art]:
			if Time.get_ticks_usec()-beginn >= budget_us:
				await baum.process_frame
				if not is_instance_valid(sektor) or not sektor.is_inside_tree() or sektor.is_queued_for_deletion():
					return
				beginn = Time.get_ticks_usec()
			var ort: Vector3 = platz.ort
			ort.y = platz.boden
			var k := Vector2i(floori(ort.x/48),floori(ort.z/48))
			if not felder.has(k):
				felder[k] = [[],[],[]]
			var lagen: Array = felder[k]
			var typisch := sin(ort.x*0.23+ort.z*0.18)
			var farbe := 1 if typisch<0.0 else 2
			var zahl := 3 if art=="saum" else (5 if art=="baeume" else 2)
			for i in zahl:
				var d := rng.randf()*TAU
				var radius := rng.randf_range(0.28,0.67) if art!="saum" else rng.randf()*0.12
				var fuss := ort+Vector3.RIGHT.rotated(Vector3.UP,d)*radius
				# Wechsel zwischen frisch gemähten Partien und blühenden Inseln.
				var wuchs := smoothstep(-0.64,0.38,typisch+0.38*sin(ort.z*0.71))
				var g := rng.randf_range(0.82,1.21)*(0.74+0.49*wuchs)
				var sorte := farbe if rng.randf()<0.53*absf(typisch) else 0
				lagen[sorte].append(Transform3D(Basis(Vector3.UP,d).scaled(Vector3(g*1.09,g*(0.88+0.34*wuchs),g*1.09)),fuss))
	for lagen: Array in felder.values():
		if Time.get_ticks_usec()-beginn >= budget_us:
			await baum.process_frame
			if not is_instance_valid(sektor) or not sektor.is_inside_tree() or sektor.is_queued_for_deletion():
				return
			beginn = Time.get_ticks_usec()
		_gruppen(sektor,lagen)


func _gruppen(sektor: Node3D, lagen: Array) -> void:
	for art in 3:
		if lagen[art].is_empty():
			continue
		while _horste.size()<=art:
			_horste.append(_horst(_horste.size()))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _horste[art]
		mm.instance_count = lagen[art].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,lagen[art][i])
		var gruppe := MultiMeshInstance3D.new()
		gruppe.name = "Strassensaum"
		gruppe.multimesh = mm
		gruppe.visibility_range_end = 82
		gruppe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sektor.add_child(gruppe)
