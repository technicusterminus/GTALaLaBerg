extends Node3D
var blick := Vector3.FORWARD
var _entfernung := 7.45
var _hoch := 2.67
var _sicht := 0
var _schnitt := true
var spur := preload("res://auto/reifenspur.gd").new()
var kontakt := MeshInstance3D.new()
@onready var auto = $Riedl26
@onready var kamera: Camera3D = $Kamera


func _enter_tree() -> void:
	var tasten := {"gas":[KEY_W,KEY_UP],"bremse":[KEY_S,KEY_DOWN],"links":[KEY_A,KEY_LEFT],
		"rechts":[KEY_D,KEY_RIGHT],"handbremse":[KEY_SPACE],"zuruecksetzen":[KEY_R],
		"ansicht":[KEY_V],"rueckblick":[KEY_C],"info":[KEY_H]}
	for aktion: String in tasten:
		if not InputMap.has_action(aktion):
			InputMap.add_action(aktion)
			for k in tasten[aktion]:
				var taste := InputEventKey.new()
				taste.physical_keycode = k
				InputMap.action_add_event(aktion,taste)


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	add_child(spur)
	auto.haftung_verloren.connect(_gummi)
	auto.instrumente.connect($Instrumente.anzeigen)
	auto.neu_aufgestellt.connect(_von_hinten)
	_von_hinten()
	var flaeche := PlaneMesh.new()
	flaeche.size = Vector2(3.35,6.45)
	var schatten := ShaderMaterial.new()
	schatten.shader = preload("res://auto/kontakt.gdshader")
	flaeche.material = schatten
	kontakt.mesh = flaeche
	kontakt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kontakt.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(kontakt)
	var args := OS.get_cmdline_user_args()
	if "--fahrprobe" in args or "--fpsmessung" in args:
		var messung = load("res://pruefung/fahrt.gd").new()
		add_child(messung)
		messung.start.call_deferred(self)


func _gummi(aktiv: bool, links: VehicleWheel3D, rechts: VehicleWheel3D) -> void:
	if aktiv:
		spur.zeichne(links,0)
		spur.zeichne(rechts,1)
	else:
		spur.absetzen()


func _von_hinten() -> void:
	spur.absetzen()
	blick = Vector3.FORWARD
	_schnitt = true


func _process(dt: float) -> void:
	if Input.is_action_just_pressed("ansicht"):
		_sicht = (_sicht+1)%3
	if Input.is_action_just_pressed("info"):
		$Instrumente.visible = not $Instrumente.visible
	var w: Transform3D = auto.get_global_transform_interpolated()
	var vor := -w.basis.z.slide(Vector3.UP).normalized()
	var v: Vector3 = auto.linear_velocity.slide(Vector3.UP)
	var schnell := smoothstep(4,34,v.length())
	kontakt.position = Vector3(w.origin.x,0.024,w.origin.z)
	kontakt.rotation.y = atan2(-vor.x,-vor.z)
	var ziel := vor
	if v.dot(vor)>2.0:
		ziel = vor.lerp(v.normalized(),schnell*0.34).normalized()
	if _schnitt or blick.dot(ziel)< -0.85:
		blick = ziel
		_schnitt = false
	blick = blick.slerp(ziel,1.0-exp(-dt*7.0)).normalized()
	var sicht := -blick if Input.is_action_pressed("rueckblick") else blick
	var abstand: float = [7.45,9.3,5.78][_sicht]
	var hoch: float = [2.67,4.35,1.78][_sicht]
	_entfernung = lerpf(_entfernung,abstand+schnell*0.61,1.0-exp(-dt*6))
	_hoch = lerpf(_hoch,hoch,1.0-exp(-dt*6))
	var fokus := w.origin+Vector3.UP*0.92
	var auge := w.origin-sicht*_entfernung+Vector3.UP*_hoch-sicht.cross(Vector3.UP)*0.82
	var q := PhysicsRayQueryParameters3D.create(fokus,auge,1,[auto.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		auge = hit.position+hit.normal*0.2
	kamera.global_position = auge
	kamera.fov = 52.0+schnell*7.0
	kamera.look_at(w.origin+Vector3.UP*1.03+sicht*3.1)
