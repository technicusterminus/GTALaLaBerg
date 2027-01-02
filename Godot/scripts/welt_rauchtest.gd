extends "res://scripts/welt.gd"
## Der Rauchtest (godot -- --rauchtest): spielt die Welt automatisch durch und prueft jede
## Funktion mit LALABERG_PRUEFUNG-Zeilen. Getrennt von welt.gd, damit das Spiel selbst kurz
## bleibt; die Szene nutzt dieses Skript, das Spiel verhaelt sich ohne --rauchtest gleich.

func _pruefe(name: String, bedingung: bool) -> bool:
	print("LALABERG_PRUEFUNG %s ok=%s" % [name, bedingung])
	return bedingung


func _markt_fassaden() -> bool:
	var ort := Node3D.new()
	var viertel := Hartmannviertel.new()
	viertel._rewe(ort)
	viertel._pflegeschule(ort)
	viertel._kinderhaus(ort)
	var glas := 0
	var markt := ort.get_node("REWEMarktBreslauerStrasse")
	for teil in markt.get_children():
		if teil is MeshInstance3D and teil.material_override is ShaderMaterial and teil.material_override.shader==preload("res://shader/marktglas.gdshader"):
			glas += 1
	var bauteile := 0
	var schule := ort.get_node("BerufsfachschuleFuerPflege")
	for band: MultiMeshInstance3D in ort.find_children("*","MultiMeshInstance3D",true,false):
		if band.get_parent()==markt or schule.is_ancestor_of(band) or band.get_parent().name==&"KinderhausRoemerauterrasse":
			bauteile += band.multimesh.instance_count
	var koerper := schule.find_children("*","CollisionShape3D",true,false).size()
	ort.free()
	return glas==13 and bauteile==384 and koerper==4


## Laeuft nur mit --rauchtest: prueft die Spielsysteme der Reihe nach und beendet
## das Spiel mit Exit-Code 0, wenn alles stimmt.
# Eine kurze Partie am echten Standort. Die verzerrten Ärmel wurden erst
# nach mehreren hundert Posen sichtbar, das Startbild allein genügt nicht.
func _pruefe_ballhaltung(feld) -> bool:
	if feld == null or feld.figuren.size() != 2 or not feld.spiel.neu([], 1, 1, 1471):
		return false
	for takt in 600:
		feld.spiel.schritt(1.0 / 60.0)
		feld._bild(1.0 / 60.0)
		if takt % 10 != 9:
			continue
		var kugel: Transform3D = feld.ball.transform
		if not kugel.is_finite() or kugel.basis.get_scale().distance_to(Vector3.ONE) >= 0.00001:
			return false
		for person in feld.figuren:
			var sk: Skeleton3D = person._sk
			if sk == null or person._arme.size() != 2:
				return false
			for arm in person._arme:
				if arm.size() != 3 or arm.has(-1):
					return false
				for nr in arm:
					var pose := sk.get_bone_global_pose(nr)
					if not pose.is_finite() or pose.basis.get_scale().distance_to(Vector3.ONE) >= 0.002:
						return false
	return true


# Kurzer Schutz gegen den geschlossenen Altbau. Der vollständige Lauf
# mit echten Bewegungsaktionen und Bildern steht in pruefung/klinikbesuch.gd.
func _pruefe_klinikportal() -> bool:
	var portal = innen.klinik
	if not is_instance_valid(portal):
		return _pruefe("klinik_empfang", false)
	var empfang: Node3D = portal.get_node_or_null("Empfangshalle")
	var ok := _pruefe("klinik_empfang", is_instance_valid(empfang) and empfang.has_node("Anmeldung") and empfang.has_node("Empfangskraft"))
	var physik := get_world_3d().direct_space_state
	var vorne: Vector3 = portal.to_global(Vector3(0,0.2,-11.65))
	var drinnen: Vector3 = portal.to_global(Vector3(0,0.2,-2.30))
	ok = _pruefe("klinik_bereich",not portal.innen(vorne) and portal.innen(drinnen)) and ok
	var probe := PhysicsRayQueryParameters3D.create(drinnen+Vector3.UP,drinnen-Vector3.UP,1)
	var boden := physik.intersect_ray(probe)
	ok = _pruefe("klinik_anmeldung_boden",not boden.is_empty() and drinnen.distance_to(boden.position)<0.02) and ok
	probe.from = portal.to_global(Vector3(0,1.64,-6.18))
	probe.to = portal.to_global(Vector3(0,1.64,-2.10))
	probe.hit_from_inside = true
	ok = _pruefe("klinik_lichtraum",physik.intersect_ray(probe).is_empty()) and ok
	probe.from = portal.to_global(Vector3(0.52,1.44,-7.0))
	probe.to = portal.to_global(Vector3(0.52,1.44,-6.0))
	var glas := physik.intersect_ray(probe)
	ok = _pruefe("klinik_schiebetuer",not glas.is_empty() and glas.collider is AnimatableBody3D and is_zero_approx(portal.breite)) and ok
	var ort: Vector3 = portal.to_global(Vector3(0,0.20,-6.66))
	for i in 30:
		portal.aktualisieren(ort,ort,1.0/60)
	ok = _pruefe("klinik_oeffnung",portal.breite>=2.2) and ok
	for i in 90:
		portal.aktualisieren(drinnen,drinnen,1.0/60)
	ok = _pruefe("klinik_schliesst",is_zero_approx(portal.breite)) and ok
	return ok


