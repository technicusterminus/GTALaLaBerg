extends SceneTree
## Eigentempo der Laufclips: wie schnell gleitet der stehende Fuss im Clip nach hinten?
## Daraus folgt die Abspielgeschwindigkeit, bei der die Fuesse nicht rutschen.
func _initialize() -> void:
	_lauf.call_deferred()
func _lauf() -> void:
	var f := Figur.mensch(0)
	var halter := Node3D.new()
	root.add_child(halter)
	halter.add_child(f)
	f.passe_an()
	await process_frame
	var sk: Skeleton3D = f.find_children("*", "Skeleton3D", true, false)[0]
	var li := sk.find_bone("foot_l")
	var re := sk.find_bone("foot_r")
	var lib := f._anim.get_animation_list()
	print("SCHRITT clips ", ",".join(lib))
	for clip in ["Sprint", "Run", "Jump", "Jump_Start", "Jump_Land"]:
		f._aktuell = ""
		f.spiele(clip, 1.0)
		for i in 40:
			await process_frame
		var spur := []   # [zeit, fuss_l, fuss_r]
		var t := 0.0
		for i in 300:
			await process_frame
			t += root.get_process_delta_time()
			spur.append([t, sk.global_transform * sk.get_bone_global_pose(li).origin, sk.global_transform * sk.get_bone_global_pose(re).origin])
		var werte: Array[float] = []
		for seite in [1, 2]:
			var tief := 99.0
			for e in spur:
				tief = minf(tief, e[seite].y)
			for i in range(1, spur.size()):
				var p: Vector3 = spur[i][seite]
				var q: Vector3 = spur[i - 1][seite]
				if p.y < tief + 0.015 and q.y < tief + 0.015:
					werte.append((p.z - q.z) / (spur[i][0] - spur[i - 1][0]))
		werte.sort()
		print("SCHRITT %s eigentempo=%.2f m/s (q25 %.2f q75 %.2f) laenge=%.2f s" % [clip, werte[werte.size() / 2],
				werte[werte.size() / 4], werte[werte.size() * 3 / 4], f._anim.current_animation_length])
	quit(0)
