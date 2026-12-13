extends HauptplatzFronten
## Fassadenachsen aus dem Stadtmodell am östlichen Ende der Karolinenbrücke.
## Details nach dem Lechpanorama und den historischen Aufnahmen des Brückenkopfs.
const FRONTEN := [
	[Vector2(-92.44,226.23), Vector2(-90.83,235.05), 5.75, 11.54, "#e2d4b8", "#a39b87", 1, 4, "Cafe", "Am Lech"],
	[Vector2(-88.73,224.18), Vector2(-92.44,226.23), 6.27, 11.53, "#e2d4b8", "#a39b87", 1, 2, "Wohnung", ""],
	[Vector2(-77.79,213.53), Vector2(-83.21,216.25), 6.22, 15.98, "#d5baa2", "#e6dcce", 2, 3, "Buch", "Bücher"],
	[Vector2(-83.21,216.25), Vector2(-81.67,221.58), 6.22, 16.01, "#d5baa2", "#e6dcce", 2, 2, "Wohnung", ""],
	[Vector2(-81.67,221.58), Vector2(-79.52,228.31), 5.95, 15.84, "#d6c7ad", "#a89a85", 3, 3, "Wohnung", ""],
	[Vector2(-79.52,228.31), Vector2(-78.50,231.48), 5.85, 15.85, "#c5baa3", "#eee5d3", 3, 1, "Wohnung", ""],
	[Vector2(-91.40,187.77), Vector2(-90.09,196.30), 4.55, 12.15, "#dfdace", "#c2ae91", 2, 4, "Wohnung", ""],
	[Vector2(-87.02,195.51), Vector2(-90.09,196.30), 5.55, 12.21, "#dfdace", "#c2ae91", 2, 1, "Wohnung", ""],
	[Vector2(-79.15,193.92), Vector2(-87.02,195.51), 5.55, 12.23, "#d6b699", "#e3d8be", 2, 4, "Apotheke", "Am Brückenkopf"],
	[Vector2(-73.53,211.56), Vector2(-77.79,213.53), 6.22, 15.84, "#ddd5bd", "#bca68c", 2, 2, "Wohnung", ""],
	[Vector2(-77.23,235.46), Vector2(-73.22,243.43), 4.7, 18.62, "#d8c9ae", "#c2b7a3", 3, 4, "Wohnung", ""],
]

# Katharinenstraße, vom Brückenkopf in Richtung Kapelle. Achsen aus LoD2;
# Fensterteilung, Putz und Sockel nach dem Straßenbild der Vorstadt.
const KATHARINENSTRASSE := [
	[Vector2(-273.99,276.15), Vector2(-261.64,270.09), 3.89, 16.57, "#e3d6bf", "#ac9779", 3, 6, "Wohnung", ""],
	[Vector2(-279.36,265.25), Vector2(-273.99,276.15), 4.38, 16.55, "#d0baa0", "#e9ddc6", 3, 4, "Wohnung", ""],
	[Vector2(-295.93,286.57), Vector2(-283.22,280.54), 5.10, 12.70, "#ded9c6", "#c6b495", 1, 5, "Wohnung", ""],
	[Vector2(-294.67,312.64), Vector2(-308.72,319.31), 6.63, 14.89, "#d6bbab", "#e7dfcf", 2, 6, "Wohnung", ""],
	[Vector2(-308.72,319.31), Vector2(-318.19,323.80), 7.04, 15.01, "#ded0aa", "#a49579", 2, 4, "Wohnung", ""],
	[Vector2(-318.19,323.80),Vector2(-340.85,334.56),7.48,14.92,"#d6cab9","#ece2cf",2,9,"Wohnung",""],
	[Vector2(-401.85,393.32),Vector2(-404.96,399.45),9.54,15.82,"#b26b59","#eadaca",1,3,"Wohnung",""],
	[Vector2(-416.47,423.91),Vector2(-423.72,439.64),10.22,13.05,"#ead7b9","#c3b397",0,6,"Wohnung",""],
]

