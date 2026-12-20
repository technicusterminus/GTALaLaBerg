extends RefCounted
## Nah und fern benutzen dieselben Standorte und denselben Sichtbarkeitsmittelpunkt.
## Die räumliche Bündelung verhindert, dass ein naher Baum einen ganzen Stadtsektor
## mit allen Blättern in die höchste Detailstufe holt.
const ARTEN := ["Baum_Linde","Baum_Ahorn","Baum_Birke","Baum_Fichte","Strauch"]
static var _ferne := {}


static func stelle(eltern: Node3D, art: String, modell: Mesh, lagen: Array, reichweite: float) -> void:
	var box := modell.get_aabb()
	var nah := 34.0 if art == "Strauch" else 78.0
	var raster := 26.0 if art == "Strauch" else 56.0
	var zellen := {}
	# Standorte einmalig aus den Quelldaten übernehmen. Nur Sektorwurzeln
	# liefern Grasstandorte, nicht die Untergruppen für Beete und Dekoration.
	var registrieren := eltern.has_meta(&"index")
	var standorte: Dictionary = eltern.get_meta(&"baumstandorte",{})
	for t: Transform3D in lagen:
		# Dieselbe Wuchsform für Modell und Fernansicht. Den Stammfuß
		# beibehalten, auch wenn dieselbe Art in einer Allee oft vorkommt.
		if art != "Strauch":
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
	if registrieren:
		eltern.set_meta(&"baumstandorte",standorte)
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
