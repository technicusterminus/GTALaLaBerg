extends RefCounted
## Nah und fern benutzen dieselben Standorte und denselben Sichtbarkeitsmittelpunkt.
## Die räumliche Bündelung verhindert, dass ein naher Baum einen ganzen Stadtsektor
## mit allen Blättern in die höchste Detailstufe holt.
const ARTEN := ["Baum_Linde","Baum_Ahorn","Baum_Birke","Baum_Fichte","Strauch"]
static var _ferne := {}


static func stelle(eltern: Node3D, art: String, modell: Mesh, lagen: Array, reichweite: float) -> void:
	var box := modell.get_aabb()
	var nah := 64.0 if art == "Strauch" else 132.0
	var raster := 38.0 if art == "Strauch" else 84.0
	var zellen := {}
	for t: Transform3D in lagen:
		var k := Vector2i(floori(t.origin.x/raster),floori(t.origin.z/raster))
		if not zellen.has(k):
			zellen[k] = []
		zellen[k].append(t)
	for liste: Array in zellen.values():
		var erster: Transform3D = liste[0]
		var umfang := erster * box
		for i in range(1,liste.size()):
			var t: Transform3D = liste[i]
			umfang = umfang.merge(t * box)
		_gruppe(eltern,art,modell,liste,umfang,0.0,minf(nah,reichweite))
		if reichweite>nah:
			_gruppe(eltern,art+"Ferne",_fernbild(art,box),liste,umfang,nah,reichweite)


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
