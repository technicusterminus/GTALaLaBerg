extends MultiMeshInstance3D
## Kurze, getrennte Spuren der hinteren Reifen. Die Ringstraße liegt auf Höhe null.
const LIMIT := 840
var _ende := [Vector3.INF,Vector3.INF]
var _anzahl := 0


func _ready() -> void:
	var gummi := StandardMaterial3D.new()
	gummi.albedo_color = Color("252526")
	gummi.roughness = 0.88
	var band := PlaneMesh.new()
	band.size = Vector2(0.18,1.0)
	band.material = gummi
	multimesh = MultiMesh.new()
	multimesh.mesh = band
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.instance_count = LIMIT
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func absetzen() -> void:
	_ende.fill(Vector3.INF)


func zeichne(rad: VehicleWheel3D,seite: int) -> void:
	if not rad.is_in_contact():
		_ende[seite] = Vector3.INF
		return
	var p := rad.get_contact_point()
	if p.y>0.015 or p.y< -0.02:
		_ende[seite] = Vector3.INF
		return
	p.y = 0.021
	var alt: Vector3 = _ende[seite]
	var l := alt.distance_to(p)
	if l<0.08:
		return
	_ende[seite] = p
	if l>1.25:
		return
	var richtung := Basis.looking_at((p-alt).normalized())
	var b := richtung*Basis.from_scale(Vector3(1,1,l+0.026))
	multimesh.set_instance_transform(_anzahl%LIMIT,Transform3D(b,(p+alt)*0.5))
	_anzahl+=1
	multimesh.visible_instance_count = mini(LIMIT,_anzahl)
