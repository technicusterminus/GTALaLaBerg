extends "res://scripts/wohnzeilen.gd"
## Fronten längs der Stadtstrecke. Die Türmitten bleiben frei, die
## Ausladungen sind lokal zur Straßenfront und folgen auch schrägen Häusern.
const PLAN := preload("res://strecke/stadtstrecke.json")
const GARTEN := preload("res://scripts/katharinengarten.gd")
const EISEN := "#303a3b"
var blueten: Array[Transform3D] = []
var bluetenfarben: Array[Color] = []
const MESSING := "#c79a54"

func baue(sektor: Node3D, k: Vector2i) -> void:
	if k==Vector2i.ZERO:
		_torplatz(sektor)
	if DisplayServer.get_name()=="headless" or k.x < -3 or k.x>0 or k.y< -1 or k.y>1:
		return
	var garten := GARTEN.new()
	var start := Vector3.INF
	var rng := RandomNumberGenerator.new()
	for f: Array in PLAN.data.fronten:
		if Vector2i(floori(f[0]/500.0),floori(f[2]/500.0)) != k:
			continue
		var id := int(f[7])
		if id == 104344561 or f[6]=="cafe":
			continue
		var ort := Vector3(f[0],f[1],f[2])
		if ort.distance_to(start)>78:
			if not teile.is_empty():
				_gruppe(sektor)
			if not garten.leer():
				garten.stelle(sektor)
				garten = GARTEN.new()
			start = ort
		var n := Vector3(f[3],0,f[4]).normalized()
		front = Transform3D(Basis(Vector3.UP.cross(n),Vector3.UP,n),ort)
		rng.seed = id
		var w := float(f[5])-0.44
		var seite := 1 if id%2==0 else -1
		var lack: String = LACKE[id%4]
		if ort.x < -970:
			# Luftige Wohnzeilen mit Loggien, wechselnden Stoffbahnen und Gehölzen.
			if w>9 and id!=2412231 and absf(ort.x+1410)>1.1:
				var x := w*0.24*seite
				_balkon(x,3.24,rng.randf_range(3.0,4.1),id%4,rng)
				if w>16:
					_balkon(-x,3.24,3.52,id%4,rng)
			if w>6:
				_vorgarten(sektor,garten,w,seite,rng)
			if id==2412231:
				# Doppelhaus an der Breslauer, beide Hälften teilen einen langen Garten.
				for x in [-4.6,3.4,11.4,18.9]:
					_balkon(x,3.19,4.25,0 if x<7 else 2,rng)
				front = front.translated_local(Vector3(16.6,0,0))
				_vorgarten(sektor,garten,15.4,-seite,rng)
		elif ort.x < -155:
			# Vorstadt: niedrige Rankspaliere an den Eingängen, Steinbänder am Laden.
			if f[6] in ["windfang","haustuer","portal"] and w>5:
				_vorgarten(sektor,garten,w,seite,rng)
				var x := seite*minf(w*0.35,2.7)
				for j in 4:
					_brett(Vector3(x+j*0.29-0.44,1.56,0.17),Vector3(0.046,2.83,0.05),"#876243")
				for j in 6:
					_brett(Vector3(x,0.51+j*0.44,0.20),Vector3(1.14,0.041,0.045),"#a78760")
					for blatt in 3:
						_brett(Vector3(x+sin(j+blatt*0.7)*0.38,0.46+j*0.41+blatt*0.15,0.26),Vector3(0.28,0.23,0.17),"#53703a" if blatt else "#819049",rng.randf())
			else:
				_gesims(w,3.49,KALK)
				_laterne(seite*(w*0.5-0.33),2.84)
		else:
			# Enge Gassen am Berg. Hängende Laternen über Kopfhöhe,
			# unterschiedliche Putzprofile und farbig gefasste Konsolen.
			_gesims(w,3.51,["#f2dfbb","#c8baa3","#eee5d7"][id%3])
			_laterne(seite*(w*0.5-0.38),3.0)
			if f[6]!="ausleger" and w>5:
				var x := -seite*(w*0.5-0.4)
				_brett(Vector3(x,2.66,0.38),Vector3(0.066,0.08,0.86),EISEN)
				_brett(Vector3(x,2.24,0.69),Vector3(0.07,0.83,0.49),lack)
				for h in [1.84,2.58]:
					_brett(Vector3(x,h,0.69),Vector3(0.09,0.045,0.5),MESSING)
				_brett(Vector3(x,2.21,0.69),Vector3(0.09,0.23,0.23),KALK,PI/4)
	if not teile.is_empty():
		_gruppe(sektor)
	if not garten.leer():
		garten.stelle(sektor)


