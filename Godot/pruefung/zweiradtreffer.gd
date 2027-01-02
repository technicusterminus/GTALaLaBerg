extends RefCounted
## Die Probefahrt nutzt eine eigene Fläche über der Stadt. Sie löst keine
## Fahndung beim Spieler aus. Nah- und Fernkamera bleiben unangetastet.
const Test := preload("res://scripts/zweiradtreffer.gd")
const Glas := preload("res://scripts/autoglas.gd")


static func _quer(rad: Verkehrsauto, p: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(p-Vector3.BACK*3.0,p+Vector3.BACK*3.0,17)
	return Glas.strahl(rad.get_world_3d().direct_space_state,q)


static func _gabel(m: Verkehrsauto) -> Vector3:
	var d: Array = Wagenmesh.Motorraeder.TYPEN[m.modell]
	var achse := Vector3(d[0]*0.5,d[1],0)
	var bruecke := Vector3(d[5]+0.055,d[2]-0.095,0)
	return m._netz.to_global(achse.lerp(bruecke,0.64))


static func pruefe(welt: Node) -> Dictionary:
	var baum := welt.get_tree()
	var platz := Node3D.new()
	welt.add_child(platz)
	platz.top_level = true
	var werte := {}
	var reihe: Array[Verkehrsauto] = []
	for name: String in ["fahrrad","motorrad","tourer","roller"]:
		var a := Verkehrsauto.new()
		a.modell = name
		var ort := Vector3(108+reihe.size()*9,831,66)
		a.weg.setze(PackedVector3Array([ort,ort+Vector3.RIGHT*100]),false)
		platz.add_child(a)
		a.set_physics_process(false)
		reihe.append(a)
	var wand := StaticBody3D.new()
	var form := CollisionShape3D.new()
	form.shape = BoxShape3D.new()
	wand.add_child(form)
	platz.add_child(wand)
	var auto := Auto.new()
	auto.freeze = true
	platz.add_child(auto)
	auto.set_physics_process(false)
	for i in 2: await baum.physics_frame
	for rad in reihe:
		var kopf := Test.kopf(rad._fahrer) if rad._fahrer!=null else Vector3.INF
		werte["zweirad_"+rad.modell] = kopf.is_finite() and _quer(rad,kopf).get("fahrerzone","")=="Kopf"
		if not werte["zweirad_"+rad.modell]:
			print("ZWEIRAD Kopf fehlt ",rad.modell," ",kopf)
			platz.free()
			return werte
	var m := reihe[1]
	var ziel := Test.kopf(m._fahrer)
	wand.global_position = ziel-Vector3.BACK*1.6
	auto.global_position = m.global_position+Vector3(0,0.3,auto.halbe_huelle.z+0.38)
	for i in 2: await baum.physics_frame
	werte.zweirad_wand = _quer(m,ziel).get("collider")==wand
	werte.zweirad_naeherung = m._radkontakt(auto,Vector3.FORWARD*12.0) \
			and not m._radkontakt(auto,Vector3.BACK*12.0) and not m._radkontakt(auto,Vector3.FORWARD)
	wand.free()
	auto.free()
	await baum.physics_frame
	var sk := m._fahrer._skelett
	var brust := Test.gelenk(sk,"Torso").lerp(Test.gelenk(sk,"Neck"),0.5)
	var hit := _quer(m,brust) if brust.is_finite() else {}
	werte.zweirad_koerper = hit.get("fahrerzone","")=="Koerper" and m.fahrertreffer(52.0,Vector3.BACK) \
			and m.fahrerleben==48.0 and m.leben==100.0 and not m.gestuerzt
	werte.zweirad_daneben = _quer(m,ziel+Vector3.UP).is_empty()
	var reifen: Vector3 = m._raeder[0].global_position+Vector3.RIGHT*m._lagen[0].w*0.94
	werte.zweirad_reifen = _quer(m,reifen).get("reifen",-1)==0
	# Der Fahrer verdeckt seitlich den Motor. Die Gabel liegt vor dem Knie.
	var rahmen := _quer(m,_gabel(m))
	werte.zweirad_rahmen = rahmen.has("rahmen") and not rahmen.has("reifen")
	if not werte.zweirad_reifen or not werte.zweirad_rahmen or not werte.zweirad_koerper:
		print("ZWEIRAD Rumpf ",hit," Rad ",_quer(m,reifen)," Rahmen ",rahmen)
	var vorher := m._fahrer
	m._geschwindigkeit = Vector3.RIGHT*8.0
	m.fahrertreffer(125.0,Vector3.BACK)
	werte.zweirad_sturz = m._fahrer==null and m.gestuerzt and m.fahrerleben==0.0 and m.leben==100.0 \
			and not m.weg.gueltig() and m._sturz.person==vorher and m._sturz.velocity.x>7.5 \
			and not m.fahrertreffer(52.0,Vector3.BACK)
	var kamera := Camera3D.new()
	platz.add_child(kamera)
	kamera.global_position = m.global_position+Vector3.BACK*40.0
	m._ersatz_fuer_zweirad(14.1,kamera)
	werte.zweirad_sicht = m.gestuerzt and m._fahrer==null
	kamera.rotation.y = PI
	m._ersatz_fuer_zweirad(1.1,kamera)
	werte.zweirad_neubesetzung = m._fahrer!=null and m._fahrer!=vorher and m.fahrerleben==100.0 \
			and not m.gestuerzt and m.weg.gueltig() and m.weg.ort!=m.weg.route[0]
	var alt := reihe[0]
	var ort := alt.position_jetzt()
	var id := Verkehrsauto.kreuzung_orte.size()+271
	alt.kreuzungen = PackedInt32Array([id])
	Verkehrsauto.kreuzung_autos[id] = [alt,alt]
	var verkehr := preload("res://scripts/b17_verkehr.gd").new()
	verkehr._uhr = 1.0
	verkehr._zug_uhr = 1.0
	verkehr._soll[alt] = 26.0
	var lebend := reihe[2]
	var vorher_ms := lebend.tempo_ms
	verkehr._soll[lebend] = vorher_ms+4.0
	alt.free()
	verkehr.regle(1.0/60.0,null)
	werte.zweirad_abmeldung = Verkehrsauto.kreuzung_autos[id].is_empty() and lebend.tempo_ms>vorher_ms \
			and Verkehrsauto.umgebung(ort,6.0).all(func(a): return is_instance_valid(a))
	Verkehrsauto.kreuzung_autos.erase(id)
	platz.free()
	return werte

## Für die isolierte Probefahrt ohne laufenden Spielstand. Der Empfänger
## prüft die wirklichen Meldungen der Handwaffe und der Splitterwirkung.
class Meldungen extends Node:
	var taten := 0
	var notrufe := 0

	func melde(tat: int) -> void:
		if tat==Schaden.Tat.PASSANT_BESCHOSSEN: taten += 1

	func schussmeldung(_ort: Vector3) -> void:
		notrufe += 1


static func pruefe_direkt(welt: Node) -> Dictionary:
	var platz := Node3D.new()
	welt.add_child(platz)
	platz.top_level = true
	var werte := {}
	var m := Verkehrsauto.new()
	m.modell = "motorrad"
	var ort := Vector3(80,812,55)
	m.weg.setze(PackedVector3Array([ort,ort+Vector3.RIGHT*100]),false)
	platz.add_child(m)
	m.set_physics_process(false)
	var post := Meldungen.new()
	platz.add_child(post)
	post.add_to_group("polizei")
	var halter := StaticBody3D.new()
	platz.add_child(halter)
	var w := Waffe.new()
	platz.add_child(w)
	for i in 2: await welt.get_tree().physics_frame
	var punkt: Vector3 = m._raeder[0].global_position+Vector3.RIGHT*m._lagen[0].w*0.94
	_schuss(w,halter,punkt)
	werte.zweirad_ein_reifen = m.loch[0] and not m.loch[1] and m.leben==100.0 and m.fahrerleben==100.0
	_schuss(w,halter,_gabel(m))
	var rest := m.leben
	werte.zweirad_nur_rahmen = rest<100.0 and m.fahrerleben==100.0 and post.taten==0
	var kopf := Test.kopf(m._fahrer)
	if kopf.is_finite(): _schuss(w,halter,kopf)
	werte.zweirad_nur_fahrer = m.leben==rest and m.fahrerleben==0.0 and m.gestuerzt
	werte.zweirad_meldung = post.taten==1 and post.notrufe==2
	var rad := Verkehrsauto.new()
	rad.modell = "fahrrad"
	var p := ort+Vector3.RIGHT*42.0
	rad.weg.setze(PackedVector3Array([p,p+Vector3.RIGHT*60]),false)
	platz.add_child(rad)
	rad.set_physics_process(false)
	var geschoss := preload("res://scripts/geschoss.gd").new()
	platz.add_child(geschoss)
	geschoss.set_physics_process(false)
	geschoss.wucht = 175
	geschoss.wucht_radius = 8.0
	for i in 2: await welt.get_tree().physics_frame
	geschoss._aufprall({"position":p+Vector3.UP*0.6,"normal":Vector3.UP,"collider":rad})
	for i in 23: await welt.get_tree().physics_frame
	werte.zweirad_druckwelle = rad.fahrerleben==0.0 and rad.leben==0.0 and rad.gestuerzt
	platz.free()
	return werte


static func _schuss(w: Waffe, halter: StaticBody3D, punkt: Vector3) -> void:
	var start := punkt-Vector3.BACK*3.0
	halter.global_position = start-Vector3.UP*1.35
	w._direkt(start,Vector3.BACK,halter)
