extends Node3D
## Außenwände der LoD2-Reihenhäuser. Lokales +Z weist bei Haus 0 bis 6 in
## den Garten, bei den übrigen Häusern zum Eingang.
const FRONTEN := [
	Vector4(-1611.41,-46.83,-1609.73,-41.72), Vector4(-1609.73,-41.72,-1608.11,-36.77),
	Vector4(-1608.11,-36.77,-1606.49,-31.83), Vector4(-1606.49,-31.83,-1604.80,-26.72),
	Vector4(-1604.31,-26.85,-1602.75,-22.08), Vector4(-1602.75,-22.08,-1601.13,-17.13),
	Vector4(-1601.13,-17.13,-1599.45,-12.0),
	Vector4(-1658.80,-19.86,-1664.12,-18.12), Vector4(-1653.48,-21.61,-1658.80,-19.86),
	Vector4(-1647.97,-23.42,-1653.48,-21.61), Vector4(-1640.97,-19.42,-1646.07,-17.74),
	Vector4(-1635.63,-21.17,-1640.97,-19.42), Vector4(-1630.33,-22.90,-1633.86,-21.76),
	Vector4(-1625.00,-24.66,-1630.33,-22.91), Vector4(-1619.48,-26.47,-1625.00,-24.66),
	Vector4(-1610.20,9.92,-1612.62,2.68), Vector4(-1610.56,14.45,-1611.88,10.49),
	Vector4(-1605.54,24.05,-1607.90,16.93), Vector4(-1603.18,31.19,-1605.54,24.05),
	Vector4(-1642.87,21.18,-1645.07,14.50), Vector4(-1639.60,27.96,-1641.93,20.87),
	Vector4(-1637.24,35.10,-1639.60,27.96), Vector4(-1634.88,42.25,-1637.24,35.10),
	Vector4(-1694.99,30.56,-1692.64,37.67), Vector4(-1692.64,37.67,-1690.31,44.75),
	Vector4(-1690.31,44.75,-1687.96,51.86), Vector4(-1687.96,51.86,-1685.59,59.01)
]
# Reihenfolge wie FRONTEN. Benachbarte Haushälften teilen Traufe und Grundriss,
# bekamen im Lauf der Zeit aber unterschiedliche Fenster und Dachausbauten.
enum Fenster { HOLZ, OBERLICHT, TEILUNG, PANORAMA, SPROSSEN, ALU }
const FENSTERFOLGE := [0,3,1,5,2,4,3, 1,3,0,2,5,4,3,1, 2,1,5,0, 3,0,4,2, 1,5,0,3]
# Anstrich, Körnung und Sockelhöhe der benachbarten Reihenhäuser.
const PUTZFARBEN := ["#eee9df", "#e5bf93", "#f2e4c9", "#cead94", "#ddd6c9", "#d7c8ac", "#c4cdc2", "#e9cbb8", "#d4bfae"]
const ANSTRICHE := [2,0,1,4,7,2,0, 3,8,0,5,2,1,4,6, 0,2,7,4, 1,5,0,8, 2,0,1,4]
const KOERNUNG := [0,2,1,2,0,1,0,1,2]
const SOCKELHOEHE := [0.24,0.43,0.32,0.54,0.28,0.38,0.31,0.46,0.35]
const SOCKELTON := ["#a9aaa1","#ad9079","#c6bba7","#968c80","#b5b0a6","#a0947c","#959c91","#b3a092","#ab9889"]
enum Hecke { THUJA, LIGUSTER, HAINBUCHE, MISCHUNG }
const HECKENLAUB := [Color("#527039"),Color("#588043"),Color("#697740"),Color("#71874b")]
const RAHMEN := ["#74533d","#f4efe1","#c4c8bb","#deded3","#8a9786","#5a6161"]
const FALZ := ["#4c372c","#c3beb0","#999e92","#adaea6","#687565","#414849"]
const SOLARFELDER := [Vector2(227,1454),Vector2(251,1496),Vector2(267,1519),
	Vector2(183,1631),Vector2(196,1656),Vector2(89,1686),Vector2(317,1602)]
const DECKUNGEN := ["#b76c49","#976049","#be754e","#9e5541","#925740","#bc7855","#a25d47",
	"#995c46","#b46b49","#a45d41","#b77a5d","#9b6d57","#996045","#b66648","#ac7158",
	"#a65d43","#ad7154","#ad6550","#81584b","#ad6748","#b47652","#96553f","#ab6952",
	"#ac7356","#815e52","#b66b49","#a15c45"]
static var _dachkarte: ImageTexture


static func dachkarte() -> Texture2D:
	if _dachkarte != null:
		return _dachkarte
	const PIXEL := 0.25
	const URSPRUNG := Vector2(-1712,-56)
	var bild := Image.create(512,512,false,Image.FORMAT_RGBA8)
	for i in FRONTEN.size():
		var f: Vector4 = FRONTEN[i]
		var a := Vector2(f.x,f.y)
		var b := Vector2(f.z,f.w)
		var weg := a.direction_to(b)
		var innen := Vector2(weg.y,-weg.x)
		var breite := a.distance_to(b)
		var bereich := Rect2(a,Vector2.ZERO).expand(b).expand(a+innen*12.0).expand(b+innen*12.0).grow(0.6)
		var farbe := Color(DECKUNGEN[i])
		for z in range(maxi(0,floori((bereich.position.y-URSPRUNG.y)/PIXEL)),mini(512,ceili((bereich.end.y-URSPRUNG.y)/PIXEL))):
			for x in range(maxi(0,floori((bereich.position.x-URSPRUNG.x)/PIXEL)),mini(512,ceili((bereich.end.x-URSPRUNG.x)/PIXEL))):
				var rel := URSPRUNG+(Vector2(x,z)+Vector2(0.5,0.5))*PIXEL-a
				var laengs := rel.dot(weg)
				var tiefe := rel.dot(innen)
				if laengs>=0.0 and laengs<breite and tiefe>=-0.44 and tiefe<11.75:
					bild.set_pixel(x,z,farbe)
	bild.generate_mipmaps()
	_dachkarte=ImageTexture.create_from_image(bild)
	return _dachkarte


const GEHOELZ := [Vector2(109,1341),Vector2(136,1354),Vector2(163,1351),Vector2(190,1372),
	Vector2(213,1352),Vector2(226,1387),Vector2(229,1338),Vector2(282,1371),Vector2(281,1409),
	Vector2(298,1432),Vector2(314,1455),Vector2(326,1483),Vector2(332,1513),Vector2(345,1535),
	Vector2(361,1556),Vector2(377,1581),Vector2(397,1604),Vector2(421,1618),Vector2(432,1641)]
var sektor: Vector2i
var fronten := 0
var _frames := 0
var _gruppen := {}
var _modell := Brueckenmodell.new()
var _strauch: Mesh
var _laub: Array[Transform3D] = []
var _beete := SurfaceTool.new()
var _stauden := SurfaceTool.new()
var _hecken := SurfaceTool.new()
var _hat_hecke := false
var _zwerchdach := SurfaceTool.new()
var _hat_zwerchdach := false
var _hat_beet := false
var _hat_stauden := false
var _hauslampen: Array[SpotLight3D] = []
var _milchglas := StandardMaterial3D.new()
var _lichttakt := 0.0
var _hauswege := {}
var _zaunpaar: Array[Passant] = []
var _thema := 0
var garagenzufahrten := 0
const ZAUNPLAUSCH := [
	["Sind das die Kräuter vom Wochenmarkt?", "Ja, riech mal! Der Thymian hat den Winter überstanden."],
	["Soll ich dir vom REWE was mitbringen?", "Eine Milch wär lieb. Ich bring dir später das Geld rüber."],
	["Deine Blumen sind früh dran dieses Jahr.", "Die Ecke hier kriegt schon morgens Sonne."],
	["Hast du die kleine Schaufel noch?", "Ja! Ich leg sie dir nachher ans Gartentürl."],
]


func _process(delta: float) -> void:
	_lichttakt -= delta
	if _lichttakt > 0.0 or _hauslampen.is_empty():
		return
	_lichttakt = 0.25
	_zaunplausch()
	var licht := smoothstep(0.30,0.88,Wetter.nachtwert)
	_milchglas.emission_energy_multiplier = licht * 0.85
	for lampe in _hauslampen:
		lampe.visible = licht > 0.015
		lampe.light_energy = licht * 1.8


func _physics_process(_delta: float) -> void:
	_frames += 1
	if _frames < 3:
		return
	set_physics_process(false)
	_strauch = Moebel.modell("Strauch")
	_beete.begin(Mesh.PRIMITIVE_TRIANGLES)
	_stauden.begin(Mesh.PRIMITIVE_TRIANGLES)
	_hecken.begin(Mesh.PRIMITIVE_TRIANGLES)
	_zwerchdach.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in FRONTEN.size():
		_eingang(FRONTEN[i], i)
	_wegsaum()
	if sektor == Vector2i(-4,-1):
		_hangtreppe()
		_garagenzeile()
	elif sektor == Vector2i(-4,0):
		# LoD2 DEBY_LOD2_107996932: Straßenflucht, Eckrücksprung und Dachhöhe.
		_holzbauwand(Vector2(-1661.48,70.50),Vector2(-1697.60,82.29),7)
		_holzbauwand(Vector2(-1697.60,82.29),Vector2(-1688.03,111.58),5)
		_garten_am_strasseneck()
	for i in GEHOELZ.size():
		var p := _dop(GEHOELZ[i])
		if _hier(p):
			var y := _boden(p)
			if is_finite(y):
				_busche(Vector3(p.x, y, p.y), 1.5 + i % 3 * 0.35, 1.4 + i % 4 * 0.28, i)
	_dachmodule()
	_bauteilfarben()
	for farbe: String in _gruppen:
		if farbe.begins_with("#"):
			continue
		if farbe in ["Fensterglas","Tuerglas"]:
			var glas := ShaderMaterial.new()
			glas.shader = preload("res://shader/wohnfenster.gdshader")
			glas.set_shader_parameter("strukturglas",farbe == "Tuerglas")
			_modell._sammelnetz(self, _gruppen[farbe], glas)
		elif farbe == "Dachglas":
			_modell._sammelnetz(self,_gruppen[farbe],Brueckenmodell._material("#647d86",0.16,0.28))
		elif farbe.begins_with("Putz"):
			var mineral := ShaderMaterial.new()
			mineral.shader = preload("res://shader/reihenhausputz.gdshader")
			var nummer := farbe.trim_prefix("Putz").to_int()
			mineral.set_shader_parameter("anstrich", Color(PUTZFARBEN[nummer]))
			mineral.set_shader_parameter("koernigkeit", float(KOERNUNG[nummer]))
			mineral.set_shader_parameter("putz",preload("res://texturen/putz.jpg"))
			_modell._sammelnetz(self,_gruppen[farbe],mineral)
		elif farbe == "Holzschalung":
			var holz := ShaderMaterial.new()
			holz.shader = preload("res://shader/holzschalung.gdshader")
			_modell._sammelnetz(self,_gruppen[farbe],holz)
		elif farbe == "Hauslicht":
			_milchglas.albedo_color = Color("#ded5b8")
			_milchglas.emission_enabled = true
			_milchglas.emission = Color("#ffd398")
			_milchglas.emission_energy_multiplier = 0.0
			_modell._sammelnetz(self,_gruppen[farbe],_milchglas)
		else:
			_modell._sammelnetz(self, _gruppen[farbe], Brueckenmodell._material(farbe))
	if _hat_beet:
		var erde := ShaderMaterial.new()
		erde.shader = preload("res://shader/vorgartenboden.gdshader")
		_gartennetz(_beete, erde)
	if _hat_stauden:
		var blueten := StandardMaterial3D.new()
		blueten.vertex_color_use_as_albedo = true
		blueten.cull_mode = BaseMaterial3D.CULL_DISABLED
		_gartennetz(_stauden, blueten)
	if _hat_hecke:
		var laub := ShaderMaterial.new()
		laub.shader = preload("res://shader/schnitthecke.gdshader")
		laub.set_shader_parameter("kleinlaub",preload("res://texturen/laub.jpg"))
		laub.set_shader_parameter("breitlaub",preload("res://texturen/laub2.jpg"))
		_gartennetz(_hecken,laub)
	if _hat_zwerchdach:
		var ziegel := StandardMaterial3D.new()
		ziegel.albedo_texture = preload("res://texturen/dach.jpg")
		ziegel.albedo_color = Color("#bd7964")
		ziegel.roughness = 0.88
		ziegel.cull_mode = BaseMaterial3D.CULL_DISABLED
		_gartennetz(_zwerchdach,ziegel)
	if _strauch != null and not _laub.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _strauch
		mm.instance_count = _laub.size()
		for i in _laub.size():
			mm.set_instance_transform(i, _laub[i])
		var busch := MultiMeshInstance3D.new()
		busch.multimesh = mm
		busch.visibility_range_end = 220.0
		add_child(busch)
	for haus: int in _hauswege:
		var person := Passant.new()
		person.name = "NachbarHaus%d" % haus
		person.farbe = 162 + haus * 3
		person.tempo_ms = 0.98 + 0.08*(haus%4)
		person.halt_am_ziel = Vector2(6.5+haus%4,12.0 if haus<2 else 5.0)
		person.weg.setze(_hauswege[haus],false)
		person.weg.bewege(0.25 if haus<2 else 1.5)
		person.add_to_group("wohnhof_nachbarn")
		add_child(person)
		if haus in [0,1]:
			_zaunpaar.append(person)
	print("LALABERG_FRIEDA sektor=", sektor, " Eingaenge=", fronten," Hauswege=",_hauswege.size())


