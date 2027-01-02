extends RefCounted
## Echtes Gelände östlich der Fuchstalbahn, X -1355 bis -495 und Z 2180 bis 7812.
## Höhen, Flurkarte, Schläge, Bäume und Häuser erzeugt Tools/baue_bahnflur.py. Dreiecke,
## Kollision und jede Höhenabfrage benutzen dieselben Stützpunkte. An der Unterführung der B 17 ersetzt
## tief.bin die groben Felder durch ein Raster von 2 m mit zwei Ebenen: Einschnitt und Deckel.
const ORDNER := "res://strecke/bahnflur/"
const AB := Vector2(-1355,2180)
const GROESSE := Vector2(860,5632)
const SPALTEN := 87
const REIHEN := 705
const JE := 32                 ## Reihen zu 8 m je Abschnitt
const DORF := preload("res://shader/dorf.gdshader")
var hoehen := PackedFloat32Array()
var weite: Node3D              ## Fernflur des Fuchstals für die Baumkronen in der Ferne
var _schlaege: ImageTexture
var _licht: ImageTexture
var _auftraege := {}          ## Abschnitt -> [Auftrag, Ergebnis]
var _tief := {}               ## grobes Feld -> Nummer des feinen Blocks zu 5 x 6 Höhen
var _unten := PackedFloat32Array()
var _oben := PackedFloat32Array()
var _wand := PackedFloat32Array()   ## Wandlinien: zweimal Normale nach Osten und Abstand
var _netze := []              ## je Abschnitt [Orte, Normalen, Nummern]


func _init() -> void:
	hoehen = FileAccess.get_file_as_bytes(ORDNER+"hoehen.bin").to_float32_array()
	if hoehen.size() != SPALTEN*REIHEN:
		push_error("Bahnflur fehlt. Bitte Tools/baue_bahnflur.py ausführen.")
	_lies_tief(FileAccess.get_file_as_bytes(ORDNER+"tief.bin"))


func _lies_tief(d: PackedByteArray) -> void:
	if d.size()<32:
		push_error("tief.bin fehlt. Bitte Tools/baue_bahnflur.py ausführen.")
		return
	var n := d.decode_s32(0)
	_wand = d.slice(8,32).to_float32_array()
	var o := 32
	var felder := d.slice(o,o+n*4).to_int32_array()
	for i in n:
		_tief[felder[i]] = i
	o += n*4
	_unten = d.slice(o,o+n*120).to_float32_array()
	_oben = d.slice(o+n*120,o+n*240).to_float32_array()
	o += n*240
	for nr in d.decode_s32(4):
		var ecken := d.decode_s32(o)
		var nummern := d.decode_s32(o+4)
		o += 8
		_netze.append([d.slice(o,o+ecken*12).to_vector3_array(),d.slice(o+ecken*12,o+ecken*24).to_vector3_array(),
				d.slice(o+ecken*24,o+ecken*24+nummern*4).to_int32_array()])
		o += ecken*24+nummern*4


## Auf dem Deckel und in seiner Verlängerung gilt die obere Ebene.
func auf_deckel(x: float, z: float) -> bool:
	return _wand.size()==6 and x*_wand[0]+z*_wand[1]>=_wand[2] and x*_wand[3]+z*_wand[4]<=_wand[5]


func hoehe(x: float, z: float) -> float:
	var u := clampf((x-AB.x)*0.1,0.0,SPALTEN-1.0)
	var v := clampf((z-AB.y)*0.125,0.0,REIHEN-1.0)
	var i := mini(SPALTEN-2,floori(u))
	var j := mini(REIHEN-2,floori(v))
	var k := j*SPALTEN+i
	u -= i
	v -= j
	if _tief.has(k):
		var raster := _oben if auf_deckel(x,z) else _unten
		u *= 5.0
		v *= 4.0
		i = mini(4,floori(u))
		j = mini(3,floori(v))
		u -= i
		v -= j
		k = _tief[k]*30+j*6+i
		if u+v <= 1.0:
			return raster[k]*(1.0-u-v)+raster[k+1]*u+raster[k+6]*v
		return raster[k+7]*(u+v-1.0)+raster[k+6]*(1.0-u)+raster[k+1]*(1.0-v)
	if u+v <= 1.0:
		return hoehen[k]*(1.0-u-v)+hoehen[k+1]*u+hoehen[k+SPALTEN]*v
	return hoehen[k+SPALTEN+1]*(u+v-1.0)+hoehen[k+SPALTEN]*(1.0-u)+hoehen[k+1]*(1.0-v)


