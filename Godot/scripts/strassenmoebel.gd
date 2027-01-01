class_name Strassenmoebel
extends Node
## Leben an der Strasse: Laternen, Strassenbaeume und Straeucher entlang des Strassennetzes.
## Die Plaetze werden einmal aus den Strassenabschnitten der Polizei berechnet und je Sektor
## gestellt, sobald er steht. Ein Bodenstrahl prueft jeden Platz: nur wo ungefaehr auf
## Strassenhoehe fester Boden ist (nicht in Haeusern, auf Daechern oder im Fluss), wird
## etwas gestellt. Alles haengt am Sektorknoten und verschwindet mit ihm.

const LAMPE_ABSTAND := 32.0
const BAUM_ABSTAND := 12.0
const BUSCH_ABSTAND := 4.5
const BANK_ABSTAND := 55.0
const BODENPRUEFUNG_US := 850

var stadt: Stadt
var polizei: Polizei
var gestellt := {"lampen": 0, "baeume": 0, "buesche": 0, "baenke": 0, "zaeune": 0, "obst": 0,
		"huetten": 0}

const Sichtfeld := preload("res://scripts/sichtfeld.gd")
var _saum := preload("res://scripts/strassensaum.gd").new()

# Platzbedarf ab dem Stamm bzw. der Mitte des Möbels bis zur Außenkante.
const HALBBREITE := {"saum":0.4,"lampen":0.4,"baeume":4.2,"buesche":1.4,"obst":3.0,
		"zaeune":3.12,"baenke":1.15,"huetten":3.0}

var _plaetze := {}   # Vector2i -> {"lampen": Array, "baeume": Array, "buesche": Array}
var _lampe: ArrayMesh
var _bank: ArrayMesh
var _zaun: ArrayMesh
var _huette: ArrayMesh
var _mat_metall: StandardMaterial3D
const ALTSTADT_MITTE := Vector2(110.0, -40.0)   ## wie moebel.gd und shader/stadt.gdshader
const ALTSTADT_R := 330.0
var _mat_licht: StandardMaterial3D


var auftraege_aktiv := 0


func _ready() -> void:
	if stadt == null or polizei == null:
		return
	_berechne()
	_saum.breslauer(stadt,_plaetze,_leer)
	stadt.sektor_bereit.connect(_sektor_bereit)


static func _hash(a: float, b: float) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0)


func _berechne() -> void:
	var knoten := polizei.netz_knoten()
	var kanten := polizei.netz_kanten()
	for i in range(0, kanten.size() - 1, 2):
		var a := knoten[kanten[i]]
		var b := knoten[kanten[i + 1]]
		var flach := Vector3(b.x - a.x, 0.0, b.z - a.z)
		var laenge := flach.length()
		if laenge < 10.0:
			continue
		var r := flach / laenge
		var rechts := Vector3(-r.z, 0.0, r.x)
		var samen := _hash(a.x, a.z)
		var zaehler := 0
		var s := 3.0 + samen * 4.0
		while s < laenge - 3.0:
			var p := a.lerp(b, s / laenge)
			var seite := 1.0 if (zaehler + int(samen * 10.0)) % 2 == 0 else -1.0
			_merke(p, rechts, seite, 4.4, "lampen", r)
			zaehler += 1
			s += LAMPE_ABSTAND
		s = 5.0 + samen * 9.0
		zaehler = 0
		while s < laenge - 4.0:
			var p := a.lerp(b, s / laenge)
			var seite := 1.0 if zaehler % 2 == 0 else -1.0
			_merke(p, rechts, seite, 5.6 + 1.2 * _hash(p.x, p.z), "baeume", r)
			zaehler += 1
			s += BAUM_ABSTAND
		s = 2.0
		while s < laenge - 2.0:
			var p := a.lerp(b, s / laenge)
			var wuerfel := _hash(p.x * 1.7, p.z * 2.3)
			if wuerfel < 0.6:
				var seite := 1.0 if wuerfel < 0.3 else -1.0
				_merke(p, rechts, seite, 6.3 + 1.4 * wuerfel, "buesche", r)
			s += BUSCH_ABSTAND
		# Gaerten (nicht in der Altstadt): Lattenzaun hinter dem Gehweg, Obstbaeume und
		# Gartenhaeuschen auf dem Grundstueck dahinter.
		if not _in_altstadt(a):
			s = 3.0
			while s < laenge - 3.0:
				var p := a.lerp(b, s / laenge)
				for seite in [1.0, -1.0]:
					if _hash(p.x * 0.7 + seite, p.z * 1.3) < 0.92:
						_merke(p, rechts, seite, 8.2, "zaeune", r)
				s += 6.0
			s = 7.0 + samen * 6.0
			while s < laenge - 5.0:
				var p := a.lerp(b, s / laenge)
				var w := _hash(p.x * 2.1, p.z * 0.9)
				if w < 0.55:
					_merke(p, rechts, 1.0 if w < 0.27 else -1.0, 13.0 + 8.0 * w, "obst", r)
				s += 11.0
			s = 30.0 + samen * 30.0
			while s < laenge - 8.0:
				var p := a.lerp(b, s / laenge)
				if _hash(p.x * 3.3, p.z * 2.7) < 0.45:
					_merke(p, rechts, 1.0 if _hash(p.z, p.x) < 0.5 else -1.0, 19.0, "huetten", r)
				s += 45.0
		s = 20.0 + samen * 25.0
		zaehler = 0
		while s < laenge - 6.0:
			var p := a.lerp(b, s / laenge)
			_merke(p, rechts, 1.0 if zaehler % 2 == 0 else -1.0, 4.6, "baenke", r)
			zaehler += 1
			s += BANK_ABSTAND