func _zaunplausch() -> void:
	if _zaunpaar.size()!=2:
		return
	var a := _zaunpaar[_thema%2]
	var b := _zaunpaar[1-_thema%2]
	var kamera := get_viewport().get_camera_3d()
	if kamera == null or kamera.global_position.distance_squared_to(a.global_position)>55.0**2:
		return
	for p in _zaunpaar:
		if p.im_gespraech() or not p.ist_gespraechsbereit() or p.global_position.distance_to(p.weg.route[-1])>0.38:
			return
	if a.global_position.distance_to(b.global_position)>1.95:
		return
	var satz: Array = ZAUNPLAUSCH[_thema]
	_thema = (_thema+1)%ZAUNPLAUSCH.size()
	a.begegne(b,satz[0],6.0,"Reden")
	b.begegne(a,"",6.0,"Idle")
	get_tree().create_timer(2.45,false).timeout.connect(_zaunantwort.bind(a,b,satz[1]))


func _zaunantwort(a: Passant,b: Passant,text: String) -> void:
	if is_instance_valid(a) and is_instance_valid(b) and a.redet_mit(b) and b.redet_mit(a):
		a.begegne(b,"",3.2,"Idle")
		b.begegne(a,text,3.2,"Reden")


func _dop(p: Vector2) -> Vector2:
	return Vector2(-1669.35 + 0.29109 * p.x, -461.45 + 0.29078 * p.y)


func _hier(p: Vector2) -> bool:
	return Vector2i(floori(p.x / 500.0), floori(p.y / 500.0)) == sektor


func _boden(p: Vector2) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 51, p.y), Vector3(p.x, 10, p.y), 1)
	var t := get_world_3d().direct_space_state.intersect_ray(q)
	if t.is_empty() or t["normal"].y < 0.65:
		return NAN
	return t["position"].y


# Die ersten sieben FRONTEN sind die Gartenseiten. Die gegenüberliegende
# Traufe liegt rund 11,46 m weiter Richtung REWE (OSM 107666962).
const REIHENTIEFE := 11.46
var reihengaerten := 0


func _terrasse(t: Transform3D, b: float, x: float, i: int, putz: String) -> void:
	reihengaerten += 1
	if i==0:
		_zwerchgiebel(t,b,6.1)
	else:
		_teil(t,Vector3(0,1.33,0.065),Vector3(b-0.07,3.03,0.14),putz)
		_teil(t,Vector3(0,0.115,0.13),Vector3(b-0.07,0.24,0.14),SOCKELTON[ANSTRICHE[i]])
		_wohnfenster(t,x,1.17,1.31,1.94,Fenster.TEILUNG)
		_wohnfenster(t,-x,1.38,1.85,1.48,FENSTERFOLGE[i])
		_obergeschoss(t,b,putz,i)
	_vorgarten(t,b,x,i)
	if i in [0,1]:
		_hausweg(t,x,i)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7019+i
	var rand := b*0.5-0.13
	var hoehe := rng.randf_range(0.75,1.24)
	if i in [0,2,5]:
		_schnitthecke(t,-rand,x-0.71,4.18,hoehe,i%4,rng)
		_schnitthecke(t,x+0.71,rand,4.18,hoehe,i%4,rng)
	else:
		_schnitthecke(t,-rand,rand,4.18,hoehe,i%4,rng)
	if i==0 or i>=2:
		var seitlich := t*Transform3D(Basis(Vector3.UP,-PI/2),Vector3(-rand,0,0))
		_schnitthecke(seitlich,0.52,4.11,0,1.18,i%4,rng)
	if i in [0,3,5]:
		var stoff: String = {0:"#b77a52",3:"#64836e",5:"#b9a372"}[i]
		var dach := t*Transform3D(Basis(Vector3.RIGHT,0.22),Vector3(0,2.59,0.96))
		for j in 15:
			_teil(dach,Vector3((j-7)*0.29,0,0),Vector3(0.29,0.045,1.64),stoff if j%2==0 else "#f3ebd4")
		_teil(dach,Vector3(0,-0.07,0.81),Vector3(4.35,0.15,0.04),stoff)
	# Holzbank auf der Terrasse neben der Glastür.
	if i in [0,1,4,6]:
		var p := _gartenpunkt(t,-x,3.29)
		if is_finite(p.y):
			var bank := Transform3D(t.basis*Basis(Vector3.UP,PI),p)
			for s: float in [-0.54,0.54]:
				_teil(bank,Vector3(s,0.20,0),Vector3(0.07,0.42,0.39),"#45463d")
				_teil(bank,Vector3(s,0.59,-0.20),Vector3(0.05,0.53,0.05),"#45463d")
			for j in 3:
				_teil(bank,Vector3(0,0.43,j*0.145-0.145),Vector3(1.38,0.045,0.13),"#966947")
				_teil(bank,Vector3(0,0.56+j*0.12,-0.16),Vector3(1.38,0.10,0.04),"#976b48")


func _zugang(t: Transform3D, x: float, i: int) -> void:
	for j in (0 if i==0 else 4):
		var p := _gartenpunkt(t,x,0.52+j*0.45)
		if not is_finite(p.y) or absf(p.y-t.origin.y)>0.42:
			break
		_teil(Transform3D(t.basis,p),Vector3.ZERO,Vector3(1.19,0.05,0.44),"#b5aca0" if i%2 else "#b49a82")
	if i==0:
		var nummer := Label3D.new()
		nummer.name = "Hausnummer102"
		nummer.text = "102"
		nummer.pixel_size = 0.0025
		nummer.font_size = 44
		nummer.modulate = Color("#203241")
		nummer.outline_size = 0
		nummer.visibility_range_end = 38
		nummer.transform = t*Transform3D(Basis.IDENTITY,Vector3(x-0.78,1.49,0.21))
		_teil(t,Vector3(x-0.78,1.49,0.19),Vector3(0.24,0.15,0.03),"#f5f3eb")
		add_child(nummer)


func _eingang(koordinaten: Vector4, i: int) -> void:
	var a := Vector2(koordinaten.x, koordinaten.y)
	var b := Vector2(koordinaten.z, koordinaten.w)
	var m := (a + b) * 0.5
	if not _hier(m):
		return
	var r := a.direction_to(b)
	var n := Vector2(-r.y, r.x)
	var fuss := _boden(m + n * 0.94)
	if not is_finite(fuss):
		return
	var achse := Basis(Vector3.UP, -r.angle())
	var ort := Transform3D(achse, Vector3(m.x, fuss, m.y))
	var breite := a.distance_to(b)
	var farbe: String = ["#88715f","#54716c","#905f53","#928675","#4d6069","#706346"][i % 6]
	var anstrich: int = ANSTRICHE[i]
	var putz := "Putz%d" % anstrich
	var tuer := -breite * (0.22 if i % 3 else -0.21)
	var fenster := -tuer * 0.84
	if i<7:
		if i == 0:
			var mitte := a-n*REIHENTIEFE*0.5
			var stirn := Transform3D(Basis(Vector3(n.x,0,n.y),Vector3.UP,Vector3(-r.x,0,-r.y)),Vector3(mitte.x,fuss,mitte.y))
			_eckgiebel(stirn)
		_terrasse(ort,breite,tuer,i,putz)
		var vorne := m-n*REIHENTIEFE
		fuss = _boden(vorne-n*0.94)
		if not is_finite(fuss):
			return
		ort = Transform3D(Basis(Vector3.UP,-r.angle()+PI),Vector3(vorne.x,fuss,vorne.y))
	if i==0:
		# Die EG- und OG-Fassaden mit den echten Öffnungen gehören zum Haus.
		_zugang(ort,tuer,i)
		_zwerchgiebel(ort,breite,6.1)
		fronten+=1
		return
	_teil(ort,Vector3(0,1.33,0.065),Vector3(breite-0.07,3.03,0.14),putz)
	var sockel: float = SOCKELHOEHE[anstrich]
	_teil(ort, Vector3(0,sockel*0.5-0.025,0.13), Vector3(breite-0.07,sockel+0.05,0.14), SOCKELTON[anstrich])
	if i in [2,7,12,17,24,25]:
		# Heller abgesetzte Eingangsfassung, wie bei den warm gestrichenen Häusern.
		for seite: float in [-1.0,1.0]:
			_teil(ort,Vector3(tuer+0.61*seite,1.11,0.152),Vector3(0.16,2.22,0.055),"Putz0")
		_teil(ort,Vector3(tuer,2.22,0.152),Vector3(1.38,0.18,0.055),"Putz0")
	if i in [1,4,9,14,20,24]:
		_teil(ort,Vector3(0,2.76,0.144),Vector3(breite-0.07,0.105,0.055),"Putz2")
	_teil(ort,Vector3(tuer,1.05,0.18),Vector3(1.04,2.13,0.17),"#625e54")
	_teil(ort,Vector3(tuer,1.04,0.275),Vector3(0.89,2.04,0.05),farbe)
	_teil(ort,Vector3(tuer-0.13,1.44,0.31),Vector3(0.30,0.65,0.03),"Tuerglas")
	_teil(ort,Vector3(tuer+0.31,1.04,0.326),Vector3(0.03,0.22,0.045),"#c8ba97")
	if i % 4 == 1 or i % 4 == 2:
		var neigung := ort * Transform3D(Basis(Vector3.RIGHT,0.14),Vector3(tuer,2.34,0.45))
		_teil(neigung,Vector3.ZERO,Vector3(1.62,0.09,0.88),"#74675d")
		for seite: float in [-0.56,0.56]:
			_teil(ort,Vector3(tuer+seite,2.18,0.32),Vector3(0.06,0.12,0.46),"#846f55")
	elif i % 4 == 3:
		for seite: float in [-0.52,0.52]:
			_teil(ort,Vector3(tuer+seite,1.09,0.26),Vector3(0.10,2.18,0.19),"#c6af92")
		_teil(ort,Vector3(tuer,2.20,0.26),Vector3(1.14,0.13,0.19),"#c6af92")
	else:
		_teil(ort,Vector3(tuer,2.27,0.46),Vector3(1.55,0.11,0.89),farbe)
	var typ: Fenster = FENSTERFOLGE[i]
	var fw := minf(breite * 0.39, [1.42,1.28,1.77,2.02,1.48,1.62][typ])
	var fh: float = [1.39,1.64,1.25,1.12,1.40,1.31][typ]
	var bruestung := 0.91 if typ != Fenster.PANORAMA else 0.78
	if i in [2,7,13,17,25]:
		_fensterfasche(ort,fenster,bruestung+fh/2,fw,fh,i)
	if i in [3,14,18,24]:
		# Ein schmaler, frisch gekalkter Eckstreifen an der freien Hauskante.
		var seite := -1.0 if i in [3,18] else 1.0
		_teil(ort,Vector3(seite*(breite*0.5-0.145),1.52,0.143),Vector3(0.22,2.63,0.032),"Putz0")
	_wohnfenster(ort,fenster,bruestung+fh/2,fw,fh,typ)
	_teil(ort,Vector3(tuer+0.68,1.12,0.26),Vector3(0.24,0.27,0.13),"#565e5b")
	if i<7:
		_zugang(ort,tuer,i)
	else:
		_vorgarten(ort,breite,tuer,i)
	_obergeschoss(ort,breite,putz,i)
	_hausalltag(ort,tuer,fenster,i)
	fronten += 1


