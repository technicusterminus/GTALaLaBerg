extends "res://scripts/flugfeld.gd"
## Segelflugbetrieb am Geratshof: Halle, Clubheim, Anhänger, Startwagen, Winde und ein
## Doppelsitzer, der im Windenstart steigt, kreist und wieder landet.
## Alle Orte in Bahnkoordinaten (x längs nach Osten, z nach Süden). Der Platz und die
## Betriebsart sind echt, Gebäude und Fluggeräte sind frei gestaltet.
const Bau := preload("res://scripts/gleisbau.gd")
const LACK := Color("#f7f6f1")
const GELB := Color("#e8b321")
const GLASTON := Color("#24323b")
const START_X := 120.0
const BAHN_Z := -27.0
const WINDE_X := 905.0
enum {WARTEN,ZIEHEN,FLIEGEN,ROLLEN,ZURUECK}
var feld
var phase := WARTEN
var uhr := 0.0
var flieger: Node3D
var starts := 0
var hoehe := 0.0
var _seil: MeshInstance3D
var _bahn := Curve3D.new()
var _weg := 0.0
var _tempo := 0.0
var _querlage := 0.0
var _boden := PackedFloat32Array()
var _achsen: Basis
var _flotte: Mesh
var _lampe: StandardMaterial3D
var _helfer: Array[Figur] = []


func baue(neu) -> void:
	feld=neu
	_achsen=Basis(Vector3.UP,feld.GIER)
	_bau.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bau.set_smooth_group(-1)
	for i in 121:_boden.append(feld.piste(i*8.0,BAHN_Z).y)
	_halle(130,50)
	_clubheim(176,47)
	_anhaenger()
	_startwagen(START_X-14,-41)
	_winde()
	_landezeichen()
	_wegweiser()
	_bau.generate_normals()
	_bau.index()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=0.68
	_zeige(_bau,mat,"Segelflugplatz",true)
	_flotte=_segler()
	# Zwei Einsitzer in der Halle, einer mit abgelegter Fläche am Feldrand.
	for lage: Vector3 in [Vector3(124,53,0.10),Vector3(137,49,-0.06),Vector3(152,21,0.2)]:
		var steht := _fluggeraet(0.88)
		steht.transform=Transform3D(_achsen*Basis(Vector3.UP,PI/2+lage.z)*Basis(Vector3.RIGHT,0.075),feld.piste(lage.x,lage.y)+Vector3.UP*(0.20 if lage.y>40 else 0.05))
	flieger=_fluggeraet(1.0)
	flieger.name="Doppelsitzer"
	_seil=MeshInstance3D.new()
	var linie := BoxMesh.new()
	linie.size=Vector3(0.035,0.035,1)
	_seil.mesh=linie
	_seil.material_override=Bau._material("#3a3d3e")
	_seil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seil.visible=false
	add_child(_seil)
	_menschen()
	_am_start()


func _lage(x: float,z: float,dreh := 0.0) -> Transform3D:
	return Transform3D(_achsen*Basis(Vector3.UP,dreh),feld.piste(x,z))


func _fest(t: Transform3D,ort: Vector3,masse: Vector3) -> void:
	var body := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var kasten := BoxShape3D.new()
	kasten.size=masse
	form.shape=kasten
	body.add_child(form)
	add_child(body)
	body.transform=t.translated_local(ort)