func _vorgarten(sektor: Node3D, garten: GARTEN, w: float, seite: int, rng: RandomNumberGenerator) -> void:
	var haus := Node3D.new()
	haus.transform = front
	sektor.add_child(haus)
	var blume: String = ["#f8d791","#ca8474","#ac8dc4","#fff3db"][rng.randi_range(0,3)]
	var ende := minf(w*0.47,7.8)
	var x := seite*(ende-0.76)
	garten.beet(haus,minf(x,seite*1.51),maxf(x,seite*1.51),1.23,rng.randf_range(0.5,1.04),blume)
	if w>8:
		garten.beet(haus,-ende,-1.9,2.55,rng.randf_range(0.53,1.21),"" if seite>0 else blume)
		garten.baum(haus,-x,3.65,rng.randf_range(4.1,7.2),["Baum_Birke","Baum_Linde","Baum_Ahorn"][rng.randi_range(0,2)])
	if w>12:
		garten.beet(haus,2.6,ende,3.77,0.83,"")
		garten.beet(haus,3.1,5.1,4.56,0.49,blume)


func _gesims(w: float, h: float, stein: String) -> void:
	_brett(Vector3(0,h,0.04),Vector3(w,0.16,0.18),stein)
	_brett(Vector3(0,h+0.12,0.09),Vector3(w+0.12,0.08,0.23),KALK)


func _laterne(x: float, y: float) -> void:
	_brett(Vector3(x,y,0.09),Vector3(0.14,0.56,0.16),EISEN)
	_brett(Vector3(x,y+0.21,0.49),Vector3(0.06,0.06,0.92),EISEN)
	_brett(Vector3(x,y,0.36),Vector3(0.045,0.045,0.65),EISEN,-0.68)
	_brett(Vector3(x,y-0.12,0.78),Vector3(0.29,0.44,0.29),"#ffdfa4")
	for h in [-0.37,0.12]:
		_brett(Vector3(x,y+h,0.78),Vector3(0.41,0.065,0.41),EISEN)
	for dx in [-0.15,0.15]:
		for dz in [-0.15,0.15]:
			_brett(Vector3(x+dx,y-0.12,0.78+dz),Vector3(0.03,0.48,0.03),EISEN)


## Zwei Sitznischen auf der Nordseite, Pflanzkübel gegenüber. Höhen von
## der Platzoberfläche, Durchfahrt und Sicht auf den Torbogen bleiben frei.
func _torplatz(sektor: Node3D) -> void:
	var strauch: Mesh = Moebel.modell("Strauch") if DisplayServer.get_name()!="headless" else null
	for ort: Vector3 in [Vector3(334,55.17,111),Vector3(347,55.34,108),Vector3(358,55.39,120)]:
		front = Transform3D(Basis(Vector3.UP,0.095 if ort.z<115 else PI+0.095),ort)
		if ort.z<115:
			for i in 5:
				_brett(Vector3(0,0.44,0.11*i-0.22),Vector3(1.96,0.065,0.09),"#9a6743")
			for i in 3:
				_brett(Vector3(0,0.62+0.13*i,-0.26-i*0.018),Vector3(1.96,0.107,0.058),"#92613c", -0.13)
			for x in [-0.74,0.74]:
				_brett(Vector3(x,0.19,0),Vector3(0.08,0.48,0.43),EISEN)
				_brett(Vector3(x,0.62,-0.33),Vector3(0.06,0.62,0.06),EISEN,-0.13)
			_form(sektor,Vector3.ZERO,Vector3(1.96,0.61,0.56))
		for x in [-1.66,1.66]:
			_brett(Vector3(x,0.28,0),Vector3(0.89,0.72,0.89),"#887964")
			_brett(Vector3(x,0.63,0),Vector3(0.97,0.1,0.97),"#b2a58d")
			_brett(Vector3(x,0.68,0),Vector3(0.82,0.04,0.82),"#584332")
			_form(sektor,Vector3(x,0,0),Vector3(0.95,0.68,0.95))
			if strauch!=null:
				var gruen := MeshInstance3D.new()
				gruen.mesh = strauch
				var box := strauch.get_aabb()
				var skala := Vector3(1.31,1.25 if x<0 else 0.87,1.31)/box.size
				var fuss := box.get_center()
				fuss.y = box.position.y
				gruen.transform = front * Transform3D(Basis.from_scale(skala),Vector3(x,0.65,0)-fuss*skala)
				gruen.visibility_range_end = 131
				sektor.add_child(gruen)
	if DisplayServer.get_name()!="headless":
		_gruppe(sektor)


