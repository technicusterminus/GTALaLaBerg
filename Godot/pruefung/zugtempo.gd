extends RefCounted
## Kurzer Fahrplanvergleich mit den echten Haltepositionen. Die Spielfigur
## und die beiden laufenden Züge bleiben während dieser Prüfung unangetastet.
const Zug := preload("res://scripts/regionalbahn.gd")
const Takt := 0.1


static func _fahrzeit(halte: PackedFloat32Array, tempo: float) -> Dictionary:
	var probe := Zug.new()
	probe.halte = halte
	probe.hoechsttempo = tempo
	probe.richtung = 1
	probe.strecke = halte[0]
	probe.tempo = 0.0
	var spitze := 0.0
	var sauber := true
	var sekunden := PackedFloat32Array()
	for nr in range(1,halte.size()):
		probe.wartezeit = 0.0
		var zeit := 0.0
		while probe.letztes_ziel != nr and zeit < 400.0:
			var start := probe.strecke
			var v := probe.tempo
			probe._fahrt(Takt)
			spitze = maxf(spitze,probe.tempo)
			sauber = sauber and probe.tempo-v <= 0.161 and v-probe.tempo <= 0.181 \
					and probe.strecke >= start and probe.strecke-start <= Takt*tempo+0.001
			zeit += Takt
		sauber = sauber and probe.strecke == halte[nr] and probe.tempo == 0 and probe.wartezeit > 0
		sekunden.append(zeit)
	probe.free()
	return {"zeit":sekunden,"spitze":spitze,"sauber":sauber}


## Erste Vollschranke nach der Abfahrt und bei Rückfahrt mit Vorspulen.
static func _schranke(zug, rueckfahrt: bool) -> bool:
	var probe := Zug.new()
	probe.halte = zug.halte
	probe.hoechsttempo = zug.hoechsttempo
	probe.station = 0 if rueckfahrt else 1
	probe.richtung = -1 if rueckfahrt else 1
	probe.strecke = zug.halte[0]+(zug.VORLAUF if rueckfahrt else 0.0)
	probe.tempo = zug.hoechsttempo if rueckfahrt else 0.0
	var schranke := Bahnuebergang.new()
	schranke.bei = zug.uebergaenge[0].bei
	schranke.gesichert = true
	var gequert := false
	var sauber := true
	for i in 240:
		schranke.aktualisiere(Takt,probe.strecke,Zug.HALB*2,probe.tempo*probe.richtung,Zug.ANZUG,absf(probe.halte[probe.station]-probe.strecke))
		probe._fahrt(Takt)
		if absf(schranke.bei-probe.strecke) < Zug.HALB*2+3.3:
			gequert = true
			sauber = sauber and schranke.zu and schranke.stellung == 1.0
	var frei := not schranke.zu and schranke.stellung == 0.0
	schranke.free()
	probe.free()
	return gequert and sauber and frei


static func pruefe(welt) -> Dictionary:
	var rb = welt.bahn
	var ft = welt.sued.bahn
	var trocken := 0
	for zug in [rb,ft]:
		for wagen in zug.wagen:
			var schutz := wagen.get_node_or_null("Regenschutz") as GPUParticlesCollisionBox3D
			if schutz == null or schutz.cull_mask != Wetter.REGENEBENE:
				continue
			var raum := AABB(schutz.position-schutz.size*0.5,schutz.size)
			if raum.has_point(Vector3(-1.35,0.82,-9.4)) and raum.has_point(Vector3(1.35,3.10,8.94)) \
					and not raum.has_point(Vector3(1.55,2.0,1.0)):
				trocken += 1
	var stadt := _fahrzeit(PackedFloat32Array([rb.halte[0],rb.halte[1]]),rb.hoechsttempo)
	var land := _fahrzeit(ft.halte,ft.hoechsttempo)
	print("ZUGTEMPO Schule ",stadt," Fuchstal ",land," Regenschutz ",trocken)
	return {
		"regenschutz":trocken == 4,
		"schulhalt":stadt.sauber and absf(stadt.spitze-30.0)<0.01 and absf(stadt.zeit[0]-41.0)<0.25,
		"landfahrt":land.sauber and absf(land.spitze-40.0)<0.01 and absf(land.zeit[0]-156.2)<0.25 \
				and absf(land.zeit[1]-53.3)<0.25 and absf(land.zeit[2]-59.5)<0.25,
		"schranke_abfahrt":_schranke(ft,false),
		"schranke_spulen":_schranke(ft,true),
	}