## Stahlhalle 26 x 16 m, Tor nach Norden zur Piste, linkes Torblatt offen.
func _halle(x: float,z: float) -> void:
	var t := _lage(x,z)
	var blech := Color("#b9c0bd")
	var gruen := Color("#4c6250")
	_kasten(t,Vector3(0,-0.35,0),Vector3(26.6,1.0,16.6),Color("#9b9a92"))
	_fest(t,Vector3(0,-0.35,0),Vector3(26.6,1.0,16.6))
	_kasten(t,Vector3(0,-0.40,-12.5),Vector3(26.0,0.98,8.6),Color("#a39d8e"))
	_fest(t,Vector3(0,-0.40,-12.5),Vector3(26.0,0.98,8.6))
	for wand: Array in [[Vector3(0,2.4,8),Vector3(26,4.8,0.12)],[Vector3(-13,2.4,0),Vector3(0.12,4.8,16)],[Vector3(13,2.4,0),Vector3(0.12,4.8,16)]]:
		_kasten(t,wand[0],wand[1],blech)
		_fest(t,wand[0],wand[1])
	# Trapezblech: senkrechte Sicken auf den drei Wänden.
	for i in 52:_kasten(t,Vector3(-12.75+i*0.5,2.4,8.08),Vector3(0.16,4.8,0.05),Color("#a8b0ad"))
	for s: float in [-1,1]:
		for i in 32:_kasten(t,Vector3(s*13.08,2.4,-7.75+i*0.5),Vector3(0.05,4.8,0.16),Color("#a8b0ad"))
		var hang := t.translated_local(Vector3(0,5.72,s*4.1)).rotated_local(Vector3.RIGHT,s*0.21)
		_kasten(hang,Vector3.ZERO,Vector3(27.2,0.12,8.75),gruen)
		for i in 28:_kasten(hang,Vector3(-13.5+i,0.09,0),Vector3(0.09,0.07,8.75),Color("#43584a"))
		_feld(t*Vector3(s*13,4.8,-8),t*Vector3(s*13,4.8,8),t*Vector3(s*13,6.5,0),t*Vector3(s*13,6.5,0),blech)
	# Stützen, Binder, Torblätter mit Fensterband.
	for i in 5:
		var px := -12.4+i*6.2
		for s: float in [-1,1]:_kasten(t,Vector3(px,2.4,s*7.7),Vector3(0.2,4.8,0.2),ALU)
		_kasten(t,Vector3(px,4.75,0),Vector3(0.14,0.22,15.6),ALU)
	_kasten(t,Vector3(0,4.55,-8.0),Vector3(26,0.5,0.35),gruen)
	for i in 4:
		var px: float = [-9.7,-8.9,9.7,8.9][i]
		var blatt := Vector3(px,2.15,-8.12-0.16*(i%2))
		_kasten(t,blatt,Vector3(6.3,4.3,0.09),Color("#c9cdc6"))
		_kasten(t,blatt+Vector3(0,1.1,-0.02),Vector3(5.6,0.75,0.1),GLASTON)
		for k in 5:_kasten(t,blatt+Vector3(-2.8+k*1.4,1.1,-0.05),Vector3(0.08,0.75,0.1),Color("#c9cdc6"))
		if i%2==0:_fest(t,blatt,Vector3(7.2,4.3,0.3))
	_schrift(t.rotated_local(Vector3.UP,PI),Vector3(0,4.56,8.19),"SEGELFLUGGELÄNDE  GERATSHOF",0.0052,WEISS)
	# Werkbank, Spinde und Fässer an der Rückwand.
	_kasten(t,Vector3(-8,0.62,7.3),Vector3(5,0.9,0.8),HOLZ)
	for i in 6:_kasten(t,Vector3(4+i*0.62,1.12,7.6),Vector3(0.58,1.9,0.5),Color("#6d7f8c") if i%2 else Color("#7b8d99"))
	_fest(t,Vector3(-8,0.62,7.3),Vector3(5,0.9,0.8))