func _rauchtest_ablauf() -> void:
	# Parallele Prüfläufe aus anderen Arbeitskopien teilen sich user://.
	# Nur in diesem Prozess das schon vom Konto getrennte Testkonto umleiten.
	if not _pruefe("testkonto", Konto._pruefung and Konto._pfad=="user://spielstand_test.json"):
		get_tree().quit(1)
		return
	var testdatei := _testdatei()
	Konto._pfad = testdatei
	# Wie beim Fotodurchlauf mehr Aufbauarbeit je Bild zulassen.
	fassaden.scheibe_us = 12000
	strassendetail.scheibe_us = 12000
	strassenschilder.scheibe_us = 12000
	var ok := true
	while auto == null:
		await get_tree().process_frame
	await get_tree().create_timer(6.0).timeout

	var fahrmaterial := preload("res://pruefung/fahrmaterial.gd").pruefe(stadt)
	for fall: String in fahrmaterial:
		ok = _pruefe("fahrmaterial_"+fall,fahrmaterial[fall]) and ok
	var fahrnetze := preload("res://pruefung/fahrnetze.gd").pruefe()
	fahrnetze.merge(await preload("res://pruefung/fahrnetze.gd").nachladen(self))
	for fall: String in fahrnetze:
		ok = _pruefe("fahrnetze_"+fall,fahrnetze[fall]) and ok
	var anfahrt := preload("res://scripts/startverkehr.gd").pruefe(verkehr)
	ok = _pruefe("anfahrten=%s" % [anfahrt],anfahrt.ok) and ok
	var fb = sued.bahn
	var zugwerte: Dictionary = preload("res://pruefung/zugtempo.gd").pruefe(self)
	for fall: String in zugwerte:
		ok = _pruefe("zug_"+fall,zugwerte[fall]) and ok
	var kai := Node3D.new()
	preload("res://scripts/lechrand.gd").baue(kai,Vector2i(-1,0))
	var lechsaum := kai.get_node_or_null("Lechkante") as MeshInstance3D
	ok = _pruefe("lechkante",lechsaum != null and lechsaum.mesh != null and lechsaum.mesh.get_aabb().size.z > 240 and kai.get_node_or_null("Uferbruchsteine") is MultiMeshInstance3D) and ok
	ok = _pruefe("lechkante_schwimmfrei",kai.find_children("*","CollisionObject3D",true,false).is_empty()) and ok
	kai.free()
	ok = _pruefe("zwei_bahnen",is_instance_valid(fb) and fb != bahn and bahn.linie == "RB 69" and bahn.bahnsteigseite == 1 and fb.bahnsteigseite == -1 and fb.wagen.size() == 2 and fb.tueren.size() == 8) and ok
	for zug in [bahn,fb]:
		var fest := 0
		var fluegel := 0
		for kopf in zug.wagen:
			for teil in kopf.get_children():
				if teil is MultiMeshInstance3D and teil.multimesh.mesh == zug._wuerfel and teil.visibility_range_end >= 410.0:
					fest += teil.multimesh.instance_count
		for tuer in zug.tueren:
			for blatt in tuer.blaetter:
				if blatt.get_parent() == tuer.wagen and blatt.get_child_count() == 6:
					fluegel += 1
		ok = _pruefe("zugteile_%s_%d" % [zug.linie.replace(" ","_"),fest],fest >= 200 and fluegel == 16) and ok
	if is_instance_valid(fb):
		ok = _pruefe("fuchstal_halte",fb.halte.size() == 4 and absf(fb.halte[1]-fb.halte[0]-5300)<2 and absf(fb.halte[3]-fb.halte[0]-7922.5)<1 and fb.halte[0]>=28 and fb.gleis.get_baked_length()-fb.halte[3]>=28) and ok
		ok = _pruefe("fuchstal_steige",fb.gruppen.size() == 2 and fb.gruppen[0].wartende.size() == 4 and fb._steige.size() == 4) and ok
	ok = _pruefe_klinikportal() and ok
	var leiter = innen.leiter
	ok = _pruefe("klinik_leiter",leiter.angebot(leiter.to_global(leiter.UNTEN)).contains("Dachleiter hoch") and leiter.angebot(leiter.to_global(leiter.OBEN)).contains("hinunter")) and ok
	ok = _pruefe("streetball_regeln",preload("res://pruefung/ballspiel.gd").pruefe()) and ok
	ok = _pruefe("streetball_eingaben",preload("res://pruefung/geraete.gd").pruefe()) and ok

	# Vom ersten Bild an alle acht Plätze, ohne Kauf oder Missionsfortschritt.
	var ausruestung := spieler.waffe
	var ursprung := ausruestung.art
	var varianten := {}
	for art in Waffe.NAMEN.size():
		ausruestung.setze_art(art)
		var unten := spieler._figur.halte_waffe(ausruestung, Vector3.ZERO) and spieler._figur.griff_sitzt(ausruestung)
		var angelegt := spieler._figur.halte_waffe(ausruestung, Vector3.FORWARD) and spieler._figur.griff_sitzt(ausruestung)
		ok = _pruefe("griff_%d" % art, unten and angelegt) and ok
		var form := ausruestung._ansicht.mesh
		var passt := form.get_surface_count()==2 and absf(form.get_aabb().position.z-ausruestung.Form.muendung(art).z)<.001
		ok = _pruefe("waffenform_%d" % art, passt and not varianten.has(form)) and ok
		varianten[form] = true
	var handgriff := spieler._figur._griff
	ok = _pruefe("fingergelenke", handgriff!=null and handgriff.abzug.size()==3 and handgriff.stuetzfinger.size()==15) and ok
	if handgriff!=null:
		var griffformen := {}
		for i in handgriff.stuetzfinger.size():
			if handgriff.schale[i].angle_to(handgriff.umfassen[i])>.05:
				var knochen := spieler._figur._hand_sk.get_bone_name(handgriff.stuetzfinger[i])
				griffformen[String(knochen).get_slice("_",0)] = true
		ok = _pruefe("stuetzgriffe", griffformen.size()==5 and handgriff.finger.size()==15) and ok
		var mitte := handgriff.abzug.find(handgriff.mittelglied)
		var winkel := handgriff.druck[mitte].angle_to(handgriff.am_abzug[handgriff.mittelglied]) if mitte>=0 else 0.0
		ok = _pruefe("abzugsweg",winkel>=.25 and winkel<=.35) and ok
	ausruestung.setze_art(ursprung)
	ok = _pruefe("markt_fassaden",_markt_fassaden()) and ok
	var glasprobe := Wetter.Strassenspiegel.new()
	ok = _pruefe("glas_aufnahme", glasprobe.box_projection and glasprobe.update_mode == ReflectionProbe.UPDATE_ONCE and not glasprobe.enable_shadows and glasprobe.max_distance <= 48.0 and glasprobe.max_distance >= 30.0 and glasprobe.size.x == 48.0 and glasprobe.ambient_mode == ReflectionProbe.AMBIENT_DISABLED) and ok
	glasprobe.free()
	var rahmen := Wagenmesh.netz(Color.WHITE,false,"fahrrad").surface_get_material(0) as ShaderMaterial
	var auto_lack := Wagenmesh.netz(Color.WHITE,false,"klein").surface_get_material(0) as ShaderMaterial
	ok = _pruefe("fahrzeugoberflaechen",rahmen!=null and rahmen.shader==Wagenmesh.ZWEIRAD_SHADER and rahmen.get_shader_parameter("ausschneiden")==true and auto_lack!=null and auto_lack.shader==Wagenmesh.AUTO_SHADER) and ok
	var altstand := Konto._spielstand({"waffen":513, "geld":123, "flags":{"katze":true}, "kapitel":4})
	ok = _pruefe("startinventar", Konto._stand.waffen == 255 and Konto._spielstand().waffen == 255) and ok
	ok = _pruefe("altinventar", altstand.waffen == 767 and altstand.geld == 123 and altstand.flags.katze and altstand.kapitel == 4) and ok
	for i in Waffe.NAMEN.size():
		ok = _pruefe("magazin_start_%d" % (i+1), Konto.hat_waffe(i) and ausruestung.magazin[i] == ausruestung.kapazitaet(i)) and ok

	# Stehen Spieler und Auto auf dem Boden, ist niemand durchgefallen?
	var p := spieler.global_position
	var steht := absf(p.y - _boden_y) < 15.0 and auto.global_position.y > _boden_y - 15.0
	var achse: Array = preload("res://strecke/gleisachse.json").data
	var schotter := stadt._material("Rail",[0.25,0.25,0.25],false,Vector2i(-1,1))
	var feld := schotter.get_shader_parameter("achse") as Texture2D
	ok = _pruefe("gleisprofil",feld != null and feld.get_width()==achse.size() and achse.size()==955 and absf(achse[322][0]+398.8)<0.2) and ok
	var hang: Dictionary = preload("res://scripts/rueckweg.gd").EINSCHNITT.data.S_N1_P1
	ok = _pruefe("gleisboeschung",hang.mesh["14"].art=="Rail" and hang.mesh["0"].art=="Gehweg" and hang.kollision.neu.size()%3==0 and hang.kollision.weg.size()>=500) and ok
	var bplan = preload("res://scripts/brueckenplan.gd")
	ok = _pruefe("bruecken_hoehe",absf(bplan.hoehe(Vector3(-53,1.9,-578.2))-3.93)<0.2 and bplan.hoehe(Vector3(-53,30,-578.2))==30.0) and ok
	ok = _pruefe("bruecken_vollzaehlig",bplan.fehlende({"id":"S_N1_N2"}).size()==1 and bplan.fehlende({"id":"S_P0_P2"}).size()==5 and bplan.fehlende({"id":"S_N1_N2","lechbruecken":[{"name":"SandauerBruecke"}]}).is_empty()) and ok
	# Wanddaten gelten nur mit der Kennung ihres Bodenpakets. Wird eines davon allein erneuert,
	# fehlen dem Sektor still die Wanddetails.
	var ungleich := []
	for e: Dictionary in stadt._eintraege.values():
		var id: String = e.id
		if not stadt._wandpakete.has(id):
			continue
		var paket := ResourceLoader.load("res://strecke/bodenpakete/%s.res" % id, "", ResourceLoader.CACHE_MODE_IGNORE)
		if paket == null or paket.get_meta("quelle","") != stadt._wandpakete[id].quelle or paket.get_meta("quelle","") != stadt.bodenquelle(e):
			ungleich.append(id)
	if not ungleich.is_empty():
		print("   Pakete ungleich: ", ungleich)
	ok = _pruefe("pakete_gleich",stadt._wandpakete.size()==30 and ungleich.is_empty()) and ok
	ok = _pruefe("steht", steht) and ok

	# Konto: gutschreiben, bezahlen, nicht ueberziehen.
	var geld0 := Konto.geld()
	Konto.gutschrift(100)
	var bezahlt := Konto.bezahle(30)
	var ueberzogen := Konto.bezahle(1000000)
	ok = _pruefe("konto", bezahlt and not ueberzogen and Konto.geld() == geld0 + 70) and ok

	ok = await _pruefe_spielcode() and ok
	var nah = get_node("/root/Nahkampf")
	nah._beginne(spieler,0)
	var haende_frei := not spieler.waffe.visible and not spieler.feuere_auf(spieler.global_position + Vector3.UP)
	nah._beende(spieler)
	ok = _pruefe("nahkampf_haende", haende_frei and spieler.waffe.visible and ausruestung.huelsen == null) and ok

	# Treffer: ein Passant und ein KI-Auto ohne Route stehen vor dem Spieler.
	var vorn := spieler.global_position + kamera.vorwaerts() * 8.0
	var passant := Passant.new()
	add_child(passant)
	passant.global_position = _boden(vorn)
	var wagen := Verkehrsauto.new()
	add_child(wagen)
	wagen.global_position = _boden(vorn + kamera.rechts() * 5.0)
	for i in 4:
		await get_tree().physics_frame
	spieler.feuere_auf(passant.global_position + Vector3(0, 1.0, 0))
	await get_tree().create_timer(1.0).timeout
	var fall = ausruestung.huelsen
	ok = _pruefe("huelse_erster_schuss", is_instance_valid(fall) and fall.anzahl == 1) and ok
	ok = _pruefe("treffer_passant", passant.leben < 100.0 and farbtreffer > 0) and ok
	ok = _pruefe("zielsicherheit", Konto.hole_wert(Konto.Wert.ZIELSICHERHEIT) > 0) and ok
	spieler.feuere_auf(wagen.global_position + Vector3(0, 0.8, 0))
	await get_tree().create_timer(1.0).timeout
	if is_instance_valid(fall):
		ok = _pruefe("huelse_abprall", fall.anzahl == 2 and fall.kontakte >= 2 and fall.klang.anzahl > 0) and ok
		fall.auswurf(Waffe.Art.RAKETENWERFER, spieler.global_position, Vector3.FORWARD, spieler)
		ok = _pruefe("rakete_ohne_huelse", fall.anzahl == 2) and ok
	ok = _pruefe("treffer_auto", wagen.leben < 100.0) and ok

	# Zusammenbruch: Krankenhaus, Leben voll, ein Viertel des Geldes weg.
	var vor_geld := Konto.geld()
	spieler.verletze(150.0, Vector3.UP, Schaden.Art.ANPRALL)
	for i in 10:
		await get_tree().physics_frame
	var am_klinikum := Vector2(spieler.global_position.x - Spieler.KLINIKUM.x,
			spieler.global_position.z - Spieler.KLINIKUM.z).length() < 15.0
	ok = _pruefe("krankenhaus", spieler.krankenhausbesuche == 1 and spieler.leben == 100.0
			and am_klinikum and Konto.geld() == vor_geld - vor_geld / 4) and ok

	# Fahndung: zwei Sterne, die Streife kommt, wer stehen bleibt, wird festgenommen.
	ok = await _pruefe_fahndung() and ok

	# Ampeln und Bremsen.
	ok = _pruefe_ampelplan() and ok
	ok = await _pruefe_bremsen() and ok

	# Auftraege, Laeden, Lackiererei und Reviere.
	ok = await _pruefe_wirtschaft() and ok

	# Panzer und Hubschrauber.
	ok = await _pruefe_sonder() and ok
	ok = _pruefe_flug_und_ufer() and ok

	# Farbdosen: fuenfzig gestellt, zehn einsammeln bringt den Staffelpreis.
	ok = _pruefe_dosen() and ok

	# Ueberholen: ein Wagen faehrt auf ein stehendes Hindernis zu und schert aus.
	ok = await _pruefe_ueberholen() and ok

	# Straßennetz im Osten: Streifen finden vom Hauptplatz zum Kreisverkehr und zurück.
	var platz := polizei._naechster_knoten(Vector3(-10.0, 8.0, 1.0))
	var kreisel := polizei._naechster_knoten(Vector3(425.0, 56.0, 138.0))
	ok = _pruefe("netz_osten", kreisel >= polizei.netz_alt and polizei._astar.get_id_path(platz, kreisel).size() > 20
			and polizei._astar.get_id_path(kreisel, platz).size() > 20) and ok

	# Hallen mit Toren und Dachkanten, Stadtmauer am echten Verlauf (Bayertor bis Sandauer Tor).
	ok = _pruefe("hallen_bauteile", hallendetail.gestellt.get("Tor",0) > 10 and hallendetail.gestellt.get("Attika",0) > 100
			and hallendetail.gestellt.get("Sockel",0) > 100) and ok
	ok = _pruefe("stadtmauer_verlauf", hallendetail.an_der_stadtmauer(Vector2(299.5,-147.5),0.5)
			and hallendetail.an_der_stadtmauer(Vector2(126.1,242.3),0.5) and not hallendetail.an_der_stadtmauer(Vector2.ZERO,20.0)) and ok

	# Häuser am Hang stehen auf ihrem Unterbau, und die Wege darunter bleiben befahrbar.
	var mauerwerk: Dictionary = unterbau.pruefe("S_P0_N1")
	print("UNTERBAU ",mauerwerk," Sektoren=",unterbau.stuecke.size())
	ok = _pruefe("unterbau_geschlossen", unterbau.stuecke.size() > 3 and mauerwerk.mauer > 20 and mauerwerk.loch == 0) and ok
	ok = _pruefe("unterbau_durchfahrt", mauerwerk.durchfahrt > 5 and mauerwerk.versperrt == 0) and ok

	# Freileitung am westlichen Stadtrand, sie läuft dort über eine Sektorgrenze.
	await _gehe_zu(Vector3(-1990.0, 30.0, 0.0))
	var leitung: Dictionary = await load("res://pruefung/freileitung.gd").pruefe(self)
	for merkmal in leitung:
		ok = _pruefe("leitung_" + merkmal, leitung[merkmal]) and ok

	# Kontakt-Einsatz: bei drei Sternen laufen Beamte los und nehmen fest.
	ok = await _pruefe_kontakt() and ok

	# Schiessbude: Runde starten, Scheiben treffen, auszahlen.
	ok = await _pruefe_bude() and ok

	# Radio: schaltet durch alle Sender und wieder aus.
	ok = _pruefe_radio() and ok

	# Karte und Menue.
	ok = await _pruefe_karte() and ok

	# Drehbuch: die ganze Hauptgeschichte im Zeitraffer, alle drei Enden.
	ok = await _pruefe_drehbuch() and ok

	# Steuerung: die Tasten wirken in die richtige Richtung (zu Fuss und im Wagen).
	ok = await _pruefe_steuerung() and ok

	await get_tree().create_timer(maxf(0.0, 22.0 - _rauch_zeit)).timeout
	ok = _pruefe("giebel=%d" % stadt.giebel_zahl, stadt.giebel_zahl >= 0) and ok
	# Die Datenbaeume stellt moebel.gd (Pruefung "baeume=" oben), nicht mehr baeume.gd.
	ok = _pruefe("gauben=%d" % stadt.gauben, stadt.gauben > 5) and ok
	ok = _pruefe("strassenmoebel=%s" % [strassenmoebel.gestellt], strassenmoebel.gestellt["baeume"] > 5
			and strassenmoebel.gestellt["buesche"] > 5) and ok
	# Laternen und Baeume (moebel.gd): am Start muessen um den Spieler herum welche stehen.
	ok = _pruefe("laternen=%d" % moebel.gesetzt, moebel.gesetzt > 20) and ok
	ok = _pruefe("baeume=%d" % moebel.baeume, moebel.baeume > 50) and ok
	var ki := verkehr.bewegung()
	ok = _pruefe("verkehr", ki > 1.0) and ok
	var knoten := verkehr.bewegung_knoten()
	ok = _pruefe("verkehr_knoten_bewegt=%.1f" % knoten, knoten > 1.0) and ok
	await _bild_am_ort()
	ok = _pruefe("lech_pegel", is_finite(spieler.wasser.pegel(Vector3(-232,0,88)))) and ok
	var sprung := Spieler.wassersprung(Vector3.RIGHT*0.2,false)
	ok = _pruefe("wassersprung",sprung.x>=3.0 and sprung.y>=6.4 and Spieler.wassersprung(Vector3.FORWARD,true).z < -sprung.x and Spieler.wassersprung(Vector3.ZERO,false).slide(Vector3.UP).is_zero_approx()) and ok
	ok = _pruefe("klinik_trocken", not is_finite(spieler.wasser.pegel(Spieler.KLINIKUM)) and not spieler.schwimmt) and ok
	ok = _pruefe("motorprofile", Auto.Technik.profil("city")[0] < Auto.Technik.profil("sport")[0]) and ok
	ok = _pruefe_fahrklang() and ok
	var griffwerte: Dictionary = await load("res://pruefung/fahrerzugriff.gd").pruefe(self)
	for merkmal in griffwerte:
		ok = _pruefe("fahrerzugriff_"+str(merkmal),griffwerte[merkmal]) and ok
	var sitzwerte: Dictionary = await load("res://pruefung/sitzreaktion.gd").pruefe(self)
	for merkmal in sitzwerte:
		ok = _pruefe(merkmal,sitzwerte[merkmal]) and ok
	ok = _pruefe_aussenkanten() and ok
	ok = _pruefe_stosskontakt() and ok
	var rest := Spieler.wandrest(Vector3(0.08,0,-0.06),Vector3(0.02,0,-0.02),Vector3.LEFT)
	ok = _pruefe("wand_nur_restweg",rest.is_equal_approx(Vector3(0,0,-0.04)) and Spieler.wandrest(Vector3.RIGHT,Vector3.ZERO,Vector3.LEFT)==Vector3.ZERO and Spieler.wandrest(Vector3.FORWARD,Vector3.FORWARD,Vector3.LEFT)==Vector3.ZERO) and ok
	ok = _pruefe_zaunabstand() and ok
	ok = _pruefe_erpfting() and ok
	var reifen := preload("res://scripts/fahrtechnik.gd")
	ok = _pruefe("lenken_ohne_pfeifen",reifen.reifenreibung(14.0,0.65,false,true)==0.0 and reifen.reifenreibung(3.0,3.0,true,true)==0.0 and reifen.reifenreibung(15.0,7.0,false,false)==0.0) and ok
	ok = _pruefe("drift_mit_reibung",reifen.reifenreibung(16.0,7.0,false,true)>0.8 and reifen.reifenreibung(16.0,0.0,true,true)>0.5) and ok
	ok = _pruefe("taxistand",is_instance_valid(flugplatztaxi) and flugplatztaxi.wagen.position_jetzt().distance_to(Spieler.KLINIKUM.slide(Vector3.UP)+Vector3.UP*28.6)<9.0) and ok
	ok = _pruefe("start_ohne_dialog",_freies_spiel(PackedStringArray(["--testkonto","--spielbeginn=frei"])) and not _freies_spiel(PackedStringArray())) and ok
	ok = _pruefe_zugfolge() and ok
	ok = _pruefe("ausrollen_druck", Auto.auslaufbremsung(14,0.0)<0.6 and Auto.auslaufbremsung(14,1.0)>2.0) and ok
	ok = _pruefe("vier_reifen", auto.reifen.size()==4 and auto.loch.size()==4) and ok
	ok = _pruefe("parkfelder", verkehr.geparkt>0 and not verkehr.parkfelder.is_empty()) and ok
	ok = _pruefe("parkhuellen", verkehr.parkhuellen_vollstaendig() and (Spieler.FUSS_MASKE & Verkehr.PARK_EBENE)!=0) and ok
	var vorheriger_zoom := hud.zoom
	hud.zoom=false
	var text_vorher := hud.hinweis
	hud.hinweis="F  einsteigen"
	hud.zoom=true
	var frei := hud.hinweis.is_empty()
	hud.zoom=false
	ok = _pruefe("fernrohr_frei",frei and hud.hinweis=="F  einsteigen") and ok
	hud.hinweis=text_vorher
	hud.zoom=vorheriger_zoom
	var rad := get_node("/root/Waffenrad")
	ok = _pruefe("rad_magazin",rad.munitionsstand(spieler.waffe,0)=="%d/12" % spieler.waffe.magazin[0]) and ok
	ok = _pruefe("waffen_auswahl", Waffe.NAMEN.size()==8 and Waffe.KAPAZITAET.min()>0 and Waffe.KENNZAHLEN.size()==8 and Waffe.KAPAZITAET.size()==8) and ok
	ok = _pruefe("waffen_plaetze", Waffe.NAMEN.slice(0,7) == ["Pistole","Maschinenpistole","Schrotflinte","Raketenwerfer","Präzisionsgewehr","Karabiner","Revolver"] and Waffe.Art.SCHNELLPISTOLE == 7) and ok
	ok = _pruefe("fernrohr_stufen", Kamera.BILDWINKEL == [23.0,13.0,7.0] and kamera.zoomstufe == Kamera.NORMALSTUFE) and ok
	var probe := Waffe.new()
	add_child(probe)
	probe.magazin[0] = 0
	probe.nachladen()
	var blockiert := probe.ladeende > 0 and not probe.feuern(spieler.global_position, Vector3.FORWARD, spieler)
	await get_tree().create_timer(1.3).timeout
	ok = _pruefe("nachladen", blockiert and probe.magazin[0] == probe.kapazitaet()) and ok
	probe.setze_art(Waffe.Art.SCHNELLPISTOLE)
	ok = _pruefe("schnellpistole", InputMap.has_action("waffe8") and probe.kapazitaet()==20 and probe._modell.has_node("Schnellpistole") and Waffe.KENNZAHLEN[probe.art].feuerrate < Waffe.KENNZAHLEN[0].feuerrate) and ok
	probe.queue_free()
	ok = _pruefe("haus_102_eingang", innen.angebot(Vector3(-1598.45,22,-49.48)).contains("102")) and ok
	ok = _pruefe("kirche_eingang", innen.angebot(innen.KIRCHE).contains("Himmelfahrt")) and ok
	ok = _pruefe("gehweg_parkhoehe", verkehr.ausgerichtet > 0) and ok
	var geplant := 0
	var profile := {}
	var getrennt := false
	for gast in verkehr.passanten:
		if gast.tagesplan != null:
			geplant += 1
			profile[gast.tagesplan.profil] = true
			getrennt = getrennt or gast.begleitung != null or not gast.is_in_group("stadtspaziergang")
	ok = _pruefe("alltag_plaene_%d" % geplant, geplant >= 100 and profile.size() == 4 and not getrennt) and ok
	var wegprobe := Wegfolger.new()
	wegprobe.setze(PackedVector3Array([Vector3.ZERO, Vector3(50,2,0), Vector3(100,2,0)]), false)
	var uhr := Wetter.new()
	var plan := preload("res://scripts/stadtalltag.gd").new(wegprobe, 1, uhr)
	uhr.stunde = 9.0
	plan.plane(wegprobe)
	var trocken := plan.eilfaktor()
	uhr.regen = 1.0
	ok = _pruefe("alltag_regen", plan.eilfaktor() > trocken and hauptplatz_leben.alltagsszene(9,1) != hauptplatz_leben.alltagsszene(9,0)) and ok
	wegprobe.bewege(plan.rest)
	plan.plane(wegprobe)
	ok = _pruefe("alltag_halt", plan.phase == 0 and plan.rest < 0.1) and ok
	ok = _pruefe("alltag_dienst", plan.im_dienst() and plan.antwort()==plan.ANTWORTEN[1]) and ok
	var vor_pause := wegprobe.ort
	uhr.stunde = 12.5
	plan.plane(wegprobe)
	ok = _pruefe("alltag_pause", plan.phase == 1 and wegprobe.ort == vor_pause and wegprobe.richtung == -1 and plan.rest > 1) and ok
	ok = _pruefe("alltag_dienstpause", not plan.im_dienst()) and ok
	wegprobe.bewege(plan.rest)
	uhr.stunde = 2.0
	plan.plane(wegprobe)
	wegprobe.bewege(plan.rest)
	ok = _pruefe("alltag_heim", plan.phase == 6 and absf(plan.position_auf_weg(wegprobe)-plan.ziele[6]) < 0.1) and ok
	uhr.free()
	ok = _pruefe_stadtstimmen() and ok
	var rand := stadt._material("Bordstein",[0.42,0.42,0.4],false,Vector2i(-2,1))
	ok = _pruefe("bordstein_kalk",rand.shader == preload("res://shader/bordstein.gdshader") and rand.get_shader_parameter("kalk")!=null) and ok
	var auswahl := preload("res://scripts/figurenwahl.gd").new()
	add_child(auswahl)
	auswahl.zeigen(spieler)
	var sport = innen.sport
	var sichtbar := spieler.visible
	ok = _pruefe("streetball_zugang",sport.nah(karte.BASKETBALL) and sport.oeffnen(auswahl) and sport.offen and not spieler.visible) and ok
	if sport.offen:
		ok = _pruefe("streetball_match",sport.starten() and sport.feld.spiel.feld.size()==2) and ok
		ok = _pruefe("streetball_proportionen",_pruefe_ballhaltung(sport.feld)) and ok
		sport.ausstieg()
		ok = _pruefe("streetball_ausstieg",get_tree().paused and auswahl.visible and spieler.visible == sichtbar and not sport.offen) and ok
	ok = _pruefe("vier_namen",auswahl.NAMEN == ["Susn","Tobi","Bini","Basti"] and auswahl.index == 0) and ok
	ok = _pruefe("susn_statur",spieler._figur.statur.x < 1.0 and spieler._figur.statur.y > 1.0 and is_equal_approx(spieler.augenhoehe,1.41)) and ok
	var rechts := InputEventKey.new()
	rechts.keycode = KEY_RIGHT
	rechts.pressed = true
	for i in 4:
		if i > 0:
			auswahl._input(rechts)
		await get_tree().process_frame
		var art_ok: bool = spieler._figur.mensch_name == ["Frau_jung","Mann_jung","Kind","Kind"][i]
		var form := spieler._spielform.shape as CapsuleShape3D
		ok = _pruefe("startfigur_"+auswahl.NAMEN[i],art_ok and is_equal_approx(form.height,auswahl.HOEHEN[i]) and is_equal_approx(kamera.hoehe,spieler.augenhoehe)) and ok
		ok = _pruefe("gesicht_"+auswahl.NAMEN[i],spieler._figur.spielergesicht_bereit()) and ok
	auswahl._input(rechts)
	ok = _pruefe("figuren_umlauf",auswahl.index == 0) and ok
	var start := InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_A
	start.pressed = true
	auswahl._input(start)
	ok = _pruefe("figur_bestaetigt",not get_tree().paused and Konto._stand.get("startfigur")=="Susn") and ok
	await get_tree().process_frame
	var mensch := spieler._figur
	mensch.spiele("Walk")
	mensch._anim.seek(mensch._anim.current_animation_length*0.37,true)
	mensch.spiele("Run")
	var schritt := mensch._anim.current_animation_position/mensch._anim.current_animation_length
	ok = _pruefe("schrittphase",absf(schritt-0.37)<0.02) and ok
	mensch.spiele("Idle")
	ok = _pruefe("gangwechsel",Figur.uebergang("Idle","Walk")<=0.18 and Figur.uebergang("Run","Idle")>=0.18 and Figur.uebergang("Run","Idle")<=0.24) and ok
	var pose := Figur.Strassenhaltung.new()
	ok = _pruefe("blickwinkel",Figur.Strassenhaltung.im_blickfeld(Vector3(1,0,-2)) and not Figur.Strassenhaltung.im_blickfeld(Vector3(0,0,1)) and not Figur.Strassenhaltung.im_blickfeld(Vector3(0,0,-5.1))) and ok
	pose._naechster_blick = INF
	for j in 60:
		pose.aktualisiere(1.0/60.0,1.0+j/60.0,mensch,"Idle",false)
	var last := absf(pose.standgewicht)
	for j in 36:
		pose.aktualisiere(1.0/60.0,2.0+j/60.0,mensch,"Walk",false)
	ok = _pruefe("standgewicht",last>0.01 and last<0.045 and absf(pose.standgewicht)<0.05*last) and ok
	pose.free()
	ok = _pruefe_annahme() and ok
	ok = (await _pruefe_haus()) and ok
	ok = (await _pruefe_schule()) and ok
	ok = _pruefe_ruhe() and ok
	ok = _pruefe("huelsen_abgebaut", is_instance_valid(fall) and fall.teile.is_empty() and not fall.is_physics_processing()) and ok
	ok = (await _pruefe_katharina()) and ok
	# Fehlt hier ein Umzug, laufen Gehende oder Wagen nur noch dort, wo sie zu Beginn verteilt wurden.
	# Kein Kurs darf mitten auf einer Hauptstraße enden, dort bliebe der Wagen auf der Spur stehen.
	ok = _pruefe("verkehr_kursenden",verkehrsnaehe._kurse.size()>200 and verkehrsnaehe._kurse.all(
			func(k: Dictionary) -> bool: return not k.has("offen") or k.klassen[-1]>1)) and ok
	ok = _pruefe("belebung_gehende=%d_wagen=%d" % [belebung.umgezogen, verkehrsnaehe.umgezogen],
			belebung.umgezogen > 20 and verkehrsnaehe.umgezogen > 5) and ok
	ok = _pruefe("testdatei_entfernt", Konto._pfad==testdatei and DirAccess.remove_absolute(testdatei)==OK) and ok
	Konto._pfad = ""
	print("LALABERG_RAUCHTEST ende pos=%s auto=%s ki_bewegt=%.1f fps=%d ok=%s" % [
		spieler.global_position, auto.global_position, ki,
		Engine.get_frames_per_second(), ok])
	get_tree().quit(0 if ok else 1)


