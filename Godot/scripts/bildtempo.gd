extends RefCounted
## Beim Fahren kann die 3D-Ansicht bei länger hoher Bildzeit in Stufen
## skalieren. HUD und Karte werden stets in Fensterauflösung gezeichnet.
const STUFEN := [1.0, 0.88, 0.77, 0.68, 0.61]
var _stufe := 0
var _bilder := 0
var _langsame_bilder := 0
var _letztes_bild := 0
var _messbeginn := 0
var _schnelle_fenster := 0
var _voriger_modus: Viewport.Scaling3DMode
var _aktiv := false
var _schattenweite := 0.0
var _spiegelschritte := 0
var _kontaktschatten := true
var _schattenmodus: DirectionalLight3D.ShadowMode
var _detailgrenze := 1.0
var _schattenatlas := 2048
var _atlas_16_bit := true
var _schattenfilter := RenderingServer.SHADOW_QUALITY_SOFT_LOW
var _kleiner_atlas := false
var _verdeckung := true

func _setze_schattenatlas(klein: bool) -> void:
	if klein == _kleiner_atlas:
		return
	_kleiner_atlas = klein
	RenderingServer.directional_soft_shadow_filter_set_quality(mini(_schattenfilter,RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW) if klein else _schattenfilter)
	RenderingServer.directional_shadow_atlas_set_size(mini(1024,_schattenatlas) if klein else _schattenatlas, _atlas_16_bit)


func aktualisiere(port: Viewport, wetter: Wetter, faehrt: bool) -> void:
	if not faehrt:
		if _aktiv:
			port.use_occlusion_culling = _verdeckung
			if _stufe > 0:
				_setze_schattenatlas(false)
				port.scaling_3d_scale = 1.0
				port.scaling_3d_mode = _voriger_modus
				wetter.env.ssao_enabled = _kontaktschatten
				wetter.sonne.directional_shadow_mode = _schattenmodus
				port.mesh_lod_threshold = _detailgrenze
				wetter.sonne.directional_shadow_max_distance = _schattenweite
				wetter.env.ssr_max_steps = _spiegelschritte
			_aktiv = false
			_stufe = 0
		return
	var jetzt := Time.get_ticks_msec()
	if not _aktiv:
		if not is_equal_approx(port.scaling_3d_scale, 1.0) or DisplayServer.get_name() == "headless" or wetter.sonne == null:
			return
		_schattenatlas = ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size",2048)
		_schattenfilter = ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality",2)
		_atlas_16_bit = ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/16_bits",true)
		_verdeckung = port.use_occlusion_culling
		_kontaktschatten = wetter.env.ssao_enabled
		_schattenmodus = wetter.sonne.directional_shadow_mode
		_schattenweite = wetter.sonne.directional_shadow_max_distance
		_spiegelschritte = wetter.env.ssr_max_steps
		_detailgrenze = port.mesh_lod_threshold
		_voriger_modus = port.scaling_3d_mode
		_messbeginn = jetzt
		_letztes_bild = jetzt
		_langsame_bilder = 0
		_bilder = 0
		_schnelle_fenster = 0
		_aktiv = true
		return
	if jetzt - _letztes_bild > 33:
		_langsame_bilder += 1
	_letztes_bild = jetzt
	_bilder += 1
	var ms := jetzt - _messbeginn
	if ms < 1000:
		return
	var fps := _bilder * 1000.0 / ms
	var spaet := float(_langsame_bilder) / _bilder
	_langsame_bilder = 0
	_messbeginn = jetzt
	_bilder = 0
	_schnelle_fenster = _schnelle_fenster + 1 if fps > 45.0 and spaet < 0.02 else 0
	var ziel := _stufe
	if fps < 32.0 or spaet > 0.05:
		ziel = mini(_stufe + 1, STUFEN.size() - 1)
	elif _schnelle_fenster >= 9:
		ziel = maxi(_stufe - 1, 0)
	if ziel == _stufe:
		return
	_stufe = ziel
	# Während laufend neue Gebäude hinzukommen kostet der CPU-Verdeckungstest
	# mehr als das Zeichnen der übrig gebliebenen, entfernungsbegrenzten Netze.
	port.use_occlusion_culling = _verdeckung and ziel < 2
	_schnelle_fenster = 0
	port.scaling_3d_mode = _voriger_modus if ziel == 0 else Viewport.SCALING_3D_MODE_FSR
	port.scaling_3d_scale = STUFEN[ziel]
	_setze_schattenatlas(ziel >= 3)
	port.mesh_lod_threshold = _detailgrenze * (1.0 + 0.4 * ziel)
	wetter.sonne.directional_shadow_max_distance = _schattenweite * (1.0 - 0.15 * ziel)
	# Kurze Reflexionsstrahlen halten Wasser und nassen Asphalt in der
	# Fahransicht sichtbar. Auflösung und Schärfung laufen davon unabhängig.
	var spiegelbudget := mini(16, _spiegelschritte) if ziel >= 3 else roundi(_spiegelschritte * (1.0 - 0.17 * ziel))
	wetter.env.ssr_max_steps = maxi(1, spiegelbudget)

	# Ein Nahschatten-Pass entlastet die Fahrt bei weitem Blick über den Lech.
	wetter.env.ssao_enabled = _kontaktschatten and ziel < 2
	wetter.sonne.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if ziel >= 2 else _schattenmodus