## Flaches Holzhaus mit Terrasse, Bänken, Grill und Fahnenmast.
func _clubheim(x: float,z: float) -> void:
	var t := _lage(x,z)
	var wand := Color("#8a5f3d")
	_kasten(t,Vector3(0,-0.3,-1.6),Vector3(14.5,0.9,11.0),Color("#a49c8c"))
	_fest(t,Vector3(0,-0.3,-1.6),Vector3(14.5,0.9,11.0))
	_kasten(t,Vector3(0,1.55,0.6),Vector3(12.9,2.8,5.9),wand.darkened(0.25))
	for j in 14:_kasten(t,Vector3(0,0.28+j*0.2,0.6),Vector3(13.0-0.02*(j%2),0.185,6.0-0.02*(j%2)),wand if j%2 else wand.lightened(0.05))
	_fest(t,Vector3(0,1.55,0.6),Vector3(13,2.8,6))
	for s: float in [-1,1]:
		var hang := t.translated_local(Vector3(0,3.42,0.1+s*2.25)).rotated_local(Vector3.RIGHT,s*0.27)
		_kasten(hang,Vector3.ZERO,Vector3(14.4,0.14,4.8),Color("#8c4433"))
		for k in 9:_kasten(hang,Vector3(0,0.08,-2.2+k*0.55),Vector3(14.4,0.04,0.07),Color("#793a2c"))
		_feld(t*Vector3(s*6.5,2.95,-2.5),t*Vector3(s*6.5,2.95,3.6),t*Vector3(s*6.5,3.95,0.1),t*Vector3(s*6.5,3.95,0.1),wand)
	for px: float in [-4.6,-1.6,4.4]:
		_kasten(t,Vector3(px,1.65,-2.42),Vector3(1.75,1.25,0.08),WEISS)
		_kasten(t,Vector3(px,1.65,-2.45),Vector3(1.55,1.05,0.08),GLASTON)
		_kasten(t,Vector3(px,1.65,-2.47),Vector3(0.06,1.05,0.08),WEISS)
	_kasten(t,Vector3(1.4,1.2,-2.43),Vector3(1.05,2.1,0.08),Color("#35566e"))
	_schrift(t.rotated_local(Vector3.UP,PI),Vector3(-1.4,2.55,2.47),"FLIEGERSTÜBERL",0.0035,WEISS)
	for px: float in [-4.5,-1.6]:
		_kasten(t,Vector3(px,0.88,-4.8),Vector3(2.0,0.06,0.72),HOLZ)
		for s: float in [-0.62,0.62]:
			_kasten(t,Vector3(px,0.60,-4.8+s),Vector3(2.0,0.05,0.27),HOLZ)
			for e: float in [-0.8,0.8]:_kasten(t,Vector3(px+e,0.36,-4.8+s),Vector3(0.06,0.45,0.24),SCHIEFER)
		for e: float in [-0.8,0.8]:_kasten(t,Vector3(px+e,0.5,-4.8),Vector3(0.06,0.72,0.55),SCHIEFER)
		_fest(t,Vector3(px,0.5,-4.8),Vector3(2,0.8,1.4))
	_kasten(t,Vector3(5.4,0.62,-4.6),Vector3(0.9,0.12,0.6),SCHIEFER)
	for e: float in [-0.35,0.35]:_kasten(t,Vector3(5.4+e,0.33,-4.6),Vector3(0.05,0.5,0.5),SCHIEFER)
	_kasten(t,Vector3(8.6,3.6,-5),Vector3(0.09,7.2,0.09),WEISS)
	for i in 2:_kasten(t,Vector3(9.35,6.7-i*0.45,-5),Vector3(1.4,0.45,0.02),WEISS if i==0 else Color("#2b6fb3"))


## Geschlossene Transportanhänger, in denen die Segler über Winter stehen.
func _anhaenger() -> void:
	for i in 5:
		var t := _lage(66+i*3.6,56,PI/2+0.05*sin(i*2.0))
		var farbe := LACK if i!=2 else Color("#dfe5e6")
		for k in 8:
			var f := k/7.0
			_kasten(t,Vector3(-3.9+k*1.12,1.12,0),Vector3(1.13,0.62+0.50*sqrt(sin(PI*(0.18+0.72*f))),1.2),farbe)
			_kasten(t,Vector3(-3.9+k*1.12,1.12,0),Vector3(1.13,0.45+0.42*sqrt(sin(PI*(0.18+0.72*f))),1.55),farbe)
		_kasten(t,Vector3(0,0.98,0),Vector3(8.6,0.10,1.57),[ROT,BLAU,GELB,BLAU,ROT][i])
		_kasten(t,Vector3(-5.1,0.55,0),Vector3(1.6,0.09,0.10),ALU)
		_kasten(t,Vector3(-5.6,0.28,0),Vector3(0.12,0.5,0.12),ALU)
		for s: float in [-1,1]:_kasten(t,Vector3(0.5,0.32,s*0.72),Vector3(0.62,0.62,0.18),Color("#202326"))
		_fest(t,Vector3(0,1,0),Vector3(9,1.7,1.6))