func _merke(p: Vector3, rechts: Vector3, seite: float, abstand: float, art: String,
		richtung: Vector3) -> void:
	var ort := p + rechts * seite * abstand
	# Keine zufälligen Vorgärten, Obstbäume oder Zäune in der Klinikvorfahrt.
	if (art != "lampen" and Klinikum.auf_vorplatz(ort)) or Klinikum.in_ausfahrt(ort):
		return
	# Der schmale Gehweg und die beiden handgebauten Vorgärten der Nr. 21 und 23.
	if art in ["baeume", "obst", "buesche", "zaeune"]:
		var a := Vector2(-404.96, 399.45)
		var b := Vector2(-409.19, 407.81)
		var weg := (Vector2(ort.x, ort.z) - a).rotated(-(b - a).angle())
		if weg.x > -0.35 and weg.x < a.distance_to(b) and weg.y > 0 and weg.y < 4.2:
			return
	if preload("res://scripts/gleisbau.gd").auf_gleis(ort,HALBBREITE[art]):
		return
	var profil: Dictionary = stadt.eintrag_fuer(p).get("karolinenbruecke",{})
	if not profil.is_empty():
		var west := Vector2(profil.west[0],profil.west[1])
		var achse := Vector2(cos(profil.winkel),-sin(profil.winkel))
		var d := Vector2(p.x,p.z)-west
		if d.dot(achse)>0.0 and d.dot(achse)<float(profil.laenge) and absf(d.cross(achse))<float(profil.halb):
			return
	# Die Altstadt hat keine Strassenbaeume, Buesche, Gartenzaeune und Huetten: dort stehen die
	# Haeuser Wand an Wand, das Gruen setzt moebel.gd nach den Daten (Linde, Fichte).
	if art in ["baeume", "buesche", "zaeune", "obst", "huetten"] 			and Vector2(ort.x, ort.z).distance_to(ALTSTADT_MITTE) < ALTSTADT_R:
		return
	var k := stadt.sektor_an(ort)
	if not _plaetze.has(k):
		_plaetze[k] = _leer()
	# Zur Strasse hin zeigt die Laterne: Gegenrichtung der Seite.
	_plaetze[k][art].append({"ort": ort, "y": p.y, "zur_strasse": -rechts * seite,
			"richtung": richtung})


func _sektor_bereit(id: String) -> void:
	var wurzel := stadt.get_node_or_null(NodePath(id))
	if wurzel == null:
		return
	var fronten := wurzel.get_node_or_null("Strassenfronten")
	if fronten != null:
		Sichtfeld.teile_kinder(fronten)
	var k: Vector2i = wurzel.get_meta("index")
	if not _plaetze.has(k):
		return
	stadt.vormerken(wurzel,500.0,_stelle.bind(wurzel,_plaetze[k]))


func _stelle(wurzel: Node3D, plaetze: Dictionary) -> void:
	auftraege_aktiv += 1
	await _stelle_ausfuehren(wurzel, plaetze)
	auftraege_aktiv -= 1