## Nachts stehen Wahrzeichen im Licht von Bodenstrahlern: ein Bau neben dem Spieler bekommt
## Strahler auf Strassenhoehe, die nach oben auf ihn zeigen.
func _pruefe_anstrahlung() -> bool:
	var p := spieler.global_position
	anstrahlung.bauten.append([Vector2(p.x + 12.0, p.z), 20.0, 3.0, 3, Vector2.ZERO])
	anstrahlung.verteile(Vector2(p.x, p.z))
	var richtig := 0
	for s: SpotLight3D in anstrahlung.find_children("*", "SpotLight3D", false, false):
		if s.visible and s.global_position.distance_to(p + Vector3(12, 0, 0)) < 24.0 \
				and -s.global_basis.z.y > 0.3 and absf(s.global_position.y - p.y) < 6.0:
			richtig += 1
	anstrahlung.bauten.pop_back()
	print("LALABERG_ANSTRAHLUNG richtig=%d" % richtig)
	return _pruefe("anstrahlung", richtig == 3)


## Ein Verkehrswagen wird gesprengt: nach dem Brand fliegt er in die Luft, Truemmer fliegen,
## ein Brandfleck bleibt, das Bild bebt.
func _pruefe_explosion() -> bool:
	var opfer: Verkehrsauto = null
	for n in get_tree().get_nodes_in_group("verletzbar"):
		if n is Verkehrsauto and not n.ist_ausgeschaltet() \
				and n.global_position.distance_to(spieler.global_position) > 15.0:
			opfer = n
			break
	if opfer == null:
		return _pruefe("explosion", false)
	opfer.verletze(500.0, Vector3.RIGHT, Schaden.Art.SPRENGUNG)
	await get_tree().create_timer(4.6).timeout
	var truemmer := 0
	var flecken := 0
	for k in get_tree().current_scene.get_children():
		if k is RigidBody3D and k.collision_layer == 0:
			truemmer += 1
		elif k is Decal and k.size.x > 6.0:
			flecken += 1
	print("LALABERG_EXPLOSION truemmer=%d flecken=%d explodiert=%s" % [truemmer, flecken,
			opfer.has_meta("explodiert")])
	return _pruefe("explosion", truemmer >= 12 and flecken >= 1 and opfer.has_meta("explodiert"))


## Passanten sprechen ihre Saetze: der Dateiname aus Stimme und Satz trifft die Aufnahmen aus
## Tools/erzeuge_passantensprache.py (gleicher Hash in Python und GDScript, Umlaute inklusive).
func _pruefe_passantenstimme() -> bool:
	var fehlend := []
	for kat in ["mann_a", "mann_b", "frau_a", "frau_b", "senior", "seniorin", "kind", "jung"]:
		for satz in [Reaktionen.spruch("rempeln", 4), "Hörst du das Wehr heute?"]:
			if Passantenstimme._lade(Passantenstimme.datei(kat, satz)) == null:
				fehlend.append(kat + ":" + satz)
	var dauer := 0.0
	var klang := Passantenstimme._lade(Passantenstimme.datei("seniorin", "Au! Rüpel!"))
	if klang != null:
		dauer = klang.get_length()
	print("LALABERG_PASSANTENSTIMME fehlend=%s dauer=%.2f" % [fehlend, dauer])
	return _pruefe("passantenstimme", fehlend.is_empty() and dauer > 0.4 and dauer < 3.0)


func _pruefe_stadtstimmen() -> bool:
	const Stimme := preload("res://scripts/stadtstimme.gd")
	var gruss := Stimme.aufnahme("Servus!")
	var ok := _pruefe("stadtstimme_gruss", gruss != null and gruss.get_length() > 0.2 and gruss.get_length() < 0.96)
	var alle := Stimme._katalog.size() >= 239
	for text: String in Stimme._katalog:
		var klang := Stimme.aufnahme(text)
		if klang == null or klang.get_length() < 0.2:
			alle = false
			print("Stadtstimme fehlt bei ", text)
	ok = _pruefe("stadtstimmen_%d" % Stimme._katalog.size(), alle and Stimme._speicher.size() <= Stimme.MERKEN) and ok
	var gast := Passant.new()
	add_child(gast)
	# Die zwei Hörabstände werden innerhalb desselben Physikbilds geprüft.
	gast.sync_to_physics = false
	gast.global_position = get_viewport().get_camera_3d().global_position + Vector3.RIGHT
	gast.begegne(spieler, "Servus!", 1.0, "Wave")
	ok = _pruefe("stadtstimme_antwort", gast._stimme != null and gast._stimme.playing and gast._stimme.direkt) and ok
	gast.begegne(spieler, "", 1.0, "Idle")
	ok = _pruefe("stadtstimme_zuhoeren", gast._stimme != null and not gast._stimme.playing) and ok
	gast.sage("Jetzt geht’s heim.", 2.0)
	ok = _pruefe("stadtstimme_heimweg", gast._stimme != null and gast._stimme.playing and not gast._stimme.direkt) and ok
	gast.gespraech_beenden()
	ok = _pruefe("stadtstimme_ende", gast._stimme != null and not gast._stimme.playing) and ok
	gast.global_position += Vector3.RIGHT * 45.0
	gast.sage("Servus!", 1.0)
	ok = _pruefe("stadtstimme_hoerweite", gast._stimme != null and not gast._stimme.playing) and ok
	gast.free()
	return ok


## Radio: nach einem Autodiebstahl kommt die Eilmeldung, sonst Moderation, Werbung oder
## Nachrichten des Senders (wenn die Sprachdateien da sind).
func _pruefe_radiosprache() -> bool:
	var vorher := radio.nummer
	# Frühere Prüfungen (Panzerfahrt, Schüsse) haben selbst Meldungen ausgelöst; sie sperren Wiederholungen.
	print("LALABERG_RADIOSTAND wartet=%s gemeldet=%s kino=%s" % [radio._ereignis, radio._gemeldet, drehbuch.kino.laeuft()])
	radio._ereignis = ""
	radio._gemeldet.clear()
	radio.nummer = 3   # Lech
	radio.tat(Schaden.Tat.AUTO_GESTOHLEN)
	var eins := radio.waehle_zwischen()
	var zwei := radio.waehle_zwischen()
	# Eine Eilmeldung unterbricht den laufenden Titel, danach geht er an derselben Stelle weiter.
	radio.fahrt(true)
	if radio._zwischen:
		radio._fertig()
	var titel := radio._player.stream
	radio._player.seek(30.0)
	radio.ereignis("panzer")
	var zu_frueh := radio.unterbrich()
	radio._ereignis_zeit -= Radio.EREIGNIS_NACH
	radio.ereignis("panzer")   # derselbe Panzer darf die Meldung nicht hinausschieben
	var unterbrochen := radio.unterbrich() and radio._player.stream != titel
	var stelle := radio._titel_ab
	radio._fertig()
	var zurueck := radio._player.stream == titel and radio.laeuft() and stelle > 29.0
	radio.fahrt(false)
	radio.nummer = vorher
	print("LALABERG_RADIOSPRACHE gruppen=%d eins=%s zwei=%s" % [radio._sprache.size(),
			eins[0] if eins.size() == 2 else "-", zwei[0] if zwei.size() == 2 else "-"])
	if radio._sprache.is_empty():
		return _pruefe("radiosprache_ohne_dateien", false)
	var meldung_ok := _pruefe("radio_eilmeldung_unterbricht=%s_zurueck=%s" % [unterbrochen, zurueck],
			not zu_frueh and unterbrochen and zurueck and radio._sprache.size() == 13)
	return meldung_ok and _pruefe("radiosprache", eins.size() == 2 and eins[0] == "ereignis_autodiebstahl"
			and zwei.size() == 2 and zwei[0] in ["Lech_an", "alle_werbung", "alle_nachrichten"])


func _pruefe_dosen() -> bool:
	var vor_dosen := Konto.dosen()
	var vor_geld := Konto.geld()
	for i in 50:
		if Konto.dosen() >= 10:
			break
		farbdosen.sammle(i)
	var gesammelt := Konto.dosen() - vor_dosen
	var ok := _pruefe("dosen_gestellt=%d" % farbdosen.gestellt, farbdosen.gestellt == 50)
	return _pruefe("dosen_gesammelt=%d geld=%d" % [gesammelt, Konto.geld() - vor_geld],
			gesammelt >= 1 and Konto.geld() - vor_geld >= gesammelt * Farbdosen.PREIS) and ok


