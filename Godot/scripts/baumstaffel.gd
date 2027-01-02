extends RefCounted
## Nah und fern benutzen dieselben Standorte und denselben Sichtbarkeitsmittelpunkt.
## Die räumliche Bündelung verhindert, dass ein naher Baum einen ganzen Stadtsektor
## mit allen Blättern in die höchste Detailstufe holt.
const ARTEN := ["Baum_Linde","Baum_Ahorn","Baum_Birke","Baum_Fichte","Strauch"]
const Abstand := preload("res://scripts/baumabstand.gd")
static var _ferne := {}


static func stelle(eltern: Node3D, art: String, modell: Mesh, lagen: Array, reichweite: float, fest := false) -> int:
	var box := modell.get_aabb()
	var hart := Abstand.raster(eltern) if art!="Strauch" else {}
	var stammradius := 0.16 if art=="Baum_Birke" else 0.235
	var anzahl := 0
	var gruppe: StaticBody3D
	var form: CylinderShape3D
	var nah := 34.0 if art == "Strauch" else 78.0
	var raster := 26.0 if art == "Strauch" else 56.0
	var zellen := {}
	var staemme: Array[Vector3] = []
	# Standorte einmalig aus den Quelldaten übernehmen. Nur Sektorwurzeln
	# liefern Grasstandorte, nicht die Untergruppen für Beete und Dekoration.
	var registrieren := eltern.has_meta(&"index")
	var standorte: Dictionary = eltern.get_meta(&"baumstandorte",{})
	for t: Transform3D in lagen:
		# Dieselbe Wuchsform für Modell und Fernansicht. Den Stammfuß
		# beibehalten, auch wenn dieselbe Art in einer Allee oft vorkommt.
		if art != "Strauch":
			# Erst die endgültige Stammposition prüfen, dann genau diesen
			# Standort an Kollision, Gras, Nahmodell und Fernkrone weitergeben.
			t.origin = stammort(t.origin)
			if not hart.is_empty() and Abstand.schneidet(hart,t.origin,stammradius):
				continue
			if fest:
				if gruppe==null:
					gruppe = StaticBody3D.new()
					gruppe.name = "Staemme"
					gruppe.collision_layer = 8
					gruppe.collision_mask = 0
					form = CylinderShape3D.new()
					form.height = 3.6
					form.radius = stammradius
				var eig := gruppe.create_shape_owner(gruppe)
				gruppe.shape_owner_set_transform(eig,Transform3D(Basis.IDENTITY,t.origin+Vector3.UP*1.65))
				gruppe.shape_owner_add_shape(eig,form)
			var ort := Vector2(t.origin.x,t.origin.z)
			var breit := fposmod(sin(ort.dot(Vector2(12.9898,78.233)))*43758.545,1.0)
			var hoehe := fposmod(sin(ort.dot(Vector2(39.61,17.83)))*17321.09,1.0)
			var faktor := Vector3(0.74+0.42*breit,0.87+0.29*hoehe,1.08-0.28*breit)
			# Kleinere Jungbäume in lockeren Gruppen, artspezifische Silhouetten.
			var jahrgang := sin(ort.x*0.073+ort.y*0.041)*0.5+0.5
			var jung := smoothstep(0.64,0.96,jahrgang*0.59+hoehe*0.41)
			if art == "Baum_Birke":
				faktor *= Vector3(0.83,1.06,0.86)
			elif art == "Baum_Linde":
				faktor *= Vector3(1.04,0.97,1.05)
			faktor *= Vector3.ONE.lerp(Vector3(0.65,0.78,0.65),jung)
			if art == "Baum_Fichte":
				faktor = faktor.lerp(Vector3.ONE,0.42)
			t.basis = t.basis * Basis.from_scale(faktor)
			if ort.x > -1050 and ort.x < -966 and ort.y > 750 and ort.y < 838:
				staemme.append(t.origin)
		anzahl += 1
		if registrieren:
			var feld := Vector2i(floori(t.origin.x/Gras.ZELLE),floori(t.origin.z/Gras.ZELLE))
			if not standorte.has(feld):
				standorte[feld] = []
			var radius := (1.6 if art=="Strauch" else 3.2)*clampf(t.basis.x.length(),0.6,1.6)
			standorte[feld].append([t.origin,radius])
		var k := Vector2i(floori(t.origin.x/raster),floori(t.origin.z/raster))
		if not zellen.has(k):
			zellen[k] = []
		zellen[k].append(t)
	if gruppe!=null:
		eltern.add_child(gruppe)
	if registrieren:
		eltern.set_meta(&"baumstandorte",standorte)
	if not staemme.is_empty() and eltern.is_inside_tree():
		_baumscheiben(eltern,staemme)
	var fern := {}
	for liste: Array in zellen.values():
		var erster: Transform3D = liste[0]
		var umfang := erster * box
		for i in range(1,liste.size()):
			var t: Transform3D = liste[i]
			umfang = umfang.merge(t * box)
		_gruppe(eltern,art,modell,liste,umfang,0.0,minf(nah,reichweite))
		if reichweite>nah:
			# Fernkronen brauchen nur zwei Dreiecke. Mehrere kleine Gruppen
			# teilen einen Aufruf, behalten aber ihre exakten Umschaltpunkte.
			var mitte := umfang.get_center()
			var block := Vector2i(floori(mitte.x/180.0),floori(mitte.z/180.0))
			if not fern.has(block):
				fern[block] = []
			fern[block].append([umfang,liste])
	for paket: Array in fern.values():
		_fernblock(eltern,art,_fernbild(art,box),paket,reichweite)
	return anzahl