func _stelle_ausfuehren(wurzel: Node3D, plaetze: Dictionary) -> void:
	# Der Sektor hat gerade erst seine Kollision bekommen; die Strahlen brauchen sie.
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(wurzel):
		return
	var raum := stadt.get_world_3d().direct_space_state
	var gueltig := _leer()
	var fronten := wurzel.get_node_or_null("Strassenfronten")
	var zugaenge: Array = fronten.get_meta("hauszugaenge",[]).duplicate() if fronten!=null else []
	var vorstadt: Array = wurzel.get_meta("vorstadtwege",[])
	var beete: Array = wurzel.get_meta("vorstadtbeete",[])
	zugaenge.append_array(vorstadt)
	var beginn := Time.get_ticks_usec()
	for art: String in plaetze:
		for p: Dictionary in plaetze[art]:
			if Time.get_ticks_usec() - beginn >= BODENPRUEFUNG_US:
				await get_tree().process_frame
				await get_tree().physics_frame
				if not is_instance_valid(wurzel) or not wurzel.is_inside_tree() or wurzel.is_queued_for_deletion():
					return
				raum = wurzel.get_world_3d().direct_space_state
				beginn = Time.get_ticks_usec()
			var ort: Vector3 = p["ort"]
			if art == "saum":
				var q := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*40,ort-Vector3.UP*5,1)
				var hit := raum.intersect_ray(q)
				if not hit.is_empty() and hit.normal.y>0.94 and hit.position.y<30:
					p["boden"] = hit.position.y
					gueltig.saum.append(p)
				continue
			var vorplatz: Rect2 = wurzel.get_meta("kapellenvorplatz", Rect2())
			if art == "zaeune" and vorplatz.has_point(Vector2(ort.x, ort.z)):
				continue
			if art=="zaeune" and _versperrt_hausweg(ort,p["richtung"],zugaenge):
				continue
			if not vorstadt.is_empty() and art in ["buesche","baeume","baenke","obst","huetten"] and _im_zugang(ort,vorstadt):
				continue
			if art == "buesche" and not beete.is_empty() and _im_zugang(ort,beete,2.5):
				continue
			var abfrage := PhysicsRayQueryParameters3D.create(
					Vector3(ort.x, p["y"] + 20.0, ort.z), Vector3(ort.x, p["y"] - 6.0, ort.z))
			abfrage.collision_mask = 1
			var treffer := raum.intersect_ray(abfrage)
			# Ungefaehr Strassenhoehe und kein steiler Hang: sonst Haus, Dach oder Hang.
			if treffer.is_empty() or absf(treffer["position"].y - float(p["y"])) > 0.7 \
					or treffer["normal"].y < 0.85:
				continue
			if Gras.auf_fahrbahn(wurzel, treffer["position"]):
				continue
			p["boden"] = treffer["position"].y
			if art in ["zaeune", "huetten"] and not _haus_dahinter(raum, p):
				continue
			if art == "zaeune" and not preload("res://scripts/zaunabstand.gd").frei(
					stadt,wurzel,treffer["position"],p["richtung"]):
				continue
			gueltig[art].append(p)
		if art == "saum" and not gueltig.saum.is_empty():
			await _saum.stelle(wurzel,gueltig,["saum"],BODENPRUEFUNG_US)
			if not is_instance_valid(wurzel) or not wurzel.is_inside_tree() or wurzel.is_queued_for_deletion():
				return
			await get_tree().physics_frame
			if not is_instance_valid(wurzel) or not wurzel.is_inside_tree() or wurzel.is_queued_for_deletion():
				return
			raum = wurzel.get_world_3d().direct_space_state
			beginn = Time.get_ticks_usec()
	# Die Bodenprüfungen sind fertig. Große Gruppen einzeln einhängen,
	# damit sich Bänke, Zäune und Straßenbäume nicht im letzten Bild stauen.
	for arbeit: Callable in [
			_baeume.bind(wurzel,gueltig.baeume,false), _baeume.bind(wurzel,gueltig.buesche,true),
			_baenke.bind(wurzel,gueltig.baenke), _zaeune.bind(wurzel,gueltig.zaeune),
			_vorgaerten.bind(wurzel,gueltig.zaeune), _obst.bind(wurzel,gueltig.obst),
			_huetten.bind(wurzel,gueltig.huetten)]:
		if Time.get_ticks_usec()-beginn >= BODENPRUEFUNG_US:
			await get_tree().process_frame
			beginn = Time.get_ticks_usec()
		if not is_instance_valid(wurzel) or not wurzel.is_inside_tree() or wurzel.is_queued_for_deletion():
			return
		arbeit.call()
	await _saum.stelle(wurzel,gueltig,["baeume","buesche"],BODENPRUEFUNG_US)


## Parkbaenke (Holzlatten, Gusseisenfuesse) mit Muelleimer daneben, zur Strasse gedreht.
func _baenke(wurzel: Node3D, liste: Array) -> void:
	if liste.is_empty():
		return
	if _bank == null:
		_bank = ArrayMesh.new()
		var holz := StandardMaterial3D.new()
		holz.albedo_color = Color(0.42, 0.26, 0.13)
		holz.roughness = 0.8
		var eisen := StandardMaterial3D.new()
		eisen.albedo_color = Color(0.08, 0.09, 0.08)
		eisen.roughness = 0.5
		_teil_in(_bank, [[Vector3(1.8, 0.05, 0.14), Vector3(0, 0.45, -0.16)],
				[Vector3(1.8, 0.05, 0.14), Vector3(0, 0.45, 0.0)],
				[Vector3(1.8, 0.05, 0.14), Vector3(0, 0.45, 0.16)],
				[Vector3(1.8, 0.14, 0.04), Vector3(0, 0.72, 0.26)],
				[Vector3(1.8, 0.14, 0.04), Vector3(0, 0.9, 0.28)]], holz)
		_teil_in(_bank, [[Vector3(0.06, 0.45, 0.5), Vector3(-0.8, 0.22, 0.05)],
				[Vector3(0.06, 0.45, 0.5), Vector3(0.8, 0.22, 0.05)],
				[Vector3(0.06, 0.55, 0.06), Vector3(-0.8, 0.72, 0.28)],
				[Vector3(0.06, 0.55, 0.06), Vector3(0.8, 0.72, 0.28)]], eisen)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _bank
	mm.instance_count = liste.size()
	for i in liste.size():
		var p: Dictionary = liste[i]
		var zur: Vector3 = (p["zur_strasse"] as Vector3).normalized()
		var basis := Basis.looking_at(zur, Vector3.UP)
		var o: Vector3 = p["ort"]
		mm.set_instance_transform(i, Transform3D(basis, Vector3(o.x, p["boden"], o.z)))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.visibility_range_end = 160.0
	Sichtfeld.haenge(wurzel,inst)
	var koerbe := MultiMesh.new()
	koerbe.transform_format = MultiMesh.TRANSFORM_3D
	koerbe.use_custom_data = true
	koerbe.mesh = preload("res://scripts/strassendetail.gd").netz("Papierkorb")
	koerbe.instance_count = liste.size()
	for i in liste.size():
		koerbe.set_instance_transform(i,mm.get_instance_transform(i)*Transform3D(Basis(),Vector3(1.4,0,0.1)))
		koerbe.set_instance_custom_data(i,Color(0,0,0,_hash(i*3.1,liste.size())))
	var korb := MultiMeshInstance3D.new()
	korb.name = "Papierkoerbe"
	korb.multimesh = koerbe
	korb.visibility_range_end = 120.0
	Sichtfeld.haenge(wurzel,korb)
	gestellt["baenke"] += liste.size()