func _pruefe_ueberholen() -> bool:
	var start := spieler.global_position + Vector3(0, 40.0, 0)   # ueber der Stadt, ohne Verkehr
	var blocker := Verkehrsauto.new()
	add_child(blocker)
	blocker.setze_lage(start + Vector3(40, 0, 1.5), Vector3.RIGHT)
	var fahrer := Verkehrsauto.new()
	add_child(fahrer)
	fahrer.setze_lage(start, Vector3.RIGHT)
	# Eine Steigung darf weder den Vordermann verstecken noch den
	# Verkehr auf einer sechs Meter höheren Brücke einbeziehen.
	fahrer._blick = Vector3(1,.08,0).normalized()
	blocker.setze_lage(start + fahrer._blick*13.8, Vector3.RIGHT)
	var am_hang := Verkehrsbremse.hindernis_voraus(fahrer)==blocker
	blocker.setze_lage(start + fahrer._blick*8 + Vector3.UP*6, Vector3.RIGHT)
	var auf_bruecke := Verkehrsbremse.hindernis_voraus(fahrer)==null
	var abstand_ok := _pruefe("hindernis_am_hang",am_hang and auf_bruecke)
	fahrer.setze_lage(start, Vector3.RIGHT)
	blocker.setze_lage(start + Vector3(40, 0, 1.5), Vector3.RIGHT)
	fahrer.folge_weg(PackedVector3Array([start, start + Vector3(200, 0, 0)]), 40.0)
	var frist := 25.0
	while frist > 0.0 and fahrer.position_jetzt().x < start.x + 55.0:
		await get_tree().create_timer(0.25).timeout
		frist -= 0.25
	var vorbei := fahrer.position_jetzt().x > start.x + 55.0
	var ok := _pruefe("ueberholen_vorbei=%s_anzahl=%d" % [vorbei, fahrer.ueberholungen],
			vorbei and fahrer.ueberholungen >= 1)
	blocker.queue_free()
	fahrer.queue_free()
	return ok and abstand_ok


func _pruefe_aussenkanten() -> bool:
	const Rand := preload("res://scripts/kartenkante.gd")
	var frei := true
	var halt := true
	var ecken := true
	for i in Rand.AUSSEN.size():
		var a: Vector2 = Rand.AUSSEN[i-1]
		var b: Vector2 = Rand.AUSSEN[i]
		var n := (b-a).normalized().orthogonal()
		var mitte := (a+b)*0.5
		var hinaus := Vector3(n.x,0,n.y)
		var ort := Vector3(mitte.x,1,mitte.y)-hinaus*0.81
		var quer := Vector3(n.y,0,-n.x)*4.0
		var v := Rand.bremse(ort,hinaus*19.0+quer)
		halt = halt and v.dot(hinaus) < 0.1 and v.is_equal_approx(quer+hinaus*v.dot(hinaus))
		frei = frei and Rand.enthaelt(mitte-n) and not Rand.enthaelt(mitte+n)
		frei = frei and Rand.bremse(ort,-hinaus*5.0) == -hinaus*5.0
		var nach := (Rand.AUSSEN[(i+1)%Rand.AUSSEN.size()]-b).normalized().orthogonal()
		if (b-a).dot(nach)>0.0:
			var diagonal := Vector3(n.x+nach.x,0,n.y+nach.y)
			var anfahrt := Vector3(b.x,3,b.y)-diagonal*0.81
			var auslauf := Rand.bremse(anfahrt,diagonal*38.0+Vector3.UP)
			ecken = ecken and auslauf.distance_to(Vector3.UP)<0.14
	var offen := true
	for p in [Vector3(-2156,0,1900),Vector3(-1500,0,2180),Vector3(-940,0,2180),
			Vector3(-1355,0,3400),Vector3(-3120,0,2180),Vector3(-2929,0,6402),
			Vector3(-2165,0,46),Vector3(-2165,0,1326),Vector3(-2900,0,1780),Vector3(-2905,0,180)]:
		for v in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			offen = offen and Rand.bremse(p,v*12.0) == v*12.0
	var ok := _pruefe("kartenrand_auslauf",halt)
	ok = _pruefe("kartenrand_rueckweg",frei) and ok
	ok = _pruefe("kartenrand_ecken",ecken) and ok
	ok = _pruefe("kartenrand_anschluesse",offen) and ok
	ok = _pruefe("kartenrand_kulisse",sued.find_child("Horizontfläche*",false,false)!=null and sued.find_child("Lechlauf*",false,false)!=null) and ok
	# Amtliche Häuser hinter der Kante (Fuß plus 2,05 m) stehen auf dem Randgelände.
	var rand := preload("res://scripts/landschaftssaum.gd").new()
	rand.laden()
	var steht := true
	for fuss in [Vector3(-1498.5,16.03,-1500.5),Vector3(-896.5,13.71,-1406.3),Vector3(-294.9,0.07,-1550.8),
			Vector3(1094.7,51.77,-145.2),Vector3(1251.3,52.91,127.1),Vector3(381.9,16.28,3675.2)]:
		steht = steht and absf(rand._hoehe(Vector2(fuss.x,fuss.z))-fuss.y)<1.0
	ok = _pruefe("kartenrand_viertel",steht) and ok
	var belegt := true
	for ort in [Vector2(1296.6,-80.4),Vector2(-1578.2,-1415.7),Vector2(-218.9,-1359.5),Vector2(455.8,4029.4)]:
		belegt = belegt and rand._belag(ort).r < 0.5
	ok = _pruefe("kartenrand_strassen",belegt) and ok
	# Ein Keil von 5,1 bis 16,8 m Höhe muss zur 2,4 m dicken Platte werden, die Fahrbahn bleibt.
	var platte := [{"pos":PackedVector3Array([Vector3(105.1,5.1,-1492.4),Vector3(105.1,16.8,-1492.4)])}]
	preload("res://scripts/bodenschnitt.gd").autobahnbruecke({"id":"S_P0_N4","abschnitte":[{"a":"WandBeton"}]},platte)
	ok = _pruefe("kartenrand_autobahn",absf(platte[0].pos[0].y-14.4)<0.01 and absf(platte[0].pos[1].y-16.8)<0.01
			and sued.find_child("Autobahnpfeiler*",true,false)!=null) and ok
	return ok


func _pruefe_erpfting() -> bool:
	const Strasse := preload("res://scripts/erpftinger_strasse.gd")
	var daten := FileAccess.get_file_as_bytes("res://daten/sektoren/S_N4_P3.col")
	var boden: PackedVector3Array = stadt._zu_vec3(daten.to_float32_array())
	var frei := Strasse.durchfahrt({},[],boden)
	var ok := _pruefe("erpfting_fahrbahn",boden.size()>57 and boden.size()-frei.size()==57 and Strasse.durchfahrt({},[],frei)==frei)
	var flur := FileAccess.get_file_as_bytes("res://strecke/fuchstal/-2555_1780.bin").to_float32_array()
	if flur.size()<2601:
		return _pruefe("erpfting_flur",false)
	Strasse.anschliessen(Vector2i(-2555,1780),flur)
	# Die Naht bei X = −2165 verläuft zwischen den Stützstellen −2171 und −2163.
	var h := lerpf(flur[25*51+48],flur[25*51+49],0.75)
	return _pruefe("erpfting_anschluss",absf(h-43.39)<0.012) and ok


func _pruefe_zaunabstand() -> bool:
	const Abstand := preload("res://scripts/zaunabstand.gd")
	var raster := {}
	Gras._eintragen(raster,Vector3(2.94,1,-1),Vector3(3.2,1,-1),Vector3(2.94,1,1),Vector3.ZERO,true,false)
	Gras._eintragen(raster,Vector3(-4,1,3),Vector3(4,1,3),Vector3(0,1,6),Vector3.ZERO,false,true)
	var ende := Abstand.schneidet(raster,Vector3.UP,Vector3.LEFT) and Abstand.schneidet(raster,Vector3.UP,Vector3.RIGHT)
	var ok := _pruefe("zaun_fahrbahnende",ende)
	ok = _pruefe("zaun_gehweg",Abstand.schneidet(raster,Vector3(0,1,4),Vector3.RIGHT)) and ok
	ok = _pruefe("zaun_garten",not Abstand.schneidet(raster,Vector3(0,1,2),Vector3.RIGHT)) and ok
	return _pruefe("zaun_unter_bruecke",not Abstand.schneidet(raster,Vector3(0,-3,0),Vector3.RIGHT)) and ok


func _pruefe_stosskontakt() -> bool:
	var h := Vector3(0.9,0.5,2.1)
	var d := Vector3(0,0,-0.2)
	var ort := Vector3(0,-0.8,-2.55)
	var trifft := Spieler.stosskontakt(ort,h,d,0.35,1.8)
	var vorbei := not Spieler.stosskontakt(ort+Vector3.RIGHT*1.5,h,d,0.35,1.8)
	var oben := not Spieler.stosskontakt(ort+Vector3.UP*2.8,h,d,0.35,1.8)
	var fort := not Spieler.stosskontakt(ort,h,-d,0.35,1.8)
	var wurf := Spieler.wurftempo(16.0)
	var ok := _pruefe("kontakt_nur_im_fahrweg",trifft and vorbei and oben and fort)
	var knapp := Verkehrsbremse.fussgaengerbremse(0.4,14.0,14.0,1.0/60.0)
	var halt := Verkehrsbremse.fussgaengerbremse(0.03,14.0,0.1,1.0/60.0)
	ok = _pruefe("fussgaenger_bremsweg",knapp>0.97 and knapp<1.0 and halt==0.0) and ok
	return _pruefe("wurf_nach_tempo",wurf.x>7.0 and wurf.y>3.0 and Spieler.wurftempo(3.0).y<0.7) and ok


func _pruefe_zugfolge() -> bool:
	const Stil := preload("res://scripts/schwimmstil.gd")
	var rund := true
	for kurve in [Stil.BRUST_OBEN,Stil.BRUST_UNTEN,Stil.KRAUL_OBEN,Stil.KRAUL_UNTEN]:
		var start := Stil._kurve(kurve,0.0)
		rund = rund and start.distance_to(Stil._kurve(kurve,0.99999))<0.001
		for i in 120:
			var punkt := Stil._kurve(kurve,i/120.0)
			rund = rund and punkt.is_finite() and punkt.length()>0.2
	return _pruefe("schwimmzug_ohne_sprung",rund)


func _pruefe_kontakt() -> bool:
	# Der vorherige Helikopterflug kann auf einem Dach oder hinter einem Zaun enden.
	# Für den Laufkontakt starten beide Figuren auf derselben freien Platzfläche.
	await _gehe_zu(Vector3(-10.0, 8.5, 1.0))
	var mode := laeden.ort_von(Laeden.Ladenart.MODE)
	var mode_tuer := _boden(mode)
	var mode_offen := _pruefe("mode_pflaster", absf(mode_tuer.y - mode.y) < 0.3 and innen.angebot(mode_tuer).contains("Lech & Leinen"))
	var laden_ort := _pruefe("mode_laden",is_instance_valid(innen.modehaus) and not innen.angebot(mode_tuer).begins_with("E  ") and laeden._laeden[Laeden.Ladenart.MODE].marke == null)
	mode_offen = mode_offen and laden_ort
	var hocke := await _pruefe_hocke()
	var streife: Dictionary = await load("res://pruefung/streife.gd").pruefe(self)
	var einsatz: Dictionary = await load("res://pruefung/polizeieinsatz.gd").pruefe(self)
	var detail: Dictionary = await load("res://pruefung/strassendetail.gd").pruefe(self)
	var schilder: Dictionary = await load("res://pruefung/strassenschilder.gd").pruefe(self)
	var vor := polizei.festnahmen
	polizei.setze_sterne(3)
	# Den tatsächlichen Trefferpfad vor der unveränderten Kontaktprobe ausführen.
	var beamter:=Polizist.new()
	beamter.polizei=polizei
	add_child(beamter)
	beamter.global_position=spieler.global_position+Vector3.FORWARD
	var leben_vorher:=beamter.leben
	var kampf=get_node("/root/Nahkampf")
	var vorher=kampf.ziel
	kampf.ziel=beamter
	kampf._treffe(spieler,kampf.SCHLAEGE[0])
	kampf.ziel=vorher
	var getroffen:=_pruefe("polizei_nahkampf",beamter.leben<leben_vorher and beamter._griff==0.0)
	# Bricht die Prüfung mit einem Skriptfehler ab, fehlen ihre letzten Werte.
	getroffen = _pruefe("einsatz_vollstaendig", einsatz.has("stand") and einsatz.has("beschuss")) and getroffen
	for merkmal in einsatz:
		getroffen = _pruefe("einsatz_" + merkmal, einsatz[merkmal]) and getroffen
	for merkmal in detail:
		getroffen = _pruefe("detail_" + merkmal, detail[merkmal]) and getroffen
	for merkmal in schilder:
		getroffen = _pruefe("schilder_" + merkmal, schilder[merkmal]) and getroffen
	for merkmal in streife:
		getroffen = _pruefe("streife_" + merkmal, streife[merkmal]) and getroffen
	getroffen = mode_offen and hocke and getroffen
	beamter.queue_free()
	var p := Polizist.new()
	p.polizei = polizei
	add_child(p)
	p.global_position = _boden(spieler.global_position + Vector3(5, 0, 0)) + Vector3(0, 0.3, 0)
	var frist := 6.0
	while polizei.festnahmen == vor and frist > 0.0:
		await get_tree().create_timer(0.25).timeout
		frist -= 0.25
	var ok := _pruefe("kontakt_festnahme=%d" % (polizei.festnahmen - vor),
			polizei.festnahmen == vor + 1 and polizei.hole_sterne() == 0)
	await get_tree().create_timer(1.0).timeout
	return ok and getroffen


## Eine echte Kugel aus der Pistole, vom Stand aus auf eine hochstehende Scheibe.
## Frueher gekaufte Waffen streuen weiter als die Scheibe gross ist: hier zaehlt die Pistole.
func _pruefe_bude_schuss() -> bool:
	var vorige: int = spieler.waffe.art
	spieler.waehle_waffe(Waffe.Art.PISTOLE)
	spieler.global_position = _boden(schiessbude.stand()) + Vector3(0, 0.3, 0)
	schiessbude.test_oben = true
	schiessbude.starte()
	var frist := 6.0
	while schiessbude.hochstehende().is_empty() and frist > 0.0:
		await get_tree().create_timer(0.1).timeout
		frist -= 0.1
	var versuche := 0
	while schiessbude.treffer_runde == 0 and versuche < 8 and schiessbude.laeuft:
		var oben := schiessbude.hochstehende()
		if not oben.is_empty():
			spieler.feuere_auf(oben[0].global_position)
			versuche += 1
		# Physikschritte statt Zeit: im Render-Lauf mit Schatten laeuft das Spiel mit 1 bis 2
		# Bildern je Sekunde, die Kugel braucht aber ihre Schritte, um anzukommen.
		for i in 40:
			await get_tree().physics_frame
	var treffer := schiessbude.treffer_runde
	schiessbude.test_oben = false
	schiessbude.beende()
	spieler.waehle_waffe(vorige)
	return _pruefe("bude_echter_schuss_treffer=%d_versuche=%d" % [treffer, versuche], treffer >= 1)


func _pruefe_bude() -> bool:
	var echt := await _pruefe_bude_schuss()
	var gestartet := schiessbude.starte()
	var frist := 6.0
	while schiessbude.hochstehende().is_empty() and frist > 0.0:
		await get_tree().create_timer(0.1).timeout
		frist -= 0.1
	var oben := schiessbude.hochstehende()
	for k in oben:
		schiessbude.treffer(k)
	var treffer := schiessbude.treffer_runde
	# Geld unmittelbar vor und nach dem Abschluss: dazwischen kann nichts anderes buchen.
	var geld0 := Konto.geld()
	schiessbude.beende()
	var lohn := Konto.geld() - geld0
	return _pruefe("bude_start=%s_treffer=%d_lohn=%d" % [gestartet, treffer, lohn],
			gestartet and treffer >= 1 and lohn == treffer * Schiessbude.PREIS
			and Konto.beste_bude() >= treffer) and echt