# Die niedrige Zeile zum Kapellenbereich bekommt schmale Faschen,
# abgesetzte Ortgänge und Naturstein an den Hauseingängen.
const KAPELLENWEG := [
	[Vector2(-356.03,361.70), Vector2(-345.23,356.42), 8.48, 13.95, "#d3b7a2", "#e6d9c4", 1, 4, "Wohnung", "", 6.03],
	[Vector2(-352.73,341.14), Vector2(-363.51,346.42), 8.23, 13.95, "#dfd7bd", "#b6a693", 1, 4, "Wohnung", "", 6.03],
]

func stelle(eltern: Node3D) -> void:
	_stelle_zeile(eltern, "Fassaden am östlichen Brückenkopf", FRONTEN)
	_stelle_zeile(eltern, "Katharinenvorstadt", KATHARINENSTRASSE)
	_stelle_zeile(eltern, "Häuser am Kapellenweg", KAPELLENWEG)
	preload("res://scripts/katharinenkapelle.gd").new().stelle(eltern)
	preload("res://scripts/mesnerhaus.gd").new().stelle(eltern)
	preload("res://scripts/vorstadthoefe.gd").new().stelle(eltern)
	preload("res://scripts/katharinenhaeuser.gd").new().stelle(eltern)

func _stelle_zeile(eltern: Node3D, titel: String, fronten: Array) -> void:
	var gruppe := Node3D.new()
	gruppe.name = titel
	eltern.add_child(gruppe)
	var garten := Garten.new()
	for f: Array in fronten:
		var a: Vector2 = f[0]
		var b: Vector2 = f[1]
		var achse := a.direction_to(b)
		var ort := (a + b) * 0.5
		if a == Vector2(-88.73, 224.18):
			# Die alte Mauer springt am Eck vor. Die neue Putzfläche liegt
			# durchgehend davor und endet mit einer schmalen Ecklaibung.
			ort += Vector2(-achse.y, achse.x) * 0.32
		_haus = Node3D.new()
		_haus.position = Vector3(ort.x, f[2], ort.y)
		_haus.rotation.y = -achse.angle()
		gruppe.add_child(_haus)
		var breite := a.distance_to(b)
		var hoehe: float = f[3] - f[2]
		_breite = breite
		_traufe = hoehe
		if a == Vector2(-273.99,276.15) or a == Vector2(-279.36,265.25):
			_post(breite,hoehe,a == Vector2(-279.36,265.25))
		elif a == Vector2(-295.93,286.57):
			_ladenhaus(breite,hoehe)
		elif f[6] == 0:
			_wand(breite,hoehe,f[4])
			_portal(0.23*breite,2.28,1.32,0.15,"#655044",f[5],false)
			for x: float in [-6.9,-4.1,-1.35,1.41,6.81]:
				_fenster(x,1.56,1.21,1.37,f[5],3)
		else:
			_buergerhaus(breite, hoehe, f[4], f[5], f[6], f[7], f[8], f[9])
		if a.x < -200.0:
			_quartier(breite,hoehe,a,garten)
			# In diesen Streifen stehen bereits die von Hand gesetzten Beete.
			var rand := Vector2(-achse.y,achse.x)*1.8
			var streifen: Array = eltern.get_meta("vorstadtbeete",[])
			streifen.append(PackedVector2Array([a+rand,b+rand]))
			eltern.set_meta("vorstadtbeete",streifen)
			if a != Vector2(-273.99,276.15):
				var tuer := 0.0 if a == Vector2(-279.36,265.25) else breite*0.23
				var punkt := ort + achse*tuer
				var wege: Array = eltern.get_meta("vorstadtwege",[])
				wege.append(PackedVector2Array([punkt,punkt+Vector2(-achse.y,achse.x)*5.0]))
				eltern.set_meta("vorstadtwege",wege)
				_eingangspflaster(_haus,tuer,eltern)
		if a == Vector2(-88.73, 224.18):
			var putz := _putz(f[4])
			for seite in [-1.0, 1.0]:
				_modell._quader(_haus, Vector3(seite * breite * 0.5, hoehe * 0.5 - 0.3, -0.01),
						Vector3(0.044, hoehe + 0.6, 0.69), putz)
		# Traufblech und Dachrinne folgen jeder einzelnen Gebäudekante.
		if a != Vector2(-279.36,265.25):
			_leiste(0.0, hoehe + 0.025, breite, 0.075, 0.43, "#67594e")
		if f.size() > 10:
			var giebelhoehe: float = f[10]
			if giebelhoehe > 0.0:
				_giebelkante(breite, hoehe, giebelhoehe, f[4])
		_abschliessen()
	var fenster := _fenstermaterial()
	if fronten==KATHARINENSTRASSE or fronten==KAPELLENWEG:
		fenster.set_shader_parameter("vorstadtglas",true)
		fenster.set_shader_parameter("panorama",preload("res://texturen/gegenblick_lech.jpg"))
		fenster.set_shader_parameter("aufnahme",Vector3(-314.07,11.34,317.28))
		fenster.set_shader_parameter("spiegelebene",19.0)
	for farbe: String in _gesamt:
		_modell._sammelnetz(gruppe, _gesamt[farbe], fenster if farbe == "Wohnfenster" else _ton(farbe))
	_gesamt.clear()
	if not garten.leer():
		garten.stelle(eltern)

