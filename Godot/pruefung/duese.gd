extends RefCounted

## In einer leeren Ebene die normale Steuerung unter reproduzierbaren
## Bedingungen durchlaufen. Der Pilot und die Landefläche gehören nur dem Test.
static func pruefe(welt: Node3D) -> Dictionary:
	var ort := Vector3(-400,750,40)
	var pruefstand := StaticBody3D.new()
	welt.add_child(pruefstand)
	pruefstand.global_position = ort-Vector3.UP
	var form := CollisionShape3D.new()
	var deck := BoxShape3D.new()
	deck.size = Vector3(1100,2,200)
	form.shape = deck
	pruefstand.add_child(form)
	var pilot := Node3D.new()
	pruefstand.add_child(pilot)
	var jet := preload("res://scripts/duese.gd").new()
	welt.add_child(jet)
	jet.set_physics_process(false)
	jet.setze_lage(ort,0.0)
	var baum := welt.get_tree()
	await baum.physics_frame
	var werte := {}
	werte.weihe_start = not jet.gesperrt_fuer_spieler() and jet.is_in_group("sonderfahrzeug") and jet._modelle.size()==4
	jet.setze_fahrer(pilot)
	jet.test_steuerung(0,0,1.0)
	for i in 90:
		jet._physics_process(1.0/60)
	werte.weihe_senkrecht = jet._flughoehe > 15.0 and absf(jet.position_jetzt().x-ort.x)<0.02 and not jet._fahrwerk.visible
	jet.test_steuerung(1.0,0,0)
	for i in 245:
		jet._physics_process(1.0/60)
	var spitze := jet.tempo
	werte.weihe_schneller = spitze>Sonderfahrzeug.HELI_TEMPO and jet.position_jetzt().x-ort.x>120
	werte.weihe_strahl = jet._dreher.rotation.z<0.03 and jet._heck.rotation.z<0.03 and jet._dauerton.stream.get_length()>0.9
	jet.test_steuerung(-1,0.55,0)
	for i in 36:
		jet._physics_process(1.0/60)
	werte.weihe_kurve = jet._roll < -0.2 and jet.position_jetzt().z<ort.z-1
	jet.test_steuerung(-1,0,-1)
	for i in 270:
		jet._physics_process(1.0/60)
	print("WEIHE Maximaltempo in der Probe ",spitze," m/s · Landeort ",jet.position_jetzt())
	werte.weihe_landung = jet._fahrwerk.visible and jet.tempo<0.1 and absf(jet.position_jetzt().y-ort.y)<0.02 and jet._dreher.rotation.z>1.5
	jet.free()
	pruefstand.free()
	return werte