func _pruefe_radio() -> bool:
	radio._begruessung.clear()
	# Frische Sitzung einschließlich Wiederholungsschutz. Die vorangehenden
	# Fahrzeugtests haben bereits den Standardsender eingeschaltet.
	radio._zuletzt.clear()
	radio.nummer = 0
	radio.fahrt(true)
	radio.weiter()
	var an := radio.laeuft()
	var ansagen := radio._zwischen and str(radio._player.stream.get_meta("datei", "")) == "Elektronische-Nachtfahrt_an_3e02.ogg"
	if radio._zwischen:
		radio._fertig()
	var erster := radio.sender_name()
	var nachtstueck := radio._player.stream == Radio.LECH_BEI_NACHT and radio._player.stream.get_length() > 140
	var sender_ok := Konto.sender() == Radio.NACHTFAHRT
	for name_soll: String in ["Blasmusik","Klassik","Lech","Aus"]:
		radio.weiter()
		sender_ok = sender_ok and radio.sender_name() == name_soll
		if name_soll != "Aus":
			var datei: String = name_soll + "_an_" + Radio.EINSTIEG[radio.nummer-1] + ".ogg"
			ansagen = ansagen and radio.laeuft() and radio._zwischen and str(radio._player.stream.get_meta("datei", "")) == datei
	sender_ok = _pruefe("radiostart_vier_moderationen", ansagen) and sender_ok
	var aus := not radio.laeuft() and radio.nummer == 0
	radio.fahrt(false)
	return _pruefe("radio_%s_laeuft=%s_aus=%s" % [erster, an, aus],
			erster == "Elektronische Nachtfahrt" and nachtstueck and sender_ok and an and aus)


func _pruefe_karte() -> bool:
	var ok := _pruefe("karte_geladen", karte.hat_karte())
	var p := karte.bild_punkt(spieler.global_position)
	ok = _pruefe("karte_spieler_im_bild=%s" % p, p.x > 0.0 and p.y > 0.0 and p.x < 1043.0
			and p.y < 1113.0) and ok
	karte.oeffne_menue()
	await get_tree().process_frame
	var pausiert := get_tree().paused and karte.menue_offen
	karte.schliesse_menue()
	await get_tree().process_frame
	ok = _pruefe("menue_pausiert", pausiert and not get_tree().paused) and ok
	karte.schalte_vollkarte(true)
	await get_tree().process_frame
	var voll := karte.voll and get_tree().paused
	var alte_marke:Vector3=karte.markierung
	var rand:Vector2=karte._kartenrahmen().end
	karte._setze_marke(rand)
	ok = _pruefe("karte_atlasrand",karte.markierung.is_finite() and karte._auf_vollkarte(karte.markierung).distance_to(rand)<1.5) and ok
	karte._setze_marke(karte._auf_vollkarte(karte.BASKETBALL)+Vector2.RIGHT*6.0)
	ok = _pruefe("karte_streetball",karte.markierung.is_finite() and karte._auf_vollkarte(karte.markierung).distance_to(karte._auf_vollkarte(karte.BASKETBALL))<0.1) and ok
	karte.markierung=alte_marke
	karte.schalte_vollkarte(false)
	await get_tree().process_frame
	return _pruefe("vollkarte", voll and not get_tree().paused) and ok


## Mit --bildort=<Ortsname> steht am Ende ein Bild von diesem Ort (nur fuer Screenshots).
func _bild_am_ort() -> void:
	if _bildpfad.is_empty():
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bildpunkt="):
			# --bildpunkt=stand_x,stand_z,ziel_x,ziel_y,ziel_z: Nahaufnahme eines Details.
			var w := arg.substr(12).split_floats(",")
			var stand := _boden(Vector3(w[0], 0.0, w[1]))
			get_tree().call_group("welt", "versetze_spieler", stand)
			var blick := Vector3(w[2], w[3], w[4]) - (stand + Vector3(0, 1.7, 0))
			kamera.yaw = atan2(-blick.x, -blick.z)
			kamera.pitch = clampf(atan2(blick.y, Vector2(blick.x, blick.z).length()), -1.2, 1.2)
			await get_tree().create_timer(14.0).timeout
			_bild("punkt")
		if arg.begins_with("--bildort="):
			var name := arg.substr(10)
			var ziel := Orte.mitte(name)
			# Aus 24 m Abstand auf den Ort schauen, nicht mitten hinein.
			# Vom Hauptplatz her, wenn der Ort daran liegt (Rathaus, Schmalzturm), sonst von Sueden.
			var platz := Orte.mitte("Hauptplatz")
			var her := Vector3(0, 0, 1)
			if Vector2(ziel.x - platz.x, ziel.z - platz.z).length() < 120.0 \
					and Vector2(ziel.x - platz.x, ziel.z - platz.z).length() > 5.0:
				her = Vector3(platz.x - ziel.x, 0, platz.z - ziel.z).normalized()
			var stand := polizei.naechster_punkt(ziel + her * 30.0)
			get_tree().call_group("welt", "versetze_spieler", stand)
			var blick := ziel - stand
			kamera.yaw = atan2(-blick.x, -blick.z)
			kamera.pitch = -0.08
			await get_tree().create_timer(14.0).timeout
			_bild("ort")


func _pruefe_sonder() -> bool:
	var ok := _pruefe("sonder_da", panzer != null and hubschrauber != null)
	if panzer == null or hubschrauber == null:
		return false
	# --- Panzer: ohne Zuendschluessel verschlossen, dann fahren und feuern
	await _gehe_zu(panzer.position_jetzt() + Vector3(0, 0, 6))
	if not Konto.hat_fund(Konto.Fund.ZUENDUNG):
		_einsteigen()
		ok = _pruefe("panzer_verschlossen", aktuelles_sonder == null) and ok
	Konto.gib_fund(Konto.Fund.ZUENDUNG)
	_einsteigen()
	ok = _pruefe("panzer_eingestiegen", aktuelles_sonder == panzer) and ok
	var start := panzer.position_jetzt()
	panzer.test_steuerung(1.0, 0.0, 0.0)
	await get_tree().create_timer(3.0).timeout
	var weg := panzer.position_jetzt().distance_to(start)
	ok = _pruefe("panzer_faehrt weg=%.1f kmh=%.0f" % [weg, panzer.tempo_kmh()],
			weg > 5.0 and panzer.tempo_kmh() > 10.0) and ok
	var vor := farbtreffer
	ok = _pruefe("kanone_feuert", panzer.feuern()) and ok
	await get_tree().create_timer(0.4).timeout
	_bild("panzer")
	ok = _pruefe("kanone_laedt", not panzer.feuern()) and ok
	await get_tree().create_timer(6.0).timeout
	ok = _pruefe("kanone_trifft", farbtreffer > vor) and ok
	var leben := panzer.leben
	panzer.verletze(100.0, Vector3.UP, Schaden.Art.ANPRALL)
	ok = _pruefe("panzer_farbe_prallt_ab", is_equal_approx(panzer.leben, leben - 12.0)) and ok
	panzer.test_steuerung(0.0, 0.0, 0.0)
	panzer.verletze(700.0, Vector3.UP, Schaden.Art.SPRENGUNG)
	ok = _pruefe("panzer_kaputt", panzer.ist_ausgeschaltet()) and ok
	var frist := 8.0
	while aktuelles_sonder != null and frist > 0.0:
		await get_tree().create_timer(0.25).timeout
		frist -= 0.25
	ok = _pruefe("panzer_fahrer_steigt_aus", aktuelles_sonder == null) and ok

	# --- Hubschrauber: steigen, fliegen, abstuerzen
	await _gehe_zu(hubschrauber.position_jetzt() + Vector3(0, 0, 5))
	var abstand := hubschrauber.position_jetzt().distance_to(spieler.global_position)
	ok = _pruefe("rettungsheli_ohne_schluessel",not hubschrauber.gesperrt_fuer_spieler()) and ok
	_einsteigen()
	ok = _pruefe("heli_eingestiegen abstand=%.1f heli=%s figur=%s" % [
			abstand, hubschrauber.position_jetzt(), spieler.global_position],
			aktuelles_sonder == hubschrauber) and ok
	var flugwerte: Dictionary = await load("res://pruefung/heliflug.gd").pruefe(self)
	for merkmal in flugwerte:
		ok = _pruefe(merkmal,flugwerte[merkmal]) and ok
	var hoehe := hubschrauber.position_jetzt().y
	hubschrauber.test_steuerung(0.0, 0.0, 1.0)
	await get_tree().create_timer(3.0).timeout
	var gestiegen := hubschrauber.position_jetzt().y - hoehe
	ok = _pruefe("heli_steigt hoehe=%.1f" % gestiegen, gestiegen > 8.0) and ok
	hubschrauber.test_steuerung(0.6, 0.0, 1.0)
	await get_tree().create_timer(2.0).timeout
	var kmh := hubschrauber.tempo_kmh()
	_bild("heli")
	ok = _pruefe("heli_fliegt kmh=%.0f" % kmh, kmh > 20.0) and ok
	hubschrauber.test_steuerung(0.0, 0.0, 0.0)
	hubschrauber.verletze(300.0, Vector3.UP, Schaden.Art.BESCHUSS)
	ok = _pruefe("heli_kaputt", hubschrauber.ist_ausgeschaltet()) and ok
	frist = 20.0
	while aktuelles_sonder != null and frist > 0.0:
		await get_tree().create_timer(0.25).timeout
		frist -= 0.25
	ok = _pruefe("heli_stuerzt_fahrer_steigt_aus", aktuelles_sonder == null) and ok
	return ok


func _pruefe_drehbuch() -> bool:
	var ok := _pruefe("drehbuch_daten missionen=%d fehlende_orte=%d" % [
			drehbuch.missionen_zahl(), drehbuch.fehlende_orte],
			drehbuch.missionen_zahl() == 44 and drehbuch.fehlende_orte == 0)
	var fertig := await drehbuch.test_durchlauf()
	polizei.setze_sterne(0)
	ok = _pruefe("drehbuch_durchlauf fertig=%d" % fertig, fertig == 22) and ok
	ok = _pruefe("drehbuch_wahl ton=%s" % Konto.hole_flag("ton", "?"),
			Konto.hole_flag("ton", "") == "frech") and ok
	ok = _pruefe("ende_wahrheit", Konto.hole_flag("ende", "") == "wahrheit") and ok
	await drehbuch.test_wiederhole("s_f_hauptplatz", 1)
	ok = _pruefe("ende_frieden", Konto.hole_flag("ende", "") == "frieden") and ok
	await drehbuch.test_wiederhole("s_f_hauptplatz", 2)
	ok = _pruefe("ende_macht", Konto.hole_flag("ende", "") == "macht") and ok
	ok = _pruefe("kino_aus", not spieler.gesperrt and hud.visible and not polizei.pausiert) and ok
	return ok


## Setzt die Figur an einen Ort und wartet, bis sie auf dem Boden steht.
func _gehe_zu(ort: Vector3) -> void:
	spieler.setze_auf_boden(ort)
	var frist := 15.0
	while frist > 0.0:
		await get_tree().create_timer(0.25).timeout
		frist -= 0.25
		if absf(spieler.global_position.y - 60.0) > 0.5 and spieler.is_on_floor():
			break
	await get_tree().create_timer(0.3).timeout


func _pruefe_kartenzeichen(art: String, ort: Vector3) -> bool:
	var voll := karte.kartenzeichen(true)
	var mini := karte.kartenzeichen(false)
	var nah := false
	for z in mini:
		if z.art==art and z.ort.is_equal_approx(ort):
			var d: float = z.punkt.distance_to(karte._mini.size*0.5)
			nah = d>=15.0 and d<=karte._mini.size.x*0.5-9.0
	for z in voll:
		if z.art!=art or not z.ort.is_equal_approx(ort): continue
		var vorher := karte.markierung
		karte._setze_marke(z.punkt)
		var erreichbar := karte.markierung.is_equal_approx(Vector3(ort.x,0,ort.z))
		karte.markierung = vorher
		return nah and erreichbar and z.anker.distance_to(karte._auf_vollkarte(ort))<0.01
	return false