func _giebelkante(breite: float, tra_hoehe: float, giebelhoehe: float, putz: String) -> void:
	_polygon(PackedVector2Array([Vector2(-breite * 0.5, tra_hoehe - 0.025),
			Vector2(breite * 0.5, tra_hoehe - 0.025), Vector2(0.0, tra_hoehe + giebelhoehe)]),
			0.24, _putz(putz))
	var first := Vector3(0.0, tra_hoehe + giebelhoehe, 0.23)
	for seite: float in [-1.0, 1.0]:
		var traufe := Vector3(seite * breite * 0.5, tra_hoehe, 0.23)
		var leiste := _modell._stab(traufe, first, 0.09, 0.08)
		_modell._sammelnetz(_haus, [leiste], _ton("#705c49"))
	for s: float in [-1.0,1.0]:
		_fenster(s*1.33,tra_hoehe+1.58,0.91,1.26,"#eee5d4",3)
		for k: float in [-1.0,1.0]:
			_kasten(Vector3(s*1.33+k*0.76,tra_hoehe+1.58,0.46),Vector3(0.42,1.31,0.08),"#475844")
	_fenster(0,tra_hoehe+3.64,0.63,0.81,"#e8dfcc",2)


static func _eingangspflaster(haus: Node3D, tuer: float, sektor: Node3D) -> void:
	# Erst nach Registrierung der Bodenformen messen. Die Platten legen
	# sich auf den bestehenden Untergrund und verändern dessen Kollision nicht.
	var baum := haus.get_tree()
	await baum.physics_frame
	await baum.physics_frame
	if not is_instance_valid(haus) or not haus.is_inside_tree() or sektor.is_queued_for_deletion():
		return
	var raum := haus.get_world_3d().direct_space_state
	var netz := SurfaceTool.new()
	netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bauteil := Brueckenmodell.new()
	var platten := 0
	var reihen := 8 if is_equal_approx(haus.position.y,5.10) else 4
	for reihe in reihen:
		for spalte in 3:
			var x := tuer + (spalte - 1) * 0.43
			var z := 0.52 + reihe * 0.42
			var ecken := PackedVector3Array()
			for ecke: Vector2 in [Vector2(-0.208,-0.202),Vector2(0.208,-0.202),Vector2(0.208,0.202),Vector2(-0.208,0.202)]:
				var ort := haus.to_global(Vector3(x + ecke.x, 0.0, z + ecke.y))
				var abfrage := PhysicsRayQueryParameters3D.create(ort + Vector3.UP * 1.1, ort - Vector3.UP * 5.0, 1)
				var treffer := raum.intersect_ray(abfrage)
				if treffer.is_empty() or Gras.auf_fahrbahn(sektor, treffer.position):
					break
				ecken.append(haus.to_local(treffer.position + Vector3.UP * 0.024))
			if ecken.size() == 4:
				bauteil._viereck(netz, ecken[0], ecken[1], ecken[2], ecken[3])
				platten += 1
	if platten:
		netz.generate_normals()
		var pflaster := bauteil._modell(haus, netz.commit(), Brueckenmodell._material("#948b7b"))
		pflaster.name = "Pflaster am Hauseingang"