## Startwagen mit Rundumblick, Funkantenne und gelber Leuchte.
func _startwagen(x: float,z: float) -> void:
	var t := _lage(x,z)
	_kasten(t,Vector3(0,0.95,0),Vector3(3.8,1.0,2.0),WEISS)
	_kasten(t,Vector3(0,0.95,0),Vector3(3.83,0.35,2.03),ROT)
	_kasten(t,Vector3(0,1.95,0),Vector3(3.6,1.0,1.85),GLASTON)
	for px: float in [-1.8,-0.6,0.6,1.8]:
		for s: float in [-0.93,0.93]:_kasten(t,Vector3(px,1.95,s),Vector3(0.09,1.0,0.09),WEISS)
	_kasten(t,Vector3(0,2.5,0),Vector3(4.1,0.12,2.3),WEISS)
	_kasten(t,Vector3(-1.4,3.7,0.6),Vector3(0.03,2.4,0.03),ALU)
	for s: float in [-1,1]:_kasten(t,Vector3(0.2,0.33,s*0.95),Vector3(0.64,0.64,0.18),Color("#202326"))
	_kasten(t,Vector3(-2.7,0.5,0),Vector3(1.7,0.1,0.12),ALU)
	_schrift(t,Vector3(0,0.95,1.03),"START  08",0.0036,WEISS)
	_schrift(t.rotated_local(Vector3.UP,PI),Vector3(0,0.95,1.03),"START  08",0.0036,WEISS)
	_fest(t,Vector3(0,1.3,0),Vector3(3.9,2.5,2.1))
	_lampe=Bau._material("#ffb52e")
	_lampe.emission=Color("#ffa51e")
	_lampe.emission_energy_multiplier=3.0
	var licht := MeshInstance3D.new()
	var form := CylinderMesh.new()
	form.top_radius=0.11
	form.bottom_radius=0.13
	form.height=0.22
	licht.mesh=form
	licht.material_override=_lampe
	licht.transform=t.translated_local(Vector3(1.2,2.68,0))
	add_child(licht)
	# Klapptisch mit Flugbuch, Stühle.
	_kasten(t,Vector3(3.6,0.72,1.8),Vector3(1.3,0.05,0.7),HOLZ)
	for e: float in [-0.55,0.55]:_kasten(t,Vector3(3.6+e,0.36,1.8),Vector3(0.05,0.72,0.55),ALU)
	_kasten(t,Vector3(3.5,0.77,1.8),Vector3(0.32,0.04,0.23),BLAU)


## Doppeltrommelwinde auf Lkw-Fahrgestell am östlichen Bahnende.
func _winde() -> void:
	var t := _lage(WINDE_X+4,BAHN_Z)
	_kasten(t,Vector3(0,0.85,0),Vector3(6.4,0.3,2.1),SCHIEFER)
	_kasten(t,Vector3(2.0,1.85,0),Vector3(1.9,1.8,2.2),GELB)
	_kasten(t,Vector3(2.0,2.25,0),Vector3(1.96,0.75,1.9),GLASTON)
	_kasten(t,Vector3(2.0,2.82,0),Vector3(2.1,0.1,2.3),WEISS)
	_kasten(t,Vector3(0.1,1.45,0),Vector3(1.6,1.0,1.9),GELB)
	for s: float in [-0.5,0.5]:
		for k in 8:
			_kasten(t.translated_local(Vector3(-1.6,1.55,s)).rotated_local(Vector3.BACK,k*PI/8),Vector3.ZERO,Vector3(1.05,0.21,0.62),Color("#83878a"))
			_kasten(t.translated_local(Vector3(-1.6,1.55,s*1.72)).rotated_local(Vector3.BACK,k*PI/8),Vector3.ZERO,Vector3(1.4,0.28,0.05),ROT)
	for px: float in [-2.2,2.2]:
		for s: float in [-1,1]:_kasten(t,Vector3(px,0.45,s*0.95),Vector3(0.9,0.9,0.28),Color("#202326"))
	for e: float in [-1.02,1.02]:_kasten(t,Vector3(2.0,1.6,e*1.09),Vector3(1.9,0.18,0.03),ROT)
	_kasten(t,Vector3(-3.1,1.2,0),Vector3(0.12,1.0,1.7),ALU)
	_fest(t,Vector3(0,1.4,0),Vector3(6.6,2.7,2.3))


## Weißes Lande-T und Reiter der Windenstrecke.
func _landezeichen() -> void:
	var t := _lage(172,-17.5)
	_kasten(t,Vector3(0,0.05,0),Vector3(6,0.05,1),WEISS)
	_kasten(t,Vector3(3.0,0.05,0),Vector3(1,0.06,5),WEISS)
	for i in 9:
		for s: float in [-9.0,9.0]:
			if BAHN_Z+s>-19 and BAHN_Z+s<-16:pass
			_kasten(_lage(110+i*95,BAHN_Z+s),Vector3(0,0.16,0),Vector3(0.9,0.34,0.34),WEISS if i%3 else ROT)


