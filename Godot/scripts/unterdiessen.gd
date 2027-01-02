extends Node3D
## Häuser von Unterdießen in Zellen zu 100 m. Der Grobteil (Wände, Dächer, Fenster) steht im ganzen
## Ladebereich, der Feinteil (Läden, Pfetten, Rinnen, Balkonleisten) nur in der Nähe.
## Daten: Tools/baue_unterdiessen.py. Die Kollision bleibt bei den Kacheln in fuchstal.gd.
const DATEI := "res://strecke/unterdiessen.bin"
const KACHEL_AB := Vector2(-5355,1780)
const KARTE := "res://strecke/unterdiessen_boden.bin"
const GARTEN := "res://strecke/unterdiessen_garten.json"
## Je Teil: Laden ab, Entladen ab, Sichtweite (0 = ganz), wirft Schatten.
const TEILE := [["Haus",900.0,1150.0,0.0,true],["Kleinteile",330.0,420.0,300.0,false],["Zaun",260.0,340.0,240.0,true],
	["Hecke",420.0,520.0,400.0,true],["Leitung",500.0,620.0,480.0,false]]
## Licht an den nächsten Laternen, sobald es dunkel wird.
const LICHTER := 8
var zellen := []                 ## {m: Vector2, teile: [[Ecken, Indizes, gepackt, roh, Stelle], ...], n: [Knoten, Knoten]}
var flur                         ## fuchstal.gd
var lampen: Array[Vector3] = []
var _stoffe: Array[ShaderMaterial] = []
var _baeume := {}                ## Kachel -> [[Art, Ort, Maß, Drehung], ...]
var _rodung := {}
var _koerper := {}               ## Zellenmitte -> [[Enden, Höhe, Dicke in cm], ...]
var _lichter: Array[OmniLight3D] = []
var _lichttakt := 0.0
var _datei: FileAccess
var _takt := 0.0
var _karte: ImageTexture
var _offen := 0


func _ready() -> void:
	name = "Unterdiessen"
	_datei = FileAccess.open(DATEI,FileAccess.READ)
	if _datei==null:
		push_error("Dorf fehlt: "+DATEI)
		set_process(false)
		return
	for i in _datei.get_32():
		var m := Vector2(_datei.get_float(),_datei.get_float())
		var teile := []
		for k in TEILE.size():
			teile.append([_datei.get_32(),_datei.get_32(),_datei.get_32(),_datei.get_32(),0])
		zellen.append({"m":m,"teile":teile,"n":[null,null,null,null,null]})
	var stelle := _datei.get_position()
	for z: Dictionary in zellen:
		for t: Array in z.teile:
			t[4] = stelle
			stelle += t[2]
	var haus := ShaderMaterial.new()
	haus.shader = preload("res://shader/dorfhaus.gdshader")
	haus.set_shader_parameter("dachfoto",preload("res://texturen/foto_dach_farbe.jpg"))
	haus.set_shader_parameter("dachrelief",preload("res://texturen/foto_dach_relief.jpg"))
	haus.set_shader_parameter("putz",preload("res://texturen/putz.jpg"))
	var zaun := ShaderMaterial.new()
	zaun.shader = preload("res://shader/dorfzaun.gdshader")
	var hecke := ShaderMaterial.new()
	hecke.shader = preload("res://shader/schnitthecke.gdshader")
	hecke.set_shader_parameter("kleinlaub",preload("res://texturen/laub.jpg"))
	hecke.set_shader_parameter("breitlaub",preload("res://texturen/laub2.jpg"))
	var draht := ShaderMaterial.new()
	draht.shader = preload("res://shader/leitung.gdshader")
	_stoffe = [haus,haus,zaun,hecke,draht]
	_lies_garten()


func _lies_garten() -> void:
	var g: Variant = JSON.parse_string(FileAccess.get_file_as_string(GARTEN))
	if not g is Dictionary:
		push_error("Gärten fehlen: "+GARTEN)
		return
	for art: String in g.baeume:
		var a: Array = g.baeume[art]
		for i in range(0,a.size(),4):
			var e := Vector2i(floori((a[i]-KACHEL_AB.x)/400.0),floori((a[i+1]-KACHEL_AB.y)/400.0))*400+Vector2i(KACHEL_AB)
			_baeume.get_or_add(e,[]).append([art,Vector2(a[i],a[i+1]),a[i+2],a[i+3]])
	for z: Array in g.rodung:
		_rodung[Vector2i(z[0],z[1])] = true
	for l: Array in g.lampen:
		lampen.append(Vector3(l[0],l[1],l[2]))
	for k: Array in g.koerper:
		var z := Vector2(floorf((k[0]+k[3])*0.00005)*100.0+50.0,floorf((k[2]+k[5])*0.00005)*100.0+50.0)
		_koerper.get_or_add(z,[]).append(k)


