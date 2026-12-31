extends RefCounted
## Masten im Boden und neben der Straße, Leitungen an beiden Enden fest und hoch genug.


static func pruefe(welt) -> Dictionary:
	var baum: SceneTree = welt.get_tree()
	var d = welt.freileitung
	# Die nächste Trasse muss vollständig stehen und hängen.
	var ort: Vector3 = welt.spieler.global_position
	var nah := 0
	var weite := INF
	for t in d._trassen.size():
		for i in d._trassen[t].size():
			var w: float = (d._ort(t,i)-ort).slide(Vector3.UP).length()
			if w < weite:
				weite = w
				nah = t
	var felder: int = d._trassen[nah].size()-1
	var frist := Time.get_ticks_msec()+60000
	while Time.get_ticks_msec() < frist:
		var fertig: bool = d.auftraege_aktiv == 0
		for i in felder:
			fertig = fertig and d.felder.has(Vector2i(nah,i)) and is_instance_valid(d.felder[Vector2i(nah,i)])
		if fertig:
			break
		await baum.physics_frame
	var raum: PhysicsDirectSpaceState3D = welt.get_world_3d().direct_space_state
	var zahl := 0
	var auf_strasse := 0
	var spannen := 0
	var lose := 0
	var tief := INF
	var im_haus := 0
	for m: Vector2i in d.masten:
		if not d._steht(m) or not d.masten[m].knoten.visible:
			continue
		zahl += 1
		var e: Dictionary = d.masten[m]
		if Gras.auf_fahrbahn(e.knoten.get_parent(),e.fuss):
			auf_strasse += 1
		if not d.felder.has(m) or not is_instance_valid(d.felder[m]):
			continue
		spannen += 1
		var n := m+Vector2i(0,1)
		var inst: MeshInstance3D = d.felder[m]
		var punkte: PackedVector3Array = inst.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in 4:
			var h: Vector2 = d.HALTER[i]
			var a: Vector3 = inst.position+punkte[i*26]
			var b: Vector3 = inst.position+punkte[i*26+25]
			if a.distance_to(e.spitze+e.quer*h.x+Vector3.UP*h.y) > 0.01 \
					or b.distance_to(d.masten[n].spitze+d.masten[n].quer*h.x+Vector3.UP*h.y) > 0.01:
				lose += 1
		# Der unterste Draht über Straße, Feld und Dächern.
		for i in range(2,24,2):
			var p: Vector3 = inst.position+punkte[3*26+i]
			var t := raum.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*20.0,p-Vector3.UP*30.0,1))
			if not t.is_empty():
				tief = minf(tief,p.y-t.position.y)
				im_haus += 1 if p.y < t.position.y else 0
	print("FREILEITUNG Masten=%d Fahrbahn=%d Spannen=%d lose=%d niedrigste=%.2f m verdeckt=%d" % [zahl,auf_strasse,spannen,lose,tief,im_haus])
	return {"vollstaendig":felder > 3 and zahl > felder and spannen >= felder,"fahrbahn_frei":auf_strasse == 0,"fest":lose == 0,"hoehe":tief > 4.5}
