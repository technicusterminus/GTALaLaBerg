extends Node3D
## Kassenbetrieb, Bahnschwimmen und Ruhen auf den acht geländegängigen Badetüchern.
const HAUT := [Color("#dba888"),Color("#b67f61"),Color("#e5b49a"),Color("#925e47"),Color("#d49c71")]
const STOFF := [Color("#366d85"),Color("#ac4f48"),Color("#327c74"),Color("#d69839"),Color("#7e6599")]
const HAAR := [Color("#45352d"),Color("#80664b"),Color("#443e3b"),Color("#a58462")]
const BADMUETZE := [Color("#cf803b"),Color("#e6e8dc"),Color("#38709e"),Color("#a64e58")]
const KASSENTAKT := 15.0
var kundschaft: Array[Figur]=[]
var schalter: Figur
const Badegast := preload("res://scripts/badegast.gd")
var schwimmer: Array[Badegast]=[]
var ruhende: Array[Node3D]=[]
var _plaetze := PackedVector3Array()
var _rundweg := Curve3D.new()
var _sport: Dictionary
var _kassenort := Vector3.ZERO
var _kasse_angefragt := false
var _zeit := 0.0
var _rest := 0.0
var _koerper := SphereMesh.new()
var _stoff := StandardMaterial3D.new()
var _netz: MultiMesh
var _index := 0

func _punkt(p: Array) -> Vector3:
	return Vector3(p[0],p[1],p[2])

func oeffne(d: Dictionary) -> void:
	name="Badbetrieb"
	_kassenort = _punkt(d.kasse)
	_sport=d.becken.Sport
	for p: Array in d.kassenplaetze:
		_plaetze.append(_punkt(p))
	for p: Array in d.kassenumlauf:
		_rundweg.add_point(_punkt(p))
	_koerper.radius=0.5
	_koerper.height=1.0
	_koerper.radial_segments=12
	_koerper.rings=6
	_stoff.vertex_color_use_as_albedo=true
	var stapel := MultiMeshInstance3D.new()
	stapel.visibility_range_end=145
	_netz=MultiMesh.new()
	_netz.transform_format=MultiMesh.TRANSFORM_3D
	_netz.use_colors=true
	_netz.mesh=_koerper
	_netz.instance_count=360
	stapel.multimesh=_netz
	stapel.material_override=_stoff
	add_child(stapel)
	for i in 5:
		var kopf := Badegast.new()
		kopf.name="Bahn%d"%(i+1)
		kopf.variante=i
		add_child(kopf)
		schwimmer.append(kopf)
	for i: int in [0,1,3,4,5,7]:
		var tuch: Array=d.wiese[i]
		var mitte := _punkt(tuch[tuch.size()/2][1])
		var rechts := _punkt(tuch[tuch.size()/2][2])-_punkt(tuch[tuch.size()/2][0])
		var lang := _punkt(tuch.back()[1])-_punkt(tuch.front()[1])
		var platz := Node3D.new()
		platz.name="Liegewiese%d"%i
		platz.transform=Transform3D(Basis(rechts.normalized(),lang.cross(rechts).normalized(),lang.normalized()).orthonormalized(),mitte+Vector3.UP*0.018)
		add_child(platz)
		ruhende.append(platz)
	_aktualisiere()

## Die fünf unterschiedlichen Kassenfiguren sind große Modelle. Spielbare
## Wege und Becken können bereits erscheinen, während ihre Szenen einlesen.
func _besetze_kasse() -> void:
	for modell: int in [1,0,9,6,15]:
		while not Figur.mensch_bereit(modell):
			await get_tree().process_frame
			if not is_inside_tree():
				return
		if modell == 1:
			schalter = _person(modell,"Kassiererin")
			if schalter:
				schalter.position = Transform3D(Basis(Vector3.UP,2.395),_kassenort)*Vector3(-0.83,0.98,0.69)
				schalter.rotation.y = 2.395+PI
		else:
			var gast := _person(modell,"Kassengast%d"%kundschaft.size())
			if gast:
				kundschaft.append(gast)
		_anstellen()
		await get_tree().process_frame
		if not is_inside_tree():
			return


func _person(modell: int,titel: String) -> Figur:
	var person := Figur.mensch(modell)
	if person:
		person.name=titel
		person.process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED
		add_child(person)
		person.passe_an()
	return person

func _process(delta: float) -> void:
	_zeit+=delta
	for gast in schwimmer:
		if gast.ist_ausgeschaltet():
			gast.seit += delta
	_rest+=delta
	if _rest<0.041:
		return
	_rest=0.0
	var kamera := get_viewport().get_camera_3d()
	var entfernung := 0.0 if kamera == null else kamera.global_position.distance_squared_to(_kassenort)
	var in_sicht := entfernung < (250.0 if visible else 225.0)**2
	if visible != in_sicht:
		visible = in_sicht
		for person in kundschaft:
			person.process_mode = Node.PROCESS_MODE_INHERIT if in_sicht else Node.PROCESS_MODE_DISABLED
		if schalter:
			schalter.process_mode = Node.PROCESS_MODE_INHERIT if in_sicht else Node.PROCESS_MODE_DISABLED
	if not in_sicht:
		return
	if not _kasse_angefragt:
		_kasse_angefragt = true
		_besetze_kasse()
	if entfernung > 200.0**2:
		return
	_aktualisiere()

