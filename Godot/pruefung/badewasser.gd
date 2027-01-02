extends RefCounted

## Pegel sind unabhängig vom Streaming. Die fünf Bahnfiguren für diesen
## Test liegen abseits aller Szenen, ohne echte Badegäste zu verändern.
static func pruefe(welt) -> Dictionary:
	var d: Dictionary = preload("res://strecke/inselbad.json").data
	var wasser = welt.spieler.wasser
	var werte := {}
	for name: String in d.becken:
		var b: Dictionary = d.becken[name]
		var innen := Vector3.ZERO
		for ecke: Array in b.ecken:
			innen += Vector3(ecke[0],0,ecke[1])/b.ecken.size()
		var a: Array = b.ring[0]
		var rand := Vector3(a[0]+a[2]*0.5,b.pegel,a[1]+a[3]*0.5)
		werte["bad_"+name] = absf(wasser.pegel(innen)-(b.pegel-0.085)) < 0.001 and not is_finite(wasser.pegel(rand))
	var betrieb := preload("res://scripts/badbetrieb.gd").new()
	betrieb.position.y = 700.0
	welt.add_child(betrieb)
	betrieb.set_process(false)
	betrieb.oeffne(d)
	await welt.get_tree().physics_frame
	var raum := betrieb.get_world_3d().direct_space_state
	var getroffen := 0
	for gast in betrieb.schwimmer:
		var ort := gast.kopf.global_position
		var q := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*2,ort,17)
		if raum.intersect_ray(q).get("collider") == gast: getroffen += 1
	werte.bad_fuenf_bahnen = getroffen == 5
	var gast := betrieb.schwimmer[0]
	var alt := gast.global_position
	gast.verletze(52,Vector3.DOWN,Schaden.Art.BESCHUSS)
	var verletzt := gast.leben == 48.0
	gast.verletze(52,Vector3.DOWN,Schaden.Art.BESCHUSS)
	gast.verletze(52,Vector3.DOWN,Schaden.Art.BESCHUSS)
	await welt.get_tree().physics_frame
	betrieb._zeit += 15.0
	gast.seit = 15.0
	betrieb._aktualisiere()
	werte.bad_bahnende = verletzt and gast.ist_ausgeschaltet() and gast.leben == 0.0 and gast.global_position == alt and gast.collision_layer == 0
	# Beim Blick auf das Bad bleibt die bestehende Figur erhalten.
	gast.seit = 20.0
	betrieb._aktualisiere()
	werte.bad_nachfolger = gast.is_queued_for_deletion() and betrieb.schwimmer[0] != gast and betrieb.schwimmer[0].variante != gast.variante and betrieb.schwimmer.size() == 5
	betrieb.queue_free()
	return werte