# Postdienstgebäude und niedrigeres Nachbarhaus nach der Aufnahme
# Katharinenstrasse 2, Landsberg 01 (Ordercrazy). Maße der Gauben angenähert.
var _traufe := 0.0
var _breite := 0.0
const Garten := preload("res://scripts/katharinengarten.gd")

func _putz(farbe: String) -> ShaderMaterial:
	if _haus.position.x > -200.0:
		return super._putz(farbe)
	return Garten.kalk(_haus,farbe,_traufe)


func _rohr(x: float, h: float) -> void:
	# Auf den Mauerstreifen neben der äußersten Fensterachse.
	if _haus.position.x < -200.0:
		x = signf(x)*(_breite*0.5-0.114)
	super._rohr(x,h)


func _post(b: float, h: float, giebel: bool) -> void:
	const TON := "#e5c58b"
	const KALK := "#fff5e4"
	_wand(b,h,TON,-1.1)
	_leiste(0,0.15,b,0.62,0.396,"#968576")
	var halb := b*0.5
	if giebel:
		var first := Vector3(0,h+7.59,0.42)
		_modell._quader(_haus,Vector3(halb+0.148,h*0.5-0.25,0.179),
				Vector3(0.42,h+0.56,0.381),_putz(TON))
		_polygon(PackedVector2Array([Vector2(-halb,h),Vector2(halb,h),Vector2(0,first.y)]),0.348,_putz(TON))
		for s: float in [-1.0,1.0]:
			_stab(Vector3(s*halb,h,0.42),first,0.21,KALK)
			_fenster(s*1.57,h+1.93,0.83,1.21,KALK,3)
			_fenster(s*0.63,h+4.79,0.69,1.09,KALK,3)
		_leiste(0,first.y,0.45,0.81,0.46,KALK)
		_stab(first,first+Vector3.UP*1.22,0.051,"#514740")
		_portal(0,2.96,1.53,0.69,"#574239",KALK,false)
		# Gewölbtes Blechdach und verputzte Türwangen.
		for s: float in [-1.0,1.0]:
			_kasten(Vector3(s*0.952,1.38,0.574),Vector3(0.24,3.09,0.46),TON)
		for i in 10:
			var a := PI*i/10.0
			var bogen := PI*(i+1)/10.0
			var rand := Vector3(1.14*cos(a),2.92+0.43*sin(a),0.64)
			var ende := Vector3(1.14*cos(bogen),2.92+0.43*sin(bogen),0.64)
			_sammle(Transform3D(Basis(Vector3.BACK,atan2(ende.y-rand.y,ende.x-rand.x)).scaled_local(
					Vector3(rand.distance_to(ende)+0.014,0.067,0.76)),(rand+ende)*0.5),"#625a4d")
		for y: float in [5.35,8.63]:
			_bogenfenster(0,y,1.31,2.06)
		return
	for i in 5:
		var x := (i-2)*b*0.185
		_bogenfenster(x,2.22,1.32,2.58)
		for y: float in [6.01,10.0]:
			_fenster(x,y,1.18,2.19,KALK,3,"#fffaf0")
			_leiste(x,y-1.23,1.45,0.043,0.5,"#756e62")
		if i<4:
			_gaube((i-1.5)*b*0.207,h+0.14,0.12,1.45,2.29)
	for s: float in [-1.0,1.0]:
		_rohr(s*(halb-0.15),h)
		_gaube(s*1.44,h+3.81,-2.84,1.06,1.36)
	_leiste(0,h-0.16,b,0.19,0.46,KALK)
	_kasten(Vector3(1.28,3.98,0.47),Vector3(0.76,0.85,0.12),"#edb720")
	_schrift("POST",Vector3(1.28,3.95,0.538),0.004,"#352d24")