func _aktualisiere() -> void:
	_anstellen()
	_index=0
	for i in schwimmer.size():
		_schwimmen(i)
	for i in ruhende.size():
		_ausruhen(i)
	_netz.visible_instance_count=_index

func _anstellen() -> void:
	var runde := floori(_zeit/KASSENTAKT)
	var t := fmod(_zeit,KASSENTAKT)
	for i in kundschaft.size():
		var platz := posmod(i-runde,_plaetze.size())
		var gast := kundschaft[i]
		var blick := Vector3(-sin(2.395),0,-cos(2.395))
		var gehend := false
		var ort := _plaetze[platz]
		if platz==0:
			var s := clampf((t-5.0)/10.0,0.0,1.0)*_rundweg.get_baked_length()
			ort=_rundweg.sample_baked(s)
			gehend=t>5.0
			if gehend:
				blick=_rundweg.sample_baked(minf(s+0.09,_rundweg.get_baked_length()))-_rundweg.sample_baked(maxf(s-0.09,0.0))
		else:
			var f := clampf((t-7.0-platz*0.32)/1.6,0.0,1.0)
			ort=ort.lerp(_plaetze[platz-1],f)
			gehend=f>0.0 and f<1.0
		gast.position=ort
		if blick.length_squared()>0.0001:
			gast.rotation.y=atan2(-blick.x,-blick.z)
		gast.spiele("Walk" if gehend else ("Reden" if platz==0 and t<4.0 else "Idle"))
	if schalter:
		schalter.spiele("Reden" if t<3.2 else "Idle")

func _oval(lage: Transform3D,p: Vector3,masse: Vector3,ton: Color) -> void:
	_netz.set_instance_transform(_index,lage*Transform3D(Basis.from_scale(masse),p))
	_netz.set_instance_color(_index,ton.srgb_to_linear())
	_index+=1

func _glied(lage: Transform3D,a: Vector3,b: Vector3,dicke: float,farbe: Color) -> void:
	var richtung := b-a
	var basis := Basis(Quaternion(Vector3.UP,richtung.normalized())).scaled_local(Vector3(dicke,richtung.length()+dicke*0.44,dicke))
	_netz.set_instance_transform(_index,lage*Transform3D(basis,(a+b)*0.5))
	_netz.set_instance_color(_index,farbe.srgb_to_linear())
	_index+=1

func _schwimmen(i: int) -> void:
	var ecken: Array=_sport.ecken
	var a := Vector3(ecken[0][0],_sport.pegel-0.085,ecken[0][1])
	var b := Vector3(ecken[1][0],a.y,ecken[1][1])
	var quer := Vector3(ecken[3][0],a.y,ecken[3][1])-a
	var hin := a.direction_to(b)
	var laenge := a.distance_to(b)-2.6
	var s := fmod(_zeit*(0.84+0.085*i)+[39.0,13.5,32.0,8.0,24.0][i],2.0*laenge)
	var weg := s if s<laenge else 2.0*laenge-s
	var blick := hin if s<laenge else -hin
	var phase := _zeit*(2.7+i*0.16)+i*1.85
	var ort: Vector3=a+quer*(([0,2,3,5,7][i]+0.5)/8.0)+hin*(1.3+weg)
	var lage := Transform3D(Basis.looking_at(blick,Vector3.UP),ort)
	var gast := schwimmer[i]
	if gast.ist_ausgeschaltet():
		var kamera := get_viewport().get_camera_3d()
		if gast.seit >= 18.0 and Passant.ausser_sicht(kamera,gast.global_position) and Passant.ausser_sicht(kamera,to_global(ort)):
			var neu := Badegast.new()
			neu.variante = (gast.variante+2)%HAUT.size()
			gast.queue_free()
			add_child(neu)
			schwimmer[i] = neu
			gast = neu
		else:
			# Der letzte Schwimmzug läuft aus. Die Wasseroberfläche bewegt
			# die Figur noch leicht, die Bahn bleibt an dieser Stelle frei.
			lage = gast.transform
			lage.origin.y -= 0.06*smoothstep(0.0,1.3,gast.seit) + 0.012*sin(_zeit*1.6)
	var tot := gast.ist_ausgeschaltet()
	if not tot:
		gast.transform=lage
		if gast.is_inside_tree(): gast.force_update_transform()
	var haut: Color=HAUT[gast.variante]
	var bad: Color=STOFF[gast.variante]
	_oval(lage,Vector3(0,-0.035,0.01),Vector3(0.39,0.23,0.67),bad if gast.variante%2==0 else haut)
	_oval(lage,Vector3(0,-0.09,0.35),Vector3(0.32,0.22,0.30),bad)
	var kopf := Vector3(0,0.066+0.035*sin(phase),-0.39)
	if tot:
		kopf.y = 0.045
	else:
		gast.kopf.position = kopf
		if gast.kopf.is_inside_tree(): gast.kopf.force_update_transform()
	_oval(lage,kopf,Vector3(0.205,0.24,0.23),haut)
	_oval(lage,kopf+Vector3(0,0.065,0.016),Vector3(0.211,0.16,0.235),BADMUETZE[gast.variante%4])
	_oval(lage,kopf+Vector3(0,0.012,-0.093),Vector3(0.18,0.048,0.051),Color("#324551"))
	for seite: int in [-1,1]:
		var p := phase+(PI if seite>0 and i%2==0 else 0.0)
		var schulter := Vector3(seite*0.16,0.005,-0.18)
		var ellen := Vector3(seite*(0.24+0.085*cos(p)),0.04+0.16*sin(p),-0.24+0.29*cos(p))
		var hand := Vector3(seite*(0.27+0.14*cos(p)),0.015+0.09*sin(p),-0.31+0.48*cos(p))
		if tot:
			var ruhe := smoothstep(0.0,0.8,gast.seit)
			ellen = ellen.lerp(Vector3(seite*0.30,-0.03,0.06),ruhe)
			hand = hand.lerp(Vector3(seite*0.35,-0.06,0.33),ruhe)
		_glied(lage,schulter,ellen,0.104,haut)
		_glied(lage,ellen,hand,0.079,haut)
		_oval(lage,hand,Vector3(0.071,0.06,0.137),haut)
		_glied(lage,Vector3(seite*0.09,-0.10,0.36),Vector3(seite*0.115,-0.055,0.84),0.125,haut)
		_glied(lage,Vector3(seite*0.115,-0.055,0.84),Vector3(seite*0.12,-0.035 if tot else -0.035+0.085*sin(phase+seite*1.57),1.24),0.086,haut)
		if tot: continue
		for j in 2:
			_oval(lage,Vector3(seite*(0.16+j*0.1),0.012,0.64+j*0.35+0.068*sin(p)),Vector3(0.06,0.018,0.13+j*0.05),Color("#b6d9d3"))