func _lies(datei: String, stufen := false) -> Image:
	var bild := Image.new()
	if bild.load_png_from_buffer(FileAccess.get_file_as_bytes(ORDNER+datei)) != OK:
		push_error("Bahnflurkarte unlesbar: "+datei)
		return null
	if stufen:
		bild.generate_mipmaps()
	return bild


## Karte und Netz im Hintergrund rechnen. Wahr, sobald boden() ohne Wartezeit bauen kann.
func bereite(nr: int) -> bool:
	if not _auftraege.has(nr):
		var ergebnis := []
		_auftraege[nr] = [WorkerThreadPool.add_task(_rechne.bind(nr,ergebnis),false,"Bahnflur"),ergebnis]
	return WorkerThreadPool.is_task_completed(_auftraege[nr][0])


func beenden() -> void:
	for nr: int in _auftraege:
		WorkerThreadPool.wait_for_task_completion(_auftraege[nr][0])
	_auftraege.clear()


func _rechne(nr: int, ergebnis: Array) -> void:
	var karte := _lies("%02d.rgb" % nr,true)
	var orte := PackedVector3Array()
	var normalen := PackedVector3Array()
	var uv := PackedVector2Array()
	var ecken := PackedInt32Array()
	var flaechen := PackedVector3Array()
	# Normalen aus den Nachbarhöhen, so ist an den Abschnittsgrenzen keine Kante zu sehen.
	for j in JE+1:
		var reihe := nr*JE+j
		var c := maxi(reihe-1,0)
		var d := mini(reihe+1,REIHEN-1)
		for i in SPALTEN:
			var k := reihe*SPALTEN+i
			var a := maxi(i-1,0)
			var b := mini(i+1,SPALTEN-1)
			normalen.append(Vector3(
				(hoehen[reihe*SPALTEN+a]-hoehen[reihe*SPALTEN+b])/(10.0*(b-a)),1.0,
				(hoehen[c*SPALTEN+i]-hoehen[d*SPALTEN+i])/(8.0*(d-c))).normalized())
			uv.append(Vector2((i*30.0+0.5)/2581.0,(j*24.0+0.5)/769.0))
			orte.append(Vector3(AB.x+i*10.0,hoehen[k],AB.y+reihe*8.0))
			if i>0 and j>0 and not _tief.has(k-SPALTEN-1):
				var n := j*SPALTEN+i
				for ecke: int in [n-SPALTEN-1,n-SPALTEN,n-1,n-SPALTEN,n,n-1]:
					ecken.append(ecke)
					flaechen.append(orte[ecke])
	if nr<_netze.size():
		var ab := orte.size()
		for ort: Vector3 in _netze[nr][0]:
			orte.append(ort)
			uv.append(Vector2(((ort.x-AB.x)*3.0+0.5)/2581.0,((ort.z-AB.y-nr*JE*8.0)*3.0+0.5)/769.0))
		normalen.append_array(_netze[nr][1])
		for ecke: int in _netze[nr][2]:
			ecken.append(ab+ecke)
			flaechen.append(orte[ab+ecke])
	var daten := []
	daten.resize(Mesh.ARRAY_MAX)
	daten[Mesh.ARRAY_VERTEX] = orte
	daten[Mesh.ARRAY_NORMAL] = normalen
	daten[Mesh.ARRAY_TEX_UV] = uv
	daten[Mesh.ARRAY_INDEX] = ecken
	ergebnis.append_array([karte,daten,flaechen])