func _pruefe_wirtschaft() -> bool:
	var ok := true
	# --- Lieferung zu Fuß annehmen, Ziel erreichen und den nächsten Brief finden.
	var ziele := auftraege.ziele_zahl()
	ok = _pruefe("auftrag_ziele ziele=%d" % ziele, ziele >= 20) and ok
	var geld_vor := Konto.geld()
	auftraege.test_erzwinge(Auftraege.Art.LIEFERUNG)
	auftraege.setze_start_ort(spieler.global_position)
	await get_tree().create_timer(0.6).timeout
	ok = _pruefe("auftrag_angenommen", auftraege.unterwegs) and ok
	var lohn := auftraege.lohn
	var ziel_vor := auftraege.ziel_ort()
	ok = _pruefe("auftrag_zielflagge",_pruefe_kartenzeichen("ziel",ziel_vor)) and ok
	# Direkt an den Zielpunkt: geprueft wird die Ankunft, nicht das Laden der Stadt.
	spieler.global_position = ziel_vor + Vector3(0, 0.5, 0)
	spieler.velocity = Vector3.ZERO
	var frist := 6.0
	while auftraege.erledigt == 0 and frist > 0.0:
		await get_tree().create_timer(0.25).timeout
		frist -= 0.25
	var abstand := Vector2(spieler.global_position.x - ziel_vor.x,
			spieler.global_position.z - ziel_vor.z).length()
	ok = _pruefe("auftrag_erledigt lohn=%d abstand=%.1f dy=%.1f" % [
			lohn, abstand, spieler.global_position.y - ziel_vor.y],
			auftraege.erledigt == 1 and Konto.geld() == geld_vor + lohn) and ok
	ok = _pruefe("naechste_saeule", auftraege.angebot) and ok
	var start := auftraege._start_marke
	ok = _pruefe("auftrag_ohne_geometrie",start.get_child_count()==0 and auftraege.get_child_count()==1
			and start.position==auftraege.hole_wegpunkt() and Auftraege.ANNAHME_RADIUS==6.0) and ok
	ok = _pruefe("auftrag_brief",_pruefe_kartenzeichen("brief",start.position)) and ok
	var zeichen := karte.kartenzeichen(true)
	var laeden_ok := true
	for laden: Dictionary in laeden._laeden:
		laeden_ok = laeden_ok and laden.marke==null and zeichen.any(func(z: Dictionary) -> bool:
			return z.art=="laden" and z.ort==laden.ort and z.name==laden.name)
	ok = _pruefe("ladenzeichen",laeden_ok and zeichen.any(func(z: Dictionary) -> bool:
		return z.art=="stand" and z.ort==schiessbude.stand())) and ok
	var treffbar := 0
	var reine_wegweiser := 0
	for knoten in get_children():
		if knoten is Saeule:
			if knoten.koerper()!=null and knoten.get_child_count()==2 \
					and knoten.find_children("*","MeshInstance3D",false,false).size()==1:
				treffbar += 1
			else:
				reine_wegweiser += 1
	ok = _pruefe("nur_revierziele",treffbar>0 and reine_wegweiser==0) and ok

	# --- Waffenladen: zu Fuss hinein, MP kaufen und waehlen
	await _gehe_zu(laeden.ort_von(Laeden.Ladenart.WAFFEN))
	ok = _pruefe("laden_offen", laeden.offen == Laeden.Ladenart.WAFFEN) and ok
	Konto.gutschrift(2000)
	var vor := Konto.geld()
	var inventar: int = Konto._stand.waffen
	ok = _pruefe("laden_startbesitz", not laeden.kaufe(6) and Konto.geld() == vor) and ok
	# Nur für die Kaufprüfung mit einer einzelnen Waffe beginnen.
	Konto._stand.waffen = 1
	var gekauft := laeden.kaufe(0)
	ok = _pruefe("laden_kauf", gekauft and Konto.hat_waffe(1) and Konto.geld() == vor - 300) and ok
	spieler.waehle_waffe(1)
	ok = _pruefe("waffe_gewaehlt", spieler.waffe.art == Waffe.Art.MASCHINE) and ok
	ok = _pruefe("laden_nicht_doppelt", not laeden.kaufe(0)) and ok
	var vor_kauf := Konto.geld()
	var achte := laeden.kaufe(6)
	ok = _pruefe("laden_achte", achte and not laeden.kaufe(6) and Konto.hat_waffe(Waffe.Art.SCHNELLPISTOLE) and Konto.geld() == vor_kauf-540) and ok

	Konto._stand.waffen = inventar
	ok = _pruefe_nahwahl() and ok
	ok = (await _pruefe_ladenkasse()) and ok
	# --- Lackiererei: mit dem Wagen hinein, umlackieren
	# Die Figur steht ausserhalb des Rings (so ist der Boden geladen); der Wagen
	# faehrt von aussen hinein, wie im Spiel: wer zu Fuss in die Lackiererei laeuft,
	# muss erst wieder hinaus.
	var lack_ort := laeden.ort_von(Laeden.Ladenart.LACKIEREREI)
	await _gehe_zu(lack_ort + Vector3(25.0, 0, 0))
	# Die Figur steht jenseits der Sektorgrenze. Beim Versetzen des Wagens
	# muss auch die Fahrbahn direkt im Werkstattring bereits tragen.
	var werkstattsektor: String = stadt.eintrag_fuer(lack_ort).id
	var strahl := PhysicsRayQueryParameters3D.create(lack_ort + Vector3.UP * 2.0, lack_ort - Vector3.UP * 3.0, 1)
	var bodenfrist := Time.get_ticks_msec() + 15000
	var werkstattboden := false
	while Time.get_ticks_msec() < bodenfrist:
		await get_tree().physics_frame
		if stadt.ist_geladen(werkstattsektor) and not get_world_3d().direct_space_state.intersect_ray(strahl).is_empty():
			werkstattboden = true
			break
	if not _pruefe("lackiererei_fahrbahn", werkstattboden):
		return false
	auto.linear_velocity = Vector3.ZERO
	auto.angular_velocity = Vector3.ZERO
	auto.global_position = lack_ort + Vector3(0, 1.5, 0)
	auto.rotation = Vector3.ZERO
	await get_tree().create_timer(1.0).timeout
	_steige_ein(auto)
	await get_tree().create_timer(1.0).timeout
	ok = _pruefe("lackiererei_offen", laeden.offen == Laeden.Ladenart.LACKIEREREI) and ok
	polizei.setze_sterne(1)
	await get_tree().create_timer(0.5).timeout   # erst jetzt gilt man als ungesehen
	var rot := Color(0.6, 0.03, 0.03)
	ok = _pruefe("lackiererei_kauf", laeden.kaufe(2) and Konto.hat_lack() and auto.lack == rot) and ok
	# Die Streife war nicht in Sicht: die Fahndung ist vorbei.
	ok = _pruefe("lackiererei_fahndung_weg", polizei.hole_sterne() == 0) and ok

	# Der zufällige Folgeauftrag der Lieferung kann auf einem Ladenbesuch liegen.
	# Einen dort angenommenen Auftrag regulär verlassen und zuerst außerhalb
	# dem nächsten Startpunkt stehen, wie beim Anfahren im Spiel.
	auftraege.abbrechen()
	auftraege.setze_start_ort(auto.global_position + Vector3.RIGHT * (Auftraege.ANNAHME_RADIUS + 20.0))
	await get_tree().create_timer(0.4).timeout
	var geld_v := Konto.geld()
	auftraege.test_erzwinge(Auftraege.Art.VERFOLGUNG)
	auftraege.setze_start_ort(auto.global_position)
	# Bis zu 6 s warten: die Annahme braucht ein paar Bilder, und eine Beute im passenden
	# Abstand gibt es nicht immer im ersten Augenblick.
	var frist_v := 6.0
	while (not auftraege.unterwegs or auftraege.beute() == null) and frist_v > 0.0:
		await get_tree().create_timer(0.25).timeout
		frist_v -= 0.25
	var beute := auftraege.beute()
	ok = _pruefe("verfolgung_beute", auftraege.unterwegs and beute != null
			and auftraege.art == Auftraege.Art.VERFOLGUNG) and ok
	if beute != null:
		beute.verletze(9999.0, Vector3.RIGHT, Schaden.Art.BESCHUSS)
	await get_tree().create_timer(1.0).timeout
	ok = _pruefe("verfolgung_gestellt", Konto.hole_art_zahl(3) == 1 and Konto.geld() > geld_v) and ok
	_aussteigen()
	ok = _pruefe("ausrollen_gas_aus",auto.fahrer==null and is_zero_approx(auto.engine_force) and not auto._hand_an) and ok

	# --- Revier: alle Wahrzeichen, Bewaehrung, Kopf, Uebernahme
	ok = _pruefe("revier_marken", revier.reviere.size() == 4
			and revier.reviere[0]["marken"].size() == 4) and ok
	revier.test_markiere_alle()
	ok = _pruefe("revier_markiert", revier.markiert(0) == 4 and not revier.kopf_laeuft()) and ok
	for i in 3:
		Konto.zaehle_art(1)   # drei Taxifahrten: die Bewaehrung des ersten Reviers
	revier.test_markiere_alle()
	ok = _pruefe("revier_kopf", revier.kopf_laeuft()) and ok
	var geld_r := Konto.geld()
	revier.test_stelle_kopf()
	ok = _pruefe("revier_uebernommen", Konto.hat_revier(0) and Konto.kapitel() == 2
			and Konto.hat_fund(Konto.Fund.WERKSTATT) and Konto.geld() == geld_r + 800) and ok
	ok = _pruefe("revier_naechstes", revier.offenes() == 1) and ok
	return ok


## Es gibt die 44 Ampeln und die 1726 Kreuzungen, und an keiner Kreuzung zeigen zwei
## Phasen gleichzeitig Gruen.
func _pruefe_ampelplan() -> bool:
	var ok := _pruefe("ampeln", verkehr.ampeln.size() == 44
			and Verkehrsauto.kreuzung_orte.size() == 1726)
	var konflikte := 0
	for a in verkehr.ampeln:
		for b in verkehr.ampeln:
			if a.gruppe != b.gruppe or a.phase >= b.phase:
				continue
			for i in 400:
				var t := i * 0.5
				if Ampel.zustand_bei(t, a.phase, a.anzahl_phasen) == Ampel.Zustand.GRUEN \
						and Ampel.zustand_bei(t, b.phase, b.anzahl_phasen) == Ampel.Zustand.GRUEN:
					konflikte += 1
	return _pruefe("ampelplan konflikte=%d" % konflikte, konflikte == 0) and ok


## Ein Auto faehrt auf eine rote Ampel zu und muss davor stehen bleiben, bei Gruen
## weiterfahren.
func _pruefe_bremsen() -> bool:
	var x0 := 0.0
	var y := 60.0
	var z0 := -3000.0
	var ampel := Ampel.new()
	ampel.anzahl_phasen = 1
	add_child(ampel)
	ampel.global_position = Vector3(x0 + 60.0, y, z0 + 3.0)
	# Wie im Export: +X des Modells zeigt vom Fahrer nach rechts, hier also nach Süden.
	ampel.rotation.y = -PI * 0.5
	ampel.test_erzwinge(Ampel.Zustand.ROT)
	# Davor das Rot einer Querstraße. Es gilt für diesen Wagen nicht.
	var andere := Ampel.new()
	andere.anzahl_phasen = 1
	add_child(andere)
	andere.global_position = Vector3(x0 + 30.0, y, z0 + 3.0)
	andere.test_erzwinge(Ampel.Zustand.ROT)
	var wagen := Verkehrsauto.new()
	wagen.tempo_ms = 10.0
	wagen.weg.setze(PackedVector3Array([Vector3(x0, y, z0), Vector3(x0 + 150.0, y, z0)]), false)
	add_child(wagen)
	await get_tree().create_timer(11.0).timeout
	var x := wagen.position_jetzt().x
	var steht := wagen.geschwindigkeit_ms().length() < 0.5
	var ok := _pruefe("bremst_vor_rot x=%.1f" % x, x > x0 + 40.0 and x < x0 + 58.0 and steht)
	ampel.test_erzwinge(Ampel.Zustand.GRUEN)
	await get_tree().create_timer(6.0).timeout
	ok = _pruefe("faehrt_bei_gruen x=%.1f" % wagen.position_jetzt().x,
			wagen.position_jetzt().x > x0 + 70.0) and ok
	wagen.queue_free()
	ampel.queue_free()
	andere.queue_free()
	return ok


func _pruefe_fahndung() -> bool:
	var ok := true
	polizei.einsatz_min_m = 30.0
	polizei.einsatz_max_m = 60.0
	var geld_vor := Konto.geld()
	polizei.melde(Schaden.Tat.PASSANT_ANGEFAHREN)
	polizei.melde(Schaden.Tat.AUTO_GESTOHLEN)
	polizei.melde(Schaden.Tat.PASSANT_BESCHOSSEN)
	# 2 + 2 + 1 Punkte: ein Stern ab 1, zwei ab 4.
	ok = _pruefe("sterne", polizei.hole_sterne() == 2) and ok
	var frist := 60.0
	var wartet := 0.0
	while polizei.festnahmen == 0 and frist > 0.0:
		await get_tree().create_timer(0.5).timeout
		frist -= 0.5
		wartet += 0.5
		if fmod(wartet, 3.0) < 0.5:
			print("LALABERG_DIAGNOSE sterne=%d gesehen=%s balken=%.2f %s" % [
				polizei.hole_sterne(), polizei.wird_gesehen(),
				polizei.festnahme_anteil(), polizei.debug_streifen()])
	ok = _pruefe("festnahme", polizei.festnahmen == 1 and polizei.hole_sterne() == 0) and ok
	ok = _pruefe("strafe", Konto.geld() < geld_vor) and ok
	await get_tree().create_timer(3.0).timeout
	var zur_inspektion := Vector2(spieler.global_position.x - Polizei.INSPEKTION.x,
			spieler.global_position.z - Polizei.INSPEKTION.z).length() < 25.0
	ok = _pruefe("inspektion", zur_inspektion) and ok
	# Ab drei Sternen steht voraus eine Sperre.
	polizei.setze_sterne(3)
	await get_tree().create_timer(1.0).timeout
	ok = _pruefe("sperre", polizei.sperre_steht) and ok
	polizei.setze_sterne(0)
	await get_tree().create_timer(0.5).timeout
	ok = _pruefe("sperre_weg", not polizei.sperre_steht) and ok
	# Ab vier Sternen kommt der Hubschrauber und naehert sich; ohne Fahndung zieht er ab.
	polizei.setze_sterne(4)
	await get_tree().create_timer(1.0).timeout
	var heli: Polizeihubschrauber = polizei._heli
	var vorher_m := heli.global_position.distance_to(polizei.fokus.global_position) if is_instance_valid(heli) else 0.0
	await get_tree().create_timer(4.0).timeout
	var nachher_m := heli.global_position.distance_to(polizei.fokus.global_position) if is_instance_valid(heli) else 0.0
	polizei.setze_sterne(0)
	await get_tree().create_timer(0.5).timeout
	print("LALABERG_POLIZEIHUBSCHRAUBER vorher=%.0f nachher=%.0f" % [vorher_m, nachher_m])
	ok = _pruefe("polizeihubschrauber", is_instance_valid(heli) and nachher_m < vorher_m - 30.0
			and heli.abziehen) and ok
	polizei.einsatz_min_m = 250.0
	polizei.einsatz_max_m = 450.0
	return ok


# --- Aufbau -----------------------------------------------------------------


## Nennt alles, was der Wagen der Spielfigur gerade berührt.
func _nenne_beruehrung() -> void:
	var huelle := BoxShape3D.new()
	huelle.size = Vector3(2.4, 1.2, 5.4)
	var frage := PhysicsShapeQueryParameters3D.new()
	frage.shape = huelle
	frage.transform = auto.global_transform.translated_local(Vector3.UP * 0.9)
	frage.exclude = [auto.get_rid()]
	for t: Dictionary in auto.get_world_3d().direct_space_state.intersect_shape(frage):
		print("LALABERG_STEUERUNG beruehrt %s %s" % [t.collider, t.collider.global_position])


## Drueckt "links" zu Fuss und "vorwaerts + links" im Wagen und misst, wohin es geht.
func _pruefe_steuerung() -> bool:
	var ok := true
	var start := spieler.global_position
	Input.action_press("links")
	await get_tree().create_timer(0.6).timeout
	Input.action_release("links")
	var weg := spieler.global_position - start
	var nach_links := -weg.dot(kamera.rechts())
	print("LALABERG_STEUERUNG fuss links=%.2f vor=%.2f" % [nach_links, weg.dot(kamera.vorwaerts())])
	if nach_links <= 0.5:
		# Das Hindernis nennen, sonst bleibt offen, ob die Steuerung oder der Platz schuld ist.
		var probe := KinematicCollision3D.new()
		var stoss := spieler.test_move(spieler.global_transform, -kamera.rechts()*0.6, probe)
		var ding: Node = probe.get_collider() if stoss else null
		print("LALABERG_STEUERUNG ort=%s hindernis=%s normale=%s fps=%d" % [spieler.global_position,
				ding.get_path() if ding != null else "keins", probe.get_normal() if stoss else Vector3.ZERO,
				Engine.get_frames_per_second()])
	ok = _pruefe("steuerung_fuss_links", nach_links > 0.5) and ok
	start = spieler.global_position
	Input.action_press("vorwaerts")
	await get_tree().create_timer(0.6).timeout
	Input.action_release("vorwaerts")
	weg = spieler.global_position - start
	ok = _pruefe("steuerung_fuss_vor", weg.dot(kamera.vorwaerts()) > 0.5) and ok

	# Wagen: geradeaus anfahren, dann links lenken; die Fahrtrichtung muss nach links drehen.
	auto.linear_velocity = Vector3.ZERO
	auto.angular_velocity = Vector3.ZERO
	_steige_ein(auto)
	await get_tree().create_timer(0.3).timeout
	var vorn0 := -auto.global_basis.z
	Input.action_press("vorwaerts")
	await get_tree().create_timer(1.0).timeout
	var nach_gas := vorn0.dot(auto.linear_velocity)
	print("LALABERG_STEUERUNG auto nach 1 s Gas: %.1f m/s vorwaerts" % nach_gas)
	if nach_gas <= 2.0:
		# Wer steht im Weg? Der Ausfall kam einmal in drei Läufen vor.
		print("LALABERG_STEUERUNG auto ort=%s fahrer=%s gang=%s schlaeft=%s laden=%s" % [auto.global_position,
				auto.fahrer != null, auto.engine_force, auto.sleeping, laeden.offen])
		_nenne_beruehrung()
	ok = _pruefe("steuerung_auto_faehrt_vor", nach_gas > 2.0) and ok
	Input.action_press("links")
	await get_tree().create_timer(1.2).timeout
	Input.action_release("links")
	Input.action_release("vorwaerts")
	var vorn1 := -auto.global_basis.z
	var dreh := vorn0.cross(vorn1).y        # > 0: gegen den Uhrzeigersinn von oben = links
	var gefahren := auto.linear_velocity.length()
	print("LALABERG_STEUERUNG auto dreh=%.3f tempo=%.1f vorwaerts=%.2f" % [dreh, gefahren,
			vorn0.dot(auto.linear_velocity)])
	if vorn0.dot(auto.linear_velocity) <= 0.5:
		print("LALABERG_STEUERUNG auto ort=%s" % auto.global_position)
		_nenne_beruehrung()
	ok = _pruefe("steuerung_auto_links", dreh > 0.02) and ok
	ok = _pruefe("steuerung_auto_vor", vorn0.dot(auto.linear_velocity) > 0.5 or gefahren < 0.5) and ok
	ok = _pruefe_radiosprache() and ok
	ok = _pruefe_passantenstimme() and ok
	ok = await _pruefe_explosion() and ok
	ok = _pruefe_anstrahlung() and ok
	_aussteigen()
	await get_tree().create_timer(0.5).timeout
	return ok