static func _teil_in(netz: ArrayMesh, kaesten: Array, stoff: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: Array in kaesten:
		var b := BoxMesh.new()
		b.size = k[0]
		st.append_from(b, 0, Transform3D(Basis(), k[1]))
	st.generate_normals()
	st.commit(netz)
	netz.surface_set_material(netz.get_surface_count() - 1, stoff)


## Steht hinter dem Platz (weg von der Strasse) innerhalb von 25 m eine Hauswand? Nur dann ist
## dort ein Grundstueck, das einen Zaun oder ein Gartenhaeuschen bekommt.
func _haus_dahinter(raum: PhysicsDirectSpaceState3D, p: Dictionary) -> bool:
	var weg: Vector3 = -(p["zur_strasse"] as Vector3).normalized()
	var von := Vector3((p["ort"] as Vector3).x, float(p["boden"]) + 1.5, (p["ort"] as Vector3).z)
	var abfrage := PhysicsRayQueryParameters3D.create(von, von + weg * 25.0)
	abfrage.collision_mask = 1
	var t := raum.intersect_ray(abfrage)
	if t.is_empty() or absf(t["normal"].y) >= 0.3:
		return false
	p["hausabstand"] = von.distance_to(t["position"])
	return true


static func _leer() -> Dictionary:
	return {"saum": [], "lampen": [], "baeume": [], "buesche": [], "baenke": [], "zaeune": [], "obst": [],
			"huetten": []}


func _in_altstadt(p: Vector3) -> bool:
	var r: Vector4 = stadt._altstadt_m
	return r.z > r.x and p.x > r.x and p.x < r.z and p.z > r.y and p.z < r.w


func _im_zugang(ort: Vector3, wege: Array, abstand := 1.45) -> bool:
	var p := Vector2(ort.x,ort.z)
	for weg: PackedVector2Array in wege:
		if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,weg[0],weg[1])) < abstand*abstand:
			return true
	return false


## Ein Feld Lattenzaun (6 m, weiss gestrichen) laengs der Strasse.
func _versperrt_hausweg(ort: Vector3,richtung: Vector3,zugaenge: Array) -> bool:
	var mitte := Vector2(ort.x,ort.z)
	var halb := Vector2(richtung.x,richtung.z).normalized()*3.05
	for achse: PackedVector2Array in zugaenge:
		var nah := Geometry2D.get_closest_points_between_segments(mitte-halb,mitte+halb,achse[0],achse[1])
		if nah[0].distance_squared_to(nah[1])<0.6**2:
			return true
	return false


func _zaeune(wurzel: Node3D, liste: Array) -> void:
	if liste.is_empty():
		return
	if _zaun == null:
		_zaun = ArrayMesh.new()
		var weiss := StandardMaterial3D.new()
		weiss.albedo_color = Color(0.86, 0.84, 0.78)
		weiss.roughness = 0.8
		var teile: Array = [[Vector3(6.0, 0.08, 0.04), Vector3(0, 0.35, 0)],
				[Vector3(6.0, 0.08, 0.04), Vector3(0, 0.75, 0)]]
		for i in 25:
			teile.append([Vector3(0.09, 1.0, 0.03), Vector3(-3.0 + 0.24 * i + 0.12, 0.5, 0.03)])
		_teil_in(_zaun, teile, weiss)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _zaun
	mm.instance_count = liste.size()
	for i in liste.size():
		var p: Dictionary = liste[i]
		var x: Vector3 = (p["richtung"] as Vector3).normalized()
		var basis := Basis(x, Vector3.UP, x.cross(Vector3.UP))
		var o: Vector3 = p["ort"]
		mm.set_instance_transform(i, Transform3D(basis, Vector3(o.x, p["boden"], o.z)))
	var inst := MultiMeshInstance3D.new()
	inst.name = "Lattenzaun"
	inst.multimesh = mm
	inst.visibility_range_end = 150.0
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Sichtfeld.haenge(wurzel,inst)
	gestellt["zaeune"] += liste.size()