static func _fernblock(eltern: Node3D, art: String, bild: QuadMesh, paket: Array, sicht: float) -> void:
	var anzahl := 0
	var box: AABB = paket[0][0]
	for teil: Array in paket:
		box = box.merge(teil[0])
		anzahl += teil[1].size()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = bild
	mm.instance_count = anzahl
	var index := 0
	for teil: Array in paket:
		var mitte: Vector3 = teil[0].get_center()
		if eltern.is_inside_tree():
			mitte = eltern.to_global(mitte)
		var parameter := Color(mitte.x,mitte.y,mitte.z,sicht)
		for t: Transform3D in teil[1]:
			mm.set_instance_transform(index,t)
			mm.set_instance_custom_data(index,parameter)
			index += 1
	mm.custom_aabb = box.grow(0.36)
	var inst := MultiMeshInstance3D.new()
	inst.name = art+"Ferne"
	inst.multimesh = mm
	inst.visibility_range_end = sicht + box.size.length()*0.5
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eltern.add_child(inst)


static func _fernbild(art: String, box: AABB) -> QuadMesh:
	if not _ferne.has(art):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shader/baumferne.gdshader")
		mat.set_shader_parameter("ansichten", preload("res://texturen/baumansichten.png"))
		mat.set_shader_parameter("art", float(ARTEN.find(art)))
		mat.set_shader_parameter("modellmitte",box.get_center())
		mat.set_shader_parameter("ausschnitt",box.size.length()*1.03)
		var bild := QuadMesh.new()
		bild.material = mat
		_ferne[art] = bild
	return _ferne[art]


