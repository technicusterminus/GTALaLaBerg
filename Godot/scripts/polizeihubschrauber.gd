class_name Polizeihubschrauber
extends Node3D
## Der Polizeihubschrauber ab vier Fahndungssternen (polizei.gd): fliegt von weit her ein,
## kreist dann in 35 m Hoehe um den Gesuchten, legt sich in die Kurve und haelt den
## Suchscheinwerfer auf ihn (nachts hell). Solange er freie Sicht hat, verliert die Polizei
## den Gesuchten nicht. Sinkt die Fahndung unter vier Sterne, steigt er weg und verschwindet.
## Modell: der Rettungshubschrauber (Tools/baue_hubschrauber.py) in Polizeiblau.

const KREIS := 45.0          ## Radius der Kreisbahn (m)
const HOEHE := 35.0          ## ueber dem Gesuchten (m)
const TEMPO := 24.0          ## Reisegeschwindigkeit (m/s)
const SICHT := 140.0         ## so weit sieht die Besatzung den Gesuchten (m)
const BLAU := Color(0.07, 0.18, 0.50)

var ziel: Node3D
var abziehen := false        ## true: steigt weg und loescht sich in 700 m Entfernung
var _rumpf := Node3D.new()
var _rotor := Node3D.new()
var _heck := Node3D.new()
var _licht := SpotLight3D.new()
var _kegel := MeshInstance3D.new()   ## sichtbarer Lichtstrahl (shader/lichtkegel.gdshader)
var _kegel_stoff := ShaderMaterial.new()
var _ton: AudioStreamPlayer3D
var _winkel := 0.0
var _geschw := Vector3.ZERO
var _sicht_frage := 0.0
var _sieht := false


func _ready() -> void:
	add_to_group("polizeihubschrauber")
	add_child(_rumpf)
	_rumpf.add_child(_rotor)
	_rumpf.add_child(_heck)
	_lade_modell()
	_licht.light_color = Color(0.92, 0.95, 1.0)
	_licht.spot_range = 120.0
	_licht.spot_angle = 9.0
	_licht.spot_attenuation = 0.6
	_licht.shadow_enabled = false
	_licht.position = Vector3(1.6, -0.6, 0)
	add_child(_licht)
	var form := CylinderMesh.new()
	form.top_radius = 0.02   # am Scheinwerfer fast ein Punkt (wird mit dem Radius skaliert)
	form.bottom_radius = 1.0
	form.height = 1.0
	form.cap_top = false
	form.cap_bottom = false
	form.radial_segments = 24
	form.rings = 1
	_kegel.mesh = form
	_kegel_stoff.shader = preload("res://shader/lichtkegel.gdshader")
	_kegel.material_override = _kegel_stoff
	_kegel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_kegel.visible = false
	add_child(_kegel)
	_ton = Ton.schleife(self, "SFX_Rotor", 6.0)
	if _ton != null:
		_ton.unit_size = 40.0
		_ton.max_distance = 700.0
		_ton.play()


func _lade_modell() -> void:
	var pfad := "res://daten/modelle/Heli_Rettung.glb"
	if not ResourceLoader.exists(pfad):
		# Ohne Modell ein schlichter Rumpf, damit Licht und Ton trotzdem stimmen.
		var k := MeshInstance3D.new()
		var b := CapsuleMesh.new()
		b.radius = 1.1
		b.height = 6.0
		k.mesh = b
		k.rotation.z = PI / 2.0
		_rumpf.add_child(k)
		return
	var szene := (load(pfad) as PackedScene).instantiate()
	for paar in [["Rumpf", _rumpf], ["Rotor", _rotor], ["Heckrotor", _heck]]:
		var teil := szene.find_child(String(paar[0]), true, false) as Node3D
		if teil == null:
			continue
		var wohin: Node3D = paar[1]
		if wohin != _rumpf:
			wohin.position = teil.position
		teil.owner = null
		teil.get_parent().remove_child(teil)
		teil.position = Vector3.ZERO if wohin != _rumpf else teil.position
		wohin.add_child(teil)
	szene.free()
	# Rettungsgelb wird Polizeiblau; Weiss, Glas und Lichter bleiben.
	for m: MeshInstance3D in _rumpf.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i)
			if mat is BaseMaterial3D and String(mat.resource_name).begins_with("Lack_Gelb"):
				var neu := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				neu.albedo_color = BLAU
				m.set_surface_override_material(i, neu)


