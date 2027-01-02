extends RefCounted
## Eine echte Straßenfigur über der Stadt, außerhalb der Hörweite von
## Zeugen. Sie belegt keinen der begrenzten Plätze für nahe Passanten.


static func _sitzt(f: Figur) -> bool:
	if f.liegt() or f._aktuell not in ["Sitzen", "Sitzen_Reden"] or not f.position.is_zero_approx():
		return false
	if f._anim.current_animation not in ["Sitting_Idle", "Sitting_Talking"]:
		return false
	var becken := f._sitzskelett.get_bone_global_pose(f._sitzbecken).origin
	var ort := f.to_local(f._sitzskelett.to_global(becken))
	return ort.distance_to(Vector3(0, 0.60, 0.02)) < 0.015


static func pruefe(welt) -> Dictionary:
	var baum: SceneTree = welt.get_tree()
	var werte := {"sitzmodell": false, "sitztreffer": false, "sitzanprall": false,
			"sitzhaltung": false, "sitzerholung": false}
	var f := Figur.mensch(Figur.MENSCHEN.find("Rollstuhlfahrer"))
	if f == null or not f.echt:
		if f != null:
			f.free()
		return werte
	var p := Passant.new()
	p.position = Vector3(0, 700, 0)
	welt.add_child(p)
	p.set_physics_process(false)
	p._figur = f
	p._instanz.hide()
	p.set_process(true)
	f.strassenanimation = true
	p.add_child(f)
	f.passe_an()
	f.einkleiden(41)
	f.setze_in_rollstuhl()
	if f._rollstuhl != null and f._sitzreflex != null and f._sitzbecken >= 0:
		werte.sitzmodell = _sitzt(f) and not f._sitzreflex.wirbel.has(-1)
		p.verletze(9.0, Vector3.RIGHT, Schaden.Art.BESCHUSS)
		await baum.create_timer(0.12).timeout
		werte.sitztreffer = _sitzt(f) and f._sitzreflex.neigung.z < -0.025
		p.verletze(22.0, Vector3.LEFT, Schaden.Art.ANPRALL)
		await baum.create_timer(0.14).timeout
		werte.sitzanprall = _sitzt(f) and f._sitzreflex.neigung.z > 0.025 and p._reaktion == null
		p.verletze(80.0, Vector3.FORWARD, Schaden.Art.ANPRALL)
		await baum.create_timer(0.55).timeout
		werte.sitzhaltung = _sitzt(f) and p.ist_ausgeschaltet() and f._sitzreflex.neigung.x < -0.25
		# Nur die Wartefrist kürzen. Die Erholung übernimmt der normale Physikschritt.
		p._liegt_bis = 0.0
		p._physics_process(1.0 / 60.0)
		await baum.create_timer(0.2).timeout
		werte.sitzerholung = _sitzt(f) and not p.ist_ausgeschaltet() and f._sitzreflex.neigung.length() < 0.045
	# Ohne Zuteilung aus dem Figurenkontingent darf beim Entfernen auch
	# kein Platz darin frei werden. Die Figur bleibt als Kind am Passanten.
	p._figur = null
	p.queue_free()
	return werte