func boden(g: Node3D, nr: int) -> void:
	if _schlaege == null:
		_schlaege = ImageTexture.create_from_image(_lies("schlaege.bin"))
		_licht = ImageTexture.create_from_image(_lies("licht.bin"))
	bereite(nr)
	WorkerThreadPool.wait_for_task_completion(_auftraege[nr][0])
	var ergebnis: Array = _auftraege[nr][1]
	_auftraege.erase(nr)
	if ergebnis[0] == null:
		return
	var netz := ArrayMesh.new()
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ergebnis[1])
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shader/fuchstal.gdshader")
	mat.set_shader_parameter("flurstueck",ImageTexture.create_from_image(ergebnis[0]))
	mat.set_shader_parameter("schlaege",_schlaege)
	mat.set_shader_parameter("bodenlicht",_licht)
	mat.set_shader_parameter("feld_ab",AB)
	mat.set_shader_parameter("feld_groesse",GROESSE)
	mat.set_shader_parameter("wiese",preload("res://texturen/wiese.jpg"))
	mat.set_shader_parameter("korn",preload("res://texturen/putz.jpg"))
	_koerper(g,netz,mat,"Feldflur",1580.0,ergebnis[2])


func _koerper(g: Node3D, netz: Mesh, stoff: Material, titel: String, sicht: float,
		flaechen: PackedVector3Array) -> void:
	var bild := MeshInstance3D.new()
	bild.name = titel
	bild.mesh = netz
	bild.material_override = stoff
	bild.visibility_range_end = sicht
	bild.visibility_range_end_margin = 18.0
	if titel == "Feldflur":
		bild.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(bild)
	var traeger := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(flaechen)
	shape.backface_collision = true
	form.shape = shape
	traeger.add_child(form)
	g.add_child(traeger)


## Bäume und Häuser kommen einen Schritt nach dem Boden, damit kein Bild lange hängt.
func bewuchs(g: Node3D, nr: int) -> void:
	var roh := FileAccess.get_file_as_bytes(ORDNER+"%02d.bin" % nr)
	if roh.size() < 4:
		return
	var n := roh.decode_u32(0)
	var a := roh.slice(4,4+n*12).to_float32_array()
	var arten := ["Baum_Linde","Baum_Ahorn","Baum_Fichte","Baum_Fichte"]
	var baeume := {"Baum_Linde":[],"Baum_Ahorn":[],"Baum_Fichte":[]}
	var fern: Array[PackedVector3Array] = [PackedVector3Array(),PackedVector3Array(),PackedVector3Array(),PackedVector3Array()]
	for k in range(0,a.size(),3):
		var ort := Vector3(a[k],hoehe(a[k],a[k+1]),a[k+1])
		var m := 0.73+0.49*fposmod(ort.x*0.414,1.0)
		baeume[arten[int(a[k+2])]].append(Transform3D(Basis(Vector3.UP,ort.x).scaled(Vector3.ONE*m),ort-Vector3.UP*0.09))
		fern[clampi(floori((ort.x-AB.x)/215.0),0,3)].append(ort)
	Moebel.stelle_modelle(g,baeume,650)
	if weite != null:
		weite.vorbereiten()
		for teil in fern:
			weite._wald(teil)
	var v := roh.slice(4+n*12).to_float32_array()
	if v.is_empty():
		return
	var haus := SurfaceTool.new()
	haus.begin(Mesh.PRIMITIVE_TRIANGLES)
	haus.set_smooth_group(-1)
	for k in range(0,v.size(),6):
		haus.set_uv(Vector2(v[k+3],v[k+4]))
		haus.set_uv2(Vector2(v[k+5],0))
		haus.add_vertex(Vector3(v[k],v[k+1],v[k+2]))
	haus.generate_normals()
	var netz := haus.commit()
	var wand := ShaderMaterial.new()
	wand.shader = DORF
	wand.set_shader_parameter("ziegel",preload("res://texturen/dach.jpg"))
	wand.set_shader_parameter("putz",preload("res://texturen/putz.jpg"))
	_koerper(g,netz,wand,"Haeuser",1500.0,netz.get_faces())
