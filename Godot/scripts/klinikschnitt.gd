extends RefCounted
## Unter dem Portal von S_N4_P0 liegt ein eigener achteckiger LoD2-Anbau.
## Seine Dachfläche schneidet den Empfang in Kopfhöhe. Die höhere Rückwand
## des Klinikums und das Pflaster unter dem Eingang bleiben vollständig.

static func _am_anbau(p: Vector3) -> bool:
	var ort := (p - Klinikum.EINGANG).rotated(Vector3.UP, -Klinikum.ACHSE)
	if absf(ort.y - 1.64) > 0.02 and absf(ort.y + 3.008) > 0.02:
		return false
	return ort.x >= -2.65 and ort.x <= 2.51 and ort.z >= -5.76 and ort.z <= 0.02


static func oeffne(e: Dictionary, teile: Array, boden: PackedVector3Array) -> PackedVector3Array:
	if e.id != "S_N4_P0":
		return boden
	var ecken := {}
	for i in teile.size():
		if e.abschnitte[i].n not in ["LoD2_WandSchuppen", "LoD2_Flachdach"]:
			continue
		var p: PackedVector3Array = teile[i].pos
		var idx: PackedInt32Array = teile[i].idx
		var rest := PackedInt32Array()
		var von := 0
		for j in range(0, idx.size(), 3):
			var a := p[idx[j]]
			var b := p[idx[j + 1]]
			var c := p[idx[j + 2]]
			if not (_am_anbau(a) and _am_anbau(b) and _am_anbau(c)):
				continue
			ecken[a] = true
			ecken[b] = true
			ecken[c] = true
			rest.append_array(idx.slice(von, j))
			von = j + 3
		if von > 0:
			rest.append_array(idx.slice(von))
			teile[i].idx = rest

	# Das Kollisionsnetz enthält dieselben 16 Ecken in Weltkoordinaten.
	# Alle drei müssen zum Anbau gehören, auch bei anderer Drehrichtung.
	if ecken.is_empty() or boden.is_empty():
		return boden
	var frei := PackedVector3Array()
	var anfang := 0
	for j in range(0, boden.size(), 3):
		if ecken.has(boden[j]) and ecken.has(boden[j + 1]) and ecken.has(boden[j + 2]):
			frei.append_array(boden.slice(anfang, j))
			anfang = j + 3
	frei.append_array(boden.slice(anfang))
	return frei
