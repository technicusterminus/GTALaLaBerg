extends AnimatableBody3D
## Die Ellipsoide bleiben im gemeinsamen Netz. Kopf und Rumpf folgen den
## jeweiligen Bahnen und reagieren auf dieselben Treffer wie Fußgänger.
var leben := 100.0
var variante := 0
var seit := 0.0
var kopf := CollisionShape3D.new()


func _ready() -> void:
	sync_to_physics = false
	collision_mask = 0
	add_to_group("verletzbar")
	var kugel := SphereShape3D.new()
	kugel.radius = 0.13
	kopf.shape = kugel
	add_child(kopf)
	var rumpf := CollisionShape3D.new()
	var form := CapsuleShape3D.new()
	form.radius = 0.17
	form.height = 0.83
	rumpf.shape = form
	rumpf.rotation.x = PI * 0.5
	rumpf.position = Vector3(0,-0.05,0.12)
	add_child(rumpf)


func ist_ausgeschaltet() -> bool:
	return leben <= 0.0


func lebensanteil() -> float:
	return leben * 0.01


func verletze(schaden: float, _richtung: Vector3, _art: Schaden.Art) -> void:
	if ist_ausgeschaltet() or schaden <= 0.0:
		return
	leben = maxf(0.0,leben-schaden)
	if ist_ausgeschaltet():
		set_deferred("collision_layer",0)
		get_tree().call_group("welt","alarm",false,global_position)
