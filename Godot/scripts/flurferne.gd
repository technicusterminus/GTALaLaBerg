extends Node3D
## Grobnetz mit Originalrandpunkten. Keine StaticBody-Knoten im Fernbereich.
const PFAD := "res://strecke/flurweite.bin"
const FLUR := preload("res://shader/fuchstal.gdshader")
var bodenlicht: ImageTexture
var schlaege: ImageTexture
var ostkarte: ImageTexture
var flaechen := {}
var kronen := 0
var _baum := SphereMesh.new()

func _karte(pfad:String) -> ImageTexture:
	var bild:=Image.new()
	if bild.load_png_from_buffer(FileAccess.get_file_as_bytes(pfad))!=OK:
		push_error("Flurkarte unlesbar: "+pfad)
		return null
	return ImageTexture.create_from_image(bild)

func material(karte:ImageTexture, fern:bool=false) -> ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=FLUR
	mat.set_shader_parameter("flurstueck",karte)
	mat.set_shader_parameter("schlaege",schlaege)
	mat.set_shader_parameter("fern",fern)
	mat.set_shader_parameter("ostkarte",ostkarte)
	mat.set_shader_parameter("bodenlicht",bodenlicht)
	mat.set_shader_parameter("wiese",preload("res://texturen/wiese.jpg"))
	mat.set_shader_parameter("korn",preload("res://texturen/putz.jpg"))
	return mat

func _netz(datei:FileAccess) -> Array:
	var anzahl:=datei.get_32()
	var ecken:=datei.get_32()
	var daten:=[]
	daten.resize(Mesh.ARRAY_MAX)
	daten[Mesh.ARRAY_VERTEX]=datei.get_buffer(12*anzahl).to_vector3_array()
	daten[Mesh.ARRAY_NORMAL]=datei.get_buffer(12*anzahl).to_vector3_array()
	daten[Mesh.ARRAY_INDEX]=datei.get_buffer(4*ecken).to_int32_array()
	return daten

func _flaeche(daten:Array, mat:Material) -> MeshInstance3D:
	var netz:=ArrayMesh.new()
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,daten)
	var knoten:=MeshInstance3D.new()
	knoten.mesh=netz
	knoten.material_override=mat
	knoten.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(knoten)
	return knoten

func _wald(orte:PackedVector3Array) -> void:
	if orte.is_empty():return
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=_baum
	mm.instance_count=orte.size()
	kronen+=orte.size()
	for i in orte.size():
		var p:=orte[i]
		var f:=fposmod(p.x*0.414,1.0)
		var b:=2.8+1.6*f
		var h:=4.0+f*3.1
		mm.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(b,h,b)),p+Vector3.UP*(h+1.3)))
		mm.set_instance_color(i,Color(0.022,0.055,0.026).lerp(Color(0.065,0.103,0.036),f))
	var wald:=MultiMeshInstance3D.new()
	wald.multimesh=mm
	wald.visibility_range_begin=620
	wald.visibility_range_end=2600
	wald.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wald)

func vorbereiten() -> void:
	if schlaege!=null:return
	bodenlicht=_karte("res://strecke/flurlicht.bin")
	schlaege=_karte("res://strecke/flurschlaege.bin")
	ostkarte=_karte("res://strecke/flurost.bin")
	var mat:=material(_karte("res://strecke/flurferne.bin"),true)
	_baum.radius=1.0
	_baum.height=2.0
	_baum.radial_segments=5
	_baum.rings=2
	var laub:=StandardMaterial3D.new()
	laub.vertex_color_use_as_albedo=true
	laub.roughness=0.93
	_baum.material=laub
	var f:=FileAccess.open(PFAD,FileAccess.READ)
	if f==null:
		push_error("Fernnetz fehlt. Bitte Tools/erzeuge_flurweite.py ausführen.")
		return
	for i in f.get_32():
		var k:=f.get_buffer(8).to_int32_array()
		flaechen[Vector2i(k[0],k[1])]=_flaeche(_netz(f),mat)
		_wald(f.get_buffer(12*f.get_32()).to_vector3_array())
	# Ein gemeinsamer Umriss schließt den Horizont außerhalb der Spielwelt.
	var punkte:=PackedVector3Array()
	var normalen:=PackedVector3Array()
	var ind:=PackedInt32Array()
	for i in f.get_32():
		f.seek(f.get_position()+8)
		var daten:=_netz(f)
		var start:=punkte.size()
		punkte.append_array(daten[Mesh.ARRAY_VERTEX])
		normalen.append_array(daten[Mesh.ARRAY_NORMAL])
		for j in daten[Mesh.ARRAY_INDEX]:ind.append(start+j)
	var rand:=[]
	rand.resize(Mesh.ARRAY_MAX)
	rand[Mesh.ARRAY_VERTEX]=punkte
	rand[Mesh.ARRAY_NORMAL]=normalen
	rand[Mesh.ARRAY_INDEX]=ind
	var horizont:=ShaderMaterial.new()
	horizont.shader=preload("res://shader/flurrand.gdshader")
	_flaeche(rand,horizont)
	print("FLUR Fernnetz ",flaechen.size()," Kacheln, ",kronen," Kronen")

func nah(k:Vector2i,an:bool) -> void:
	if flaechen.has(k):flaechen[k].visible=not an
