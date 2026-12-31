class_name Waffe
extends Node3D
enum Art { PISTOLE, MASCHINE, SCHROTFLINTE, RAKETENWERFER, PRAEZISION, KARABINER, REVOLVER, SCHNELLPISTOLE }

const NAMEN := ["Pistole","Maschinenpistole","Schrotflinte","Raketenwerfer","Präzisionsgewehr","Karabiner","Revolver","Schnellfeuerpistole"]
const KENNZAHLEN := [
	{"feuerrate":0.28,"kugeln":1,"streuung":0.0,"muendung":0.35},
	{"feuerrate":0.09,"kugeln":1,"streuung":2.2,"muendung":0.5},
	{"feuerrate":0.75,"kugeln":7,"streuung":8.5,"muendung":0.55},
	{"feuerrate":1.4,"kugeln":1,"streuung":0.0,"muendung":0.5},
	{"feuerrate":1.15,"kugeln":1,"streuung":0.0,"muendung":0.96},
	{"feuerrate":0.15,"kugeln":1,"streuung":0.95,"muendung":0.71},
	{"feuerrate":0.54,"kugeln":1,"streuung":0.0,"muendung":0.38},
	{"feuerrate":0.105,"kugeln":1,"streuung":1.55,"muendung":0.22}
]
const MODELLE := {
	Art.PISTOLE: {"datei": "Pistol", "laenge": 0.26, "drehung": -90.0},
	Art.MASCHINE: {"datei": "Smg", "laenge": 0.50, "drehung": -90.0},
	Art.SCHROTFLINTE: {"datei": "Shotgun", "laenge": 0.85, "drehung": -90.0},
	Art.RAKETENWERFER: {"datei": "RocketLauncher", "laenge": 0.8, "drehung": -90.0},
}


const SCHUSSKLANG := {
	Art.SCHNELLPISTOLE: "SFX_Schuss_Pistole",
	Art.PRAEZISION:"SFX_Schuss_Schrot",Art.KARABINER:"SFX_Schuss_Maschine",Art.REVOLVER:"SFX_Schuss_Pistole",
	Art.PISTOLE: "SFX_Schuss_Pistole", Art.MASCHINE: "SFX_Schuss_Maschine",
	Art.SCHROTFLINTE: "SFX_Schuss_Schrot", Art.RAKETENWERFER: "SFX_Schuss_Rakete",
}

static var _blitz_mat: StandardMaterial3D
var art := Art.PISTOLE
var schuesse := 0
var huelsen
var _trommel := 0
var _traeger: WeakRef

var _letzter_schuss := -10.0
var _modell := Node3D.new()
# Der Griff liegt bei den importierten Modellen an einer anderen Stelle
# als bei den aus Einzelteilen gebauten Varianten.
var _griff := Vector3.ZERO
var _lauf := Vector3.ZERO


func _ready() -> void:
	for i in magazin.size():
		magazin[i] = kapazitaet(i)
	add_child(_modell)
	_baue_modell()


func art_name() -> String:
	return NAMEN[art]+"  "+("Lädt …" if ladeende>0 else "%d/%d"%[magazin[art],kapazitaet()])

## Auch das Rad liest die Ausbaustufe, ohne die Waffe zu wechseln.
func kapazitaet(typ: int = -1) -> int:
	if typ == -1:
		typ = art
	if typ == Art.MASCHINE and Konto.hat_waffe(typ): return 45
	if typ == Art.SCHROTFLINTE and Konto.hat_waffe(typ): return 9
	return KAPAZITAET[typ]

func setze_art(neu: int) -> void:
	if neu < 0 or neu >= NAMEN.size() or art == neu:
		return
	ladeende=0.0
	art = neu as Art
	_baue_modell()