func _ausruhen(i: int) -> void:
	var lage := ruhende[i].transform
	var haut: Color=HAUT[(i+1)%HAUT.size()]
	var farbe: Color=STOFF[(i+2)%STOFF.size()]
	var sitzt := i%3==0
	var rhythmus := sin(_zeit*0.94+i)
	var huefte := Vector3(0,0.13,0.08)
	var hals := Vector3(0,0.62 if sitzt else 0.18,-0.21 if sitzt else -0.43)
	_glied(lage,huefte,hals,0.32,farbe if i%2==0 else haut)
	_oval(lage,huefte,Vector3(0.34,0.21,0.27),farbe)
	var kopf := hals+Vector3(0,0.14 if sitzt else 0.032,-0.085 if sitzt else -0.15)
	_oval(lage,kopf,Vector3(0.204,0.244,0.222),haut)
	_oval(lage,kopf+Vector3(0,0.067 if sitzt else -0.025,-0.043),Vector3(0.215,0.152,0.20),HAAR[i%4])
	var blick := Vector3(0,0.01,0.101) if sitzt else Vector3(0,0.108,0.022)
	_oval(lage,kopf+blick,Vector3(0.058,0.055,0.060),haut)
	for seite: int in [-1,1]:
		_oval(lage,kopf+blick+Vector3(seite*0.054,0.031,0),Vector3(0.066,0.030,0.035),Color("#3c4141"))
	# Neben zwei Badetüchern liegen gerollte Handtücher und Strandtaschen.
	if i%3==0:
		_oval(lage,Vector3(0.53,0.14,0.13),Vector3(0.35,0.31,0.22),Color("#b48e61"))
		_oval(lage,Vector3(0.53,0.31,0.13),Vector3(0.19,0.040,0.077),Color("#776347"))
		_oval(lage,Vector3(0.51,0.08,-0.13),Vector3(0.34,0.14,0.15),Color("#7c9aaa"))
	for seite: int in [-1,1]:
		var schulter := hals+Vector3(seite*0.15,-0.068,0.024)
		var ellen := Vector3(seite*0.238,0.28 if sitzt else 0.095,-0.12)
		var hand := Vector3(seite*0.11,0.35+0.013*rhythmus if sitzt else 0.12,0.15 if sitzt else 0.10)
		_glied(lage,schulter,ellen,0.10,haut)
		_glied(lage,ellen,hand,0.084,haut)
		var knie := Vector3(seite*0.106,0.32 if sitzt else 0.11,0.48)
		var fuss := Vector3(seite*0.13,0.085,0.82)
		_glied(lage,huefte+Vector3.RIGHT*seite*0.076,knie,0.151,haut)
		_glied(lage,knie,fuss,0.105,haut)
		_oval(lage,fuss,Vector3(0.093,0.097,0.16),haut)
	if sitzt:
		_oval(lage,Vector3(0,0.36+0.013*rhythmus,0.17),Vector3(0.24,0.036,0.18),Color("#ddca98"))