func _bogenfenster(x: float, y: float, b: float, h: float) -> void:
	_polygon(_bogenform(x,b+0.22,y+h*0.5+0.12,b*0.55,y-h*0.5-0.09),0.408,_ton("#f8eedb"))
	_polygon(_bogenform(x,b,y+h*0.5,b*0.5,y-h*0.5),0.437,_ton("#425059"))
	var quer := y+h*0.5-b*0.5
	for i in range(-2,3):
		var dx := i*b/6.0
		_stab(Vector3(x+dx,quer if i else y-h*0.5,0.482),
				Vector3(x+dx,quer+sqrt(b*b*0.25-dx*dx),0.482),0.041,"#f8eedb")
	_kasten(Vector3(x,y-0.26,0.452),Vector3(b-0.10,h-b*0.5-0.11,0.018),"Wohnfenster")
	_leiste(x,y-0.22,b,0.039,0.422,"#f8eedb")
	_leiste(x,quer,b,0.063,0.442,"#f8eedb")
	_leiste(x,y-h*0.5,b+0.33,0.103,0.47,"#d8cbb3")


func _gaube(x: float, fuss: float, z: float, b: float, h: float) -> void:
	var tiefe := h*0.96
	var blech := "#493f3c"
	_kasten(Vector3(x,fuss+h*0.5,z-tiefe*0.5),Vector3(b,h,tiefe),blech)
	_kasten(Vector3(x,fuss+h,z-tiefe*0.5),Vector3(b+0.16,0.11,tiefe+0.22),"#302d2b")
	_kasten(Vector3(x,fuss+h*0.48,z+0.026),Vector3(b*0.71,h*0.79,0.07),"#eee7d8")
	_kasten(Vector3(x,fuss+h*0.48,z+0.069),Vector3(b*0.61,h*0.72,0.048),"Wohnfenster")
	_kasten(Vector3(x,fuss+h*0.48,z+0.105),Vector3(0.053,h*0.74,0.048),"#eee7d8")
	for s: float in [-1.0,1.0]:
		_kasten(Vector3(x,fuss+h*(0.48+0.12*s),z+0.105),Vector3(b*0.64,0.048,0.043),"#eee7d8")


func _quartier(b: float, h: float, start: Vector2, garten: Garten) -> void:
	if is_equal_approx(start.x,-273.99):
		garten.beet(_haus,-6.1,5.94,1.04,0.82,"")
		garten.baum(_haus,5.51,2.35,10.8,"Baum_Linde")
	elif is_equal_approx(start.x,-295.93):
		_gaube(-1.27,h+0.48,-0.29,2.03,1.18)
		garten.beet(_haus,-6.3,-4.55,1.21,1.39,"")
		garten.beet(_haus,-4.46,1.71,1.05,0.48,"#df637f")
		garten.beet(_haus,4.63,6.53,1.06,0.93,"#ffdc97")
	elif start.x < -293.0:
		var alt := start.x > -340.0
		_leiste(0,h-0.28,b,0.069,0.465,"#f1e1c7")
		if h>7.2:
			_leiste(0,3.13,b,0.092,0.46,"#dfcab2")
		# Große Putzfelder am Hang mit schmalen Erdgeschossfenstern gliedern.
		if h > 5.5:
			_fenster(-0.035*b,1.59,1.06,1.36,"#e9dfcc",3)
			if b > 13.0:
				_fenster(-0.406*b,1.58,0.93,1.34,"#e9dfcc",2)
				_fenster(0.41*b,1.58,1.15,1.33,"#e9dfcc",2)
		if is_equal_approx(start.x,-356.03):
			return
		var links := -b*0.5+0.48
		var rechts := b*0.5-0.46
		garten.beet(_haus,links,b*0.23-1.18,1.02,0.76 if alt else 0.53,"#edacb6" if alt else "#fff5d7")
		garten.beet(_haus,b*0.23+1.13,rechts,1.06,1.27 if alt else 0.93,"")
		if is_equal_approx(start.x,-318.19):
			garten.baum(_haus,-6.9,1.49,7.2,"Baum_Ahorn")


