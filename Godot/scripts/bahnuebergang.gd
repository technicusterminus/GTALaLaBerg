class_name Bahnuebergang
extends Node3D
## Bahnübergang der Fuchstalbahn: Andreaskreuze überall, Blinklicht und Schranken dort,
## wo sie auch in OpenStreetMap stehen. Der KI-Verkehr hält vor geschlossenen Übergängen.
const Bau := preload("res://scripts/gleisbau.gd")
const HALB := 3.3
static var alle: Array[Bahnuebergang] = []
var bei := 0.0                 ## Meter auf der Strecke
var gesichert := false
var halbschranke := false
var zu := false
var stellung := 0.0            ## 0 offen, 1 geschlossen
var _baeume: Array[Node3D] = []
var _lichter: Array[MeshInstance3D] = []
var _an: StandardMaterial3D
var _aus: StandardMaterial3D
var _uhr := 0.0
var _hell := false


func _enter_tree() -> void:
	alle.append(self)


func _exit_tree() -> void:
	alle.erase(self)


## wege: Richtung der Straße nach Westen und nach Osten (bahndamm.gd, WEGE), leer bei rechtem Winkel.
## halbe_breite: halbe Fahrbahn. Auf einer breiten, schräg kreuzenden Straße stehen die Bäume quer zur Straße.
func baue(index: int,schranke: String,wege := [],halbe_breite := HALB) -> void:
	var bau := Bau.new()
	var quer := Bau.osten(index)
	position=Bau.achse()[index]
	basis=Basis(quer,Vector3.UP,quer.cross(Vector3.UP))
	gesichert=schranke!="no"
	halbschranke=schranke=="half"
	_an=Bau._material("#ff2a1a")
	_an.emission_enabled=true
	_an.emission=Color("#ff2a1a")
	_an.emission_energy_multiplier=3.0
	_aus=Bau._material("#2c0f0d",0.3)
	var weiss := Bau._material("#f2f0e8",0.6)
	var rot := Bau._material("#c3211d",0.6)
	var grau := Bau._material("#6b7172",0.5,0.4)
	# Straße läuft entlang X; für jede Fahrtrichtung steht das Zeichen rechts.
	for s: float in [-1,1]:
		var mast := Node3D.new()
		add_child(mast)
		# Kreuzt die Straße schräg, rückt das Zeichen mit ihrem Rand, sonst stünde es in der Fahrspur.
		var schraeg := 0.0
		if not wege.is_empty():
			var hin: Vector2 = wege[1 if s>0 else 0]
			var lokal := basis.inverse()*Vector3(hin.x,0,hin.y)
			schraeg=lokal.z/lokal.x
		var strecken := sqrt(1.0+schraeg*schraeg)
		var breit := halbe_breite>HALB
		var laenge := halbe_breite+0.15
		# Quer zur schrägen Straße reicht die Baumspitze näher ans Gleis: Der ganze Baum rückt zurück.
		var zurueck := maxf(schraeg,0.0)*laenge/strecken if breit else 0.0
		mast.position=Vector3(s*(4.3+zurueck),0,s*((4.3+zurueck)*schraeg-(halbe_breite+0.7)*strecken))
		mast.rotation.y=(PI/2 if s>0 else -PI/2)-(atan(schraeg) if breit else 0.0)
		bau._quader(mast,Vector3(0,1.4,0),Vector3(0.09,3.3,0.09),grau)
		for w: float in [-1,1]:
			var arm := Node3D.new()
			mast.add_child(arm)
			arm.position=Vector3(0,2.65,0.07)
			arm.rotation.z=w*0.62
			bau._quader(arm,Vector3.ZERO,Vector3(1.25,0.17,0.025),weiss)
			for e: float in [-1,1]:bau._quader(arm,Vector3(e*0.50,0,0.003),Vector3(0.25,0.172,0.026),rot)
		bau._block(self,mast.transform*Transform3D(Basis.IDENTITY,Vector3(0,1.4,0)),Vector3(0.12,2.8,0.12))
		if not gesichert:continue
		bau._quader(mast,Vector3(0,1.85,0.06),Vector3(0.36,0.52,0.12),Bau._material("#1b1d1e"))
		var linse := MeshInstance3D.new()
		var kugel := SphereMesh.new()
		kugel.radius=0.11
		kugel.height=0.22
		kugel.radial_segments=12
		kugel.rings=6
		linse.mesh=kugel
		linse.scale.z=0.35
		linse.position=Vector3(0,1.88,0.125)
		linse.material_override=_aus
		mast.add_child(linse)
		_lichter.append(linse)
		for ende: float in ([-s] if halbschranke else [-s,s]):
			var bock := Node3D.new()
			add_child(bock)
			bock.position=Vector3(s*3.6,0,ende*(HALB+0.35))
			if breit:
				bock.position=Vector3(s*(3.6+zurueck),0,s*(3.6+zurueck)*schraeg+ende*(halbe_breite+0.35)*strecken)
				bock.rotation.y=-atan(schraeg)
			bau._quader(bock,Vector3(0,0.5,0),Vector3(0.34,1.1,0.34),grau)
			var baum := Node3D.new()
			bock.add_child(baum)
			baum.position=Vector3(0,1.0,0)
			for j in 6:
				bau._quader(baum,Vector3(0,0,-ende*(0.2+(j+0.5)*laenge/6)),Vector3(0.07,0.11,laenge/6),rot if j%2==0 else weiss)
			baum.set_meta("ende",ende)
			_baeume.append(baum)
	stellen(0.0)
	for kind in find_children("*","MeshInstance3D",true,false):
		(kind as MeshInstance3D).visibility_range_end=280