func _tafel(t: Transform3D,zeilen: PackedStringArray,farbe: Color,schrift: Color) -> void:
	for s: float in [-0.75,0.75]:_kasten(t,Vector3(s,0.95,0),Vector3(0.08,2.1,0.08),ALU)
	_kasten(t,Vector3(0,1.55,0),Vector3(1.9,0.95,0.05),farbe)
	for i in zeilen.size():
		for seite: float in [0,PI]:
			_schrift(t.rotated_local(Vector3.UP,seite),Vector3(0,1.8-i*0.25,0.032),zeilen[i],0.0021 if i==0 else 0.0014,schrift)


func _wegweiser() -> void:
	_tafel(_lage(905,-47,0.4),["ACHTUNG FLUGBETRIEB","Auf Seilfallschirme achten","Betreten der Bahn verboten"],GELB,Color("#1c1f20"))
	_tafel(_lage(16,-26,1.1),["ACHTUNG FLUGBETRIEB","Windenstart: Seil hat Vorrang","Zum Fliegerstüberl hinter der Halle"],GELB,Color("#1c1f20"))
	var ort := Vector3(-1901,0,6322)
	ort.y=feld.grund(ort)
	_tafel(Transform3D(Basis(Vector3.UP,0.9),ort),["FLUGPLATZ GERATSHOF","Fußweg durch den Wald","5 min zur Bahn, 15 min zum Stüberl"],BLAU,WEISS)


## Kunststoffsegler: ovaler Rumpf, schmale Trapezflügel, T-Leitwerk. Bug nach -Z.
func _segler() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# z, Mitte y, halbe Breite, halbe Höhe
	var spant: Array[Vector4] = [Vector4(-3.05,0.72,0.02,0.02),Vector4(-2.85,0.74,0.16,0.17),Vector4(-2.35,0.80,0.28,0.31),
		Vector4(-1.5,0.88,0.35,0.44),Vector4(-0.5,0.93,0.35,0.47),Vector4(0.4,0.96,0.29,0.38),Vector4(1.3,0.99,0.18,0.22),
		Vector4(2.8,1.02,0.115,0.13),Vector4(4.6,1.05,0.08,0.09),Vector4(5.2,1.06,0.03,0.05)]
	var n := 14
	for i in range(1,spant.size()):
		for j in n:
			for e: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
				var s := spant[i-1+e.x]
				var w := TAU*((j+e.y)%n)/n
				var haube := s.x>-2.6 and s.x<0.3 and sin(TAU*(j+0.5)/n)>0.35 and i in [3,4]
				st.set_color((GLASTON if haube else LACK).srgb_to_linear())
				st.set_smooth_group(1 if haube else 0)
				st.add_vertex(Vector3(cos(w)*s.z,s.y+sin(w)*s.w,s.x))
	st.set_smooth_group(-1)
	# Flügel als dünner Keil je Abschnitt: Spannweite 17 m, leichte V-Stellung.
	var profil := func(x: float,tiefe: float,y: float,vorne: float,dicke: float) -> PackedVector3Array:
		return PackedVector3Array([Vector3(x,y,vorne),Vector3(x,y+dicke,vorne+tiefe*0.3),Vector3(x,y+0.01,vorne+tiefe),Vector3(x,y-dicke*0.35,vorne+tiefe*0.35)])
	for s: float in [-1,1]:
		var stufen: Array = [[0.25,1.15,1.20,-0.75,0.13],[4.6,1.00,1.32,-0.70,0.10],[7.6,0.68,1.44,-0.52,0.06],[8.5,0.36,1.52,-0.32,0.03]]
		for i in range(1,stufen.size()):
			var a: Array=stufen[i-1]
			var b: Array=stufen[i]
			_haut(st,profil.call(s*a[0],a[1],a[2],a[3],a[4]),profil.call(s*b[0],b[1],b[2],b[3],b[4]),ROT if i==3 else LACK)
		_haut(st,profil.call(0.0,0.55,2.36,4.55,0.045),profil.call(s*1.6,0.36,2.36,4.65,0.025),LACK)
	# Seitenleitwerk mit farbigem Ruder.
	var seite := func(y: float,tiefe: float,vorne: float,dicke: float) -> PackedVector3Array:
		return PackedVector3Array([Vector3(0,y,vorne),Vector3(dicke,y,vorne+tiefe*0.3),Vector3(0,y,vorne+tiefe),Vector3(-dicke,y,vorne+tiefe*0.3)])
	_haut(st,seite.call(1.02,1.15,4.05,0.05),seite.call(2.36,0.78,4.40,0.035),LACK)
	_haut(st,seite.call(1.25,0.36,5.0,0.045),seite.call(2.2,0.28,4.95,0.036),ROT)
	st.generate_normals()
	st.index()
	return st.commit()


