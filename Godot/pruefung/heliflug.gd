extends RefCounted
## Kurzer Rundflug senkrecht über dem Klinikdach mit den regulären Aktionen.
## Die bestehende Absturzprüfung übernimmt danach den gelandeten Heli.


static func pruefe(welt) -> Dictionary:
	var werte := {"heli_bedienung": false, "heli_sinkflug_dosiert": false,
			"heli_sinkflug_aktiv": false, "heli_aufsetzen": false}
	var heli: Sonderfahrzeug = welt.hubschrauber
	if heli == null or welt.aktuelles_sonder != heli or not InputMap.has_action("heli_sinken"):
		return werte
	var baum: SceneTree = welt.get_tree()
	# Die Tastenbelegung wechselt im ersten Bild nach dem Einsteigen.
	await baum.process_frame
	await baum.process_frame
	var strg := false
	var links := false
	for ev in InputMap.action_get_events("heli_sinken"):
		if ev is InputEventKey and ev.physical_keycode == KEY_CTRL:
			strg = true
		if ev is InputEventJoypadMotion and ev.axis == JOY_AXIS_TRIGGER_LEFT and ev.axis_value > 0.0:
			links = true
	werte.heli_bedienung = strg and links and heli.steuerungstext().contains("Strg sinken") \
			and heli.flughinweis().contains("{heli_sinken}")
	var dach := heli.position_jetzt().y
	Input.action_press("springen")
	for i in 150:
		await baum.physics_frame
		if heli._flughoehe >= 10.0:
			break
	Input.action_release("springen")
	var oben := heli.position_jetzt().y - dach
	var gesperrt := not heli.aussteigen_hinweis().is_empty()
	Input.action_press("heli_sinken", 0.4)
	await baum.create_timer(0.6).timeout
	var teilweise := -heli._sinkflug
	Input.action_release("heli_sinken")
	await baum.create_timer(0.35).timeout
	var frei := -heli._sinkflug
	werte.heli_sinkflug_dosiert = oben > 9.5 and gesperrt and frei > 1.5 and teilweise > frei + 0.5
	Input.action_press("heli_sinken")
	var start := heli.position_jetzt().y
	await baum.create_timer(0.43).timeout
	var voll := -heli._sinkflug
	werte.heli_sinkflug_aktiv = voll > teilweise + 1.5 and start - heli.position_jetzt().y > 1.5
	var vorher := heli.position_jetzt().y
	var zuletzt := voll
	var sauber := true
	for i in 240:
		await baum.physics_frame
		var y := heli.position_jetzt().y
		sauber = sauber and y <= vorher + 0.005 and y >= dach - 0.015
		if heli._flughoehe < 0.01 and is_zero_approx(heli._sinkflug):
			break
		vorher = y
		zuletzt = -heli._sinkflug
	Input.action_release("heli_sinken")
	await baum.physics_frame
	werte.heli_aufsetzen = sauber and zuletzt <= 0.65 and is_zero_approx(heli._sinkflug) \
			and absf(heli.position_jetzt().y - dach) < 0.02 and heli.aussteigen_hinweis().is_empty()
	print("HELIFLUG Höhe %.2f m, sinken frei/teilweise/voll/kurz vor Kontakt %.2f/%.2f/%.2f/%.2f m/s" % [
			oben, frei, teilweise, voll, zuletzt])
	return werte