func stellen(wert: float) -> void:
	stellung=wert
	for baum in _baeume:
		baum.rotation.x=float(baum.get_meta("ende"))*(1.0-wert)*1.43


## spitze und ende: Strecke der Zugspitze und des Zugschlusses, tempo mit Vorzeichen.
func aktualisiere(delta: float,mitte: float,halb: float,tempo: float,anzug := 0.0,bis_halt := INF) -> void:
	var weg := (bei-mitte)*signf(tempo) if tempo!=0.0 else INF
	# Auch beim Anfahren aus dem Bahnhof genug Zeit für drei Sekunden
	# Blinklicht, 4,5 Sekunden Schließzeit und das Räumen der Fahrbahn lassen.
	var vorlauf := maxf(60.0,maxf(absf(tempo)*14.0,absf(tempo)*10.0+50.0*anzug))
	zu=absf(bei-mitte)<halb+7.0 or (weg>0 and weg-halb<minf(vorlauf,bis_halt))
	if not gesichert:return
	var soll := 1.0 if zu else 0.0
	if stellung!=soll and (_uhr>3.0 or not zu):stellen(move_toward(stellung,soll,delta/4.5))
	_uhr=_uhr+delta if zu else 0.0
	var hell := zu and fposmod(_uhr,1.0)<0.55
	if hell==_hell:return
	_hell=hell
	for l in _lichter:l.material_override=_an if hell else _aus


## Faktor für Verkehrsautos wie bei der Ampel: 1 freie Fahrt, 0 Halt.
static func bremse(auto: Verkehrsauto) -> float:
	var ort := auto.position_jetzt()
	var faktor := 1.0
	for u in alle:
		if not u.zu or u.position.distance_squared_to(ort)>900:continue
		var abstand := absf((ort-u.position).dot(u.basis.x))
		# Wer schon auf den Schienen steht, räumt sie.
		if abstand<4.0 or (u.position-ort).dot(auto.vorwaerts())<=0:continue
		faktor=minf(faktor,clampf((abstand-7.2)/10.0,0,1))
	return faktor
