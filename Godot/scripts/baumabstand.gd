extends RefCounted
## Stammquerschnitt gegen die sichtbare Fahrbahn auf derselben Höhe.
## Die inversen Dreieckskoordinaten liegen im 12-m-Raster bereits vor.
## Kein Raycast und kein zweiter Index für die ganze Stadt.


static func raster(wurzel: Node) -> Dictionary:
	var knoten := wurzel
	while knoten != null:
		if knoten.has_meta(&"harte_bodenflaechen"):
			return knoten.get_meta(&"harte_bodenflaechen")
		knoten = knoten.get_parent()
	return {}


static func schneidet(hart: Dictionary, fuss: Vector3, radius: float) -> bool:
	var p := Vector2(fuss.x,fuss.z)
	if absf(fuss.y-25.0)<0.75 and Stadt.auf_danziger_platz(p):
		return true
	var klein := Vector2i(floori((p.x-radius)/Gras.ZELLE),floori((p.y-radius)/Gras.ZELLE))
	var gross := Vector2i(floori((p.x+radius)/Gras.ZELLE),floori((p.y+radius)/Gras.ZELLE))
	if klein==gross and not hart.has(klein):
		return false
	for x in range(klein.x,gross.x+1):
		for z in range(klein.y,gross.y+1):
			var k := Vector2i(x,z)
			if not hart.has(k): continue
			for t: Array in hart[k]:
				if not t[4]: continue
				var a: Vector2 = t[0]
				var f: Vector2 = t[1]
				var g: Vector2 = t[2]
				var d := p-a
				var b := d.dot(f)
				var c := d.dot(g)
				var u := 1.0-b-c
				var h: Vector3 = t[5]
				if minf(u,minf(b,c))>=0.0:
					if absf(h.x+b*h.y+c*h.z-fuss.y)<0.75: return true
					continue
				# Erst die drei geraden Kanten ausschließen. Nur am Rand
				# braucht es noch die Endpunkte und die interpolierte Höhe.
				var r2 := radius*radius
				if (b<0.0 and b*b>r2*f.length_squared()) or (c<0.0 and c*c>r2*g.length_squared()) \
						or (u<0.0 and u*u>r2*(f+g).length_squared()): continue
				var det := f.cross(g)
				if is_zero_approx(det): continue
				var ab := Vector2(g.y,-g.x)/det
				var ac := Vector2(-f.y,f.x)/det
				if b<0.0 and _rand(d,ac,h.x-fuss.y,h.z,r2): return true
				if c<0.0 and _rand(d,ab,h.x-fuss.y,h.y,r2): return true
				if u<0.0 and _rand(d-ab,ac-ab,h.x+h.y-fuss.y,h.z-h.y,r2): return true
	return false


static func _rand(p: Vector2, kante: Vector2, y: float, gefaelle: float, r2: float) -> bool:
	var t := clampf(p.dot(kante)/kante.length_squared(),0.0,1.0)
	return p.distance_squared_to(kante*t)<r2 and absf(y+gefaelle*t)<0.75
