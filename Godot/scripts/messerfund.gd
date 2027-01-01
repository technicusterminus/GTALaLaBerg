extends Node3D
## Ein verlorenes Messer im äußersten Einkaufswagen, direkt von der Gehseite erreichbar.
const NAH := 1.26
var _messer: MeshInstance3D
var _hinweis: Label3D
var _zeit := 0.0


func _ready() -> void:
	var tasche := MeshInstance3D.new()
	var stoff := StandardMaterial3D.new()
	stoff.albedo_color = Color("#936340")
	stoff.roughness = 0.88
	var korb := BoxMesh.new()
	korb.size = Vector3(.43,.29,.34)
	korb.material = stoff
	tasche.mesh = korb
	tasche.position.y = .145
	tasche.visibility_range_end = 42
	add_child(tasche)
	for z: float in [-.135,.135]:
		var riemen := MeshInstance3D.new()
		var bogen := TorusMesh.new()
		bogen.inner_radius = .068
		bogen.outer_radius = .081
		bogen.rings = 12
		bogen.ring_segments = 5
		bogen.material = stoff
		riemen.mesh = bogen
		riemen.position = Vector3(0,.29,z)
		riemen.rotation.x = PI/2
		riemen.visibility_range_end = 25
		add_child(riemen)
	_messer = MeshInstance3D.new()
	_messer.mesh = preload("res://scripts/messermodell.gd").netz()
	_messer.position = Vector3(-.085,.309,.025)
	_messer.basis = Basis(Vector3.UP,Vector3.RIGHT,Vector3.FORWARD).rotated(Vector3.UP,.23)
	_messer.visibility_range_end = 27.0
	add_child(_messer)
	_hinweis = Label3D.new()
	_hinweis.text = "Messer  ·  Aufsammeln"
	_hinweis.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hinweis.font_size = 34
	_hinweis.pixel_size = .0032
	_hinweis.outline_size = 8
	_hinweis.position.y = .72
	_hinweis.hide()
	add_child(_hinweis)
	_abgleich()


func _abgleich() -> void:
	_messer.visible = not Konto.hat_waffe(Waffe.Art.MESSER)
	if not _messer.visible:
		_hinweis.hide()
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	_zeit -= delta
	if _zeit > 0.0: return
	_zeit = .15
	_abgleich()
	if not _messer.visible: return
	var welt := get_tree().current_scene
	if not welt or not "spieler" in welt: return
	var s := welt.get("spieler") as Spieler
	if not s or not s.kann_interagieren():
		_hinweis.hide()
		return
	var weg := s.global_position - global_position
	_hinweis.visible = weg.length_squared() < 4.5*4.5
	if _hinweis.visible: aufnehmen(s)


func aufnehmen(s: Spieler) -> bool:
	if not s.kann_interagieren() or Konto.hat_waffe(Waffe.Art.MESSER):
		return false
	var weg := s.global_position - global_position
	if absf(weg.y)>1.35 or Vector2(weg.x,weg.z).length() > NAH:
		return false
	var sicht := PhysicsRayQueryParameters3D.create(s.global_position+Vector3.UP*1.35,_messer.global_position,1,[s.get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(sicht).is_empty():
		return false
	Konto.gib_waffe(Waffe.Art.MESSER)
	_abgleich()
	Schaden.rueckmeldung(get_tree(),"Messer gefunden – im Waffenrad verfügbar")
	return true