func _hausalltag(ort: Transform3D, tuer: float, fenster: float, i: int) -> void:
	if i % 3 == 2:
		var x := tuer - signf(tuer)*0.66
		_teil(ort,Vector3(x,1.88,0.23),Vector3(0.18,0.29,0.16),"#62635c")
		_teil(ort,Vector3(x,1.88,0.32),Vector3(0.135,0.20,0.07),"Hauslicht")
		var lampe := SpotLight3D.new()
		lampe.position = ort * Vector3(x,1.81,0.40)
		lampe.basis = ort.basis * Basis(Vector3.RIGHT,deg_to_rad(-105.0))
		lampe.light_color = Color("#ffd09a")
		lampe.spot_range = 4.0
		lampe.spot_angle = 62.0
		lampe.distance_fade_enabled = true
		lampe.distance_fade_begin = 27.0
		lampe.distance_fade_length = 12.0
		lampe.visible = false
		add_child(lampe)
		_hauslampen.append(lampe)
	if i in [1,5,10,16,19] and Wagenmesh.hat_modell("fahrrad"):
		var p := _gartenpunkt(ort,fenster,0.42)
		if is_finite(p.y):
			var rad := MeshInstance3D.new()
			rad.name = "Gartenrad%d" % i
			rad.mesh = Wagenmesh.netz(Color("#507671") if i%2 else Color("#944f41"),false,"fahrrad")
			rad.transform = Transform3D(ort.basis*Basis(Vector3.RIGHT,-0.10),p+Vector3.UP*0.01)
			rad.visibility_range_end = 95.0
			add_child(rad)
	if i == 13:
		_garagenhof(ort,tuer)
	if i in [2,13,20]:
		_hausweg(ort,tuer,i)


func _hausweg(ort: Transform3D, tuer: float, i: int) -> void:
	var endpunkt := -9.0 if i==2 else -7.0 if i==13 else 9.0
	# Der Zugang im mittleren Hof führt erst zwischen den Garagen hindurch.
	var abstand := 8.9 if i==13 else 1.76 if i==2 else 5.55
	var ecken := PackedVector2Array([Vector2(tuer,0.70),Vector2(tuer,abstand-0.45),
		Vector2(tuer+signf(endpunkt)*0.45,abstand),Vector2(tuer+endpunkt,abstand)])
	if i in [0,1]:
		var v := FRONTEN[i] as Vector4
		var grenze := Vector2(v.x,v.y).distance_to(Vector2(v.z,v.w))*0.5
		var seite := 1.0 if i==0 else -1.0
		ecken = PackedVector2Array([Vector2(tuer + (0.91 if i==0 else 0.0),1.25),Vector2(tuer,3.28),
			Vector2(seite*(grenze-0.69),3.40)])
		if i==0:
			_nachbarzaun(ort,grenze)
	var weg := PackedVector3Array()
	for j in range(1,ecken.size()):
		var schritte := ceili(ecken[j-1].distance_to(ecken[j]))
		for k in range(0 if j==1 else 1,schritte+1):
			var f := ecken[j-1].lerp(ecken[j],float(k)/schritte)
			var p := _gartenpunkt(ort,f.x,f.y)
			if not is_finite(p.y) or absf(p.y-ort.origin.y)>0.75 or (not weg.is_empty() and absf(weg[-1].y-p.y)>0.24):
				return
			weg.append(p+Vector3.UP*0.025)
	_hauswege[i] = weg


func _nachbarzaun(ort: Transform3D,x: float) -> void:
	# Niedriger Lattenzaun entlang der gemeinsamen Grenze; beide Wege enden davor.
	for j in 16:
		var p := _gartenpunkt(ort,x,2.10+j*0.145)
		if not is_finite(p.y) or absf(p.y-ort.origin.y)>0.45:
			continue
		var t := Transform3D(ort.basis,p)
		var pfosten := j in [0,8,15]
		var h := 0.86 if pfosten else 0.70+0.024*cos(j*0.71)
		_teil(t,Vector3(0,h/2,0),Vector3(0.083 if pfosten else 0.046,h,0.082), "#79674f" if pfosten else "#a38d6f")
		if j<15:
			for y: float in [0.23,0.54]:
				_teil(t,Vector3(0.035,y,0.073),Vector3(0.047,0.059,0.15),"#877357")
	var mitte := _gartenpunkt(ort,x,3.1875)
	if is_finite(mitte.y) and absf(mitte.y-ort.origin.y)<0.45:
		var zaun := StaticBody3D.new()
		zaun.name = "Nachbarzaun"
		zaun.transform = Transform3D(ort.basis,mitte+Vector3.UP*0.36)
		var form := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.10,0.72,2.26)
		form.shape = box
		zaun.add_child(form)
		add_child(zaun)


func _garagenhof(ort: Transform3D,tuer: float) -> void:
	# Außenkante jeder Garage am LoD2-Baukörper abtasten. Das Gefälle
	# bleibt im ursprünglichen befahrbaren Boden und setzt sich im Belag fort.
	var achsen := [-5.0,7.0,12.2]
	# Außenkante des Gehwegs, in lokalen Metern an der Stufe zur Fahrbahn gemessen.
	var bord := [8.30,9.74,10.08]
	for stil in achsen.size():
		var x: float = tuer+achsen[stil]
		var strahl := PhysicsRayQueryParameters3D.create(ort*Vector3(x,1.2,13),ort*Vector3(x,1.2,4.0),1)
		var hit := get_world_3d().direct_space_state.intersect_ray(strahl)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit["normal"]
		if normal.dot(ort.basis.z)<0.88:
			continue
		var start: Vector3 = ort.affine_inverse()*Vector3(hit["position"])
		var anfang := start.z + 0.03
		var ende: float = bord[stil]
		var tor := Transform3D(Basis(Vector3.UP.cross(normal).normalized(),Vector3.UP,normal),hit["position"])
		var fuss := _gartenpunkt(ort,x,anfang+0.04)
		if not is_finite(fuss.y) or absf(fuss.y-ort.origin.y)>0.5:
			continue
		tor.origin.y = fuss.y
		_garagentor(tor,stil)
		var reihen := maxi(1,ceili((ende-anfang)/0.35))
		var gesetzt := false
		for j in reihen:
			for k in 5:
				var punkte := PackedVector3Array()
				var uv := PackedVector2Array()
				for e: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)]:
					var a := lerpf(-1.15,1.15,(k+e.x)/5.0)
					var wand := anfang - a * ort.basis.x.dot(normal)/ort.basis.z.dot(normal)
					var kante := ende+a*0.12
					if kante<=wand:
						break
					var b := lerpf(wand,kante,(j+e.y)/reihen)
					var p := _gartenpunkt(ort,x+a,b)
					if not is_finite(p.y) or absf(p.y-ort.origin.y)>0.52:
						break
					punkte.append(p+Vector3.UP*0.032)
					uv.append(Vector2(a,b-anfang))
				if punkte.size()!=4:
					continue
				for n: int in [0,1,2,1,3,2]:
					_beete.set_normal(Vector3.UP)
					_beete.set_color(Color(0,0.4+0.23*stil,0))
					_beete.set_uv(uv[n])
					_beete.add_vertex(punkte[n])
				_hat_beet = true
				gesetzt = true
		if gesetzt:
			garagenzufahrten += 1


func _garagentor(t: Transform3D,stil: int) -> void:
	_teil(t,Vector3(0,1.09,0.034),Vector3(2.40,2.18,0.06),"#59584f")
	var farbe: String = ["#e0ded6","#d3d4d0","#ede9dd"][stil]
	if stil==2:
		for j in 17:
			_teil(t,Vector3((j-8)*0.134,1.04,0.078),Vector3(0.128,2.04,0.04),farbe)
	else:
		for j in 8:
			_teil(t,Vector3(0,0.143+j*0.254,0.078),Vector3(2.26,0.245,0.04),farbe)
	_teil(t,Vector3(0,0.84,0.113),Vector3(0.20,0.036,0.055),"#545650")
	_teil(t,Vector3(0,2.21,0.09),Vector3(2.49,0.066,0.19),"#898478")