## Loest einen Schuss aus, wenn die Feuerrate es zulaesst; true bei Schuss.
## ort: Muendung in Weltkoordinaten, richtung: Zielrichtung.
func feuern(ort: Vector3, richtung: Vector3, halter: Node3D) -> bool:
	var k: Dictionary = KENNZAHLEN[art]
	var jetzt := Time.get_ticks_msec() / 1000.0
	if jetzt - _letzter_schuss < k["feuerrate"]:
		return false
	if ladeende>0: return false
	if magazin[art]<=0:
		nachladen()
		return false
	magazin[art]-=1
	_letzter_schuss = jetzt
	var klang := 1.22 if art == Art.SCHNELLPISTOLE else 1.0
	Ton.einmal(get_tree(), SCHUSSKLANG[art], ort, -3.0, klang * randf_range(0.96, 1.04))
	_blitz(ort, richtung.normalized())
	if art == Art.REVOLVER:
		_trommel += 1
		_traeger = weakref(halter)
	elif art != Art.RAKETENWERFER:
		_auswerfen(halter, richtung.normalized())
	get_tree().call_group("passanten", "hoere_schuss", ort)
	get_tree().call_group("verkehrsauto", "hoere_schuss", ort)
	for i in int(k["kugeln"]):
		# Zielsicherheit halbiert die Streuung, wenn sie ausgebaut ist.
		var streuung: float = k["streuung"] * (1.0 - 0.5 * Konto.anteil(Konto.Wert.ZIELSICHERHEIT))
		var kegel := _kegel(richtung, deg_to_rad(streuung)) if streuung > 0.0 else richtung
		if art==Art.RAKETENWERFER:
			var rakete := preload("res://scripts/geschoss.gd").new()
			rakete.halter=halter
			rakete.wucht=175.0
			rakete.wucht_radius=8.0
			get_tree().current_scene.add_child(rakete)
			rakete.global_position=ort
			rakete.abschiessen(richtung,52.0)
		else:
			_direkt(ort,richtung if i==0 and art not in [Art.MASCHINE,Art.KARABINER,Art.SCHNELLPISTOLE] else kegel,halter)
	if magazin[art]==0: nachladen()
	schuesse += 1
	return true


func _auswerfen(halter: Node3D, blick: Vector3) -> void:
	if not is_instance_valid(huelsen):
		huelsen = preload("res://scripts/huelsen.gd").new()
		get_tree().current_scene.add_child(huelsen)
	var ort := global_position + global_basis.x * 0.04 + blick * minf(0.18, muendung_abstand() * 0.32)
	huelsen.auswurf(art, ort, blick, halter)


func muendung_abstand() -> float:
	return KENNZAHLEN[art]["muendung"]


## Weltlage der Endpunkte, auch bei einer verkleinerten Darstellung.
func muendung() -> Vector3:
	return global_transform * _lauf


func griffmitte() -> Vector3:
	return global_transform * _griff


## Der Drehpunkt bleibt in der geschlossenen Faust. Die Handgröße beeinflusst
## nur das sichtbare Modell, die Zielrichtung bleibt davon unabhängig.
func anlegen(faust: Transform3D, richtung: Vector3, mass: float) -> void:
	var basis := faust.basis
	if richtung.length_squared()>0.001:
		var oben := Vector3.UP if absf(richtung.y)<0.998 else faust.basis.y
		if absf(oben.dot(richtung))>0.998: oben = Vector3.RIGHT
		basis = Basis.looking_at(richtung,oben)
	basis = basis.scaled(Vector3.ONE*mass)
	global_transform = Transform3D(basis,faust.origin-basis*_griff)