## Vorgärten zwischen Lattenzaun und Hauswand: Beet oder Kiesstreifen an der Wand mit
## Sträuchern und Stauden, manchmal eine geschnittene Hecke hinter dem Zaun, manchmal die
## Tonnen. Jedes Zaunfeld würfelt aus seiner Lage, das Bild bleibt also bei jedem Laden gleich.
const HECKENTON := [Color("#4d6b36"), Color("#5b7d40"), Color("#6a7a3e")]
const TONNENDECKEL := [Color("#3a3d3f"), Color("#6b4a2b"), Color("#2f5d8c"), Color("#c9a227")]
var _vorgartenboden: ShaderMaterial
var _schnitt: ShaderMaterial

var _gartenjobs := {}


func _exit_tree() -> void:
	for job: int in _gartenjobs:
		WorkerThreadPool.wait_for_task_completion(job)
	_gartenjobs.clear()

func _vorgaerten(wurzel: Node3D, liste: Array) -> void:
	# Ein Netz je 95 m statt je Sektor, sonst fehlen die Gärten am Sektorrand (sichtfeld.gd).
	var felder := {}
	for p: Dictionary in liste:
		var k := Vector2i(floori(p.ort.x/95.0),floori(p.ort.z/95.0))
		if not felder.has(k):
			felder[k] = []
		felder[k].append(p)
	auftraege_aktiv += 1
	for k: Vector2i in felder:
		await _vorgaerten_ausfuehren(wurzel, felder[k])
		if not is_instance_valid(wurzel):
			break
	auftraege_aktiv -= 1


