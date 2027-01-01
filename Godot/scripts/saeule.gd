class_name Saeule
extends Node3D
## Nur die treffbaren Revierziele stehen in der Welt. Alle reinen Wegweiser
## zeichnet die Karte, ohne Geometrie auf den Straßen.

var _pfeiler := MeshInstance3D.new()
var _pfeiler_stoff := StandardMaterial3D.new()
var _koerper: StaticBody3D


## Die Signatur bleibt mit den bestehenden Revierdaten kompatibel.
static func neu(farbe: Color, _ring: float, hoehe: float, dicke: float,
		versatz := Vector3.ZERO, treffbar := false) -> Saeule:
	if not treffbar: return null
	var s := Saeule.new()
	s._baue(farbe,hoehe,dicke,versatz)
	return s


func _baue(farbe: Color, hoehe: float, dicke: float, versatz: Vector3) -> void:
	var pf := CylinderMesh.new()
	pf.top_radius = dicke / 2.0
	pf.bottom_radius = dicke / 2.0
	pf.height = hoehe
	_pfeiler.mesh = pf
	_pfeiler.position = versatz + Vector3(0, hoehe / 2.0, 0)
	_pfeiler_stoff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pfeiler_stoff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pfeiler.material_override = _pfeiler_stoff
	_pfeiler.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pfeiler)
	setze_farbe(farbe)

	_koerper = StaticBody3D.new()
	var form := CollisionShape3D.new()
	var zs := CylinderShape3D.new()
	zs.radius = dicke / 2.0
	zs.height = hoehe
	form.shape = zs
	_koerper.add_child(form)
	_koerper.position = _pfeiler.position
	add_child(_koerper)


func setze_farbe(farbe: Color) -> void:
	_pfeiler_stoff.albedo_color = Color(farbe.r, farbe.g, farbe.b, 0.35)


## Der Körper, den eine Farbkugel trifft.
func koerper() -> StaticBody3D:
	return _koerper


func zeige(an: bool) -> void:
	visible = an
	if _koerper != null:
		_koerper.collision_layer = 1 if an else 0
