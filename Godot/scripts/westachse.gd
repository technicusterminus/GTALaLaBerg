extends Brueckenmodell
## Westliche Hauptstraßen. Bezugspunkte in Weltkoordinaten, jeweils mit
## Fahrtrichtung und seitlichem Abstand (+ rechts). Keine Laufzeit-Routensuche.
const ORTE := {
	Vector2i(-1,0): [
		[Vector3(-282,5,296.4),Vector2(-0.90,0.43),11.7,"Baum_Ahorn",6.2],
		[Vector3(-307.3,6.5,308.45),Vector2(-0.90,0.43),11.35,"Baum_Birke",7.0],
		[Vector3(-313.5,6.8,311.4),Vector2(-0.90,0.43),11.25,"Baum_Linde",7.8],
		[Vector3(-332,7.5,320.1),Vector2(-0.90,0.43),11.3,"Baum_Ahorn",6.1],
		[Vector3(-348,7.8,327.5),Vector2(-0.90,0.43),-9.6,"Baum_Linde",7.3],
		[Vector3(-374,8.5,341.5),Vector2(-0.84,0.55),9.5,"Baum_Birke",8.2],
		[Vector3(-389,8.9,353.3),Vector2(-0.61,0.79),-9.2,"Baum_Linde",8.3],
		[Vector3(-396,9,361.5),Vector2(-0.61,0.79),-8.9,"Baum_Ahorn",6.8],
		[Vector3(-434,10.6,460),Vector2(-0.4,0.92),-10.1,"Baum_Birke",7.5],
		[Vector3(-446,10.9,487),Vector2(-0.46,0.89),8.8,"Baum_Linde",7.8],
	],
	Vector2i(-1,1): [
		[Vector3(-465,10.8,505),Vector2(-0.57,0.82),3.95,"Katharinenstraße"],
	],
	Vector2i(-2,1): [
		[Vector3(-991.5,24.9,794.4),Vector2(0.79,0.61),0.0,"Baum_Birke",5.2],
		[Vector3(-557,11.7,609),Vector2(-0.75,0.66),9.5,"Baum_Birke",6.4],
		[Vector3(-990,24.9,807.3),Vector2(-0.92,-0.39),8.6,"Danziger Platz"],
	],
	Vector2i(-3,1): [
		[Vector3(-1028.5,25,816.0),Vector2(0.31,-0.95),0.0,"Baum_Linde",8.4],
		[Vector3(-1023.5,25,815.4),Vector2(0.36,-0.93),0.0,"Baum_Birke",6.9],
		[Vector3(-1163,23,527),Vector2(-0.48,-0.88),10.9,"Baum_Birke",7.2],
	],
	Vector2i(-3,0): [
		[Vector3(-1270,22.5,335),Vector2(-0.50,-0.87),5.0,"Breslauer Straße"],
		[Vector3(-1275,22.6,326),Vector2(-0.50,-0.87),10.5,"Baum_Ahorn",6.5],
		[Vector3(-1425,22,57.5),Vector2(-0.48,-0.88),5.0,"↑  Klinikum"],
	],
	Vector2i(-4,-1): [
		[Vector3(-1867,27.7,-76.3),Vector2(1,0),0,"Baum_Ahorn",6.7],
		[Vector3(-1863,27.7,-74.9),Vector2(1,0),0,"Baum_Birke",8.7],
		[Vector3(-1861,27.7,-80),Vector2(1,0),0,"Baum_Birke",7.1],
		[Vector3(-1871,27.7,-64),Vector2(1,0),0,"Baum_Linde",5.4],
		[Vector3(-1840,27.85,-57),Vector2(1,0),0,"Baum_Birke",8.5],
		[Vector3(-1837,27.85,-61),Vector2(1,0),0,"Baum_Birke",6.4],
		[Vector3(-1845,27.85,-55),Vector2(1,0),0,"Baum_Ahorn",6.7],
		[Vector3(-1821,28,-81),Vector2(1,0),0,"Baum_Linde",9.1],
		[Vector3(-1814,28,-83),Vector2(1,0),0,"Baum_Ahorn",6.8],
		[Vector3(-1800,28,-74),Vector2(1,0),0,"Baum_Birke",7.2],
		[Vector3(-1586,25,-85.7),Vector2(-1,-0.07),5.8,"↑  Klinikum"],
		[Vector3(-1674,27,-72),Vector2(-0.97,0.23),5.6,"←  Klinikum"],
		[Vector3(-1632,27,-81.5),Vector2(0.98,-0.2),5.0,"↑  Stadtmitte"],
	],
	Vector2i(-4,0): [
		[Vector3(-1704.8,28.3,94.2),Vector2(0.35,0.94),3.95,"←  Klinikum"],
		[Vector3(-1703.6,28.3,97.4),Vector2(-0.35,-0.94),4.9,"Baum_Birke",6.6],
		[Vector3(-1715,28,66),Vector2(-0.35,-0.94),-8.2,"Baum_Linde",8.9],
	],
	Vector2i(-3,-1): [
		[Vector3(-1384,21.5,-112.9),Vector2(0.99,-0.1),5.65,"Holzhauser Straße"],
		[Vector3(-1371,21.5,-114.4),Vector2(0.99,-0.1),7.9,"Baum_Linde",8.3],
		[Vector3(-1325,21.4,-119.5),Vector2(0.99,-0.1),6.5,"Baum_Ahorn",6.8],
		[Vector3(-1149,22.4,-138.7),Vector2(1,-0.09),5.65,"Baum_Birke",7.5],
		[Vector3(-1131,22.5,-140.4),Vector2(1,-0.09),5.75,"Baum_Birke",6.7],
		[Vector3(-1119,22.1,-141.6),Vector2(1,-0.09),5.3,"Baum_Linde",8.6],
	],
	Vector2i(-2,-1): [
		[Vector3(-783,16.5,-281),Vector2(0.64,-0.77),9.1,"Baum_Ahorn",8.3],
		[Vector3(-689.5,15.6,-352.5),Vector2(0.88,-0.47),3.78,"Hindenburgring"],
		[Vector3(-633,15,-393),Vector2(0.67,-0.74),8.5,"Baum_Linde",9.6],
		[Vector3(-644.15,15.6,-450.12),Vector2(0.86,0.51),19.2,"Baum_Linde",10.8],
		[Vector3(-644.15,15.6,-450.12),Vector2(0.86,0.51),-20.0,"Baum_Ahorn",9.4],
	],
}

