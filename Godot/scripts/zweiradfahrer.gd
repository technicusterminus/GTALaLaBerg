class_name Zweiradfahrer
extends Node3D
## Der Fahrer auf einem Zweirad (Motorrad, Fahrrad): Figur in Fahrhaltung auf dem Sitz,
## Motorradfahrer mit Helm, beim Fahrrad eine Tretkurbel, deren Pedale die Beine per
## Zwei-Gelenk-IK mitnehmen. Haengt im Aufbau des Fahrzeugs (dessen Netz nach +X schaut).

const KURBEL := 0.17              ## Kurbellaenge (m)
const UEBERSETZUNG := 2.6         ## Radumdrehungen je Kurbelumdrehung
const TRETEN_BIS := 60.0          ## so nah an der Kamera werden die Beine nachgefuehrt (m)

var modell := "fahrrad"
var figur: Figur
var _kurbel: MeshInstance3D
var _winkel := randf() * TAU
var _lager := Vector3.ZERO
var _rad_radius := 0.35
var _helm_offen := false


## samen waehlt Figur und Kleidung. Liefert false, wenn es keine Figurmodelle gibt.
func richte_ein(neues_modell: String, samen: int) -> bool:
	modell = neues_modell
	var f := Figur.neu(samen % 2)
	if f == null:
		return false
	var p := Wagenmesh._profil(modell)
	var sitz: Dictionary = p.get("sitz", {"u": 0.6, "hoehe": 0.8})
	add_child(f)
	f.passe_an()
	if modell=="motorrad":
		var leder:=Color("232a31")
		f.faerbe({"LightBrown":leder,"Worker_Yellow":leder,"Worker_Vest":Color("762d25"),"LightBlue":Color("343c4d"),"Brown":leder,"Brown2":leder})
	else:
		f.einkleiden(samen % 100003)
	# Die Figur schaut nach -Z, das Fahrzeug nach +X.
	f.rotation.y = -PI / 2.0
	f.position = Vector3((0.5 - float(sitz["u"])) * float(p["laenge"]) - 0.05,
			float(sitz["hoehe"]) - 0.92, 0.0)
	f.fahrhaltung(modell)
	for m: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 140.0
	figur = f
	var lagen := Wagenmesh.radlagen(modell)
	if lagen.size() >= 2:
		_rad_radius = (lagen[1] as Vector4).w
	if modell == "motorrad":
		f.position+=Vector3(-0.06,0.115,0)
		f.rotation.z=-0.14
		_helm_offen = true
	elif modell == "fahrrad" and lagen.size() >= 2:
		_lager = Vector3((lagen[1] as Vector4).x + 0.42, 0.30, 0.0)
		_baue_kurbel()
	return true


## Integralhelm: glaenzende Schale (Farbe nach der Instanz) mit dunklem Visier nach vorn, auf
## den Kopf gesetzt. Der Kopf bewegt sich in der Fahrhaltung nicht, deshalb genuegt es, seine
## Lage einmal aus der Knochenkette zu rechnen - sobald der Fahrer in der Szene steht.
func _setze_helm() -> void:
	_helm_offen = false
	var sk: Skeleton3D = null
	for k in figur.find_children("*", "Skeleton3D", true, false):
		sk = k
	if sk == null or sk.find_bone("Head") < 0:
		return
	var kopf := sk.global_transform * figur._knochen_global(sk, sk.find_bone("Head")).origin
	var oben := (global_transform.basis * Vector3.UP).normalized()
	var vor := (global_transform.basis * Vector3.RIGHT).normalized()
	var mitte := to_local(kopf + oben * 0.11 + vor * 0.07)
	var schale := MeshInstance3D.new()
	var kugel := SphereMesh.new()
	kugel.radius = 0.156
	kugel.height = 0.326
	schale.mesh = kugel
	var farben := [Color(0.05, 0.05, 0.06), Color(0.85, 0.85, 0.86), Color(0.7, 0.05, 0.04),
			Color(0.08, 0.2, 0.55)]
	var lack := StandardMaterial3D.new()
	lack.albedo_color = farben[absi(get_instance_id()) % farben.size()]
	lack.roughness = 0.15
	lack.metallic = 0.3
	schale.material_override = lack
	schale.position = mitte
	schale.scale.x=1.11
	schale.visibility_range_end = 140.0
	add_child(schale)
	var visier := MeshInstance3D.new()
	var platte := SphereMesh.new()
	platte.radius=0.15
	platte.height=0.30
	visier.scale=Vector3(0.76,0.39,0.94)
	visier.mesh = platte
	var glas := StandardMaterial3D.new()
	glas.albedo_color = Color(0.02, 0.02, 0.03)
	glas.roughness = 0.05
	glas.metallic = 0.6
	visier.material_override = glas
	visier.position = mitte + global_transform.basis.inverse() * (vor * 0.076) + Vector3(0, -0.01, 0)
	visier.visibility_range_end = 140.0
	add_child(visier)


## Tretkurbel: zwei Arme mit Pedalen um das Tretlager (vor dem Hinterrad, 30 cm hoch).
func _baue_kurbel() -> void:
	var netz := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1.0, 1.0]:
		# Arm nach oben (+Y) links, nach unten rechts; Pedal quer am Ende.
		var richtung := 1.0 if s < 0.0 else -1.0
		var arm := BoxMesh.new()
		arm.size = Vector3(0.025, KURBEL, 0.012)
		st.append_from(arm, 0, Transform3D(Basis(), Vector3(0, richtung * KURBEL * 0.5, s * 0.075)))
		var pedal := BoxMesh.new()
		pedal.size = Vector3(0.09, 0.02, 0.08)
		st.append_from(pedal, 0, Transform3D(Basis(), Vector3(0, richtung * KURBEL, s * 0.12)))
	st.commit(netz)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.08, 0.08, 0.09)
	m.metallic = 0.6
	m.roughness = 0.4
	netz.surface_set_material(0, m)
	_kurbel = MeshInstance3D.new()
	_kurbel.mesh = netz
	_kurbel.position = _lager
	_kurbel.visibility_range_end = 80.0
	add_child(_kurbel)


## Jedes Bild: Kurbel nach dem Tempo (m/s, vorwaerts) drehen und nah an der Kamera die Beine
## auf die Pedale stellen.
func bewege(delta: float, tempo: float) -> void:
	if _helm_offen and figur != null and is_inside_tree():
		_setze_helm()
	if _kurbel == null:
		return
	_winkel = fmod(_winkel + maxf(tempo, 0.0) / maxf(_rad_radius, 0.2) / UEBERSETZUNG * delta, TAU)
	_kurbel.rotation.z = -_winkel
	if figur == null or not is_inside_tree():
		return
	var kamera := get_viewport().get_camera_3d()
	if kamera == null or kamera.global_position.distance_to(global_position) > TRETEN_BIS:
		return
	# Pedale: links oben bei Winkel 0, rechts gegenueber; vorwaerts ist +X.
	var kreis := Vector3(sin(_winkel), cos(_winkel), 0.0) * KURBEL
	var links := _lager + kreis + Vector3(0, 0.03, -0.12)
	var rechts := _lager - kreis + Vector3(0, 0.03, 0.12)
	var g := global_transform
	figur.tritt([g * links, g * rechts], (g.basis * Vector3.RIGHT).normalized(),
			(g.basis * Vector3.UP).normalized())