func _holzbauwand(a: Vector2,b: Vector2,felder: int) -> void:
	var laenge := a.distance_to(b)
	var mitte := (a+b)*0.5
	var t := Transform3D(Basis(Vector3.UP,-a.direction_to(b).angle()),Vector3(mitte.x,28.45,mitte.y))
	var feld := (laenge-4.0)/felder
	_teil(t,Vector3(0,0.16,0.12),Vector3(laenge,0.44,0.27),"#4e5151")
	for band: Vector2 in [Vector2(0.36,1.02),Vector2(2.62,4.12),Vector2(5.88,7.08)]:
		_teil(t,Vector3(0,(band.x+band.y)/2,0.13),Vector3(laenge,band.y-band.x,0.31),"Holzschalung")
	for kante: float in [-laenge/2+1.0,laenge/2-1.0]:
		for band: Vector2 in [Vector2(1.02,2.62),Vector2(4.12,5.88)]:
			_teil(t,Vector3(kante,(band.x+band.y)/2,0.13),Vector3(2.0,band.y-band.x,0.31),"Holzschalung")
	for y: float in [1.82,5.0]:
		var h := 1.60 if y<3 else 1.76
		var bandbreite := laenge-4.0
		_teil(t,Vector3(0,y,0.055),Vector3(bandbreite,h,0.10),"#41484a")
		_teil(t,Vector3(0,y-h/2,0.20),Vector3(bandbreite,0.065,0.22),"#736c60")
		for j in felder:
			var x := -bandbreite/2 + (j+0.5)*feld
			var glas := feld*(0.43 if j%3==1 else 0.31)
			_teil(t,Vector3(x,y,0.125),Vector3(glas+0.12,h-0.06,0.10),"#242b2d")
			_teil(t,Vector3(x,y,0.19),Vector3(glas,h-0.16,0.036),"Fensterglas")
			_teil(t,Vector3(x+glas*0.20,y,0.215),Vector3(0.054,h-0.12,0.053),"#353d3e")
	_teil(t,Vector3(0,7.09,0.14),Vector3(laenge+0.08,0.06,0.36),"#737672")


func _garten_am_strasseneck() -> void:
	# Gartenkante gegenüber dem Holzbau, parallel zur Frieda-Weber-Straße.
	var start := Vector2(-1700.3,69.2)
	var richtung := Vector2(0.950,-0.311).normalized()
	var basis := Basis(Vector3.UP,-richtung.angle())
	for i in 10:
		var p := start + richtung*(i*1.8)
		var fuss := _boden(p)
		if not is_finite(fuss):
			continue
		var t := Transform3D(basis,Vector3(p.x,fuss,p.y))
		_teil(t,Vector3(0,0.49,0),Vector3(0.045,1.0,0.045),"#44604e")
		if i==9:
			continue
		var dy := _boden(p+richtung*1.8)-fuss
		if not is_finite(dy):
			continue
		var draht := t*Transform3D(Basis(Vector3.BACK,atan2(dy,1.8)),Vector3(0.9,dy*0.5,0))
		for j in 7:
			_teil(draht,Vector3(0,0.13+j*0.125,0),Vector3(Vector2(1.8,dy).length(),0.012,0.012),"#50614e")
		for j in 12:
			var f := (j+0.5)/12.0
			_teil(t,Vector3(f*1.8,0.50+dy*f,0),Vector3(0.012,0.77,0.012),"#50614e")
		var busch := _gartenpunkt(t,0.65,-1.1-0.28*(i%2))
		if is_finite(busch.y):
			_busche(busch,1.8+0.29*(i%3),1.0+0.32*(i%4),31+i)


const HOFANFANG := Vector2(-1645.58,-36.98)
const HOFRICHTUNG := Vector2(0.96815,-0.25039)
const HOFQUER := Vector2(0.25039,0.96815)
const HOFBEREICH := Rect2(-1653,-47,40,22)

static func hofmeter(p: Vector2) -> Vector2:
	return Vector2((p-HOFANFANG).dot(HOFRICHTUNG),(p-HOFANFANG).dot(HOFQUER))


static func in_der_fahrgasse(p: Vector2) -> bool:
	var m := hofmeter(p)
	return m.x > -2.9 and m.x < 27.05 and m.y > 0.25 and m.y < 7.6+0.017*m.x


## Der Straßenimport hat vor den Garagentoren einen durchgehenden Bordstein
## extrudiert. Die realen Torzufahrten münden eben in die Fahrgasse. Die
## Bezugshöhen stammen von der Fahrbahn im selben Sektor.
static func ebne_garagenzufahrten(e: Dictionary, teile: Array, koll: PackedVector3Array) -> PackedVector3Array:
	var strasse := PackedVector3Array()
	for i in teile.size():
		if e.abschnitte[i].a == "Road":
			for p: Vector3 in teile[i].pos:
				if HOFBEREICH.has_point(Vector2(p.x,p.z)):
					strasse.append(p)
	if strasse.is_empty():
		return koll
	var ersatz := {}
	for i in teile.size():
		if e.abschnitte[i].a not in ["Gehweg","Sidewalk","Bordstein"]:
			continue
		var pos: PackedVector3Array = teile[i].pos
		for j in pos.size():
			var p := pos[j]
			var ort := Vector2(p.x,p.z)
			if not HOFBEREICH.has_point(ort):
				continue
			var m := hofmeter(ort)
			var kante := minf(minf(m.x+3.2,27.1-m.x),minf(m.y+0.08,6.75-m.y))
			if kante <= 0.0:
				continue
			var abstand := 3.2*3.2
			var h := p.y
			for q: Vector3 in strasse:
				var d := ort.distance_squared_to(Vector2(q.x,q.z))
				if d < abstand:
					abstand = d
					h = q.y
			var ziel := p
			ziel.y = lerpf(p.y,minf(p.y,h+0.005),smoothstep(0.0,0.65,kante))
			ersatz[p] = ziel
			pos[j] = ziel
		teile[i].pos = pos
	for i in koll.size():
		if ersatz.has(koll[i]):
			koll[i] = ersatz[koll[i]]
	return koll


func _garagenzeile() -> void:
	# Südliche Torflucht der neun LoD2-Einzelgaragen am nördlichen Wohnhof.
	var a := Vector2(-1645.58,-36.98)
	var b := Vector2(-1619.48,-43.73)
	var r := a.direction_to(b)
	var n := Vector2(-r.y,r.x)
	var breite := a.distance_to(b)/9.0
	var basis := Basis(Vector3.UP,-r.angle())
	for j in 9:
		var ort := a.lerp(b,(j+0.5)/9.0)
		var fuss := _boden(ort+n*0.38)
		var dach := _boden(ort-n*0.28)
		if not is_finite(fuss) or not is_finite(dach) or dach-fuss<2.05:
			continue
		var t := Transform3D(basis,Vector3(ort.x,fuss,ort.y))
		var h := dach-fuss
		_teil(t,Vector3(0,h/2,0.12),Vector3(breite,h,0.16),"#e2dfd5")
		_teil(t,Vector3(0,h+0.008,0.10),Vector3(breite,0.085,0.29),"#a4a69f")
		var tor := t.translated_local(Vector3(0,0,0.18))
		_garagentor(tor,[0,0,1,0,2,0,1,0,0][j])
		_befestigung(t,breite,0.30,3.1,Color.BLUE,true)
		for k in 21:
			var x := (k-10)*breite/21
			_teil(t,Vector3(x,(h+2.28)/2,0.218),Vector3(0.016,maxf(h-2.28,0.08),0.030),"#b9bab2")
		for k in 13:
			var x := (k-6)*breite/13
			var p := _gartenpunkt(t,x,0.54)
			if is_finite(p.y):
				_teil(Transform3D(basis,p),Vector3(0,0.015,0),Vector3(breite/13-0.008,0.04,0.18),"#b3afa2")

	# Rechts der Gasse liegen ebenfalls Garagen. Nur die zwei tatsächlich freien
	# Gartenkanten bepflanzen, damit Tore, Pflasterzufahrten und Gehlinie frei bleiben.
	var grund := _boden(a+n*4.0)
	if not is_finite(grund):
		return
	var hof := Transform3D(basis,Vector3(a.x,grund,a.y))
	var rng := RandomNumberGenerator.new()
	rng.seed = 391207
	_schnitthecke(hof,-7.35,-3.95,8.15,1.98,Hecke.THUJA,rng)
	_schnitthecke(hof,11.25,15.80,9.35,1.62,Hecke.LIGUSTER,rng)
	# Die kurze Stirnseite unter dem Blechabschluss liegt am Einbiegen im Blick.
	# Gedämpftes Weiß und versetzte Brettfugen statt einer glatten dunklen Wand.
	var stirn := hof.translated_local(Vector3(-0.065,0.0,-2.75))
	var dach := _boden(a+r*0.25-n*2.75)
	var fuss := _boden(a-r*0.22-n*2.75)
	if is_finite(dach) and is_finite(fuss) and dach-fuss>2.05:
		stirn.origin.y = fuss
		var h := dach-fuss
		_teil(stirn,Vector3(-0.02,h*0.5,0),Vector3(0.085,h,5.32),"#adafa6")
		var weiss := ["#dadbd2","#e1e1d8","#d2d3ca","#dfe0d5","#d8dad2"]
		for j in 39:
			var z := (j-19)*0.136
			_teil(stirn,Vector3(-0.071,h*0.5+0.045,z),Vector3(0.037,h-0.12,0.132),weiss[(j*7+j/4)%weiss.size()])
		_teil(stirn,Vector3(-0.085,h+0.015,0),Vector3(0.19,0.085,5.42),"#9ba29d")


func _obergeschoss(ort: Transform3D, breite: float, putz: String, i: int) -> void:
	var innen := ort * Vector3(0,0,-0.42)
	var dach := _boden(Vector2(innen.x,innen.z))
	if not is_finite(dach):
		return
	var hoehe := clampf(dach - ort.origin.y - 0.43, 3.0, 6.18)
	if hoehe < 4.75:
		return
	if i in [0,5,15,21,23,26]:
		_zwerchgiebel(ort,breite,dach-ort.origin.y)
	elif i in [2,9,19,25]:
		_schleppgaube(ort,breite)
	elif i in [1,3,4,6,7,10,11,13,16,17,20,22,24]:
		var paar := i in [3,10,16,24]
		_dachfenster(ort,-0.52 if paar else breite*0.17)
		if paar:
			_dachfenster(ort,0.52)
	_teil(ort,Vector3(0,hoehe+0.045,0.155),Vector3(breite,0.097,0.15),"#817c6e")
	if i % 3 == 0:
		var rohr := breite * 0.5 - 0.12
		_teil(ort,Vector3(rohr,hoehe*0.5,0.214),Vector3(0.082,hoehe,0.086),"#88877b")
		for anteil: float in [0.18,0.51,0.87]:
			_teil(ort,Vector3(rohr,hoehe*anteil,0.217),Vector3(0.103,0.038,0.11),"#696c64")
	var basis := 2.84
	_teil(ort,Vector3(0,(basis+hoehe)*0.5,0.062),Vector3(breite-0.068,hoehe-basis,0.145),putz)
	var typ: Fenster = FENSTERFOLGE[i]
	var anzahl := 3 if breite > 6.4 and typ != Fenster.PANORAMA else 2
	var spannweite := breite * 0.83
	for j in anzahl:
		var x := ((j+0.5)/anzahl-0.5)*spannweite
		var y := basis + (hoehe-basis)*0.52
		var fw := minf(1.42,spannweite/anzahl*0.67)
		var fh := minf(1.48,(hoehe-basis)*0.65)
		if typ == Fenster.PANORAMA or typ == Fenster.TEILUNG:
			fw = minf(spannweite/anzahl-0.36,fw*(1.48 if j==1 else 1.06))
			if j==1:
				fh *= 0.86
		elif typ == Fenster.OBERLICHT:
			fw *= 0.88
			fh = minf(1.64,(hoehe-basis)*0.70)
		var balkon := j == 0 and i in [0,2,3,6,15,17,19,22,23,24,26] and hoehe-basis > 1.95
		if balkon:
			var sturz := y + fh * 0.5
			fh = sturz - basis - 0.12
			y = sturz - fh * 0.5
			var bw := fw + 0.46
			_teil(ort,Vector3(x,basis+0.045,0.48),Vector3(bw+0.10,0.14,0.90),"#bcbab2")
			for ax: float in [-bw*0.5,bw*0.5]:
				_teil(ort,Vector3(x+ax,basis+0.58,0.88),Vector3(0.033,0.97,0.033),"#707979")
				_teil(ort,Vector3(x+ax,basis+1.06,0.51),Vector3(0.038,0.04,0.79),"#909795")
			for h: float in [0.24,1.06]:
				_teil(ort,Vector3(x,basis+h,0.88),Vector3(bw,0.043,0.04),"#808b88")
			for k in 12:
				_teil(ort,Vector3(x+(k+0.5)*bw/12-bw/2,basis+0.64,0.88),Vector3(0.018,0.80,0.018),"#828b8a")
		if i in [2,7,13,17,25] and not balkon:
			_fensterfasche(ort,x,y,fw,fh,i)
		_wohnfenster(ort,x,y,fw,fh,typ,balkon)
		if i % 6 in [1,5] and spannweite/anzahl-fw > 0.53:
			var ladenfarbe := "#71807a" if i%6 == 1 else "#927664"
			for seite: float in [-1.0,1.0]:
				var lx := x + seite*(fw*0.5+0.195)
				_teil(ort,Vector3(lx,y,0.186),Vector3(0.26,fh+0.11,0.056),ladenfarbe)
				for k in 6:
					_teil(ort,Vector3(lx,y+fh*(k-2.5)/6.6,0.225),Vector3(0.21,0.026,0.027),ladenfarbe)
		if not balkon and (i+2*j)%5 == 0:
			_teil(ort,Vector3(x,y-fh*0.5-0.01,0.40),Vector3(fw*0.81,0.15,0.16),"#916951")
			for k in 3:
				_busche(ort*Vector3(x+(k-1)*fw*0.22,y-fh*0.5+0.055,0.41),fw*0.28,0.16+0.035*k,i+k)
		elif (i+j)%4 == 2:
			_teil(ort,Vector3(x,y+fh*0.33,0.331),Vector3(fw,fh*0.29,0.047),"#c1b6a0")