func stelle(sektor: Node3D, k: Vector2i) -> void:
	if k == Vector2i(-1,0):
		# Die Bordsteine verlaufen unterschiedlich schräg zum Kiesweg.
		# Jeweils Mittelpunkt, Tangente und Gegenkante aus S_N1_P0.col.
		_anschluss(sektor,Vector3(-305.25,6.471,296.23),Vector3(-2.11,0.063,1),Vector3(-1.65,-0.151,0))
		_anschluss(sektor,Vector3(-323.42,6.852,296.79),Vector3(0.538,0.003,1),Vector3(1.62,-0.216,0))
	preload("res://scripts/stadtviertel.gd").new().baue(sektor,k)
	if DisplayServer.get_name() != "headless":
		preload("res://scripts/wohnzeilen.gd").new().stelle(sektor,k)
		preload("res://scripts/dachlandschaft.gd").new().stelle(sektor,k)
	if k == Vector2i.ZERO and DisplayServer.get_name() != "headless":
		preload("res://scripts/bergstrasse.gd").new().stelle(sektor)
	# Die Werkstatt enthält eine begehbare Annahme mit Tür und Reifendienst.
	# Sie ist auch ohne Grafikausgabe Teil der spielbaren Welt.
	if k == Vector2i(-3,-1):
		preload("res://scripts/euromaster.gd").new().stelle(sektor)
	if not ORTE.has(k) or DisplayServer.get_name()=="headless":
		return
	if k in [Vector2i(-2,1),Vector2i(-3,1)]:
		preload("res://scripts/danziger_haeuser.gd").new().stelle(sektor,k)
	var achse := self
	var baumwelt := sektor.get_tree()
	await baumwelt.physics_frame
	await baumwelt.physics_frame
	if not is_instance_valid(sektor) or not sektor.is_inside_tree() or sektor.is_queued_for_deletion():
		return
	var raum := sektor.get_world_3d().direct_space_state
	var garten := preload("res://scripts/katharinengarten.gd").new()
	if k == Vector2i(-1,0):
		achse._wiesenecke(sektor)
	for eintrag: Array in ORTE[k]:
		var mitte: Vector3 = eintrag[0]
		var d: Vector2 = eintrag[1].normalized()
		var rechts := Vector3(-d.y,0,d.x)
		var ort := mitte + rechts*float(eintrag[2])
		var strahl := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*1.3,ort-Vector3.UP*1.4,1)
		var hit := raum.intersect_ray(strahl)
		if hit.is_empty() or hit.normal.y < 0.9 or Gras.auf_fahrbahn(sektor,hit.position):
			continue
		var rand := Node3D.new()
		rand.name = eintrag[3]
		sektor.add_child(rand,true)
		rand.global_transform = Transform3D(Basis(Vector3(d.x,0,d.y),Vector3.UP,rechts),hit.position)
		if eintrag.size()==4:
			achse._tafel(rand,eintrag[3])
			continue
		garten.baum(rand,0,0,eintrag[4],eintrag[3])
		if eintrag[3]=="Baum_Birke":
			garten.beet(rand,-2.35,-0.42,0,0.44,"#b399ce")
		else:
			garten.beet(rand,0.36,3.25,0.1,0.6,"#f3ddad" if eintrag[3]=="Baum_Linde" else "")
	if not garten.leer():
		garten.stelle(sektor)