func _vorgaerten_ausfuehren(wurzel: Node3D, liste: Array) -> void:
	if liste.is_empty():
		return
	if _vorgartenboden == null:
		_vorgartenboden = ShaderMaterial.new()
		_vorgartenboden.shader = preload("res://shader/vorgartenboden.gdshader")
		_schnitt = ShaderMaterial.new()
		_schnitt.shader = preload("res://shader/schnitthecke.gdshader")
		_schnitt.set_shader_parameter("kleinlaub",preload("res://texturen/laub.jpg"))
		_schnitt.set_shader_parameter("breitlaub",preload("res://texturen/laub2.jpg"))
	var boden := SurfaceTool.new()
	boden.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hecken := []
	var tonnen := []
	var beginn := Time.get_ticks_usec()
	var lagen := {"Strauch": []}
	var hat_beet := false
	var laden: Transform3D = wurzel.get_meta(&"ladenfront_25", Transform3D.IDENTITY)
	for p: Dictionary in liste:
		if Time.get_ticks_usec() - beginn >= BODENPRUEFUNG_US:
			await get_tree().process_frame
			if not is_instance_valid(wurzel) or not wurzel.is_inside_tree() or wurzel.is_queued_for_deletion():
				return
			beginn = Time.get_ticks_usec()
		var tief := float(p.get("hausabstand", 0.0))
		if tief < 0.9:
			continue
		var o: Vector3 = p["ort"]
		var y := float(p["boden"])
		var x: Vector3 = (p["richtung"] as Vector3).normalized()
		var z: Vector3 = -(p["zur_strasse"] as Vector3).normalized()
		var fuss := Vector3(o.x, y, o.z)
		var w := _hash(o.x * 1.31, o.z * 0.47)
		var w2 := _hash(o.z * 0.83, o.x * 1.77)
		# Beet an der Wand, 0.7-1.3 m tief; jedes dritte Feld ein Kiesstreifen.
		var beet := minf(lerpf(0.7, 1.3, w2), tief - 0.45)
		var kies := w2 > 0.66
		var von := maxf(tief - 0.12 - beet, 0.35)
		var bis := tief - 0.12
		if tief > 8.0:
			# Tiefes Grundstück: das Beet liegt innen am Zaun, nicht an der fernen Wand.
			von = 0.4 if w >= 0.38 else 1.0
			bis = von + beet
		var l := -2.7 + w * 0.5
		var r := 2.75 - w2 * 0.4
		var ecken := [fuss + x * l + z * von, fuss + x * r + z * von,
				fuss + x * l + z * bis, fuss + x * r + z * bis]
		# Ein Zaun kann zur Parallelstraße gehören. Das dahinter erzeugte
		# Beet muss mit seiner ganzen Tiefe außerhalb der Fahrbahn bleiben.
		if _westen(fuss) and _beet_auf_strasse(wurzel,ecken):
			continue
		hat_beet = true
		for e in 4:
			ecken[e].y += 0.025
		for n: int in [0, 2, 1, 1, 2, 3]:
			boden.set_normal(Vector3.UP)
			boden.set_color(Color(1.0 if kies else 0.0, 0.0, 0.0))
			boden.add_vertex(ecken[n])
		# Sträucher und Stauden im Beet; im Kies nur einzelne Kugeln.
		var anzahl := 1 + int(w * 2.0) if kies else 2 + int(w * 3.0)
		for j in anzahl:
			var t := (j + 0.5 + (_hash(o.x + j, o.z) - 0.5) * 0.6) / anzahl
			var stelle := fuss + x * lerpf(l + 0.4, r - 0.4, t) + z * lerpf(von, bis, 0.5)
			# Keine automatisch gesetzten Sträucher durch Glas oder Eingangspflaster.
			if laden != Transform3D.IDENTITY:
				var lokal := laden * stelle
				if absf(lokal.x) < 3.75 and lokal.z > -0.65 and lokal.z < 2.05:
					continue
			var g := lerpf(0.32, 0.62, _hash(stelle.x, stelle.z)) * clampf(beet / 0.9, 0.55, 1.0)
			lagen["Strauch"].append(Transform3D(Basis(Vector3.UP, t * 37.0 + w).scaled(
					Vector3(g, g * lerpf(0.6, 1.1, w2), g)), stelle))
		# Geschnittene Hecke 40 cm hinter dem Zaun, wo der Garten tief genug ist.
		if w < 0.38 and tief > 3.2:
			hecken.append([fuss + z * 0.45, x, z, -2.85, 2.85, lerpf(0.85, 1.25, w2),
					HECKENTON[int(w2 * 2.99)], w * 50.0])
		# Mülltonnen nahe am Zugang, an der Zaunseite.
		elif w > 0.8:
			for j in 2 + int(w2 * 1.99):
				var ort := fuss + x * (2.1 - j * 0.68) + z * 0.75
				var farbe: Color = TONNENDECKEL[(j + int(w * 7.0)) % 4].srgb_to_linear()
				farbe.a = _hash(ort.x, ort.z)
				# Griff und Räder zeigen zum Zaun, der Deckel öffnet zum Haus.
				tonnen.append([Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z)
						*Basis(Vector3.UP, (farbe.a-0.5)*0.3), ort), farbe])
	if not hat_beet:
		return
	var netz := ArrayMesh.new()
	boden.commit(netz)
	netz.surface_set_material(0, _vorgartenboden)
	# Nur lokale Daten in den Worker geben. Bodenabfragen, Materialien und
	# der Szenenbaum bleiben im Hauptthread. Der Sektor kann inzwischen entladen.
	if not hecken.is_empty():
		var flaechen := {}
		var job := WorkerThreadPool.add_task(_heckennetz.bind(hecken, flaechen))
		_gartenjobs[job] = true
		while not WorkerThreadPool.is_task_completed(job):
			await get_tree().process_frame
			if not _gartenjobs.has(job):
				return
		WorkerThreadPool.wait_for_task_completion(job)
		_gartenjobs.erase(job)
		if not is_instance_valid(wurzel) or not wurzel.is_inside_tree() or wurzel.is_queued_for_deletion():
			return
		for art: String in flaechen:
			netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, flaechen[art])
			netz.surface_set_material(netz.get_surface_count()-1, _schnitt)
	var inst := MeshInstance3D.new()
	inst.name = "Vorgarten"
	inst.mesh = netz
	inst.visibility_range_end = 160.0
	wurzel.add_child(inst)
	if not tonnen.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = preload("res://scripts/strassendetail.gd").netz("Tonne")
		mm.instance_count = tonnen.size()
		for i in tonnen.size():
			mm.set_instance_transform(i,tonnen[i][0])
			mm.set_instance_custom_data(i,tonnen[i][1])
		var reihe := MultiMeshInstance3D.new()
		reihe.name = "Gartentonnen"
		reihe.multimesh = mm
		reihe.visibility_range_end = 125.0
		wurzel.add_child(reihe)
	if not lagen["Strauch"].is_empty() and Moebel.modell("Strauch") != null:
		Moebel.stelle_modelle(wurzel, lagen, 160.0)


