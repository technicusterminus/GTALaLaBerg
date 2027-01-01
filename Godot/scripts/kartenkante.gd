extends RefCounted
## Durchgehende Außenkontur von Stadt, Westanschluss, Bahndamm, den
## 176 Flurkacheln und dem Nordwesten mit dem Autobahnkreisel. Die gemeinsamen Kanten sind in beide Richtungen offen.
const STADT := Rect2(-2165, -1160, 3130, 3340)
const WEST := Rect2(-4555, 1780, 2400, 400)
const FLUR := Rect2(-5355, 2180, 4000, 6800)
const NORDWEST := Rect2(-3355, -220, 1200, 2000)
const BAHN := Rect2(-1355, 2180, 860, 5632)
const AUSSEN: Array[Vector2] = [
	Vector2(-2165, -1160), Vector2(965, -1160),
	Vector2(965, 2180), Vector2(-495, 2180),
	Vector2(-495, 7812), Vector2(-1355, 7812),
	Vector2(-1355, 8980), Vector2(-5355, 8980),
	Vector2(-5355, 2180), Vector2(-4555, 2180),
	Vector2(-4555, 1780), Vector2(-3355, 1780),
	Vector2(-3355, -220), Vector2(-2165, -220)
]


static func enthaelt(p: Vector2) -> bool:
	return STADT.has_point(p) or WEST.has_point(p) or FLUR.has_point(p) or BAHN.has_point(p) or NORDWEST.has_point(p)


## Die Bremsstrecke gilt nur quer zur Kante. Längs bleibt das Tempo erhalten.
## Zusätzlich zum physikalischen Bremsweg bleibt ein kurzer Auslauf für die
## letzten Zentimeter. So kommt die Bewegung auch bei variabler Schrittweite
## ohne Rückprall zur Ruhe. Die Feder ist nur für dynamische Fahrzeuge nötig,
## die Motor und Gefälle nach der Begrenzung noch nach außen drücken können.
static func bremse(ort: Vector3, v: Vector3, platz: float = 0.8, verzug: float = 7.0,
		feder: bool = false) -> Vector3:
	var w := Vector2(v.x, v.z)
	if not feder and w == Vector2.ZERO:
		return v
	var p := Vector2(ort.x, ort.z)
	var auslauf := 0.14
	var reichweite := platz + w.length_squared() / (2.0 * verzug) + w.length() * auslauf
	# Häufigster Fall im Stadtverkehr. Kein Dateizugriff und kein Physikstrahl.
	if reichweite < 1500.0 and (STADT.grow(-reichweite).has_point(p) or FLUR.grow(-reichweite).has_point(p)):
		return v
	var ziel := w
	for i in AUSSEN.size():
		var anfang := AUSSEN[i - 1]
		var kante := AUSSEN[i] - anfang
		var entlang := kante.sign()
		var hinaus := entlang.orthogonal()
		var tempo := w.dot(hinaus)
		if tempo < 0.0 or (tempo == 0.0 and not feder):
			continue
		var abstand := (anfang - p).dot(hinaus)
		if abstand < -platz or abstand > reichweite:
			continue
		# Auf die voraussichtliche Querung prüfen. Dadurch greifen die kurzen
		# Kanten an den Innenecken nur bei einer Fahrt aus dem Gebiet heraus.
		var rest := abstand - platz
		var zeit := maxf(rest, 0.0) / maxf(tempo, 0.0001)
		var jetzt := (p - anfang).dot(entlang)
		var treffpunkt := jetzt + w.dot(entlang) * zeit
		# Um eine Innenecke kann der Weg frei weiterführen. An einer Außenecke
		# dagegen bremsen beide Seiten, auch wenn eine zuerst erreicht wird.
		if treffpunkt < -platz:
			if jetzt < -platz or (AUSSEN[i - 2] - anfang).dot(hinaus) > 0.0:
				continue
		var ende := kante.dot(entlang) + platz
		if treffpunkt > ende:
			var danach := AUSSEN[(i + 1) % AUSSEN.size()]
			if jetzt > ende or (danach - anfang).dot(hinaus) > 0.0:
				continue
		var grenze := 0.0
		if rest > 0.0:
			var reserve := verzug * auslauf
			grenze = sqrt(2.0 * verzug * rest + reserve * reserve) - reserve
		elif feder:
			grenze = maxf(-1.0, rest * 4.0)
		var zu_schnell := ziel.dot(hinaus) - grenze
		if zu_schnell > 0.0:
			ziel -= hinaus * zu_schnell
	return Vector3(ziel.x, v.y, ziel.y)