func _haut(st: SurfaceTool,a: PackedVector3Array,b: PackedVector3Array,farbe: Color) -> void:
	st.set_color(farbe.srgb_to_linear())
	for i in 4:
		var j := (i+1)%4
		for p: Vector3 in [a[i],b[i],b[j],a[i],b[j],a[j]]:st.add_vertex(p)
	for p: Vector3 in [b[0],b[1],b[2],b[0],b[2],b[3]]:st.add_vertex(p)


func _fluggeraet(groesse: float) -> Node3D:
	var knoten := Node3D.new()
	add_child(knoten)
	var m := MeshInstance3D.new()
	m.mesh=_flotte
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=0.22
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.metallic_specular=0.6
	m.material_override=mat
	m.scale=Vector3.ONE*groesse
	m.position.y=-0.10
	m.visibility_range_end=2200
	knoten.add_child(m)
	var rad := MeshInstance3D.new()
	var form := CylinderMesh.new()
	form.top_radius=0.2
	form.bottom_radius=0.2
	form.height=0.12
	rad.mesh=form
	rad.rotation.z=PI/2
	rad.position=Vector3(0,0.20,-0.35)
	rad.material_override=Bau._material("#202326")
	rad.visibility_range_end=150
	knoten.add_child(rad)
	return knoten


func _menschen() -> void:
	# Startleiter, Flächenhalter, Wartende und zwei Gäste am Stüberl.
	for lage: Array in [[START_X-9,-37,0.0],[START_X-2,-18.0,2.9],[START_X-12,-36,1.9],[START_X-19,-37,0.8],[173.5,40.2,0.4],[171,40.4,-1.0]]:
		var f := Figur.mensch(_helfer.size()*2+7)
		add_child(f)
		f.passe_an()
		f.spiele("Idle")
		f.position=feld.piste(lage[0],lage[1])+Vector3.UP*(0.15 if lage[1]>30 else 0.0)
		f.rotation.y=feld.GIER+float(lage[2])
		_helfer.append(f)


# --- Flug ----------------------------------------------------------------------

func _grund(x: float) -> float:
	var i := clampf(x/8.0,0,119.99)
	return lerpf(_boden[int(i)],_boden[int(i)+1],i-floorf(i))


func _punkt(x: float,y: float,z: float) -> Vector3:
	var s: Vector2 = feld.START
	var p := Vector3(s.x,0,s.y)+_achsen.x*x+_achsen.z*z
	p.y=_grund(x)+y
	return p


func _am_start() -> void:
	phase=WARTEN
	uhr=0.0
	hoehe=0.0
	_seil.visible=false
	# Bug nach Osten, eine Fläche liegt bis zum Start am Boden.
	flieger.transform=Transform3D(_achsen*Basis(Vector3.UP,-PI/2)*Basis(Vector3.BACK,0.09),_punkt(START_X,0.02,BAHN_Z))


## Windenstart: Anrollen, steiler Steigflug, Ausklinken fast über der Winde.
static func schlepp(t: float) -> Vector2:
	var f := clampf(t/42.0,0,1)
	var x := lerpf(0,610,f*f*(1.6-0.6*f))
	var h := 345.0*smoothstep(0.07,1.0,f)
	return Vector2(x,h)