func _tafel(pfosten: Node3D, aufdruck: String) -> void:
	var ziel := aufdruck.contains("←") or aufdruck.contains("↑")
	var breite := 2.04 if ziel else 1.86
	var hoehe := 0.45 if ziel else 0.28
	var grund := _material("#ecece3" if ziel else "#185595",0.52)
	var rand := _material("#253037" if ziel else "#dadeda",0.55)
	var stahl := _material("#859193",0.53,0.36)
	# Vorderseite rechtwinklig zur Fahrtrichtung, Edelstahlrücken und Schellen.
	pfosten.rotate_y(-PI*0.5)
	_quader(pfosten,Vector3(0,1.27,0),Vector3(0.072,2.56,0.072),stahl)
	_quader(pfosten,Vector3(0,2.36,0.055),Vector3(breite,hoehe,0.05),rand)
	_quader(pfosten,Vector3(0,2.36,0.084),Vector3(breite-0.032,hoehe-0.032,0.012),grund)
	for y: float in [2.28,2.44]:
		_quader(pfosten,Vector3(0,y,0),Vector3(0.12,0.035,0.11),stahl)
	var text := Label3D.new()
	text.text = aufdruck
	text.font_size = 64
	text.pixel_size = 0.0036 if ziel else 0.00265
	text.outline_size = 0
	text.modulate = Color("#1b2732") if ziel else Color.WHITE
	text.position = Vector3(0,2.36,0.094)
	text.double_sided = false
	pfosten.add_child(text)
	for teil: GeometryInstance3D in pfosten.get_children():
		teil.visibility_range_end = 96.0


## Zwischen dem Gehweg und der ersten Häuserreihe an der Katharinenstraße.
## Der geschwungene Kiesweg in hofpflaster() bleibt zwischen den Pflanzgruppen frei.
func _wiesenecke(sektor: Node3D) -> void:
	# Eigenes Blütennetz, damit die 48-m-Sichtweite vom Garten aus zählt.
	var garten := preload("res://scripts/katharinengarten.gd").new()
	var hof := Node3D.new()
	var x := Vector3(-0.895,0,0.446).normalized()
	hof.name = "Wiesenecke"
	hof.transform = Transform3D(Basis(x,Vector3.UP,x.cross(Vector3.UP)),Vector3(-305.34,6.30,293.2))
	sektor.add_child(hof)
	garten.baum(hof,2.1,3.9,6.8,"Baum_Ahorn")
	garten.baum(hof,12.8,7.2,8.1,"Baum_Linde")
	garten.baum(hof,14.8,1.9,4.5,"Baum_Birke")
	garten.beet(hof,0.5,3.8,4.4,0.85,"")
	garten.beet(hof,1.8,4.25,3.55,0.54,"#f6e2b4")
	garten.beet(hof,6.6,10.4,6.7,0.62,"#ad89ce")
	garten.beet(hof,8.2,14.7,7.55,1.04,"")
	garten.beet(hof,12.1,14.4,6.46,0.48,"#efe2ce")
	garten.beet(hof,13.2,15.8,1.7,0.80,"")
	garten.beet(hof,13.6,15.0,0.98,0.50,"#d99b7d")
	garten.stelle(sektor)


## Die untere Kante läuft unter die Grasnarbe aus. Die sichtbare Oberfläche
## und die Gehfläche verwenden die gleichen Dreiecke.
func _anschluss(sektor: Node3D, oben: Vector3, tangente: Vector3, lauf: Vector3) -> void:
	var quer := tangente*0.78*signf(lauf.x)
	var a := oben-quer-lauf*0.045
	var b := oben+quer-lauf*0.045
	var c := oben+quer+lauf
	var d := oben-quer+lauf
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in [a,d,b,b,d,c]:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(p.x,p.z)*0.44)
		st.add_vertex(p)
	var mesh := st.commit()
	var koerper := StaticBody3D.new()
	koerper.name = "KieswegAnschluss"
	sektor.add_child(koerper,true)
	var form := CollisionShape3D.new()
	form.shape = mesh.create_trimesh_shape()
	koerper.add_child(form)
	if DisplayServer.get_name() != "headless":
		var material := _material("#ecddbe")
		material.albedo_texture = preload("res://daten/texturen/T_Gehweg_D.png")
		var sicht := _modell(koerper,mesh,material)
		sicht.visibility_range_end = 90
		sicht.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