## Muendungsblitz: kurzes Licht und ein heller Stern an der Muendung, ein Bild lang.
func _blitz(ort: Vector3, richtung: Vector3) -> void:
	var licht := OmniLight3D.new()
	licht.light_color = Color(1.0, 0.78, 0.45)
	licht.light_energy = 2.5
	licht.omni_range = 4.0
	licht.shadow_enabled = false
	var stern := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.18)
	if _blitz_mat == null:
		_blitz_mat = StandardMaterial3D.new()
		_blitz_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blitz_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_blitz_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blitz_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var bild := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var v := Vector2(x - 15.5, y - 15.5) / 16.0
				var a := clampf(1.0 - v.length() * 1.6, 0.0, 1.0) + clampf(1.0 - absf(v.x) * 12.0, 0.0, 1.0) * clampf(1.0 - absf(v.y), 0, 1) * 0.6 						+ clampf(1.0 - absf(v.y) * 12.0, 0.0, 1.0) * clampf(1.0 - absf(v.x), 0, 1) * 0.6
				bild.set_pixel(x, y, Color(1.0, 0.85, 0.5, clampf(a, 0.0, 1.0)))
		_blitz_mat.albedo_texture = ImageTexture.create_from_image(bild)
	q.material = _blitz_mat
	stern.mesh = q
	var baum := get_tree()
	baum.current_scene.add_child(licht)
	baum.current_scene.add_child(stern)
	licht.global_position = ort + richtung * 0.1
	stern.global_position = ort + richtung * 0.06
	baum.create_timer(0.05).timeout.connect(func():
		licht.queue_free()
		stern.queue_free())


## Zufaellige Richtung in einem Kegel um "richtung".
func _kegel(richtung: Vector3, halbwinkel: float) -> Vector3:
	var r := richtung.normalized()
	var hoch := Vector3.UP if absf(r.y) < 0.99 else Vector3.RIGHT
	var basis := Basis.looking_at(r, hoch)
	var winkel := acos(lerpf(1.0, cos(halbwinkel), randf()))
	var phi := randf() * TAU
	return basis * Vector3(sin(winkel) * cos(phi), sin(winkel) * sin(phi), -cos(winkel))


## Einfaches Ansichtsmodell aus Kasten und Zylinder; zeigt nach -Z.
## Setzt das Modell aus der GLB-Datei ein; false, wenn sie fehlt (dann bleiben die Kasten).
func _lade_glb() -> bool:
	var k: Dictionary = MODELLE[art]
	var pfad := "res://daten/modelle/%s.glb" % k["datei"]
	if not ResourceLoader.exists(pfad) or not is_inside_tree():
		return false
	var szene := load(pfad) as PackedScene
	if szene == null:
		return false
	var n := szene.instantiate() as Node3D
	_modell.add_child(n)
	var box := _huelle(n)
	if box.size.x < 0.000001:
		n.queue_free()
		return false
	n.scale = Vector3.ONE * (float(k["laenge"]) / box.size.x)
	n.rotation.y = deg_to_rad(float(k["drehung"]))
	# Den Bezugsrahmen für Miniaturen und den Gürtel der Streife beibehalten.
	var neu := _huelle(n)
	n.position += Vector3(-(neu.position.x + neu.size.x / 2.0), -(neu.position.y + neu.size.y * 0.7),
			0.1 - neu.end.z)
	# Griff und Lauf in der Seitenansicht der vier GLBs vermessen.
	# Angaben ab Hinterkante und Unterseite nach der Normierung auf Meter.
	var hinten := Vector3(0,-neu.size.y*0.7,0.1)
	match art:
		Art.PISTOLE:
			_griff = hinten + Vector3(0,.044,-.040)
			_lauf = hinten + Vector3(0,.121,-.260)
		Art.MASCHINE:
			_griff = hinten + Vector3(0,.091,-.047)
			_lauf = hinten + Vector3(0,.223,-.500)
		Art.SCHROTFLINTE:
			_griff = hinten + Vector3(0,.090,-.241)
			_lauf = hinten + Vector3(0,.140,-.850)
		Art.RAKETENWERFER:
			_griff = hinten + Vector3(0,.084,-.333)
			_lauf = hinten + Vector3(0,.304,-.800)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true


func _huelle(wurzel: Node3D) -> AABB:
	var summe := AABB()
	var erste := true
	for m: MeshInstance3D in wurzel.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = _modell.global_transform.affine_inverse() * m.global_transform \
				* m.get_aabb()
		summe = b if erste else summe.merge(b)
		erste = false
	return summe