func _platzrunde() -> void:
	# Kreisen im Aufwind, dann Gegenanflug im Norden, Queranflug, Endteil auf 08.
	_bahn=Curve3D.new()
	var p := PackedVector3Array([Vector3(START_X+610,345,BAHN_Z),Vector3(START_X+700,348,BAHN_Z-10)])
	for i in 24:
		var w := i*TAU/8.0
		p.append(Vector3(870+sin(w)*105,350+i*2.4-maxf(0,i-14)*9,-150+cos(w)*105))
	p.append_array([Vector3(800,275,-275),Vector3(600,235,-300),Vector3(350,190,-300),Vector3(100,150,-300),Vector3(-130,118,-285),
		Vector3(-255,96,-215),Vector3(-285,74,-120),Vector3(-215,52,-45),Vector3(-120,34,BAHN_Z),Vector3(0,14,BAHN_Z),
		Vector3(95,2.6,BAHN_Z),Vector3(160,0.35,BAHN_Z),Vector3(215,0.02,BAHN_Z)])
	var orte := PackedVector3Array()
	for q in p:orte.append(_punkt(q.x,q.y,q.z))
	for i in orte.size():
		var vor := orte[maxi(0,i-1)]
		var nach := orte[mini(orte.size()-1,i+1)]
		var tangente := (nach-vor)/6.0
		_bahn.add_point(orte[i],-tangente,tangente)


func _physics_process(dt: float) -> void:
	if feld==null:return
	uhr+=dt
	_lampe.emission_enabled=phase==ZIEHEN and fposmod(uhr,0.9)<0.45
	match phase:
		WARTEN:
			if uhr>25:
				phase=ZIEHEN
				uhr=0.0
				starts+=1
		ZIEHEN:
			var a := schlepp(uhr)
			var b := schlepp(uhr+0.1)
			var ort := _punkt(START_X+a.x,a.y+0.02,BAHN_Z)
			var nach := _punkt(START_X+b.x,b.y+0.02,BAHN_Z)
			hoehe=a.y
			var blick := _achsen.x if ort.distance_squared_to(nach)<0.0025 else ort.direction_to(nach)
			flieger.transform=Transform3D(Basis.looking_at(blick,Vector3.UP),ort)
			_seil.visible=true
			var haken := ort+Vector3.UP*0.35
			var trommel := _punkt(WINDE_X,1.6,BAHN_Z)
			_seil.transform=Transform3D(Basis.looking_at(haken.direction_to(trommel),Vector3.UP).scaled_local(Vector3(1,1,haken.distance_to(trommel))),(haken+trommel)*0.5)
			if uhr>=42:
				_platzrunde()
				_seil.visible=false
				_weg=0.0
				_tempo=22.0
				_querlage=0.0
				phase=FLIEGEN
		FLIEGEN:
			var rest := _bahn.get_baked_length()-_weg
			var soll := 25.0 if rest>330 else maxf(2.0,sqrt(2.0*2.1*maxf(rest,1.0))) if rest<110 else 23.0
			_tempo=move_toward(_tempo,soll,dt*4.5)
			_weg+=_tempo*dt
			var ort := _bahn.sample_baked(_weg,true)
			var vor := ort.direction_to(_bahn.sample_baked(_weg+6,true)) if rest>7 else _achsen.x
			var weit := _bahn.sample_baked(minf(_weg+6,_bahn.get_baked_length())).direction_to(_bahn.sample_baked(_weg+22,true)) if rest>30 else vor
			# Schräglage aus der Kurvenkrümmung: tan(phi) = v² / (r g).
			var dreh := Vector2(vor.x,vor.z).angle_to(Vector2(weit.x,weit.z))/14.0
			hoehe=ort.y-_grund((ort-Vector3(feld.START.x,0,feld.START.y)).dot(_achsen.x))
			_querlage=lerpf(_querlage,clampf(atan(_tempo*_tempo*dreh/9.81),-0.85,0.85)*smoothstep(3,30,hoehe),minf(1,dt*1.6))
			flieger.transform=Transform3D(Basis.looking_at(vor,Vector3.UP)*Basis(Vector3.BACK,-_querlage),ort)
			if rest<0.6:
				phase=ROLLEN
				uhr=0.0
		ROLLEN:
			flieger.transform=Transform3D(_achsen*Basis(Vector3.UP,-PI/2)*Basis(Vector3.BACK,0.09*smoothstep(0,1.5,uhr)),_punkt(215,0.02,BAHN_Z))
			if uhr>8:
				phase=ZURUECK
				uhr=0.0
		ZURUECK:
			# Zurückschieben im Schritttempo, waagrecht gehalten.
			var x := maxf(START_X,215-uhr*1.6)
			flieger.transform=Transform3D(_achsen*Basis(Vector3.UP,-PI/2),_punkt(x,0.02,BAHN_Z))
			if x<=START_X:_am_start()
