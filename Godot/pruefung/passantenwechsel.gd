extends RefCounted
## Eine eigene Strecke außerhalb der Stadt. Keine vorhandene Person oder
## Route ändern. Die Wartefrist kürzen, den normalen Wechsel durchlaufen.

static func pruefe(welt) -> Dictionary:
	var werte := {"passant_sicht": false, "passant_tot": false,
			"passant_neue_person": false, "passant_anzahl": false, "passant_szene": false}
	var baum: SceneTree = welt.get_tree()
	var verkehr: Verkehr = welt.verkehr
	var leben = welt.belebung
	var kamera := Camera3D.new()
	welt.add_child(kamera)
	kamera.global_position = Vector3(0, 700, 0)
	werte.passant_sicht = not Passant.ausser_sicht(kamera, Vector3(0, 700, -60)) \
			and not Passant.ausser_sicht(kamera, Vector3(0, 700, 5)) \
			and Passant.ausser_sicht(kamera, Vector3(0, 700, 60))
	kamera.queue_free()

	var anzahl := verkehr.passanten.size()
	var poolgroesse: int = leben._pool.size()
	var alt := Passant.new()
	var ort := Vector3(9000, 700, 9000)
	alt.weg.setze(PackedVector3Array([ort, ort + Vector3.FORWARD * 20.0]), false)
	alt.weg.bewege(8.0)
	alt.position = verkehr.to_local(alt.weg.ort)
	alt.farbe = 42
	alt.weg_frei.connect(leben._besetze_weg)
	verkehr.passanten.append(alt)
	verkehr.add_child(alt)
	alt.set_physics_process(false)
	leben._pool.append(alt)
	leben._belegt[alt] = 15
	alt.verletze(52.0, Vector3.RIGHT, Schaden.Art.BESCHUSS)
	var verwundet := not alt.tot and alt.leben == 48.0
	alt.verletze(52.0, Vector3.RIGHT, Schaden.Art.BESCHUSS)
	alt.verletze(50.0, Vector3.RIGHT, Schaden.Art.ANPRALL)
	await baum.physics_frame
	alt._physics_process(1.0 / 60.0)
	werte.passant_tot = verwundet and alt.tot and alt.leben == 0.0 and alt.collision_layer == 0 and alt.collision_mask == 0 \
			and not alt.is_queued_for_deletion() and verkehr.passanten[anzahl] == alt
	alt._liegt_bis = 0.0
	alt._physics_process(1.0 / 60.0)
	var neu := verkehr.passanten[anzahl]
	neu.set_physics_process(false)
	werte.passant_neue_person = neu != alt and alt.tot and alt.leben == 0.0 \
			and alt.is_queued_for_deletion() and neu.farbe != alt.farbe and neu.leben == 100.0 \
			and neu.weg.route == alt.weg.route and neu.weg.ort != alt.weg.ort \
			and neu.weg_frei.is_connected(leben._besetze_weg) and neu.is_in_group("stadtspaziergang")
	await baum.physics_frame
	werte.passant_anzahl = not is_instance_valid(alt) and verkehr.passanten.size() == anzahl + 1 \
			and leben._pool.size() == poolgroesse + 1 and leben._pool.back() == neu \
			and leben._belegt.get(neu) == 15
	leben._belegt.erase(neu)
	leben._pool.erase(neu)
	verkehr.passanten.erase(neu)
	neu.queue_free()

	# Ein ortsfester Gast, etwa am Inselbad, verbleibt beim Besitzer.
	var gast := Passant.new()
	gast.position = ort
	welt.add_child(gast)
	gast.verletze(125.0, Vector3.RIGHT, Schaden.Art.BESCHUSS)
	gast._liegt_bis = 0.0
	gast._physics_process(1.0 / 60.0)
	werte.passant_szene = gast.tot and gast.leben == 0.0 and not gast.visible \
			and not gast.is_queued_for_deletion() and not gast.is_physics_processing()
	gast.queue_free()
	return werte