## Die Fasche ist auf die Putzfläche gestrichen. Rahmen, Fensterblech und
## Rollladenkasten springen weiterhin davor und werfen ihren eigenen Schatten.
func _fensterfasche(ort: Transform3D,x: float,y: float,b: float,h: float,haus: int) -> void:
	var streifen := 0.10 if haus in [2,17] else 0.16
	var ton := "Putz2" if haus in [7,25] else "Putz0"
	for seite: float in [-1.0,1.0]:
		_teil(ort,Vector3(x+seite*(b*0.5+0.07+streifen*0.5),y,0.147),Vector3(streifen,h+0.20,0.028),ton)
	_teil(ort,Vector3(x,y+h*0.5+0.10+streifen*0.5,0.147),Vector3(b+0.14+2*streifen,streifen,0.028),ton)


func _wohnfenster(ort: Transform3D,x: float,y: float,b: float,h: float,typ: Fenster,balkon := false) -> void:
	var rahmen: String = RAHMEN[typ]
	_teil(ort,Vector3(x,y,0.172),Vector3(b+0.16,h+0.17,0.13),FALZ[typ])
	_teil(ort,Vector3(x,y,0.240),Vector3(b+0.095,h+0.095,0.048),rahmen)
	_teil(ort,Vector3(x,y,0.271),Vector3(b,h,0.028),"Fensterglas")
	_teil(ort,Vector3(x,y-h/2-0.095,0.32),Vector3(b+0.24,0.065,0.35),"#b6afa2")
	# Kämpfer und Flügel stehen vor der Scheibe, die Dichtung bleibt dahinter sichtbar.
	var unten := y-h/2
	var oben := y+h/2
	if typ == Fenster.OBERLICHT or typ == Fenster.SPROSSEN:
		var linie := oben-h*(0.24 if typ==Fenster.OBERLICHT else 0.35)
		_teil(ort,Vector3(x,linie,0.300),Vector3(b,0.054,0.045),rahmen)
		if typ==Fenster.OBERLICHT:
			oben=linie
	if typ == Fenster.TEILUNG or typ == Fenster.SPROSSEN:
		for abstand: float in [-0.23,0.23]:
			_teil(ort,Vector3(x+b*abstand,(oben+unten)/2,0.301),Vector3(0.046,oben-unten,0.048),rahmen)
	elif typ != Fenster.PANORAMA or balkon:
		var versatz: float = [0.0,0.06,0.0,0.26,0.0,-0.21][typ]
		_teil(ort,Vector3(x+b*versatz,(oben+unten)/2,0.301),Vector3(0.055,oben-unten,0.048),rahmen)
	if typ==Fenster.HOLZ:
		_teil(ort,Vector3(x,y+h*0.38,0.30),Vector3(b,0.035,0.04),rahmen)


