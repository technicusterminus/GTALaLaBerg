extends Node3D
const LEBENSDAUER := 8.0
const SCHWERKRAFT := 9.81
var farbe := Color(1.0,0.64,0.22)
var radius := 0.06
var schwerkraft := 0.25
var wucht := 0.0
var wucht_radius := 0.0
var halter: Node3D
var geschwindigkeit := Vector3.ZERO
var _alter := 0.0
var _ignoriere: Array[RID] = []

func abschiessen(richtung: Vector3, tempo: float) -> void:
	geschwindigkeit = richtung.normalized() * tempo


## Die Kugeln einer Salve entstehen dicht nebeneinander und sollen sich nicht treffen.
func ignoriere(koerper: CollisionObject3D) -> void:
	_ignoriere.append(koerper.get_rid())


func _ready() -> void:
	var kugel := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	kugel.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = farbe
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	kugel.material_override = m
	kugel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(kugel)
	if halter is CollisionObject3D:
		_ignoriere.append((halter as CollisionObject3D).get_rid())


func _physics_process(delta: float) -> void:
	_alter += delta
	if _alter > LEBENSDAUER:
		queue_free()
		return
	geschwindigkeit.y -= SCHWERKRAFT * schwerkraft * delta
	var von := global_position
	var nach := von + geschwindigkeit * delta
	var abfrage := PhysicsRayQueryParameters3D.create(von, nach,17)
	abfrage.exclude = _ignoriere
	var treffer := get_world_3d().direct_space_state.intersect_ray(abfrage)
	if treffer.is_empty():
		global_position = nach
		return
	_aufprall(treffer)
	queue_free()


func _aufprall(treffer: Dictionary) -> void:
	var ziel: Node3D=treffer.collider
	if ziel.has_meta("parkplatz"):
		var park: Dictionary=ziel.get_meta("parkplatz")
		if not park.frei: ziel=ziel.get_parent().uebernehme_parker(park,false)
	_wirkung_im_umkreis(treffer.position)
	Einschuss._funken(ziel,treffer.position,treffer.normal)
	get_tree().call_group("welt","zaehle_farbtreffer")

func _wirkung_im_umkreis(ort: Vector3) -> void:
	var getroffen := 0
	for n: Node in get_tree().get_nodes_in_group("verletzbar"):
		if n == halter or not (n is Node3D):
			continue
		var weg: Vector3 = (n as Node3D).global_position - ort
		var abstand := weg.length()
		if abstand > wucht_radius:
			continue
		n.verletze(wucht * (1.0 - abstand / wucht_radius),
				weg / abstand if abstand > 0.01 else Vector3.UP, Schaden.Art.SPRENGUNG)
		getroffen += 1
	print("LALABERG_WUCHT radius=%.0fm getroffen=%d" % [wucht_radius, getroffen])
