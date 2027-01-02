extends Node3D
const LEBENSDAUER := 8.0
const SCHWERKRAFT := 9.81
const Effekte := preload("res://scripts/effekte.gd")
const Druckwelle := preload("res://scripts/druckwelle.gd")
const Klaenge := preload("res://scripts/klaenge.gd")
var farbe := Color(1.0,0.64,0.22)
var radius := 0.06
var schwerkraft := 0.25
var wucht := 0.0
var wucht_radius := 0.0
var rauchspur := false
var halter: Node3D
var geschwindigkeit := Vector3.ZERO
var _alter := 0.0
var _ignoriere: Array[RID] = []

func abschiessen(richtung: Vector3, tempo: float) -> void:
	geschwindigkeit = richtung.normalized() * tempo
	if rauchspur:
		Effekte.spur(self)
		Klaenge.schleife(self,"Rakete",-1.0,7.0,140.0)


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
	if wucht>0.0: Druckwelle.zuende(get_tree(),treffer.position+treffer.normal*0.4,wucht,wucht_radius,[halter])
	var groesse := clampf(wucht_radius/8.0,0.45,1.35)
	if wucht_radius>0.0 and Effekte.explosion(get_tree(),treffer.position+treffer.normal*0.3,groesse):
		Effekte.blitz(get_tree(),treffer.position+treffer.normal*1.4,Color("ffb151"),19.0*groesse,30.0*groesse,0.55)
	else:
		Einschuss._funken(ziel,treffer.position,treffer.normal)
	get_tree().call_group("welt","zaehle_farbtreffer")