func _dachfenster(ort: Transform3D,x: float) -> void:
	var mitte := ort*Vector3(x,0,-2.38)
	for raster: Vector2 in SOLARFELDER:
		if _dop(raster).distance_to(Vector2(mitte.x,mitte.z)) < 2.6:
			return
	var q := PhysicsRayQueryParameters3D.create(mitte+Vector3.UP*22.0,mitte+Vector3.UP*3.2,1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var n: Vector3=hit.normal
	if n.y<0.57 or n.y>0.985:
		return
	var quer := Vector3.UP.cross(n).normalized()
	var t := Transform3D(Basis(quer,n,quer.cross(n)),hit.position)
	for dx: float in [-0.43,0.43]:
		for dz: float in [-0.62,0.62]:
			var ecke := t*Vector3(dx,0,dz)
			var y := _boden(Vector2(ecke.x,ecke.z))
			if not is_finite(y) or absf(y-ecke.y)>0.10:
				return
	_teil(t,Vector3(0,0.045,0),Vector3(0.91,0.09,1.38),"#5c554f")
	_teil(t,Vector3(0,0.10,0),Vector3(0.80,0.047,1.25),"#434a49")
	_teil(t,Vector3(0,0.131,0),Vector3(0.70,0.027,1.12),"Dachglas")
	_teil(t,Vector3(0,0.125,0.60),Vector3(0.81,0.053,0.065),"#89887e")


func _schleppgaube(ort: Transform3D,breite: float) -> void:
	var vorne := ort*Vector3(0,0,-0.58)
	var hinten := ort*Vector3(0,0,-2.68)
	var fuss := _boden(Vector2(vorne.x,vorne.z))-ort.origin.y
	var anschluss := _boden(Vector2(hinten.x,hinten.z))-ort.origin.y
	if not is_finite(fuss) or not is_finite(anschluss) or anschluss-fuss < 0.63:
		return
	var b := minf(breite*0.54,2.85)
	var h := minf(1.31,anschluss-fuss+0.15)
	var decke := fuss+h
	var t := ort*Transform3D(Basis.IDENTITY,Vector3(0,0,-0.55))
	_teil(t,Vector3(0,fuss+h/2-0.06,0),Vector3(b,h+0.12,0.22),"Holzschalung")
	_wohnfenster(t,0,fuss+h*0.50,b-0.42,h-0.30,Fenster.ALU)
	var seiten := SurfaceTool.new()
	seiten.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vorzeichen: float in [-1.0,1.0]:
		var x := b*vorzeichen/2
		var punkte := [Vector3(x,fuss-0.10,0),Vector3(x,decke,0),Vector3(x,anschluss+0.08,-2.13),
			Vector3(x,fuss-0.10,0),Vector3(x,anschluss+0.08,-2.13),Vector3(x,anschluss-0.12,-2.13)]
		for punkt: Vector3 in punkte:
			seiten.set_normal(ort.basis.x*vorzeichen)
			seiten.add_vertex(t*punkt)
	_gartennetz(seiten,Brueckenmodell._material("#746f64"))
	var auf := atan2(anschluss+0.08-decke,2.13)
	var deck := t*Transform3D(Basis(Vector3.RIGHT,auf),Vector3(0,(decke+anschluss+0.08)/2,-1.065))
	_teil(deck,Vector3(0,0.05,0.03),Vector3(b+0.25,0.11,2.38/cos(auf)),"#655d52")
	_teil(t,Vector3(0,decke-0.005,0.13),Vector3(b+0.27,0.14,0.15),"#ac9b84")


func _zwerchgiebel(ort: Transform3D, breite: float, traufe: float) -> void:
	var halb := minf(1.48,breite*0.26)
	var schulter := traufe+0.61
	var first := schulter+halb*0.77
	var front := 0.20
	var hinterkante := ort*Vector3(0,0,-2.85)
	var hinten := _boden(Vector2(hinterkante.x,hinterkante.z))-ort.origin.y
	if not is_finite(hinten) or hinten<traufe+0.42:
		return
	_teil(ort,Vector3(0,traufe-0.05,0.09),Vector3(halb*2,1.42,0.19),"Putz2")
	# Senkrechte Putzfläche bis unter die Sparren, als Giebeldreieck aus einem Stück.
	var giebel := SurfaceTool.new()
	giebel.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e: Vector3 in [Vector3(-halb,schulter,front),Vector3(0,first,front),Vector3(halb,schulter,front)]:
		giebel.set_normal(ort.basis.z)
		giebel.add_vertex(ort*e)
	_gartennetz(giebel,Brueckenmodell._material("#e9dfcc"))
	_teil(ort,Vector3(0,traufe+0.08,0.216),Vector3(1.14,1.10,0.09),"#eeeae0")
	_teil(ort,Vector3(0,traufe+0.08,0.268),Vector3(1.02,0.97,0.031),"Fensterglas")
	_teil(ort,Vector3(0,traufe+0.08,0.30),Vector3(0.039,0.98,0.038),"#d9d9cd")
	for vorzeichen: float in [-1.0,1.0]:
		var x := vorzeichen*(halb+0.12)
		var ecken := [Vector3(0,first+0.07,front+0.17),Vector3(x,schulter-0.02,front+0.17),
			Vector3(x,schulter-0.02,-2.88),Vector3(0,first+0.07,-2.88)]
		var normal := (ort.basis.x*vorzeichen*0.77+Vector3.UP).normalized()
		for k: int in ([0,1,2,0,2,3] if vorzeichen<0 else [0,2,1,0,3,2]):
			var e: Vector3 = ecken[k]
			_zwerchdach.set_normal(normal)
			_zwerchdach.set_uv(Vector2(e.z/1.65,absf(e.x)/1.35))
			_zwerchdach.add_vertex(ort*e)
		var neigung := atan2(schulter-0.02-first-0.07,x)
		var pfette := ort*Transform3D(Basis(Vector3.BACK,neigung),Vector3(x/2,(first+schulter)/2,front+0.15))
		_teil(pfette,Vector3.ZERO,Vector3(Vector2(x,first-schulter+0.09).length(),0.08,0.11),"#ae795d")
	_hat_zwerchdach = true


func _gartennetz(flaeche: SurfaceTool, material: Material) -> void:
	flaeche.set_material(material)
	var instanz := MeshInstance3D.new()
	instanz.mesh = flaeche.commit()
	instanz.visibility_range_end = 140.0
	add_child(instanz)


func _gartenpunkt(ort: Transform3D, x: float, z: float) -> Vector3:
	var p := ort * Vector3(x,0,z)
	p.y = _boden(Vector2(p.x,p.z))
	return p


func _wegsaum() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 75421
	for linie: Vector4 in [Vector4(191,1443,224,1551),Vector4(203,1620,228,1707),Vector4(53,1637,79,1720)]:
		var a := _dop(Vector2(linie.x,linie.y))
		var b := _dop(Vector2(linie.z,linie.w))
		var richtung := a.direction_to(b)
		var quer := Vector2(-richtung.y,richtung.x)
		for seite: float in [-1.0,1.0]:
			var s := rng.randf_range(0.4,1.0)
			while s < a.distance_to(b)-0.4:
				var ort := a + richtung*s + quer*seite*rng.randf_range(1.04,1.17)
				s += rng.randf_range(0.52,1.65)
				if not _hier(ort):
					continue
				var y := _boden(ort)
				if not is_finite(y):
					continue
				var mitte := Vector3(ort.x,y+0.007,ort.y)
				for j in 17:
					var winkel := rng.randf_range(0.0,TAU)
					var achse := Vector3(cos(winkel),0,sin(winkel))
					var fuss := mitte + achse*rng.randf_range(0.0,0.11)
					var blatt := Vector3(-achse.z,0,achse.x)*0.009
					var spitze := fuss + achse*rng.randf_range(0.015,0.057) + Vector3.UP*rng.randf_range(0.033,0.085)
					_dreieck(fuss-blatt,fuss+blatt,spitze,Color("#819456").lerp(Color("#afac6e"),rng.randf()))


func _vorgarten(ort: Transform3D, breite: float, tuer: float, i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8831 + i * 379
	var stil := [0,2,1,4,3,1,0,3,4,2,3,0,1,2,4,1,3,0,2,1,4,2,0,2,1,0,4][i] as int
	var seite := -signf(tuer)
	var l := minf(tuer + seite * 0.72, seite * (breite * 0.5 - 0.16))
	var r := maxf(tuer + seite * 0.72, seite * (breite * 0.5 - 0.16))
	var tiefe := rng.randf_range(1.75,2.52)
	var mitte := (l + r) * 0.5
	# Die Zugänge bleiben offen. Einige Gärten enden am Drahtzaun, andere
	# haben eine niedrige Hainbuche oder eine fast mannshohe Thuja.
	match i:
		2, 6, 19, 24:
			_schnitthecke(ort,l,r,tiefe+0.48,1.67 if i==2 else 1.48,Hecke.THUJA,rng)
		3, 15, 21:
			_schnitthecke(ort,l+0.12,r-0.18,tiefe+0.40,0.88 if i==3 else 1.14,Hecke.LIGUSTER,rng)
		4, 11, 17, 25:
			_schnitthecke(ort,l+0.18,r,tiefe+0.43,1.12 if i==4 else 1.28,Hecke.HAINBUCHE,rng)
		5, 8, 23:
			var luecke := lerpf(l,r,0.57)
			_schnitthecke(ort,l,luecke-0.38,tiefe+0.31,0.99,Hecke.MISCHUNG,rng)
			_schnitthecke(ort,luecke+0.32,r,tiefe+0.49,1.20,Hecke.LIGUSTER,rng)
	# Bodengleiche Einzelplatten, wahlweise zweireihig oder mit größeren Grasfugen.
	var stein: String = ["#b4a892","#ab9582","#beb9a7","#a6a399","#b59a86"][stil]
	for j in (8 if i in [0,1,6,14,21] else 6):
		var p := _gartenpunkt(ort,tuer,0.63+j*0.41)
		if not is_finite(p.y) or absf(p.y-ort.origin.y) > 0.46:
			continue
		var boden := Transform3D(ort.basis,p)
		if i in [0,9,16]:
			# Kleinformatige Ziegel in versetzten Reihen, zum Gehweg leicht aufgeweitet.
			var w := 0.96+j*0.045
			for zeile in 2:
				var x := -w/2
				for k in 5:
					var feld := minf(w/4*(0.5 if k==0 and zeile==1 else 1.0),w/2-x)
					if feld>0.02:
						_teil(boden,Vector3(x+feld/2,0.017,(zeile-0.5)*0.203),Vector3(feld-0.009,0.030,0.193),"#ac8269" if (j+k)%3 else "#997c68")
					x += feld
		elif stil in [1,3]:
			for k: float in [-0.249,0.249]:
				_teil(boden,Vector3(k,0.017,0),Vector3(0.485,0.030,0.396),stein)
		else:
			_teil(boden,Vector3(0,0.017,0),Vector3(0.95,0.030,0.33 if stil==0 else 0.39),stein)
	# Das Beet folgt dem tatsächlichen Boden. Eine leicht geschwungene Vorderkante
	# lässt im Stauden- und Rosengarten kleine Rasenzungen zwischen den Gruppen.
	var links: Array[Vector3] = []
	for j in 7:
		var f := j / 6.0
		var x := lerpf(l,r,f)
		var rand := tiefe
		if stil in [0,4]:
			rand -= 0.38 * sin(f*PI) ** 2 + 0.13 * sin(f*TAU)
		var rechts: Array[Vector3] = []
		for k in 4:
			var p := _gartenpunkt(ort,x,lerpf(0.49,rand,k/3.0))
			p.y += 0.029
			rechts.append(p)
		if not links.is_empty():
			for k in 3:
				var ecken := [links[k],rechts[k],links[k+1],rechts[k+1]]
				if ecken.all(func(p: Vector3) -> bool: return is_finite(p.y) and absf(p.y-ort.origin.y)<0.6):
					for index: int in [0,1,2,1,3,2]:
						_beete.set_normal(Vector3.UP)
						_beete.set_color(Color.WHITE if stil==2 else Color.BLACK)
						_beete.set_uv(Vector2.ZERO)
						_beete.add_vertex(ecken[index])
					_hat_beet = true
		links = rechts
	var akzent: Color = [Color("#aa81c7"),Color("#b6c77a"),Color("#faf0ce"),Color("#d5e3bb"),Color("#dd8590")][stil]
	_gartendetails(ort,l,r,tiefe,i,rng)
	var gruppen := 6 if stil in [0,4] else 4
	for j in gruppen:
		var p := _gartenpunkt(ort,lerpf(l+0.20,r-0.20,(j+0.5)/gruppen),rng.randf_range(0.75,tiefe-0.54))
		if not is_finite(p.y) or absf(p.y-ort.origin.y)>0.58:
			continue
		if stil == 3 or (stil == 2 and j % 2 == 0):
			var radius := rng.randf_range(0.56,0.83)
			_busche(p,radius,radius*(1.16 if stil==2 else 0.78),i+j)
		else:
			_staude(p, rng, akzent, rng.randf_range(0.26,0.45) * (1.35 if stil==4 else 1.0))
	if stil in [1,4]:
		var p := _gartenpunkt(ort,mitte,0.60 if stil==4 else tiefe)
		if is_finite(p.y) and absf(p.y-ort.origin.y)<0.55:
			var t := Transform3D(ort.basis,p)
			var h := 1.65 if stil==4 else 0.42
			for j in 7:
				_teil(t,Vector3((j-3)*(r-l)*0.13,h*0.50,0),Vector3(0.046,h,0.047),"#947654")
			for j in (5 if stil==4 else 2):
				_teil(t,Vector3(0,0.15+j*h*0.19,0.03),Vector3((r-l)*0.89,0.045,0.044),"#947654")
			if stil == 4:
				for ast in 3:
					var trieb := t * Vector3((ast-1)*(r-l)*0.18,0.07,0.075)
					for k in 9:
						var neben := t.basis.x * (rng.randf_range(-0.09,0.09)+(ast-1)*0.036)
						var oben := trieb + neben + Vector3.UP*rng.randf_range(0.14,0.20)
						_gruener_trieb(trieb,oben,t.basis.x,rng)
						if k%3 == 2:
							_bluete(oben,rng,akzent,0.065)
						trieb = oben


func _gartendetails(ort: Transform3D,l: float,r: float,tiefe: float,i: int,rng: RandomNumberGenerator) -> void:
	var mitte := (l+r)/2.0
	var p := _gartenpunkt(ort,mitte,tiefe+0.25)
	if not is_finite(p.y) or absf(p.y-ort.origin.y)>0.46:
		return
	var t := Transform3D(ort.basis,p)
	var breite := minf(1.55,r-l-0.18)
	if i in [0,6,15,22]:
		# Kiesbett mit niedriger, zweilagiger Natursteinfassung.
		for lage in 2:
			var x := -breite*0.5
			while x<breite*0.5-0.03:
				var stein := minf(rng.randf_range(0.28,0.52),breite*0.5-x)
				_teil(t,Vector3(x+stein/2,0.085+0.15*lage,0),Vector3(stein-0.012,0.15,0.26-0.025*lage),"#a99981" if rng.randf()>0.45 else "#b8ab93")
				x += stein
	elif i in [2,8,11,17]:
		# Bohlen und Eckpfosten um einen gefüllten Kräuterkasten.
		for lage in 3:
			for z: float in [-0.23,0.23]:
				_teil(t,Vector3(0,0.07+lage*0.125,z),Vector3(breite,0.118,0.055),"#987354")
			for x: float in [-0.5,0.5]:
				_teil(t,Vector3(x*breite,0.07+lage*0.125,0),Vector3(0.056,0.118,0.51),"#856549")
		_teil(t,Vector3(0,0.32,0),Vector3(breite-0.05,0.065,0.40),"#66513a")
		for k in 4:
			_staude(t*Vector3((k-1.5)*breite/4.3,0.35,0),rng,Color("#aa99af"),0.20+k%2*0.055)
	elif i in [1,3,10,14,19]:
		for k in 2:
			var f := 0.78 if k==0 else 1.0
			var topf := t*Vector3((k-0.5)*0.60,0,k*0.07)
			var ton := Color("#b17c5c") if k==0 else Color("#956e53")
			for seg in 12:
				var a := Vector3(cos(seg*TAU/12),0,sin(seg*TAU/12))
				var b := Vector3(cos((seg+1)*TAU/12),0,sin((seg+1)*TAU/12))
				var oben := topf+Vector3.UP*0.37*f
				var boden_a := topf+a*0.155*f
				var boden_b := topf+b*0.155*f
				_dreieck(boden_a,boden_b,oben+a*0.24*f,ton)
				_dreieck(boden_b,oben+b*0.24*f,oben+a*0.24*f,ton)
				_dreieck(oben,oben+a*0.24*f,oben+b*0.24*f,Color("#544737"))
			_staude(topf+Vector3.UP*0.365*f,rng,Color("#df9996") if k==0 else Color("#d4c5e1"),0.31*f)
	elif i in [4,12,18,21]:
		# Sitzbank aus Latten mit zwei gemauerten Füßen, zum Hof gewandt.
		for x: float in [-0.39,0.39]:
			_teil(t,Vector3(x*breite,0.195,0),Vector3(0.21,0.39,0.38),"#9b9487")
		for k in 4:
			_teil(t,Vector3(0,0.418,(k-1.5)*0.108),Vector3(breite,0.06,0.098),"#9b795b")


func _gruener_trieb(a: Vector3,b: Vector3,rechts: Vector3,rng: RandomNumberGenerator) -> void:
	_dreieck(a-rechts*0.012,a+rechts*0.012,b,Color("#6b7947"))
	for seite: float in [-1.0,1.0]:
		var blatt := b + rechts*seite*rng.randf_range(0.07,0.12)
		_dreieck(b,blatt+Vector3.DOWN*0.038,blatt+rechts*seite*0.055+Vector3.UP*0.015,Color("#79915c"))
		_dreieck(b,blatt+rechts*seite*0.055+Vector3.UP*0.015,blatt+Vector3.UP*0.03,Color("#92a46b"))


func _bluete(p: Vector3,rng: RandomNumberGenerator,farbe: Color,radius: float) -> void:
	var phi := rng.randf_range(0.0,TAU)
	for j in 5:
		var dir := Vector3(cos(phi+j*TAU/5),0,sin(phi+j*TAU/5))
		var a := p + dir*radius + Vector3.UP*radius*0.26
		var seite := Vector3(-dir.z,0,dir.x)*radius*0.38
		_dreieck(p,a+seite,a-seite,farbe.lightened(0.08*(j%3)))
	_dreieck(p+Vector3.RIGHT*radius*0.24,p+Vector3.BACK*radius*0.20,p+Vector3.UP*radius*0.34,Color("#d7ae58"))


func _staude(p: Vector3, rng: RandomNumberGenerator, farbe: Color, hoehe: float) -> void:
	# Spitz zulaufende Blätter und Blütenrispen in versetztem Wuchs.
	for j in 22:
		var phi := rng.randf_range(0.0,TAU)
		var achse := Vector3(cos(phi),0,sin(phi))
		var quer := Vector3(-achse.z,0,achse.x)
		var fuss := p + achse * rng.randf_range(0.01,0.12)
		var knick := fuss + achse * 0.075 + Vector3.UP * hoehe * 0.45
		var spitze := fuss + achse * rng.randf_range(0.14,0.28) + Vector3.UP * hoehe * rng.randf_range(0.34,0.79)
		var gruen := Color("#63804b").lerp(Color("#96a86a"),rng.randf())
		_dreieck(fuss,knick-quer*0.029,spitze,gruen)
		_dreieck(fuss,spitze,knick+quer*0.029,gruen.darkened(0.13))
		if j%3 == 0:
			var kopf := spitze + Vector3.UP * hoehe * rng.randf_range(0.32,0.75)
			_gruener_trieb(knick,kopf,quer,rng)
			_bluete(kopf,rng,farbe,rng.randf_range(0.035,0.057))


func _dreieck(a: Vector3,b: Vector3,c: Vector3,farbe: Color) -> void:
	for p: Vector3 in [a,b,c]:
		_stauden.set_color(farbe.srgb_to_linear())
		_stauden.set_normal(Vector3.UP)
		_stauden.add_vertex(p)
	_hat_stauden = true


func _schnitthecke(ort: Transform3D, links: float, rechts: float, z: float, h: float, art: Hecke, rng: RandomNumberGenerator) -> void:
	# Abgeschrägte Schultern und unregelmäßige Triebspitzen am geschnittenen Laubkörper.
	var profil := PackedVector2Array([Vector2(-0.32,0.05),Vector2(-0.37,0.68),
		Vector2(-0.29,0.94),Vector2(-0.16,1.0),Vector2(0.19,0.99),
		Vector2(0.31,0.92),Vector2(0.38,0.62),Vector2(0.32,0.04)])
	var laenge := rechts-links
	if laenge < 0.32:
		return
	var phase := rng.randf() * TAU
	var breite: float = [0.95,1.23,1.08,1.32][art]
	var wuchs: float = [0.055,0.14,0.10,0.22][art]
	var farbe: Color = HECKENLAUB[art].srgb_to_linear()
	var segmente := maxi(2,ceili(laenge/0.23))
	var vorher := PackedVector3Array()
	for j in segmente+1:
		var x := lerpf(links,rechts,float(j)/segmente)
		var fuss := _gartenpunkt(ort,x,z)
		if not is_finite(fuss.y) or absf(fuss.y-ort.origin.y)>0.55:
			vorher.clear()
			continue
		var ring := PackedVector3Array()
		var u := float(j)/segmente
		var saum := sin(PI*u)
		var gipfel := sin((x-links)*3.7+phase)*wuchs + sin((x-links)*1.7+phase)*wuchs*0.42
		var endhoehe := 1.0 if art==Hecke.THUJA else 0.80+0.20*minf(saum*2.5,1.0)
		for ecke in profil:
			var schulter := ecke.x * breite
			if art!=Hecke.THUJA:
				schulter *= 1.0-0.43*ecke.y*ecke.y + 0.11*sin(4.1*x+phase)
			var hoehe := ecke.y * (h*endhoehe+gipfel)
			ring.append(fuss + ort.basis.z*(schulter+rng.randf_range(-0.037,0.037))
					+ Vector3.UP*(hoehe+rng.randf_range(-0.032,0.032)))
		if j in [0,segmente]:
			for k in range(1,ring.size()-1):
				_heckenflaeche(ring[0],ring[k],ring[k+1],ort.basis.x*(-1 if j==0 else 1),farbe,art)
		if not vorher.is_empty():
			for k in range(profil.size()-1):
				var normal := (ort.basis.z*((profil[k].x+profil[k+1].x)*1.4)
					+Vector3.UP*maxf(0,(profil[k].y+profil[k+1].y)*0.5-0.65)).normalized()
				_heckenflaeche(vorher[k],ring[k],ring[k+1],normal,farbe,art)
				_heckenflaeche(vorher[k],ring[k+1],vorher[k+1],normal,farbe,art)
			for k in 7:
				var ast := rng.randi_range(2,6)
				var p := vorher[ast].lerp(ring[ast],rng.randf()).lerp(ring[ast+1],rng.randf())
				var blatt := ort.basis.x*rng.randf_range(0.010,0.024)
				_dreieck(p-blatt,p+blatt,p+ort.basis.z*0.035+Vector3.UP*0.045,HECKENLAUB[art].lerp(Color("#c5b96b"),rng.randf_range(0.07,0.35)))
		vorher = ring


func _heckenflaeche(a: Vector3,b: Vector3,c: Vector3,normal: Vector3,farbe: Color,art: Hecke) -> void:
	var ecken := [a,c,b] if (b-a).cross(c-a).dot(normal)>0.0 else [a,b,c]
	for p: Vector3 in ecken:
		_hecken.set_color(farbe)
		_hecken.set_uv(Vector2(float(art),0))
		_hecken.set_normal(normal)
		_hecken.add_vertex(p)
	_hat_hecke = true


func _befestigung(t: Transform3D,breite: float,von: float,bis: float,belag: Color,garagentor := false) -> void:
	var rampenprofil := PackedVector2Array()
	var kontakt := PackedVector3Array()
	if garagentor:
		for i in 5:
			var x := (i/4.0-0.5)*breite
			rampenprofil.append(Vector2(_gartenpunkt(t,x,von).y,_gartenpunkt(t,x,1.65).y))
	var reihen := ceili((bis-von)/0.28)
	for j in reihen:
		for spalte in 4:
			var ecken := PackedVector3Array()
			for e: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE]:
				var x := ((spalte+e.x)/4.0-0.5)*breite
				var z := lerpf(von,bis,(j+e.y)/reihen)
				var p := _gartenpunkt(t,x,z)
				if not is_finite(p.y) or absf(p.y-t.origin.y)>0.55:
					break
				if garagentor and z < 1.65:
					var h := rampenprofil[spalte+int(e.x)]
					if is_finite(h.x) and is_finite(h.y):
						var fortschritt := inverse_lerp(von,1.65,z)
						# Früh vom tieferen Toranschluss ansteigen und vor dem
						# vorhandenen Gehwegrand flach in die Fahrgasse auslaufen.
						p.y = maxf(p.y,lerpf(h.x,h.y,1.0-pow(1.0-fortschritt,3)))
				ecken.append(p+Vector3.UP*0.038)
			if ecken.size()!=4:
				continue
			for k: int in [0,1,2,1,3,2]:
				if garagentor:
					kontakt.append(ecken[k]-Vector3.UP*0.032)
				_beete.set_color(belag)
				_beete.set_normal(Vector3.UP)
				_beete.set_uv(Vector2(ecken[k].x,ecken[k].z))
				_beete.add_vertex(ecken[k])
			_hat_beet = true
	if not kontakt.is_empty():
		var form := ConcavePolygonShape3D.new()
		form.set_faces(kontakt)
		var kollision := CollisionShape3D.new()
		kollision.shape = form
		var koerper := StaticBody3D.new()
		koerper.name = "Garagenrampe"
		koerper.add_child(kollision)
		add_child(koerper)


func _hangbewuchs(t: Transform3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 96357064
	# Einzelne mehrstämmige Gruppen, mit Durchblick am Treppenkopf.
	# Positive X-Werte liegen vom unteren Zugang aus auf der linken Seite.
	var baeume := {"Baum_Birke": [], "Baum_Ahorn": []}
	for bestand: Vector3 in [Vector3(5.9,4.7,10.3),Vector3(6.8,5.7,8.7),
			Vector3(8.7,9.5,11.8),Vector3(11.3,6.1,9.8),Vector3(10.8,12.9,13.7),
			Vector3(13.3,15.2,11.4),Vector3(4.3,11.3,7.6),Vector3(7.3,15.6,10.8),
			Vector3(4.2,17.9,8.2),Vector3(-6.8,6.8,9.3),Vector3(-7.7,8.0,7.4),
			Vector3(-8.7,12.8,12.2),Vector3(-7.3,13.4,10.8),Vector3(-8.1,17.7,8.6)]:
		var art := "Baum_Birke" if bestand.z>8.5 and bestand.x>0 else "Baum_Ahorn"
		var netz := Moebel.modell(art)
		var fuss := _gartenpunkt(t,bestand.x,bestand.y)
		if netz == null or not is_finite(fuss.y) or absf(fuss.y-t.origin.y)>4.6:
			continue
		var box := netz.get_aabb()
		var h := bestand.z/box.size.y
		var breite := h*rng.randf_range(0.64,0.85)
		var basis := Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled_local(Vector3(breite,h,breite))
		var mitte := Vector3(box.get_center().x,box.position.y,box.get_center().z)
		baeume[art].append(Transform3D(basis,fuss-basis*mitte))
	Moebel.stelle_modelle(self,baeume,170)

	# Gestaffelter Unterwuchs: Haselgebüsch hinter dem Handlauf, niedrige
	# Farnwedel in den Lücken. Der Nebenweg rechts und der Schrank bleiben frei.
	for gruppe: Vector2 in [Vector2(3.4,3.4),Vector2(5.1,5.1),Vector2(3.1,7.8),
			Vector2(8.4,5.8),Vector2(9.7,7.4),Vector2(11.3,10.6),
			Vector2(5.6,9.6),Vector2(3.3,12.6),Vector2(6.4,13.5),Vector2(3.2,16.3),
			Vector2(4.7,18.6),Vector2(-5.4,5.8),Vector2(-6.1,9.3),Vector2(-5.7,12.8),
			Vector2(-4.7,16.1),Vector2(-4.3,17.4)]:
		for j in 6:
			var x := gruppe.x+rng.randf_range(-0.72,0.72)
			var z := gruppe.y+rng.randf_range(-1.2,1.2)
			var p := _gartenpunkt(t,x,z)
			if not is_finite(p.y) or absf(p.y-t.origin.y)>4.2:
				continue
			var b := rng.randf_range(1.25,2.18)
			var h := rng.randf_range(1.05,2.85)*smoothstep(-2.0,6.5,z)
			if x<0.0 and z>14.0:
				h = minf(h,1.05+0.12*absf(x))
			_busche(p,b,h,rng.randi_range(0,500))
		for j in 4:
			var p := _gartenpunkt(t,gruppe.x-signf(gruppe.x)*rng.randf_range(0.6,1.25),gruppe.y+rng.randf_range(-1.1,1.1))
			if is_finite(p.y) and absf(p.y-t.origin.y)<3.8:
				_hangfarn(p,rng)


func _hangfarn(p: Vector3,rng: RandomNumberGenerator) -> void:
	var drehung := rng.randf_range(0,TAU)
	for j in 6:
		var richtung := Vector3(cos(drehung),0,sin(drehung))
		drehung += rng.randf_range(0.85,1.22)
		var quer := richtung.cross(Vector3.UP)
		var laenge := rng.randf_range(0.31,0.61)
		var hoehe := rng.randf_range(0.25,0.52)
		var ton := Color("#506c3c").lerp(Color("#909e54"),rng.randf())
		var unten := p
		for k in range(1,9):
			var f := k/8.0
			var oben := p+richtung*(laenge*f)+Vector3.UP*(hoehe*sin(f*2.1))
			_dreieck(unten-quer*0.008,unten+quer*0.008,oben,ton)
			for seite: float in [-1.0,1.0]:
				var feder := unten+quer*seite*(0.014+0.094*sin(f*PI))+richtung*0.078
				_dreieck(unten,feder,oben,ton.lightened(0.05*f))
			unten = oben


func _hangtreppe() -> void:
	# OSM 96357064, von der signalisierten Querung zum Wohnweg. Beide Anschlüsse
	# auf dem importierten Gelände messen, damit das obere Podest bündig endet.
	var unten := Vector2(-1591.2,-74.9)
	var oben := Vector2(-1596.6,-57.1)
	var y0 := _boden(unten)
	var y1 := _boden(oben)
	if not is_finite(y0) or not is_finite(y1) or y1<=y0:
		return
	var achse := unten.direction_to(oben)
	var vor := Vector3(achse.x,0,achse.y)
	var t := Transform3D(Basis(Vector3.UP.cross(vor),Vector3.UP,vor),Vector3(unten.x,y0,unten.y))
	var koerper := StaticBody3D.new()
	koerper.name = "Hangtreppe"
	koerper.transform = t
	add_child(koerper)
	var hoehe := (y1-y0)/31.0
	# Der untere Teil des kartierten Wegs liegt noch auf dem ebenen Vorplatz.
	var vorplatz := 5.55
	_befestigung(t,2.60,-0.7,vorplatz+0.14,Color(0,0.58,0))
	var schrankfuss := _gartenpunkt(t,-1.97,vorplatz-0.45)
	if is_finite(schrankfuss.y):
		var schrank := Transform3D(t.basis,schrankfuss)
		_teil(schrank,Vector3(0,0.61,0),Vector3(0.67,1.22,0.37),"#aaa89d")
		_teil(schrank,Vector3(0,1.07,-0.014),Vector3(0.68,0.28,0.39),"#b84644")
		_teil(schrank,Vector3(0,0.53,-0.20),Vector3(0.58,0.77,0.024),"#c9c6b8")
	_hangbewuchs(t)
	# Die Naht zwischen den beiden schrägen Bodenflächen am oberen Austritt
	# durch ein gemeinsames, leicht ansteigendes Podest überbrücken.
	var podest := StaticBody3D.new()
	podest.name = "Treppenaustritt"
	add_child(podest)
	for lauf: Vector4 in [Vector4(-58.10,26.75,-56.31,27.435),Vector4(-56.31,27.435,-54.1,27.44)]:
		var delta := Vector2(lauf.z-lauf.x,lauf.w-lauf.y)
		var ebene := Basis(Vector3.RIGHT,-delta.angle())
		var mitte := Vector3(-1598.39,(lauf.y+lauf.w)*0.5,(lauf.x+lauf.z)*0.5)
		var platte := CollisionShape3D.new()
		var decke := BoxShape3D.new()
		decke.size = Vector3(2.42,0.18,delta.length())
		platte.shape = decke
		platte.transform = Transform3D(ebene,mitte-ebene.y*0.09)
		podest.add_child(platte)
		_teil(platte.transform,Vector3(0,0.068,0),Vector3(2.42,0.05,delta.length()),"#969389")
		for k in range(-2,3):
			_teil(platte.transform,Vector3(0,0.094,k*delta.length()/5.0),Vector3(2.41,0.003,0.012),"#69665e")
	var auftritt := (unten.distance_to(oben)-vorplatz-2.4)/31.0
	var stand := Vector2(vorplatz,0) # Laufmeter, relative Höhe
	var stufe := 0
	for anzahl: int in [10,0,11,0,10]:
		var ende := stand + (Vector2(1.20,0) if anzahl==0 else Vector2(auftritt,hoehe)*anzahl)
		var mitte := (stand+ende)/2
		var delta := ende-stand
		var neigung := Basis(Vector3.RIGHT,-delta.angle())
		var geneigt := t*Transform3D(neigung,Vector3(0,mitte.y,mitte.x))
		# Eine durchgehende Gehfläche vermeidet Hängenbleiben an den Setzstufen.
		var form := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.48,0.16,delta.length())
		form.shape = box
		form.transform = Transform3D(neigung,Vector3(0,mitte.y+hoehe*0.5,mitte.x)-neigung.y*0.08)
		koerper.add_child(form)
		for j in maxi(1,anzahl):
			var laenge := 1.20 if anzahl==0 else auftritt
			var y := stand.y+(0.0 if anzahl==0 else (j+1)*hoehe)
			var z := stand.x+(j+0.5)*laenge
			var tiefe := maxf(0.24,y+0.11)
			_teil(t,Vector3(0,y-tiefe/2,z),Vector3(2.48,tiefe,laenge),"#97938a")
			_teil(t,Vector3(0,y+0.003,z),Vector3(2.48,0.024,laenge-0.009),"#afaca0" if stufe%4 else "#a9a79e")
			stufe += 1
		for x: float in [-0.98,-0.53]:
			_teil(geneigt,Vector3(x,hoehe*0.6+0.018,0),Vector3(0.18,0.073,delta.length()+0.013),"#c3c0b3")
		for seite: float in [-1.0,1.0]:
			var x := seite*1.30
			_teil(geneigt,Vector3(x,0,0)+neigung.inverse()*Vector3.UP*0.92,Vector3(0.085,0.095,delta.length()+0.02),"#94836a")
			if anzahl>0:
				for f: float in [0.04,0.52,0.96]:
					var p := stand.lerp(ende,f)
					_teil(t,Vector3(x,p.y+0.40,p.x),Vector3(0.071,1.03,0.071),"#727a73")
		stand = ende


func _dachmodule() -> void:
	# Dunkle Felder im Luftbild. Nur auf getroffenen Dachschrägen aufsetzen.
	for raster: Vector2 in SOLARFELDER:
		var punkt := _dop(raster)
		if not _hier(punkt):
			continue
		var q := PhysicsRayQueryParameters3D.create(Vector3(punkt.x, 53, punkt.y), Vector3(punkt.x, 32, punkt.y), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit["normal"]
		if normal.y < 0.55 or normal.y > 0.96:
			continue
		var traufe := Vector3.UP.cross(normal).normalized()
		var t := Transform3D(Basis(traufe,normal,traufe.cross(normal)),hit["position"]+normal*0.11)
		for j in 3:
			var x := (j-1)*0.94
			_teil(t,Vector3(x,0.0,0.0),Vector3(0.93,0.047,1.59),"#777e7d")
			_teil(t,Vector3(x,0.031,0.0),Vector3(0.89,0.024,1.54),"#334654")
			_teil(t,Vector3(x,0.046,0.0),Vector3(0.88,0.006,0.016),"#71787a")



func _busche(pos: Vector3, breit: float, hoch: float, i: int) -> void:
	if _strauch == null:
		return
	var box := _strauch.get_aabb()
	var skal := Vector3(breit / box.size.x, hoch / box.size.y, breit / box.size.z)
	var basis := Basis(Vector3.UP, i * 1.73).scaled_local(skal)
	var bodenmitte := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	_laub.append(Transform3D(basis, pos - basis * bodenmitte))


## Lackierte Rahmen, Geländer und Gartenholz verwenden dasselbe matte Material.
## Mit Instanzfarbe reichen pro Straßenabschnitt gemeinsame Zeichenaufrufe.
func _bauteilfarben() -> void:
	var zellen := {}
	for code: String in _gruppen:
		if not code.begins_with("#"):
			continue
		var farbe := Color(code).srgb_to_linear()
		for t: Transform3D in _gruppen[code]:
			var zelle := Vector2i(floori(t.origin.x/32.0),floori(t.origin.z/32.0))
			if not zellen.has(zelle):
				zellen[zelle] = []
			zellen[zelle].append([t,farbe])
	var stoff := Brueckenmodell._material("#ffffff")
	stoff.vertex_color_use_as_albedo = true
	for teile: Array in zellen.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _modell._schiene
		mm.instance_count = teile.size()
		for j in teile.size():
			mm.set_instance_transform(j,teile[j][0])
			mm.set_instance_color(j,teile[j][1])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = stoff
		inst.visibility_range_end = 210.0
		add_child(inst)


func _teil(t: Transform3D, p: Vector3, groesse: Vector3, farbe: String) -> void:
	if not _gruppen.has(farbe):
		var teile: Array[Transform3D] = []
		_gruppen[farbe] = teile
	_gruppen[farbe].append(t * Transform3D(Basis.from_scale(groesse), p))


# Stirnseite am Treppenweg. Der Sockel bleibt unterhalb der Fensterbänke.
func _eckgiebel(t: Transform3D) -> void:
	var h := _boden(Vector2(t.origin.x,t.origin.z)+Vector2(t.basis.z.x,t.basis.z.z)*1.25)
	if not is_finite(h):
		return
	t.origin.y = minf(h,t.origin.y+0.20)
	_teil(t,Vector3(0,2.77,0.07),Vector3(REIHENTIEFE-0.09,5.94,0.16),"Putz2")
	_teil(t,Vector3(0,0.14,0.16),Vector3(REIHENTIEFE-0.07,0.58,0.10),"#918a79")
	_teil(t,Vector3(0,5.72,0.16),Vector3(REIHENTIEFE,0.14,0.16),"Putz0")
	for x: float in [-3.85,-0.52,3.54]:
		_fensterfasche(t,x,4.27,1.31,1.48,2)
		_wohnfenster(t,x,4.27,1.31,1.48,Fenster.SPROSSEN)
		for s: float in [-1,1]:
			var u := x+s*1.12
			_teil(t,Vector3(u,4.27,0.21),Vector3(0.63,1.62,0.085),"#39574e")
			for k in 13:
				_teil(t,Vector3(u,3.61+k*0.11,0.26),Vector3(0.51,0.073,0.035),"#59796b")
		if x!= -0.52:
			_teil(t,Vector3(x,3.34,0.39),Vector3(1.47,0.22,0.33),"#965338")
			for j in 9:
				var p := Vector3(x-0.6+j*0.15,3.49+0.04*sin(j*3.7),0.42)
				_teil(t,p,Vector3(0.18,0.15,0.24),"#496432")
				_teil(t,p+Vector3(0,0.073,0.11),Vector3(0.078,0.065,0.087),"#be4545" if j%3 else "#f7e0cc")
