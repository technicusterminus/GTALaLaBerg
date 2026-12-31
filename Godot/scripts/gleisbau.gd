extends Brueckenmodell
## Trasse der Fuchstalbahn für alles neben dem Zug: Übergänge, Lichtraum, Einbauten.
## Die Achse ist dieselbe, die auch Zug und Bahndamm benutzen.
const DATEN := preload("res://strecke/fuchstalbahn.json")
static var _achse := PackedVector3Array()


static func achse() -> PackedVector3Array:
	if _achse.is_empty():
		for p: Array in DATEN.data.achse:
			_achse.append(Vector3(p[0],p[1],p[2]))
	return _achse


## Quer nach Osten. Die Achse läuft von Landsberg nach Süden.
static func osten(i: int) -> Vector3:
	var a := achse()
	var d := a[maxi(0,i-1)].direction_to(a[mini(a.size()-1,i+1)])
	return -Vector3(d.x,0,d.z).normalized().cross(Vector3.UP)


## Liegt ein Möbel oder Strauch im Weg des Zuges? Nur für die Stadtstrecke nötig.
static func im_lichtraum(ort: Vector3,radius: float) -> bool:
	var a := achse()
	if ort.z < a[0].z or ort.z > 2200:
		return false
	var links := 0
	var rechts := a.size()-1
	while rechts-links>1:
		var mitte := (links+rechts)>>1
		if a[mitte].z<ort.z:links=mitte
		else:rechts=mitte
	for i in range(maxi(0,links-3),mini(a.size()-1,links+4)):
		var q := Geometry3D.get_closest_point_to_segment(Vector3(ort.x,a[i].y,ort.z),a[i],a[i+1])
		if Vector2(q.x-ort.x,q.z-ort.z).length()<1.75+radius and ort.y<q.y+3.85 and ort.y+6.0>q.y:
			return true
	return false


## Lichtraum beider Bahnen. Steht hier statt in rueckweg.gd, weil jede Änderung dort
## die gebackenen Bodenpakete und Fassaden entwertet (vorlagen.gd).
static func auf_gleis(ort: Vector3,radius: float) -> bool:
	return preload("res://scripts/rueckweg.gd").im_lichtraum(ort,radius) or im_lichtraum(ort,radius)


## Achspunkt, der einer Nord-Süd-Lage am nächsten liegt. Z wächst entlang der Strecke.
static func index_bei(z: float) -> int:
	var a := achse()
	var links := 0
	var rechts := a.size()-1
	while rechts-links>1:
		var mitte := (links+rechts)>>1
		if a[mitte].z<z:links=mitte
		else:rechts=mitte
	return links if z-a[links].z<a[rechts].z-z else rechts


func _fest(knoten: Node3D,mesh: Mesh) -> void:
	var form := CollisionShape3D.new()
	var grund := mesh.create_trimesh_shape()
	grund.backface_collision=true
	form.shape=grund
	var body := StaticBody3D.new()
	body.add_child(form)
	knoten.add_child(body)


func _block(eltern: Node3D,lage: Transform3D,masse: Vector3) -> void:
	var body := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var kasten := BoxShape3D.new()
	kasten.size=masse
	form.shape=kasten
	body.add_child(form)
	eltern.add_child(body)
	body.transform=lage


func _text(eltern: Node3D,ort: Vector3,wort: String,hoehe: float,farbe: Color,gier := 0.0) -> Label3D:
	var t := Label3D.new()
	t.text=wort
	t.font_size=64
	t.pixel_size=hoehe/64.0
	t.outline_size=0
	t.modulate=farbe
	t.position=ort
	t.rotation.y=gier
	t.visibility_range_end=110
	eltern.add_child(t)
	return t