func _baue_modell() -> void:
	for c in _modell.get_children():
		c.hide()
		c.queue_free()
	if MODELLE.has(art) and _lade_glb():
		return
	_griff = Vector3(0,-.08,0)
	_lauf = Vector3.FORWARD*muendung_abstand()
	var metall := StandardMaterial3D.new()
	metall.albedo_color = Color(0.09, 0.09, 0.10)
	metall.metallic = 0.6
	metall.roughness = 0.4
	var oliv := StandardMaterial3D.new()
	oliv.albedo_color = Color(0.20, 0.22, 0.14)
	match art:
		Art.PRAEZISION, Art.KARABINER:
			var lang := art==Art.PRAEZISION
			_griff = Vector3(0,-.094,-.04)
			_lauf = Vector3(0,.013,-.96 if lang else -.705)
			_kasten(Vector3(0.064,0.088,0.44),Vector3(0,0,-0.21),metall)
			_kasten(Vector3(0.055,0.115,0.28),Vector3(0,-0.04,0.15),oliv)
			_kasten(Vector3(0.045,0.14,0.067),Vector3(0,-0.09,-0.04),metall)
			_kasten(Vector3(0.058,0.14,0.095),Vector3(0,-0.078,-0.22),oliv)
			_kasten(Vector3(0.075,0.074,0.26),Vector3(0,0,-0.45),oliv)
			_rohr(0.016,0.48 if lang else 0.21,Vector3(0,0.013,-0.72 if lang else -0.60),metall)
			_kasten(Vector3(0.032,0.045,0.16),Vector3(0,0.06,-0.15),metall)
			if lang:
				_rohr(0.033,0.31,Vector3(0,0.10,-0.14),metall)
				_rohr(0.046,0.09,Vector3(0,0.10,-0.29),oliv)
		Art.SCHNELLPISTOLE:
			_schnellpistole()
			_griff = Vector3(0,-.082,-.001)
		Art.REVOLVER:
			_griff = Vector3(0,-.072,0)
			_lauf = Vector3(0,.028,-.35)
			_rohr(0.049,0.083,Vector3(0,0,-0.077),metall)
			_rohr(0.019,0.24,Vector3(0,0.028,-0.23),metall)
			_kasten(Vector3(0.046,0.13,0.072),Vector3(0,-0.064,0.0),oliv)
			_kasten(Vector3(0.032,0.021,0.20),Vector3(0,0.0,-0.212),metall)
		Art.PISTOLE:
			_lauf = Vector3(0,0,-.19)
			_kasten(Vector3(0.05, 0.07, 0.22), Vector3(0, 0, -0.08), metall)
			_kasten(Vector3(0.04, 0.10, 0.05), Vector3(0, -0.08, 0.0), metall)
		Art.MASCHINE:
			_griff = Vector3(0,-.10,-.05)
			_lauf = Vector3(0,0,-.56)
			_kasten(Vector3(0.06, 0.09, 0.40), Vector3(0, 0, -0.15), oliv)
			_kasten(Vector3(0.04, 0.12, 0.05), Vector3(0, -0.10, -0.05), metall)
			_kasten(Vector3(0.03, 0.03, 0.22), Vector3(0, 0.0, -0.45), metall)
		Art.SCHROTFLINTE:
			_griff = Vector3(0,-.015,-.04)
			_lauf = Vector3(0,-.04,-.60)
			_kasten(Vector3(0.06, 0.08, 0.50), Vector3(0, 0, -0.22), oliv)
			_kasten(Vector3(0.05, 0.05, 0.40), Vector3(0, -0.04, -0.40), metall)
		Art.RAKETENWERFER:
			_griff = Vector3(.05,-.05,0)
			_lauf = Vector3(.05,.06,-.55)
			_kasten(Vector3(0.16, 0.16, 0.70), Vector3(0.05, 0.06, -0.2), oliv)
			_kasten(Vector3(0.05, 0.09, 0.05), Vector3(0.05, -0.05, 0.0), metall)