func _form(sektor: Node3D, ort: Vector3, masse: Vector3) -> void:
	var koerper := StaticBody3D.new()
	koerper.transform = front.translated_local(ort+Vector3.UP*masse.y*0.5)
	var form := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = masse
	form.shape = box
	koerper.add_child(form)
	sektor.add_child(koerper)


## Außen am Geländer. Blätter, Blüten und Halterungen der ganzen Brücke
## werden gemeinsam gezeichnet, der Gehweg bleibt frei.
func blumenkasten(ort: Vector3, seite: float, feld: int) -> void:
	front = Transform3D(Basis.IDENTITY,ort)
	_brett(Vector3.ZERO,Vector3(1.49,0.24,0.32),"#704e3c")
	for x in [-0.56,0.56]:
		_brett(Vector3(x,0.08,0),Vector3(0.045,0.42,0.36),EISEN)
		_brett(Vector3(x,0.26,-seite*0.12),Vector3(0.045,0.05,0.29),EISEN)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(ort)
	for j in 11:
		var p := Vector3((j-5)*0.136,rng.randf_range(0.14,0.29),rng.randf_range(-0.084,0.084))
		_polster(p,Vector3(0.29,0.27,0.41),"#577136" if j%2 else "#3c592b",rng.randf())
		var ton := "#ffe4bf" if j%4==0 else ("#be3951" if feld%3 else "#a55787")
		for i in 3:
			var versatz := Vector3(rng.randf_range(-0.07,0.07),0.085+0.036*i,seite*(0.15-0.15*i))
			_polster(p+versatz,Vector3(0.113,0.086,0.118),ton,rng.randf())
		if j%3==1:
			_polster(p+Vector3(0,-0.125,seite*0.166),Vector3(0.17,0.32,0.15),"#64813f",seite*-0.28)


func _polster(p: Vector3, masse: Vector3, ton: String, winkel: float) -> void:
	blueten.append(front * Transform3D(Basis(Vector3.RIGHT,winkel)*Basis.from_scale(masse),p))
	bluetenfarben.append(Color(ton).srgb_to_linear())


func _gruppe(sektor: Node3D) -> void:
	super._gruppe(sektor)
	if blueten.is_empty():
		return
	var kugel := SphereMesh.new()
	kugel.height = 1.0
	kugel.radius = 0.5
	kugel.radial_segments = 7
	kugel.rings = 3
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = kugel
	mm.instance_count = blueten.size()
	for i in blueten.size():
		mm.set_instance_transform(i,blueten[i])
		mm.set_instance_color(i,bluetenfarben[i])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	var blattwerk := MultiMeshInstance3D.new()
	blattwerk.multimesh = mm
	blattwerk.material_override = mat
	blattwerk.visibility_range_end = 158
	blattwerk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sektor.add_child(blattwerk)
	blueten.clear()
	bluetenfarben.clear()