## Zäune, Mauern und Hecken einer Zelle als feste Körper. Masten und Laternen sind dünn genug zum Umfahren.
func _baue_koerper(z: Dictionary, eltern: Node3D) -> void:
	var liste: Array = _koerper.get(z.m,[])
	if liste.is_empty():
		return
	var traeger := StaticBody3D.new()
	traeger.name = "Zaunkoerper"
	for k: Array in liste:
		var a := Vector3(k[0],k[1],k[2])*0.01
		var b := Vector3(k[3],k[4],k[5])*0.01
		var kasten := BoxShape3D.new()
		# Unten 30 cm im Boden, damit an Hängen keine Lücke bleibt.
		kasten.size = Vector3(a.distance_to(b),k[6]*0.01+0.3,k[7]*0.01)
		var form := CollisionShape3D.new()
		form.shape = kasten
		var laengs := (b-a).normalized()
		var quer := laengs.cross(Vector3.UP).normalized()
		form.transform = Transform3D(Basis(laengs,quer.cross(laengs),quer),(a+b)*0.5+Vector3.UP*(k[6]*0.005-0.15)-Vector3(z.m.x,0,z.m.y))
		traeger.add_child(form)
	eltern.add_child(traeger)


## Flurgehölz im Ort weglassen: Dort stehen stattdessen die Baummodelle der Stadt.
func lichte_gehoelz(daten: PackedFloat32Array) -> PackedFloat32Array:
	if _rodung.is_empty():
		return daten
	var aus := PackedFloat32Array()
	for i in range(0,daten.size(),16):
		if not _rodung.has(Vector2i(floori(daten[i+3]/10.0),floori(daten[i+11]/10.0))):
			aus.append_array(daten.slice(i,i+16))
	return aus


## Bäume und Sträucher der Gärten für eine Kachel, in die Liste von fuchstal.gd.
func baeume(e: Vector2i, liste: Dictionary) -> void:
	for b: Array in _baeume.get(e,[]):
		var y: float = flur.hoehe(b[1])
		if is_finite(y):
			liste.get_or_add(b[0],[]).append(Transform3D(Basis(Vector3.UP,b[3]).scaled(Vector3.ONE*b[2]),Vector3(b[1].x,y-0.06,b[1].y)))


func _beleuchte(p: Vector3) -> void:
	var nacht: float = Wetter.nachtwert
	if nacht<0.05 and _lichter.is_empty():
		return
	while _lichter.size()<LICHTER:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0,0.83,0.58)
		l.omni_range = 15.0
		l.omni_attenuation = 1.25
		l.shadow_enabled = false
		add_child(l)
		_lichter.append(l)
	var nah := lampen.duplicate()
	nah = nah.filter(func(o: Vector3) -> bool: return o.distance_squared_to(p)<25600.0)
	nah.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(p)<b.distance_squared_to(p))
	for i in LICHTER:
		var an := i<nah.size() and nacht>=0.05
		_lichter[i].visible = an
		if an:
			_lichter[i].position = nah[i]-Vector3.UP*0.35
			_lichter[i].light_energy = 3.2*nacht*(1.0-smoothstep(90.0,150.0,nah[i].distance_to(p)))


## Kacheln im Ort zeichnen Straßen, Höfe und Bach nach der Abstandskarte.
func boden(mat: ShaderMaterial, e: Vector2i) -> void:
	if not Rect2(-4000,7200,1080,1040).intersects(Rect2(Vector2(e),Vector2(400,400))):
		return
	if _karte==null:
		var bild := Image.new()
		if bild.load_png_from_buffer(FileAccess.get_file_as_bytes(KARTE))!=OK:
			push_error("Dorfboden fehlt: "+KARTE)
			return
		bild.generate_mipmaps()
		_karte = ImageTexture.create_from_image(bild)
	mat.set_shader_parameter("dorfkarte",_karte)
	mat.set_shader_parameter("dorf",true)


## Wie viele Zellen in Reichweite noch fehlen.
func offen() -> int:
	return _offen