func _pruefe_flug_und_ufer() -> bool:
	var a := Vector3.LEFT * 100
	var b := Vector3.RIGHT * 100
	var durch := sued.kurs.durchquert(a,b,Vector3.ZERO,Vector3.RIGHT,19)
	var vorbei := sued.kurs.durchquert(a,b,Vector3.UP*20,Vector3.RIGHT,19)
	var zurueck := sued.kurs.durchquert(b,a,Vector3.ZERO,Vector3.RIGHT,19)
	var ok := _pruefe("tor_schnell_nur_vorwaerts", durch and not vorbei and not zurueck)
	ok = _pruefe("flugschule_3_kurse",sued.kurs.WEGE.size()==4 and sued.kurs.WEGE[2].size()==8) and ok
	var links:=Vector2(19,1)
	var rechts:=Vector2(26,3)
	var tor:=Vector2(22,2)
	ok = _pruefe("fahrschule_richtung",fahrschule.durchfahrt(links,rechts,tor,1.0) and not fahrschule.durchfahrt(rechts,links,tor,1.0)) and ok
	ok = _pruefe("fahrschule_bremsen",fahrschule.bremspunkt(Vector2(90,0),0.2) and not fahrschule.bremspunkt(Vector2(90,0),1.0) and not fahrschule.bremspunkt(Vector2(94,0),0.2)) and ok
	var ort:=sued.piste(0,0)
	# Jede Fernkrone braucht ihren Baum in der nahen Kachel, sonst steht sie dort allein auf dem Weg.
	var baeume_nah := 0
	for e: Vector2i in sued.weite.flaechen:
		var kachel := FileAccess.open("res://strecke/fuchstal/%d_%d.bin" % [e.x,e.y],FileAccess.READ)
		baeume_nah += (kachel.get_length()/4-2601)/3
	ok = _pruefe("ferne_ohne_kollision",sued.weite.flaechen.size()==176 and baeume_nah>40000 and sued.weite.kronen==baeume_nah and sued.weite.find_children("*","CollisionObject3D",true,false).is_empty()) and ok
	var nachweis := ConfigFile.new()
	nachweis.set_value("punkte","1",230)
	nachweis.set_value("punkte","2",190)
	var original: ConfigFile = sued.kurs.best
	sued.kurs.best = nachweis
	ok = _pruefe("flugschule_teil",not sued.kurs.bestanden() and sued.kurs.anzahl_bestanden()==2) and ok
	nachweis.set_value("bestanden","3",true)
	ok = _pruefe("flugschule_abschluss",sued.kurs.bestanden()) and ok
	sued.kurs.best = original
	ok = _pruefe("feldkarten",sued.weite.schlaege.get_size()==Vector2(2000,3600) and sued.weite.bodenlicht.get_size()==Vector2(2000,3600)) and ok
	var wege:Dictionary=preload("res://scripts/weganschluss.gd").daten
	var wege_ok:bool=wege.size()>=7 and wege.has("S_N1_P3") and wege["S_N1_P3"].punkte.size()>=3500
	for id in wege:
		var s:Dictionary=wege[id]
		wege_ok=wege_ok and s.punkte.size()>0 and s.punkte.size()%3==0 and not s.Kollision.aus.is_empty()
	ok = _pruefe("uferpfade_mit_boden",wege_ok) and ok
	var rand:=Node3D.new()
	var anzahl:=preload("res://scripts/lechrand.gd").baue(rand,Vector2i(-1,2))
	ok = _pruefe("lechwald",anzahl>1000 and rand.get_child_count()>3 and rand.find_children("*","CollisionObject3D",true,false).is_empty()) and ok
	rand.free()
	ok = _pruefe("geratshof_grasbahn",ort.is_finite() and absf(ort.distance_to(sued.piste(945,0))-945.0)<1.0) and ok
	ok = _pruefe("fuchstalbahn_halte",sued.bahn.halte.size()==4 and sued.bahn.uebergaenge.size()==9 and sued.bahn.uebergaenge.all(func(u) -> bool: return not u.zu)) and ok
	ok = _pruefe("b17_unterfuehrung",_pruefe_unterfuehrung()) and ok
	ok = _pruefe_dorf() and ok
	ok = _pruefe("segelflug",sued.segelflug==null or sued.segelflug._helfer.size()==6) and ok
	ok = _pruefe("fluggrenze",sued.im_gebiet(Vector2(-1500,1760)) and not sued.im_gebiet(Vector2(40000,40000))) and ok
	for typ in 2:
		var maschine:=preload("res://scripts/flugzeug.gd").new()
		maschine.feld=sued
		maschine.typ=typ
		sued.add_child(maschine)
		sued.parken(maschine)
		sued.kurs.best = ConfigFile.new()
		ok = _pruefe("flugplatz_vor_abschluss_%d" % typ,maschine.gesperrt_fuer_spieler()==(typ==1)) and ok
		sued.kurs.best = nachweis
		ok = _pruefe("sportflugzeug_%d" % typ,maschine.propeller!=null and not maschine.fliegt and not maschine.gesperrt_fuer_spieler() and maschine.aussteigen_hinweis().is_empty()) and ok
		maschine.queue_free()
	sued.kurs.best = original
	ok = _pruefe("schirm_kappe",sued.schirm.segel.get_child_count()>=23 and not sued.schirm.aktiv) and ok
	var fluss:=stadt._material("Water",[0.1,0.3,0.2],false,Vector2i(-1,0))
	var maske:Texture2D=fluss.get_shader_parameter("ufermaske")
	ok = _pruefe("ufermaske",maske!=null and maske.get_size()==Vector2(2048,6680)) and ok
	var gruppe:=Node3D.new()
	preload("res://scripts/lechsaum.gd").new().baue(gruppe)
	var ufer:=gruppe.get_node("Lechsaum")
	ok = _pruefe("beide_lechufer",ufer.has_node("Promenade") and ufer.has_node("Kiesbank") and ufer.has_node("Schilfgürtel") and ufer.find_children("*","StaticBody3D",false,false).size()==1) and ok
	gruppe.free()
	return ok


## Unterdießen: Zellen vollständig, jede steht über ihrem Platz, Nah- und Fernteil bauen, Bodenkarte da.
## Unter Gleis und Schongauer Straße bleiben 4,5 m frei (Deckel 90 cm), davor liegt das Gelände unter der Fahrbahn.
func _pruefe_unterfuehrung() -> bool:
	var land = sued.bahn.damm._flurland
	var zug: Dictionary = preload("res://scripts/b17.gd").plan().zuege[0]
	var unten := 0
	for i in range(100,240):
		var ort := Vector3(zug.p[i*2],zug.y[i*2],zug.p[i*2+1])*0.01
		var boden: float = land.hoehe(ort.x,ort.z)
		if land.auf_deckel(ort.x,ort.z) and absf(ort.z-2725.0)<60.0:
			unten += 1
			if boden-ort.y<5.2:
				return false
		elif boden>ort.y-0.03 or boden<ort.y-0.9:
			return false
	return unten>=8


func _pruefe_dorf() -> bool:
	var dorf = sued.dorfbau
	# Die 16 Kacheln, deren einfache Häuser Tools/baue_unterdiessen.py ersetzt.
	var gebiet := Rect2(-4155,6980,1600,1600)
	var ok := _pruefe("dorf_zellen",dorf.zellen.size()>=70 and dorf.zellen.all(func(z) -> bool: return gebiet.intersects(Rect2(z.m-Vector2(50,50),Vector2(100,100)))))
	# Eine Zelle mit Haus, Kleinteilen, Zaun und Hecke.
	var z: Dictionary = dorf.zellen.filter(func(c) -> bool: return range(4).all(func(k) -> bool: return c.teile[k][1]>300))[0]
	var gut := true
	var fest := 0
	for k in 4:
		if z.n[k]!=null:
			continue
		dorf._baue(z,k)
		var kiste: AABB = z.n[k].mesh.get_aabb()
		if kiste.size.y<1.0 or kiste.size.y>60.0:
			print("DORF Zelle ",z.m," Teil ",k," ",kiste)
		gut = gut and kiste.size.y>(6.0 if k<2 else 1.0) and kiste.size.y<60.0 and maxf(kiste.size.x,kiste.size.z)<190.0
		if k==1 and z.n[k].has_node("Zaunkoerper"):
			fest = z.n[k].get_node("Zaunkoerper").get_child_count()
		z.n[k].free()
		z.n[k] = null
	ok = _pruefe("dorf_haus_baut",gut) and ok
	ok = _pruefe("dorf_zaun_fest",fest>=5) and ok
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shader/fuchstal.gdshader")
	dorf.boden(mat,Vector2i(-3755,7380))
	var karte: Texture2D = mat.get_shader_parameter("dorfkarte")
	ok = _pruefe("dorf_gaerten",dorf.lampen.size()>=80 and dorf._baeume.size()>=6 and dorf._rodung.size()>=300) and ok
	ok = _pruefe("dorf_boden",karte!=null and karte.get_size()==Vector2(2700,2600)) and ok
	var wagen: Array = _dorfwagen()
	ok = _pruefe("dorf_wagen",wagen.size()==9 and wagen.all(func(a) -> bool: return a.weg.rund and Rect2(-4000,7200,1080,1040).has_point(Vector2(a.weg.ort.x,a.weg.ort.z)))) and ok
	return ok


func _dorfwagen() -> Array:
	return verkehr.autos.filter(func(a) -> bool: return is_instance_valid(a) and a.has_meta("dorf"))


func _pruefe_haus() -> bool:
	var haus=innen.zuhause
	if not _pruefe("haus_geladen",is_instance_valid(haus)):return false
	var ok:=_pruefe("haus_tiere",haus.tiere.size()==4 and haus.angebot(haus.to_global(Vector3(0,0,-3))).contains("Tiere"))
	var pfad=load("res://pruefung/hauslauf.gd").new()
	var rueckpunkt:=spieler.global_transform
	var blick:=kamera.yaw
	var halte:=spieler.gesperrt
	spieler.gesperrt=false
	var resultat:Dictionary=await pfad.pruefe(self,haus)
	for name_pruefung in resultat:
		ok=_pruefe(name_pruefung,resultat[name_pruefung]) and ok
	var kraft: Dictionary = await load("res://pruefung/krafttraining.gd").pruefe(self)
	for merkmal in kraft:
		ok = _pruefe(merkmal,kraft[merkmal]) and ok
	# Beide Durchgänge im Keller mit der Spielfigur und dem realen Schrank überprüfen.
	spieler.global_position=haus.to_global(Vector3(0.63,-2.81,1.05))
	spieler.velocity=Vector3.ZERO
	for i in 12:await get_tree().physics_frame
	var cam:=kamera._kamera
	var ort_vorher:=cam.global_position
	var kopf:=spieler.global_position+Vector3.UP*spieler.augenhoehe
	cam.global_position=kopf
	Kamerafuehrung._figur_blenden(kamera,spieler,true)
	var verdeckt:=Kamerafuehrung._figur_alpha==1.0
	cam.global_position=kopf+Vector3.BACK*1.1
	Kamerafuehrung._figur_blenden(kamera,spieler,true)
	var teile:=spieler._figur.find_children("*","GeometryInstance3D",true,false)
	var sichtbar:=not teile.is_empty()
	for m in teile:
		sichtbar=sichtbar and m.transparency==0.0
	cam.global_position=ort_vorher
	Kamerafuehrung._figur_blenden(kamera,spieler,true)
	ok=_pruefe("haus_kamera_haut",verdeckt and sichtbar) and ok
	var instanzen:=0
	for m in haus.find_children("*","MultiMeshInstance3D",true,false):
		if m.material_override is StandardMaterial3D:
			instanzen+=m.multimesh.instance_count-1
	ok=_pruefe("haus_serien",instanzen>=50) and ok
	var nacht:=Wetter.nachtwert
	Wetter.nachtwert=1.0
	haus.aktualisieren(spieler.global_position,cam.global_position,0.0)
	var beleuchtet:bool=haus.hauslicht.is_visible_in_tree() and haus.hauslicht.light_energy>0.0
	Wetter.nachtwert=0.0
	haus.aktualisieren(spieler.global_position,cam.global_position,0.0)
	ok=_pruefe("haus_vordach",beleuchtet and not haus.hauslicht.visible) and ok
	Wetter.nachtwert=nacht
	haus.aktualisieren(spieler.global_position,cam.global_position,0.0)
	var gang:bool=await pfad._folge([Vector2(0.63,-1.10),Vector2(1.43,-1.28)])
	ok=_pruefe("haus_kellergang",gang and not pfad.sprung and pfad.groesster_schritt<0.25) and ok
	var q:=PhysicsRayQueryParameters3D.create(haus.to_global(Vector3(1.43,-1.55,-1.53)),haus.to_global(Vector3(1.43,-1.55,-2.61)),1,[spieler.get_rid()])
	var raum:=spieler.get_world_3d().direct_space_state
	ok=_pruefe("haus_schrank_zu",not haus.geheim and not raum.intersect_ray(q).is_empty()) and ok
	innen.wechsle(spieler)
	ok=_pruefe("haus_schrank_fund",haus.geheim and Konto.hole_flag(haus.FUND,false)==true and not haus.sperren[2].disabled) and ok
	await get_tree().create_timer(0.75).timeout
	await get_tree().physics_frame
	ok=_pruefe("haus_schrank_offen",haus.sperren[2].disabled and raum.intersect_ray(q).is_empty()) and ok
	var kammer:bool=await pfad._weg(Vector2(1.43,-3.65))
	var vorher:=spieler.waffe.magazin.duplicate()
	spieler.waffe.magazin.fill(0)
	innen.wechsle(spieler)
	var voll:=not spieler.waffe.magazin.has(0)
	for i in spieler.waffe.magazin.size():
		voll=voll and spieler.waffe.magazin[i]==spieler.waffe.kapazitaet(i)
	ok=_pruefe("haus_vorrat",kammer and voll) and ok
	spieler.waffe.magazin=vorher
	innen.sektor_bereit("S_N4_N1")
	ok=_pruefe("haus_eindeutig",haus==innen.zuhause and haus.tiere.size()==4) and ok
	spieler.global_transform=rueckpunkt
	spieler.velocity=Vector3.ZERO
	spieler.gesperrt=halte
	kamera.yaw=blick
	return ok