func _kasten(groesse: Vector3, ort: Vector3, material: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = groesse
	m.mesh = b
	m.position = ort
	m.material_override = material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_modell.add_child(m)

const KAPAZITAET := [12,30,6,1,5,24,6,20]
var magazin := KAPAZITAET.duplicate()
var ladeende := 0.0

func nachladen() -> void:
	if ladeende>0 or magazin[art]>=kapazitaet(): return
	if art == Art.REVOLVER and _trommel > 0:
		var halter = _traeger.get_ref()
		if is_instance_valid(halter):
			for i in _trommel:
				_auswerfen(halter, -global_basis.z.normalized())
		_trommel = 0
	ladeende = Time.get_ticks_msec()*0.001+[1.1,1.55,1.9,2.4,2.2,1.8,1.7,1.25][art]
	Schaden.rueckmeldung(get_tree(),"Nachladen …")

func _process(_delta: float) -> void:
	if ladeende>0 and Time.get_ticks_msec()*0.001>=ladeende:
		magazin[art]=kapazitaet()
		ladeende=0.0

func _direkt(ort: Vector3, dir: Vector3, halter: Node3D) -> void:
	# Das kurze Stück bis zur Mündung folgt auch in der Hocke dem Oberkörper.
	var hoehe := (halter as Spieler).augenhoehe * 0.9 if halter is Spieler else 1.35
	var brust := halter.global_position + Vector3.UP * hoehe
	var q := PhysicsRayQueryParameters3D.create(brust,ort,17,[halter.get_rid()])
	var raum := get_world_3d().direct_space_state
	var hit := raum.intersect_ray(q)
	if hit.is_empty():
		q.from=ort
		q.to=ort+dir*(520.0 if art==Art.PRAEZISION else 165.0)
		hit=raum.intersect_ray(q)
	if hit.is_empty(): return
	var ziel: Node3D=hit.collider
	if ziel.has_meta("parkplatz"):
		var platz: Dictionary=ziel.get_meta("parkplatz")
		if platz.frei:
			ziel=platz.wagen
		else:
			ziel=ziel.get_parent().uebernehme_parker(platz,false)
	get_tree().call_group("welt","zaehle_farbtreffer")
	get_tree().call_group("revier","markiere",ziel,Color.ORANGE)
	get_tree().call_group("schiessbude","treffer",ziel)
	if ziel is Auto or ziel is Verkehrsauto:
		if ziel is Verkehrsauto and ziel.polizei: Schaden.melde(get_tree(),Schaden.Tat.POLIZEI_BESCHOSSEN)
		else: get_tree().call_group("polizei","schussmeldung",halter.global_position)
	if (ziel is Auto or ziel is Verkehrsauto) and ziel.reifentreffer(hit.position,dir):
		get_tree().call_group("hud","trefferzeichen")
		return
	if ziel is Passant:
		Schaden.melde(get_tree(),Schaden.Tat.PASSANT_BESCHOSSEN)
	if ziel is Auto or ziel is Verkehrsauto or ziel is Sonderfahrzeug:
		Einschuss.setze(ziel,hit.position,hit.normal)
	elif not (ziel is Passant or ziel is Polizist):
		Einschuss._funken(ziel,hit.position,hit.normal)
	if ziel.has_method("verletze") and (not ziel.has_method("ist_ausgeschaltet") or not ziel.ist_ausgeschaltet()):
		var schaden: float=[52.0,26.0,20.0,0.0,125.0,39.0,80.0,22.0][art]
		if ziel is Auto or ziel is Verkehrsauto:
			Auto.Technik.beschuss(ziel,hit.position,schaden,dir)
		else:
			ziel.verletze(schaden,dir,Schaden.Art.BESCHUSS)
		get_tree().call_group("hud","trefferzeichen")
		Konto.uebe(Konto.Wert.ZIELSICHERHEIT,1.0)

func _rohr(radius:float,laenge:float,ort:Vector3,mat:Material) -> void:
	var m := MeshInstance3D.new()
	var z := CylinderMesh.new()
	z.top_radius=radius
	z.bottom_radius=radius
	z.height=laenge
	z.material=mat
	m.mesh=z
	m.rotation.x=PI*0.5
	m.position=ort
	_modell.add_child(m)


## Eigene Silhouette mit abgesetzten, angeschrägten Farbflächen. Die Teile
## teilen sich ein Netz, auch die Miniatur im Waffenrad benutzt dieses Modell.
func _schnellpistole() -> void:
	var flaechen := SurfaceTool.new()
	flaechen.begin(Mesh.PRIMITIVE_TRIANGLES)
	flaechen.set_smooth_group(-1)
	# Die Konturen liegen in der Seitenansicht. Die Farben unterscheiden
	# sich auch im Schatten von der silbernen Startpistole.
	_farbflaeche(flaechen, "233744", 0.027, [Vector2(-56,24),Vector2(-36,45),Vector2(196,45),Vector2(220,28),Vector2(220,-9),Vector2(-56,-9)])
	_farbflaeche(flaechen, "137579", 0.028, [Vector2(-47,30),Vector2(187,30),Vector2(205,16),Vector2(45,16),Vector2(25,1),Vector2(-47,1)])
	_farbflaeche(flaechen, "18242e", 0.024, [Vector2(-48,-3),Vector2(189,-3),Vector2(171,-35),Vector2(46,-35),Vector2(18,-140),Vector2(-39,-140),Vector2(-21,-37)])
	_farbflaeche(flaechen, "324354", 0.025, [Vector2(-14,-42),Vector2(36,-42),Vector2(13,-132),Vector2(-33,-132)])
	_farbflaeche(flaechen, "d99a45", 0.028, [Vector2(-44,-136),Vector2(25,-136),Vector2(24,-149),Vector2(-45,-149)])
	_farbflaeche(flaechen, "17242d", 0.015, [Vector2(31,-65),Vector2(94,-65),Vector2(111,-29),Vector2(102,-29),Vector2(88,-57),Vector2(31,-57)])
	for i in 5:
		var x := 113 + 12*i
		_farbflaeche(flaechen, "152f34", 0.029, [Vector2(x,17),Vector2(x+6,17),Vector2(x+14,32),Vector2(x+8,32)])
	_farbflaeche(flaechen, "dbac59", 0.013, [Vector2(181,42),Vector2(191,42),Vector2(191,54),Vector2(183,54)])
	flaechen.generate_normals()
	var stoff := StandardMaterial3D.new()
	stoff.vertex_color_use_as_albedo = true
	stoff.metallic = 0.42
	stoff.roughness = 0.35
	var bild := MeshInstance3D.new()
	bild.name = "Schnellpistole"
	bild.mesh = flaechen.commit()
	bild.material_override = stoff
	_modell.add_child(bild)


func _farbflaeche(st: SurfaceTool, farbe: String, breite: float, kontur: PackedVector2Array) -> void:
	var dreiecke := Geometry2D.triangulate_polygon(kontur)
	st.set_color(Color(farbe))
	for seite in [-1, 1]:
		for i in dreiecke.size():
			var punkt := kontur[dreiecke[i if seite == -1 else dreiecke.size()-1-i]]
			st.add_vertex(Vector3(breite*seite, punkt.y*0.001, -punkt.x*0.001))
	# Einheitlicher Umlaufsinn für die schmalen Außenflächen.
	if Geometry2D.is_polygon_clockwise(kontur):
		kontur.reverse()
	for i in kontur.size():
		var a := kontur[i] * 0.001
		var b := kontur[(i+1) % kontur.size()] * 0.001
		var links := Vector3(-breite,a.y,-a.x)
		var rechts := Vector3(breite,a.y,-a.x)
		var weiter := Vector3(-breite,b.y,-b.x)
		var ende := Vector3(breite,b.y,-b.x)
		for p in [links,rechts,weiter, rechts,ende,weiter]:
			st.add_vertex(p)
