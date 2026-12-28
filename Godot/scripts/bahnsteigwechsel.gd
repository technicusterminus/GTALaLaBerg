extends Node3D
## Eine Reisegruppe pro Wagen: je ein wartender Gast an beiden Bahnsteigen und
## ein Gast im Zug. Dieselben Figuren wechseln bei jedem Halt ihre Plätze.

const TUER_Z := -2.87
var wagen: Node3D
var seite: int
var versatz: float
var an_bord: Figur
var wartende: Array[Figur] = []
var halt := -1
var platzseite := -1
var einstieg_start := Vector3.ZERO
var eingestiegen := false
var ausgestiegen := false

func aufstellen(body: Node3D, lagen: Array[Transform3D], index: int, bahnsteigseite: int = 1) -> void:
	wagen = body
	seite = bahnsteigseite if wagen.basis.x.x > 0 else -bahnsteigseite
	versatz = index * 0.4
	for i in lagen.size():
		var gast := Figur.mensch(3 + index*3+i)
		add_child(gast)
		gast.passe_an()
		gast.global_position = lagen[i] * _warteplatz()
		gast.rotation.y = atan2(lagen[i].basis.x.x*seite,lagen[i].basis.x.z*seite)
		wartende.append(gast)
	an_bord = Figur.mensch(5 + index*3)
	wagen.add_child(an_bord)
	an_bord.passe_an()
	_setzen(an_bord)

func _warteplatz() -> Vector3:
	return Vector3(seite*(3.8+versatz),0.49,TUER_Z+1.25)

func _sitz() -> Vector3:
	return Vector3(seite*0.87,0.82,-4.84)

func _setzen(gast: Figur) -> void:
	gast.position = _sitz()
	gast.rotation = Vector3(0,PI,0)
	gast.spiele("Sitzen")

func wechsel(station: int, sekunden: float) -> void:
	if halt == -1:
		halt = station
		platzseite = -1 if wagen.to_local(wartende[halt].global_position).z >= TUER_Z else 1
		eingestiegen = false
		ausgestiegen = false
	if eingestiegen or sekunden < 1.85 + versatz:
		return
	var draussen := Vector3(seite*2.28,0.49,TUER_Z)
	var schwelle := Vector3(seite*1.38,0.82,TUER_Z)
	var innen := Vector3(seite*0.30,0.82,TUER_Z)
	var gang := Vector3(seite*0.27,0.82,-4.84)
	# Auf dem Bahnsteig gehen die Aussteiger an den seitlich Wartenden vorbei.
	var freier_platz := Vector3(seite*3.35,0.49,TUER_Z+platzseite*1.65)
	if not ausgestiegen:
		var weg := PackedVector3Array([_sitz(),gang,innen,schwelle,draussen,freier_platz])
		if _gehen(an_bord,weg,(sekunden-1.85-versatz)*1.30):
			an_bord.reparent(self,true)
			an_bord.spiele("Idle")
			ausgestiegen = true
		return
	var gast := wartende[halt]
	if gast.get_parent() != wagen:
		# Der Warteplatz kann nach dem letzten Ausstieg auf der anderen Seite der Tür liegen.
		gast.reparent(wagen,true)
		einstieg_start = gast.position
	var einstieg := PackedVector3Array([einstieg_start,draussen,schwelle,innen,gang,_sitz()])
	if _gehen(gast,einstieg,maxf(0,sekunden-8.45-versatz)*1.38):
		_setzen(gast)
		wartende[halt] = an_bord
		an_bord = gast
		eingestiegen = true

func _gehen(gast: Figur, weg: PackedVector3Array, meter: float) -> bool:
	for i in range(1,weg.size()):
		var delta := weg[i]-weg[i-1]
		var laenge := delta.length()
		if meter < laenge and laenge > 0.001:
			gast.position = weg[i-1]+delta*(meter/laenge)
			gast.rotation.y = atan2(-delta.x,-delta.z)
			gast.spiele("Walk" if meter > 0 else "Idle")
			return false
		meter -= laenge
	gast.position = weg[-1]
	return true
