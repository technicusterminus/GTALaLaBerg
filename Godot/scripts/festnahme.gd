extends CanvasLayer
## Erst nach dem ungestörten Griff endet die Flucht. Während der kurzen
## Übergabe bleibt die Spielkamera auf beiden Figuren. Die Blende deckt
## den Ortswechsel ab, auch wenn am Revier noch der Boden geladen wird.

const Haltung := preload("res://scripts/koerpersprache.gd")
const DAUER := 1.24
var _spieler: Spieler
var _beamter: Polizist
var _haende: Haltung
var _blende := ColorRect.new()
var _zeit := 0.0
var _frei := false
var _gier := 0.0
var _waffe := false


func beginne(s: Spieler, beamter: Polizist) -> void:
	_spieler = s
	_beamter = beamter
	layer = 90
	_blende.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blende.color = Color("080b11")
	_blende.modulate.a = 0.0
	add_child(_blende)
	_blende.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.in_gewahrsam = true
	s.gesperrt = true
	s.velocity = Vector3.ZERO
	s._zielt_bis = 0.0
	s.ducke(false)
	_waffe = s.waffe.visible
	s.waffe.hide()
	_gier = s._koerper.global_rotation.y
	if s._figur != null:
		s._figur.ziele_im_gehen(false)
		s._figur.spiele("Idle")
		for sk: Skeleton3D in s._figur.find_children("*", "Skeleton3D", true, false):
			_haende = Haltung.new()
			sk.add_child(_haende)
			_haende.haende = 1.0
			_haende.vorn = -s._koerper.global_basis.z
			break
	Schaden.rueckmeldung(get_tree(), "Polizei · Hände hoch!")


func weiter(delta: float) -> bool:
	_zeit += delta
	_blende.modulate.a = smoothstep(0.82, DAUER, _zeit)
	if is_instance_valid(_beamter):
		var weg := (_spieler.global_position - _beamter.global_position).slide(Vector3.UP)
		if weg.length_squared() > 0.001:
			var winkel := atan2(-weg.x, -weg.z)
			_beamter.global_rotation.y = winkel
			_spieler._koerper.global_rotation.y = lerp_angle(_gier, winkel, smoothstep(0.05, 0.58, _zeit))
		if is_instance_valid(_haende):
			_haende.vorn = -_spieler._koerper.global_basis.z
		var arm := _beamter._greifarm
		if arm != null and mini(arm.oben, mini(arm.unten, arm.hand)) >= 0:
			arm.active = true
			arm.ziel = _spieler.global_position + Vector3.UP * (_spieler.augenhoehe * 0.89) - _spieler._koerper.global_basis.x * 0.17
			arm.influence = smoothstep(0.27, 0.63, _zeit)
	return _zeit >= DAUER


func beende(abbruch := false) -> void:
	if is_instance_valid(_haende):
		_haende.active = false
		_haende.queue_free()
	if is_instance_valid(_spieler):
		_spieler.gesperrt = false
		_spieler.in_gewahrsam = false
		_spieler.waffe.visible = _waffe
	if abbruch:
		queue_free()
	else:
		_frei = true
		if is_instance_valid(_spieler) and _spieler._warte_boden:
			var einblendung := Label.new()
			einblendung.text = "Polizeiinspektion · Entlassung"
			einblendung.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			einblendung.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			einblendung.add_theme_font_size_override("font_size",23)
			_blende.add_child(einblendung)
			einblendung.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if not _frei or (is_instance_valid(_spieler) and _spieler._warte_boden):
		return
	_blende.modulate.a = move_toward(_blende.modulate.a, 0.0, delta * 2.8)
	if _blende.modulate.a == 0.0:
		queue_free()