## Sieht die Besatzung den Gesuchten (nah genug, kein Dach dazwischen)?
func sieht() -> bool:
	return _sieht and not abziehen


func _physics_process(delta: float) -> void:
	_rotor.rotate_y(delta * 28.0)
	_heck.rotate_z(delta * 40.0)
	var soll: Vector3
	if abziehen or not is_instance_valid(ziel):
		soll = global_position + Vector3(global_position.x, 0, global_position.z).normalized() * 60.0 \
				+ Vector3.UP * 25.0
		var mitte := ziel.global_position if is_instance_valid(ziel) else global_position
		if global_position.distance_to(mitte) > 700.0:
			queue_free()
			return
	else:
		var p := ziel.global_position
		var weg := Vector2(global_position.x - p.x, global_position.z - p.z)
		if weg.length() < KREIS * 1.6:
			_winkel += delta * TEMPO * 0.6 / KREIS
		else:
			_winkel = atan2(weg.y, weg.x)
		soll = p + Vector3(cos(_winkel) * KREIS, HOEHE, sin(_winkel) * KREIS)
	var richtung := soll - global_position
	var wunsch := richtung.limit_length(TEMPO)
	_geschw = _geschw.lerp(wunsch, minf(1.2 * delta, 1.0))
	global_position += _geschw * delta
	# Nase in Flugrichtung, in die Kurve geneigt, beim Beschleunigen nach vorn.
	var flach := Vector3(_geschw.x, 0, _geschw.z)
	if flach.length() > 0.5:
		var gier := -atan2(flach.z, flach.x)
		rotation.y = lerp_angle(rotation.y, gier, minf(2.0 * delta, 1.0))
	var quer := _geschw.cross(Vector3.UP).normalized()
	_rumpf.rotation.x = lerpf(_rumpf.rotation.x, clampf(-quer.dot(richtung.normalized()) * 0.25, -0.3, 0.3), delta)
	_rumpf.rotation.z = lerpf(_rumpf.rotation.z, -clampf(flach.length() / TEMPO, 0.0, 1.0) * 0.12, delta)
	_scheinwerfer(delta)


func _scheinwerfer(delta: float) -> void:
	if not is_instance_valid(ziel):
		_licht.visible = false
		return
	var p := ziel.global_position
	var nah := global_position.distance_to(p) < SICHT
	_licht.visible = nah and not abziehen
	if _licht.visible:
		_licht.look_at(p, Vector3.UP)
		_licht.light_energy = 1.5 + 14.0 * Wetter.nachtwert
	_strahl(p)
	_sicht_frage -= delta
	if _sicht_frage > 0.0:
		return
	_sicht_frage = 0.5
	_sieht = false
	if not nah or abziehen:
		return
	var frage := PhysicsRayQueryParameters3D.create(global_position, p + Vector3.UP * 1.2)
	frage.collision_mask = 1
	var treffer := get_world_3d().direct_space_state.intersect_ray(frage)
	_sieht = treffer.is_empty() or (treffer["position"] as Vector3).distance_to(p) < 3.0


## Der Lichtstrahl vom Scheinwerfer bis zum Boden beim Gesuchten; nur im Dunkeln zu sehen.
func _strahl(ziel_ort: Vector3) -> void:
	var sichtbar := _licht.visible and Wetter.nachtwert > 0.05
	_kegel.visible = sichtbar
	if not sichtbar:
		return
	var von := _licht.global_position
	var weg := ziel_ort - von
	var laenge := weg.length()
	if laenge < 1.0:
		_kegel.visible = false
		return
	# Der Zylinder steht auf Y: Y zeigt vom Boden zum Scheinwerfer (oben = UV.y 0).
	var hoch := -weg / laenge
	var quer := hoch.cross(Vector3.FORWARD if absf(hoch.y) > 0.99 else Vector3.UP).normalized()
	var tief := quer.cross(hoch)
	var radius := laenge * tan(deg_to_rad(_licht.spot_angle)) * 0.8
	_kegel.global_transform = Transform3D(Basis(quer * radius, hoch * laenge, tief * radius),
			von + weg * 0.5)
	_kegel_stoff.set_shader_parameter("staerke", 0.18 * Wetter.nachtwert)