func _pruefe_annahme() -> bool:
	var laden=innen.werkstatt
	if not _pruefe("werkstatt_kundenraum",is_instance_valid(laden)):return false
	var tresen:Vector3=laden.to_global(Vector3(4.4,0.2,-3.6))
	var ok:=_pruefe("werkstatt_tresen",innen.angebot(tresen).contains("Reifenservice") and laden.innen(tresen) and laden.angebot(spieler.global_position)=="")
	var schutz=laden.get_node_or_null("Regenschutz")
	var daheim=innen.zuhause.get_node_or_null("Regenschutz") if is_instance_valid(innen.zuhause) else null
	ok=_pruefe("regenschutz_raeume",schutz is GPUParticlesCollisionBox3D and daheim is GPUParticlesCollisionBox3D and (wetter._tropfen.layers & schutz.cull_mask & daheim.cull_mask)!=0 and wetter._tropfen.process_material.collision_mode==ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT) and ok
	var wagen:=Auto.new()
	add_child(wagen)
	wagen.global_position=laden.to_global(Vector3(13.7,0.97,27))
	wagen.loch[0]=true
	wagen._luft(1.0)
	ok=_pruefe("werkstatt_nur_hof",laden.repariere(wagen).contains("Hof") and wagen.loch[0] and wagen.reifen[0]<0.9) and ok
	wagen.global_position=laden.to_global(Vector3(13.7,0.97,6))
	wagen.linear_velocity=Vector3.RIGHT*2.0
	ok=_pruefe("werkstatt_stillstand",laden.repariere(wagen).contains("stillstehen") and wagen.loch[0]) and ok
	wagen.linear_velocity=Vector3.ZERO
	wagen.motorzustand=57
	wagen.leben=83
	var service:String=laden.repariere(wagen)
	ok=_pruefe("werkstatt_reifen",service.contains("gewechselt") and not wagen.loch.has(true) and is_equal_approx(wagen.reifen[0],1.0) and is_equal_approx(wagen._raeder[0].wheel_radius,wagen._radius) and wagen.motorzustand==57 and wagen.leben==83) and ok
	wagen.queue_free()
	return ok

# Im Originalsektor prüfen, damit ein veraltetes Bodenpaket, ein wieder
# geschlossener Sockel und fehlende Unterrichtsmöbel im Rauchtest auffallen.
func _pruefe_katharina() -> bool:
	var lage := Katharinenschule.PORTAL
	var start := lage*Vector3(0,0,8.2)
	var rueckkehr := spieler.global_position
	await _gehe_zu(start)
	var frist := Time.get_ticks_msec()+30000
	while not is_instance_valid(innen.katharina) and Time.get_ticks_msec()<frist:
		await get_tree().process_frame
	var flur = innen.katharina
	var ok := _pruefe("katharina_sektor",is_instance_valid(flur) and stadt.ist_geladen("S_N2_P2"))
	if ok:
		await get_tree().physics_frame
		ok = _pruefe("katharina_klasse",flur.has_node("Lernraum/Tafel") and flur.has_node("Lernraum/Kollision/Tisch12") and flur.has_node("Garderobe")) and ok
		var birke := Vector3(-737.8782,25.9,1060.1161)
		ok = _pruefe("katharina_bewuchs",Katharinenschule.befestigt(birke) and Katharinenschule.befestigt(start) and not Katharinenschule.befestigt(lage*Vector3(6,0,2))) and ok
		var raum := lage*Vector3(0,0,-9.6)
		var sensor := lage*Vector3(0,0,0.18)
		ok = _pruefe("katharina_bereich",not flur.innen(start) and flur.innen(raum)) and ok
		var physik := get_world_3d().direct_space_state
		var probe := PhysicsRayQueryParameters3D.create(raum+Vector3.UP,raum-Vector3.UP,1)
		var grund := physik.intersect_ray(probe)
		ok = _pruefe("katharina_boden",not grund.is_empty() and raum.distance_to(grund.position)<0.02) and ok
		probe.hit_from_inside = true
		probe.from = lage*Vector3(0.52,1.35,0.78)
		probe.to = lage*Vector3(0.52,1.35,-0.65)
		var tuer := physik.intersect_ray(probe)
		ok = _pruefe("katharina_fluegel",not tuer.is_empty() and tuer.collider is AnimatableBody3D and is_zero_approx(flur.breite)) and ok
		for i in 30:
			flur.aktualisieren(sensor,sensor,1.0/60)
		await get_tree().physics_frame
		var frei: bool = flur.breite>=1.8
		for x: float in [-0.9,0.0,0.9]:
			for y: float in [0.26,1.35,1.91]:
				probe.from = lage*Vector3(x,y,0.78)
				probe.to = lage*Vector3(x,y,-9.60)
				frei = physik.intersect_ray(probe).is_empty() and frei
		ok = _pruefe("katharina_weg_frei",frei) and ok
		for i in 90:
			flur.aktualisieren(raum,raum,1.0/60)
		ok = _pruefe("katharina_schliesst",is_zero_approx(flur.breite)) and ok
	await _gehe_zu(rueckkehr)
	return ok


func _pruefe_schule() -> bool:
	var schule=innen.schule
	if not _pruefe("schule_geladen",is_instance_valid(schule) and stadt.ist_geladen("S_N3_N1") and stadt.ist_geladen("S_N3_N2")):return false
	var ok:=_pruefe("schule_klassen",schule._raeume.size()==4)
	var hof:=preload("res://scripts/schulhof.gd")
	ok=_pruefe("schule_weg_frei",hof.befestigt(schule.to_global(Vector3(5,0,-8))) and hof.befestigt(schule.to_global(Vector3(7,0,8))) and not hof.befestigt(schule.to_global(Vector3(14,0,5)))) and ok
	var weg=load("res://pruefung/schullauf.gd").new()
	var probe:Dictionary=await weg.besuch(self,schule)
	for eintrag in probe:
		ok=_pruefe("schule_"+eintrag,probe[eintrag]) and ok
	return ok


## Der Arm muss unter einer niedrigen Decke unten bleiben, auch im Anschlag.
func _pruefe_hocke() -> bool:
	var form := spieler._spielform.shape as CapsuleShape3D
	var hoch := form.height
	var auge := spieler.augenhoehe
	var vorher := spieler.global_position
	# Eine 1,32 m hohe Mauer direkt vor der Figur unterbricht nur die
	# niedrige Sichtlinie. Der Streifenwagen steht 4 m weit weg.
	var streife := Verkehrsauto.new()
	streife._lage = vorher + Vector3.RIGHT * 4.0
	var mauer := StaticBody3D.new()
	var seite := CollisionShape3D.new()
	var stein := BoxShape3D.new()
	stein.size = Vector3(0.10, 1.32, 1.8)
	seite.shape = stein
	mauer.add_child(seite)
	add_child(mauer)
	mauer.global_position = vorher + Vector3(0.8, 0.66, 0.0)
	for i in 2: await get_tree().physics_frame
	# Passanten kreuzen den Gehweg: Erst messen, wenn niemand in der Sichtlinie steht.
	var sichtbar := polizei._sieht(streife)
	var gewartet := 0
	while not sichtbar and gewartet < 600:
		if gewartet == 0:
			var strahl := PhysicsRayQueryParameters3D.create(streife.position_jetzt() + Vector3.UP * 1.8,
					vorher + Vector3.UP * auge, 25, polizei._ausnahmen(streife))
			var davor := spieler.get_world_3d().direct_space_state.intersect_ray(strahl)
			print("HOCKE verdeckt durch ", davor.get("collider"), " bei ", davor.get("position"))
		gewartet += 1
		await get_tree().physics_frame
		sichtbar = polizei._sieht(streife)
	var ok := _pruefe("hocke", spieler.ducke(true) and spieler.schleicht() and form.height < hoch * 0.7)
	ok = _pruefe("hocke_sichtschutz", sichtbar and not polizei._sieht(streife)) and ok
	streife.free()
	mauer.queue_free()
	ok = _pruefe("hocke_kamera", kamera.hoehe < auge and spieler._anschlag(Vector3.FORWARD).y < vorher.y + form.height) and ok
	var balken := StaticBody3D.new()
	var decke := CollisionShape3D.new()
	var kasten := BoxShape3D.new()
	kasten.size = Vector3(1.2, 0.12, 1.2)
	decke.shape = kasten
	balken.add_child(decke)
	add_child(balken)
	balken.global_position = vorher + Vector3.UP * (hoch * 0.80 + 0.06)
	for i in 3: await get_tree().physics_frame
	ok = _pruefe("hocke_kopf", not spieler.ducke(false) and spieler.geduckt) and ok
	balken.queue_free()
	for i in 2: await get_tree().physics_frame
	ok = _pruefe("hocke_auf", spieler.ducke(false) and is_equal_approx(form.height, hoch) and is_equal_approx(spieler.augenhoehe, auge)) and ok
	return ok


func _pruefe_ruhe() -> bool:
	var r = innen.ruhe
	if not is_instance_valid(r.chor): r._stellen()
	if not _pruefe("ruhe_gruppe", is_instance_valid(r.chor) and r.chor.leute.size() == 3):
		return false
	var betrag := Konto.geld()
	var ok := _pruefe("ruhe_ort", not r._vor_ort())
	r._antwort()
	r._antwort()
	r._antwort()
	ok = _pruefe("ruhe_fehler", r.phase == "fehler" and Konto.geld() == betrag) and ok
	r._frist_abgelaufen()
	for i in 2:
		if i == 1:
			r._frist_abgelaufen()
			r._antwort()
		for n in [1, 3, 2]:
			for j in n: r._antwort()
			r._frist_abgelaufen()
			if r.phase == "treffer": r._frist_abgelaufen()
		ok = _pruefe("ruhe_preis_%d" % i, r.phase == "sieg" and r.bezahlt == (i == 0) and Konto.geld() == betrag + 73) and ok
	return ok


func _testdatei() -> String:
	return "user://spielstand_rauch_%d.json" % OS.get_process_id()


func _pruefe_spielcode() -> bool:
	var vorher := Konto.geld()
	var regen := wetter._regen_ziel
	for buchstabe in [KEY_B,KEY_I,KEY_N,KEY_I]:
		for an in [true,false]:
			var e := InputEventKey.new()
			e.keycode = buchstabe
			e.physical_keycode = buchstabe
			e.pressed = an
			Input.parse_input_event(e)
		await get_tree().process_frame
	for i in 3: await get_tree().process_frame
	var ok := _pruefe("bini_betrag", Konto.geld() == vorher + 10_000_000 and hud.geld == Konto.geld())
	ok = _pruefe("bini_wetter", wetter._regen_ziel == regen) and ok
	var gespeichert: Variant = JSON.parse_string(FileAccess.get_file_as_string(_testdatei()))
	ok = _pruefe("bini_gespeichert", Konto._pfad == _testdatei() and gespeichert is Dictionary and gespeichert.geld == vorher + 10_000_000) and ok
	# Die nachfolgenden Wirtschaftsprüfungen beginnen wieder bei ihrem Ausgangsbetrag.
	ok = _pruefe("bini_rueckgabe", Konto.bezahle(10_000_000) and Konto.geld() == vorher) and ok
	return ok


func _pruefe_fahrklang() -> bool:
	const Fahrklang := preload("res://scripts/fahrklang.gd")
	var spuren := {}
	var gueltig := true
	for modell: String in Fahrklang.BEREICHE:
		for lastwert in [false,true]:
			var spur := Fahrklang.motor(modell,lastwert)
			if not spur or spur.loop_end != 48000 or spur.mix_rate != 24000 or spur.loop_mode != AudioStreamWAV.LOOP_FORWARD:
				gueltig = false
				continue
			spuren[hash(spur.data)] = true
	var ok := _pruefe("motorstimmen",gueltig and spuren.size()==24 and Fahrklang.motor("fahrrad")==null)
	var klang := Fahrklang.new()
	klang._typ = "sport"
	klang.last = 1.0
	klang._schalten(14.1,1.0,0.1)
	var hoch := klang.gang == 2
	klang._schalten(12.5,1.0,0.5)
	ok = _pruefe("schaltabstand",hoch and klang.gang==2) and ok
	klang._schalten(-10,-1.0,0.5)
	return _pruefe("rueckwaertsgang",klang.gang == -1) and ok


func _pruefe_nahwahl() -> bool:
	var stand: Dictionary = Konto._stand
	var w := spieler.waffe
	var vorher: int = w.art
	var schuesse: int = w.schuesse
	var munition: Array = w.magazin.duplicate()
	Konto._stand = Konto._spielstand({"waffen": 513, "geld": 84})
	spieler.waehle_waffe(Waffe.Art.FAUST)
	var ok := _pruefe("faust", w.art == Waffe.Art.FAUST and w.nahkampf() and not w._ansicht.visible)
	w.nachladen()
	ok = _pruefe("faust_ohne_munition", not w.feuern(Vector3.ZERO,Vector3.FORWARD,spieler) and w.schuesse == schuesse and w.magazin == munition) and ok
	spieler.waehle_waffe(Waffe.Art.MESSER)
	ok = _pruefe("messer_gesperrt",not Konto.hat_waffe(Waffe.Art.MESSER) and w.art == Waffe.Art.FAUST and not laeden.kaufe(7) and Konto.geld() == 84) and ok
	Konto.gutschrift(1)
	ok = _pruefe("messer_preis",laeden.kaufe(7) and Konto.geld() == 0) and ok
	Konto._lade(Konto._pfad)
	Konto.gutschrift(85)
	spieler.waehle_waffe(Waffe.Art.MESSER)
	ok = _pruefe("messer_bleibt",w.art == Waffe.Art.MESSER and w._ansicht.visible and w._ansicht.mesh != null and not laeden.kaufe(7) and Konto.geld() == 85) and ok
	ok = _pruefe("messer_ohne_munition", not w.feuern(Vector3.ZERO,Vector3.FORWARD,spieler) and w.schuesse == schuesse and w.magazin == munition) and ok
	Konto._stand = stand
	Konto.speichere()
	spieler.waehle_waffe(vorher)
	return ok


func _pruefe_ladenkasse() -> bool:
	var vorher := Konto.geld()
	innen.wechsle(spieler)
	if not _pruefe("kasse_laden", innen.ort == 4 and is_instance_valid(innen.raub.lade)):
		return false
	var aktion = innen.raub
	spieler.global_position = innen.raum.to_global(Vector3(0,0.04,-3.85))
	for i in 6: await get_tree().physics_frame
	var taste := InputEventKey.new()
	taste.keycode = KEY_B
	taste.physical_keycode = KEY_B
	taste.pressed = true
	Input.parse_input_event(taste)
	for i in 52: await get_tree().physics_frame
	var ok := _pruefe("kasse_schublade", aktion.wert > 0.2 and aktion.lade.lade.position.z > 0.02 and Konto.geld() == vorher)
	for i in 78: await get_tree().physics_frame
	var los := taste.duplicate() as InputEventKey
	los.pressed = false
	Input.parse_input_event(los)
	ok = _pruefe("kasse_alarm", polizei.hole_sterne() >= 2 and Konto.geld() == vorher + 220) and ok
	ok = _pruefe("kasse_sperre", aktion.blockiert(4) and not aktion.blockiert(5) and not aktion.lade.geld.visible) and ok
	polizei.verwische()
	spieler.global_position = innen.raum.to_global(Vector3(0,0.04,6.6))
	innen.wechsle(spieler)
	ok = _pruefe("kasse_ausgang", innen.ort == 0 and aktion.wert == 0.0) and ok
	return ok
