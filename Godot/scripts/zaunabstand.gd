extends RefCounted
## Ein Lattenzaun misst sechs Meter. Das Zentrum kann im Garten liegen,
## während das Ende bereits bis zur Fahrbahn der nächsten Querstraße reicht.
const HALB := 3.0
const RAND := 0.12
const HOEHE := 0.78


## Der Zaun wird an den drei Kanten des Belagsdreiecks beschnitten.
## Die Gewichte und die Belagshöhe verlaufen linear entlang des Segments.
## Damit treffen wir auch schmale Spitzen zwischen zwei Zaunlatten.
static func schneidet(raster: Dictionary, mitte: Vector3, richtung: Vector3) -> bool:
	var m := Vector2(mitte.x,mitte.z)
	if absf(mitte.y-25.0)<0.75 and Stadt.auf_danziger_platz(m):
		return true
	var halb := Vector2(richtung.x,richtung.z).normalized()*HALB
	var a := m-halb
	var b := m+halb
	var lo := Vector2i(((a.min(b)-Vector2.ONE*RAND)/Gras.ZELLE).floor())
	var hi := Vector2i(((a.max(b)+Vector2.ONE*RAND)/Gras.ZELLE).floor())
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for dreieck: Array in raster.get(Vector2i(x,z),[]):
				if (dreieck[4] or dreieck[6]) and _trifft(a,b,mitte.y,dreieck):
					return true
	return false


static func _trifft(a: Vector2, b: Vector2, y: float, t: Array) -> bool:
	var u: Vector2 = t[1]
	var v: Vector2 = t[2]
	var start: Vector2 = a-t[0]
	var ende: Vector2 = b-t[0]
	var ab := start.dot(u)
	var ac := start.dot(v)
	var bb := ende.dot(u)
	var bc := ende.dot(v)
	var rand := Vector3((u+v).length(),u.length(),v.length())*RAND
	var von := Vector3(1.0-ab-ac,ab,ac)+rand
	var bis := Vector3(1.0-bb-bc,bb,bc)+rand
	var links := 0.0
	var rechts := 1.0
	for i in 3:
		if von[i]<0.0:
			if bis[i]<0.0:
				return false
			links = maxf(links,von[i]/(von[i]-bis[i]))
		elif bis[i]<0.0:
			rechts = minf(rechts,von[i]/(von[i]-bis[i]))
		if links>rechts:
			return false
	# Bei sehr spitzen Dreiecken reichen die verlängerten Kanten weit
	# über die Spitze hinaus. Auch die Querachse des Zauns muss überlappen.
	var normal := (b-a).orthogonal().normalized()
	var det := u.cross(v)
	var q0 := -start.dot(normal)
	var q1 := q0+normal.dot(Vector2(v.y,-v.x))/det
	var q2 := q0+normal.dot(Vector2(-u.y,u.x))/det
	if minf(q0,minf(q1,q2))>RAND or maxf(q0,maxf(q1,q2))< -RAND:
		return false
	var h: Vector3 = t[5]
	var ya := h.x+h.y*ab+h.z*ac
	var yb := h.x+h.y*bb+h.z*bc
	var tief := lerpf(ya,yb,links)
	var hoch := lerpf(ya,yb,rechts)
	return minf(tief,hoch)<=y+HOEHE and maxf(tief,hoch)>=y-HOEHE


static func frei(stadt: Stadt, wurzel: Node3D, mitte: Vector3, richtung: Vector3) -> bool:
	if schneidet(wurzel.get_meta(&"harte_bodenflaechen",{}),mitte,richtung):
		return false
	# Bei Sektorwechseln auch die andere Straßenseite prüfen. Keine
	# sechs Meter lange Blende über eine noch unbekannte Fläche legen.
	var sektor: Vector2i = wurzel.get_meta(&"index")
	var auslauf := richtung.abs()*HALB+Vector3(RAND,0,RAND)
	var lo := stadt.sektor_an(mitte-auslauf)
	var hi := stadt.sektor_an(mitte+auslauf)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var k := Vector2i(x,z)
			if k == sektor:
				continue
			var id: String = stadt._eintraege.get(k,{}).get("id","")
			var nachbar := stadt.wurzel_von(id)
			if not nachbar or schneidet(nachbar.get_meta(&"harte_bodenflaechen",{}),mitte,richtung):
				return false
	return true