static func _heckennetz(hecken: Array, ausgabe: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for h: Array in hecken:
		_hecke(st, h[0], h[1], h[2], h[3], h[4], h[5], h[6], h[7])
	st.generate_normals()
	ausgabe["Hecken"] = st.commit_to_arrays()


func _westen(p: Vector3) -> bool:
	return p.x < -185 and p.x > -1800 and p.z > -480 and p.z < 870


func _beet_auf_strasse(wurzel: Node3D, ecken: Array) -> bool:
	for i in [0,2]:
		var a: Vector3 = ecken[i]
		var b: Vector3 = ecken[i+1]
		for t: float in [0.0,0.5,1.0]:
			if Gras.auf_fahrbahn(wurzel,a.lerp(b,t)):
				return true
	return false


## Hecke als Strang mit leicht welligem, oben abgerundetem Profil und Laubfarbenrauschen.
static func _hecke(st: SurfaceTool, mitte: Vector3, x: Vector3, z: Vector3, l: float, r: float,
		h: float, ton: Color, phase: float) -> void:
	var profil := [Vector2(-0.30, 0.0), Vector2(-0.34, 0.65), Vector2(-0.24, 0.95),
			Vector2(0.0, 1.0), Vector2(0.24, 0.95), Vector2(0.34, 0.65), Vector2(0.30, 0.0)]
	var schritte := int((r - l) / 0.3)
	var vorher: Array = []
	for i in schritte + 1:
		var s := lerpf(l, r, float(i) / schritte)
		var buckel := 0.069 * sin(s * 3.1 + phase) + 0.04 * sin(s * 7.3 + phase * 2.0)
		var rand := smoothstep(0.0,0.66,minf(s-l,r-s))
		var ring: Array = []
		for e: Vector2 in profil:
			ring.append(mitte + x * s + z * e.x * (0.61+0.39*rand+buckel) + Vector3.UP * e.y * (h*(0.87+0.13*rand)+buckel))
		if i in [0, schritte]:
			for k in range(1, ring.size() - 1):
				_laubdreieck(st, ring[0], ring[k], ring[k + 1], ton, s)
		if not vorher.is_empty():
			for k in profil.size() - 1:
				_laubdreieck(st, vorher[k], ring[k], ring[k + 1], ton, s + k)
				_laubdreieck(st, vorher[k], ring[k + 1], vorher[k + 1], ton, s - k)
		vorher = ring


static func _laubdreieck(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ton: Color, s: float) -> void:
	var f := ton.lerp(Color("#a9a35c"), _hash(s, a.y) * 0.25).darkened(_hash(a.x, s) * 0.2)
	st.set_smooth_group(0xFFFFFFFF)
	st.set_uv(Vector2(1.0 if ton == HECKENTON[0] else 2.0,0))
	for v: Vector3 in [a, b, c]:
		st.set_color(f.srgb_to_linear())
		st.add_vertex(v)


## Kleine Gartenbäume mit verzweigter Krone und je Standort variierender Wuchsform.
func _obst(wurzel: Node3D, liste: Array) -> void:
	if liste.is_empty():
		return
	if Moebel.modell("Baum_Linde") != null and Moebel.modell("Baum_Ahorn") != null:
		var lagen := {"Baum_Linde": [], "Baum_Ahorn": []}
		for p: Dictionary in liste:
			var ort: Vector3 = p.ort
			var w := _hash(ort.x*0.53,ort.z*0.91)
			var art := "Baum_Linde" if w < 0.43 else "Baum_Ahorn"
			var breite := lerpf(0.42,0.63,w)
			var basis := Basis(Vector3.UP,w*TAU).scaled(Vector3(breite,0.38+w*0.16,breite))
			lagen[art].append(Transform3D(basis,Vector3(ort.x,p.boden-0.04,ort.z)))
		gestellt["obst"] += Moebel.stelle_modelle(wurzel,lagen,190)
		return
	var zeilen := PackedFloat32Array()
	for p: Dictionary in liste:
		var o: Vector3 = p["ort"]
		var w := _hash(o.x * 0.53, o.z * 0.91)
		var r := 1.6 + 0.8 * w
		zeilen.append_array(PackedFloat32Array([o.x, p["boden"], o.z, 2.4 + 0.6 * w, r, r * 0.85,
				0.3, 0.55, 0.25]))
	gestellt["obst"] += Baeume.stelle(wurzel, zeilen, true)


## Gartenhaeuschen: Holz, Satteldach mit Ziegeln, eine Tuer.
func _huetten(wurzel: Node3D, liste: Array) -> void:
	if liste.is_empty():
		return
	if _huette == null:
		_huette = ArrayMesh.new()
		var holz := StandardMaterial3D.new()
		holz.albedo_color = Color(0.48, 0.32, 0.18)
		holz.roughness = 0.9
		var dach := StandardMaterial3D.new()
		dach.albedo_color = Color(0.50, 0.20, 0.10)
		dach.roughness = 0.85
		var tuer := StandardMaterial3D.new()
		tuer.albedo_color = Color(0.18, 0.28, 0.18)
		_teil_in(_huette, [[Vector3(2.8, 2.1, 2.2), Vector3(0, 1.05, 0)]], holz)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for s in [1.0, -1.0]:
			var b := BoxMesh.new()
			b.size = Vector3(3.2, 0.08, 1.65)
			st.append_from(b, 0, Transform3D(Basis(Vector3.RIGHT, s * 0.6),
					Vector3(0, 2.5, s * 0.66)))
		st.generate_normals()
		st.commit(_huette)
		_huette.surface_set_material(1, dach)
		_teil_in(_huette, [[Vector3(0.8, 1.7, 0.05), Vector3(0.6, 0.85, -1.11)]], tuer)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _huette
	mm.instance_count = liste.size()
	for i in liste.size():
		var p: Dictionary = liste[i]
		var zur: Vector3 = (p["zur_strasse"] as Vector3).normalized()
		var o: Vector3 = p["ort"]
		mm.set_instance_transform(i, Transform3D(Basis.looking_at(zur, Vector3.UP),
				Vector3(o.x, p["boden"], o.z)))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.visibility_range_end = 220.0
	Sichtfeld.haenge(wurzel,inst)
	gestellt["huetten"] += liste.size()


func _lampen(wurzel: Node3D, liste: Array) -> void:
	if liste.is_empty():
		return
	_vorbereiten()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _lampe
	mm.instance_count = liste.size()
	for i in liste.size():
		var p: Dictionary = liste[i]
		var x: Vector3 = (p["zur_strasse"] as Vector3).normalized()
		var basis := Basis(x, Vector3.UP, x.cross(Vector3.UP))
		mm.set_instance_transform(i, Transform3D(basis, Vector3((p["ort"] as Vector3).x,
				p["boden"], (p["ort"] as Vector3).z)))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.visibility_range_end = 300.0
	Sichtfeld.haenge(wurzel,inst)
	gestellt["lampen"] += liste.size()


## Zeilen im Format von Baeume: x, y_fuss, z, krone_mitte, radius, halbe_hoehe, r, g, b.
func _baeume(wurzel: Node3D, liste: Array, busch: bool) -> void:
	if liste.is_empty():
		return
	# Modellbaeume (moebel.gd) statt Kugelkronen: Strassenbaeume Linde, Ahorn, Birke,
	# Strauecher aus Blattkarten.
	if Moebel.modell("Strauch") != null:
		var lagen := {"Strauch": [], "Baum_Linde": [], "Baum_Ahorn": [], "Baum_Birke": []}
		for p: Dictionary in liste:
			var o: Vector3 = p["ort"]
			var w := _hash(o.x * 0.31, o.z * 0.77)
			var g := (0.75 + 0.6 * w) if busch else (0.75 + 0.45 * w)
			var lage := Transform3D(Basis(Vector3.UP, w * 41.0).scaled(Vector3.ONE * g), Vector3(o.x, p["boden"] - 0.1, o.z))
			var art: String = "Strauch" if busch else ["Baum_Linde", "Baum_Ahorn", "Baum_Ahorn", "Baum_Birke"][int(w * 3.99)]
			lagen[art].append(lage)
		gestellt["buesche" if busch else "baeume"] += Moebel.stelle_modelle(wurzel, lagen, 220.0 if busch else 500.0)
		return
	var zeilen := PackedFloat32Array()
	for p: Dictionary in liste:
		var o: Vector3 = p["ort"]
		var w := _hash(o.x * 0.31, o.z * 0.77)
		if busch:
			var r := 0.7 + 0.6 * w
			zeilen.append_array(PackedFloat32Array([o.x, p["boden"], o.z, r * 0.7, r, r * 0.72,
					0.3, 0.5, 0.3]))
		else:
			var r := 1.8 + 1.1 * w
			zeilen.append_array(PackedFloat32Array([o.x, p["boden"], o.z, 3.6 + 1.2 * w, r,
					r * 1.15, 0.25, 0.5, 0.25]))
	var a := Baeume.stelle(wurzel, zeilen, not busch)
	gestellt["buesche" if busch else "baeume"] += a


func _vorbereiten() -> void:
	if _lampe != null:
		return
	_mat_metall = StandardMaterial3D.new()
	_mat_metall.albedo_color = Color(0.10, 0.11, 0.12)
	_mat_metall.metallic = 0.5
	_mat_metall.roughness = 0.5
	_mat_licht = StandardMaterial3D.new()
	_mat_licht.albedo_color = Color(1.0, 0.92, 0.7)
	_mat_licht.emission_enabled = true
	_mat_licht.emission = Color(1.0, 0.85, 0.55)
	_mat_licht.emission_energy_multiplier = 1.2
	_lampe = ArrayMesh.new()
	var mast := CylinderMesh.new()
	mast.top_radius = 0.035
	mast.bottom_radius = 0.06
	mast.height = 5.0
	mast.radial_segments = 6
	mast.rings = 1
	var arm := BoxMesh.new()
	arm.size = Vector3(1.3, 0.08, 0.08)
	var kopf := BoxMesh.new()
	kopf.size = Vector3(0.55, 0.1, 0.3)
	_flaeche(mast, Vector3(0, 2.5, 0), _mat_metall)
	_flaeche(arm, Vector3(0.6, 5.0, 0), _mat_metall)
	_flaeche(kopf, Vector3(1.15, 4.93, 0), _mat_licht)


## Haengt ein Grundkoerper (Zylinder oder Quader) verschoben als eigene Flaeche an.
func _flaeche(m: PrimitiveMesh, versatz: Vector3, material: Material) -> void:
	var a := m.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i] += versatz
	a[Mesh.ARRAY_VERTEX] = v
	_lampe.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_lampe.surface_set_material(_lampe.get_surface_count() - 1, material)