func _schaufenster(b: float, hoehe: float, art: String, titel: String, rahmen: String) -> void:
	if art != "Wohnung" or _haus.position.x > -200.0:
		super._schaufenster(b,hoehe,art,titel,rahmen)
		return
	var x := b*0.23
	var h := hoehe-0.2
	_fenster(-x,1.61,1.16,1.35,rahmen,2)
	_laterne(Vector3(x-0.98,2.24,0.50),false)
	if b > 18.0:
		_portal(x,h,1.72,0.49,"#534032",rahmen,true)
		for s: float in [-1.0,1.0]:
			for y: float in [1.22,1.78]:
				_leiste(x+s*0.36,y,0.72,0.047,0.55,"#604b38")
	elif b > 13.0:
		_portal(x,h,1.41,0.51,"#854e37",rahmen,false)
		for s: float in [-1.0,1.0]:
			for y: float in [0.59,1.62]:
				_kasten(Vector3(x+s*0.31,y,0.487),Vector3(0.43,0.74,0.046),"#a56b48")
				_kasten(Vector3(x+s*0.31,y,0.516),Vector3(0.35,0.66,0.02),"#70442f")
	else:
		var ton := "#466252" if b < 11.0 else "#4c596a"
		_portal(x,h,1.29,0.16,ton,rahmen,h>2.2)
		_leiste(x,h+0.03,1.53,0.081,0.59,"#796e5c")
		for y: float in [0.72,1.18,1.64]:
			_leiste(x,y,1.04,0.038,0.539,ton)


func _ladenhaus(b: float, h: float) -> void:
	_wand(b,h,"#e3ddcf",3.08)
	# Tiefe Textilauslage statt des Wohnraum-Motivs hinter den großen Scheiben.
	_modell._quader(_haus,Vector3(0,1.05,0.058),Vector3(b,4.06,0.082),_putz("#e3ddcf"))
	for rand: Vector2 in [Vector2(-b*0.5,-5.46),Vector2(-1.88,-1.57),Vector2(2.01,b*0.5)]:
		_modell._quader(_haus,Vector3((rand.x+rand.y)*0.5,1.05,0.22),
				Vector3(rand.y-rand.x,4.06,0.25),_putz("#e3ddcf"))
	_kasten(Vector3(0,-0.29,0.21),Vector3(b,1.30,0.21),"#948579")
	_rohr(b*0.48,h)
	_leiste(0,h-0.12,b,0.14,0.445,"#e0d7bf")
	for i in 5:
		var x := (i-2)*(b-0.36)/5.0
		_fenster(x,5.34,1.16,1.67,"#f1ecdf",2)
		for seite: float in [-1.0,1.0]:
			var mitte := x+seite*0.916
			_kasten(Vector3(mitte,5.34,0.468),Vector3(0.483,1.73,0.084),"#51372f")
			for j in 14:
				_kasten(Vector3(mitte,4.56+j*0.12,0.519),Vector3(0.424,0.098,0.031),"#6a493d")
			for y: float in [4.76,5.92]:
				_kasten(Vector3(mitte-seite*0.15,y,0.541),Vector3(0.17,0.032,0.03),"#473e37")
	_portal(b*0.23,2.93,1.54,0.22,"#524c46","#dad4c6",true)
	for i in 2:
		var x := -3.67 if i == 0 else 0.22
		_vitrine(x,3.59,3.06,0.0,"#483f39","#dfd8cd","Textil",i,false)
		_kasten(Vector3(x,3.07,0.74),Vector3(3.72,0.155,1.06),"#c9bca4")