static func _gruppe(eltern: Node3D, art: String, mesh: Mesh, lagen: Array, umfang: AABB,
		beginn: float, ende: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = lagen.size()
	for i in lagen.size():
		mm.set_instance_transform(i,lagen[i])
	mm.custom_aabb = umfang.grow(0.36)
	var inst := MultiMeshInstance3D.new()
	inst.name = art
	inst.multimesh = mm
	inst.visibility_range_begin = beginn
	inst.visibility_range_end = ende
	if beginn>0.0:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eltern.add_child(inst)


# Straßenbäume am Danziger Platz. Einmal pro Stamm, unabhängig von der
# Detailstufe der Krone. Der Sektor kann während der Wartezeit verschwinden.
static func _baumscheiben(eltern: Node3D, punkte: Array[Vector3]) -> void:
	var baum := eltern.get_tree()
	await baum.physics_frame
	await baum.physics_frame
	if not is_instance_valid(eltern) or not eltern.is_inside_tree():
		return
	var raum := eltern.get_world_3d().direct_space_state
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zahl := 0
	for p in punkte:
		var hit := raum.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.15,p-Vector3.UP*1.15,1))
		if hit.is_empty() or hit.normal.y < 0.94:
			continue
		var ort: Vector3 = hit.position
		if Stadt.auf_danziger_platz(Vector2(ort.x,ort.z)):
			continue
		var norm: Vector3 = hit.normal
		# Der Rost folgt dem Quergefälle. An Bordkanten den Außenradius
		# auf dem höheren Belag halten, keine Teile über die Fahrbahn legen.
		var radius := 0.59 if Vector2(ort.x,ort.z).distance_to(Vector2(-1035.01,776.50)) < 0.12 else 0.84
		for i in 12:
			var v := Vector3(cos(i*TAU/12),0,sin(i*TAU/12))
			var probe := ort+v*radius
			var rand := raum.intersect_ray(PhysicsRayQueryParameters3D.create(probe+Vector3.UP*0.4,probe-Vector3.UP*0.4,1))
			if rand.is_empty() or absf(norm.dot(rand.position-ort)) > 0.035:
				radius = 0.58
				break
		var basis := Basis(Quaternion(Vector3.UP,norm))
		var lage := eltern.global_transform.affine_inverse()*Transform3D(basis,ort)
		_scheibe(st,lage,radius)
		zahl += 1
	if zahl == 0:
		return
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.83
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	st.index()
	var inst := MeshInstance3D.new()
	inst.name = "Baumscheiben"
	inst.mesh = st.commit()
	inst.visibility_range_end = 78.0
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eltern.add_child(inst)


static func _scheibe(st: SurfaceTool, t: Transform3D, r: float) -> void:
	var eisen := Color("#494543").srgb_to_linear()
	var granit := Color("#b2a893").srgb_to_linear()
	var mulch := Color("#60432c").srgb_to_linear()
	var hohl := Color("#241f1b").srgb_to_linear()
	for i in 48:
		var a := i*TAU/48.0
		var b := (i+1)*TAU/48.0
		var k := fposmod(sin(i*45.7)*332.4,1.0)
		_ring(st,t,a,b,0.0,r*0.44,0.008,0.012,mulch*(0.73+0.42*k))
		_ring(st,t,a,b,r*0.44,r,0.010,0.010,hohl)
		_ring(st,t,a,b,r*0.44,r*0.49,0.025,0.025,eisen)
		_ring(st,t,a,b,r*0.67,r*0.70,0.022,0.022,eisen)
		_ring(st,t,a,b,r*0.84,r*0.88,0.025,0.025,eisen)
		_ring(st,t,a,a+0.044,r*0.49,r*0.84,0.024,0.024,eisen)
		var stein := granit*(0.78+0.26*fposmod(sin(floori(i/3.0)*15.2)*230.0,1.0))
		_ring(st,t,a+(0.012 if i%3==0 else 0.0),b,r*0.89,r,0.027,0.018,stein)
		_ring(st,t,a,b,r,r,0.018,-0.08,stein*0.58)


static func _ring(st: SurfaceTool,t: Transform3D,a: float,b: float,innen: float,aussen: float,
		h1: float,h2: float,ton: Color) -> void:
	var u := Vector3(cos(a),0,sin(a))
	var v := Vector3(cos(b),0,sin(b))
	var l := t*(u*innen+Vector3.UP*h1)
	var r := t*(v*innen+Vector3.UP*h1)
	var x := t*(u*aussen+Vector3.UP*h2)
	var y := t*(v*aussen+Vector3.UP*h2)
	st.set_normal(t.basis.y if innen!=aussen else t.basis*u)
	st.set_color(ton)
	st.add_vertex(l)
	st.add_vertex(x)
	st.add_vertex(y)
	if innen>0.0:
		st.add_vertex(l)
		st.add_vertex(y)
		st.add_vertex(r)


## Den Stamm an der Radwegkante für Modell und Fahrzeugkollision gemeinsam versetzen.
static func stammort(p: Vector3) -> Vector3:
	if Vector2(p.x,p.z).distance_squared_to(Vector2(-1034.619,776.282)) < 0.01:
		return p + Vector3(-0.391,-0.003,0.219)
	return p