func _process(dt: float) -> void:
	_takt -= dt
	if _takt>0.0:
		return
	_takt = 0.05
	var kamera := get_viewport().get_camera_3d()
	if kamera==null:
		return
	var p := Vector2(kamera.global_position.x,kamera.global_position.z)
	if p.distance_squared_to(Vector2(-3500,7750))>4.0e6 and _offen==0 and get_child_count()==0:
		_takt = 0.5
		return
	_lichttakt -= 0.05
	if _lichttakt<0.0:
		_lichttakt = 0.4
		_beleuchte(kamera.global_position)
	var beste: Dictionary = {}
	var art := 0
	var nah := INF
	_offen = 0
	for z: Dictionary in zellen:
		var weit: float = z.m.distance_to(p)
		for k in TEILE.size():
			if z.teile[k][1]==0:
				continue
			if z.n[k]!=null:
				if weit>TEILE[k][2]:
					z.n[k].queue_free()
					z.n[k] = null
					if k==0:
						_zeige_kacheln(z.m,true)
			elif weit<TEILE[k][1]:
				_offen += 1
				var rang := weit+k*120.0
				if rang<nah:
					nah = rang
					beste = z
					art = k
	if not beste.is_empty():
		_baue(beste,art)
		_offen -= 1
		_takt = 0.0


func _baue(z: Dictionary, k: int) -> void:
	var t: Array = z.teile[k]
	var n: int = t[0]
	_datei.seek(t[4])
	var b := _datei.get_buffer(t[2]).decompress(t[3],FileAccess.COMPRESSION_GZIP)
	var daten := []
	daten.resize(Mesh.ARRAY_MAX)
	daten[Mesh.ARRAY_VERTEX] = b.slice(0,n*12).to_vector3_array()
	daten[Mesh.ARRAY_NORMAL] = b.slice(n*12,n*24).to_vector3_array()
	daten[Mesh.ARRAY_TEX_UV] = b.slice(n*24,n*32).to_vector2_array()
	daten[Mesh.ARRAY_TEX_UV2] = b.slice(n*32,n*40).to_vector2_array()
	# Farben liegen als Bytes vor; als Farbfeld braucht Godot Fließkommazahlen.
	daten[Mesh.ARRAY_COLOR] = Image.create_from_data(n,1,false,Image.FORMAT_RGBA8,b.slice(n*40,n*44)) if n<=16384 else null
	if daten[Mesh.ARRAY_COLOR]!=null:
		var bild: Image = daten[Mesh.ARRAY_COLOR]
		bild.convert(Image.FORMAT_RGBAF)
		daten[Mesh.ARRAY_COLOR] = bild.get_data().to_color_array()
	else:
		var farben := PackedColorArray()
		for a in range(0,n,16384):
			var e := mini(a+16384,n)
			var bild := Image.create_from_data(e-a,1,false,Image.FORMAT_RGBA8,b.slice(n*40+a*4,n*40+e*4))
			bild.convert(Image.FORMAT_RGBAF)
			farben.append_array(bild.get_data().to_color_array())
		daten[Mesh.ARRAY_COLOR] = farben
	daten[Mesh.ARRAY_INDEX] = b.slice(n*44).to_int32_array()
	var netz := ArrayMesh.new()
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,daten)
	var knoten := MeshInstance3D.new()
	# Eindeutige Namen, damit --fpswechsel=Dorf alle Teile erfasst.
	knoten.name = "Dorf%s_%d_%d" % [TEILE[k][0],z.m.x,z.m.y]
	knoten.mesh = netz
	knoten.material_override = _stoffe[k]
	knoten.position = Vector3(z.m.x,0,z.m.y)
	if TEILE[k][3]>0.0:
		# Die Sichtweite zählt ab Zellenmitte; am Rand stehende Teile dürfen nicht zu früh weg.
		knoten.visibility_range_end = TEILE[k][3]
		knoten.visibility_range_end_margin = 20.0
	if not TEILE[k][4]:
		knoten.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(knoten)
	z.n[k] = knoten
	if k==1:
		_baue_koerper(z,knoten)
	if k==0:
		_zeige_kacheln(z.m,false)


## Das einfache Haus der Kachel verschwindet erst, wenn alle Zellen darüber stehen.
func _zeige_kacheln(m: Vector2, an: bool) -> void:
	for e: Vector2i in flur.aktiv:
		var r := Rect2(Vector2(e),Vector2(400,400))
		if r.grow(60.0).has_point(m):
			pruefe_kachel(e)


func pruefe_kachel(e: Vector2i) -> void:
	var eintrag: Array = flur.aktiv[e]
	if eintrag.size()<3 or eintrag[2]==null:
		return
	var r := Rect2(Vector2(e),Vector2(400,400)).grow(49.0)
	var dabei := 0
	var fertig := true
	for z: Dictionary in zellen:
		if r.has_point(z.m):
			dabei += 1
			if z.n[0]==null and z.teile[0][1]>0:
				fertig = false
	eintrag[2].visible = not (fertig and dabei>0)
