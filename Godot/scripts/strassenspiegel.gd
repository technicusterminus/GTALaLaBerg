extends ReflectionProbe
## Eine gemeinsame Aufnahme für die ganze Straßenfront. Die Kamera kann
## schwenken, ohne dass Häuser hinter ihr aus dem Spiegelbild verschwinden.

const REICHWEITE := 24.0
const WECHSEL := 9.0
var _zuletzt := Vector3.INF
var _aufnahme := Vector3.INF
var _ruhig := 0
var _beginn := -100
var _uhr := -12.0
var _nass := -1.0


func _init() -> void:
	visible = false
	update_mode = ReflectionProbe.UPDATE_ONCE
	ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	enable_shadows = false
	box_projection = true
	size = Vector3(2*REICHWEITE,28,2*REICHWEITE)
	max_distance = 48.0
	cull_mask = 1
	intensity = 1.12


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("glasort",Vector4.ZERO)


func erneuere() -> void:
	if not _aufnahme.is_finite(): return
	# UPDATE_ONCE nimmt bei einer Ortsänderung erneut auf. Ein Zentimeter
	# versetzt die Sonde auch bei gleichbleibendem Standort und neuem Licht.
	global_position = _aufnahme + Vector3.UP * (0.01 if global_position == _aufnahme else 0.0)
	_beginn = Engine.get_frames_drawn()


func verfolge(kamera: Camera3D, uhr: float, nass: float) -> void:
	if kamera == null: return
	var ort := kamera.global_position
	var schritt := ort.distance_squared_to(_zuletzt)
	_zuletzt = ort
	_ruhig = mini(4,_ruhig+1) if schritt < 1.44 else 0
	var weg := ort.distance_squared_to(_aufnahme)
	var licht := absf(uhr-_uhr)>0.42 or absf(nass-_nass)>0.3
	# Bei schneller Durchfahrt keine sechs Ansichten am Stück nachladen.
	if _ruhig>=4 and (weg > WECHSEL*WECHSEL or licht):
		_aufnahme = ort
		_uhr = uhr
		_nass = nass
		erneuere()
		visible = true
	elif visible and weg > 32.0*32.0:
		visible = false
		_aufnahme = Vector3.INF
		RenderingServer.global_shader_parameter_set("glasort",Vector4.ZERO)
	if visible:
		# Erst das Nahbild einblenden, wenn alle Seiten und Filterstufen vorliegen.
		var faktor := smoothstep(13.0,22.0,float(Engine.get_frames_drawn()-_beginn))
		RenderingServer.global_shader_parameter_set("glasort",Vector4(_aufnahme.x,_aufnahme.y,_aufnahme.z,faktor))
