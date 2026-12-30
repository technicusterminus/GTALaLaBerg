extends Node3D
## Gemeinsame Mittellinie für Landschaft, Fahrplan, Bus, Kamera und Fahrgastwechsel.
const TOR := Vector3(-1186.5,0,-5020.14)
const HALTE := ["Kosthaus 102","Moosrain · Gärtnerei","Westwerk · Bahnhof","Güterbahnhof","Auen","Eisenried · Schichttor","Auen","Güterbahnhof","Westwerk · Bahnhof","Moosrain · Gärtnerei","Kosthaus 102"]
const ANKUNFT := 5
const ENDE := 10
const MITTE := Vector3(0,0,-2.30)
enum { PARK, EINSTIEG, BEREIT, ZU, ROLLT, HALT, EINLASS, AUSSTIEG, PAUSE }
var weg := Curve3D.new()
var marken: Array[float]=[]
var boegen: Array[Vector2]=[]
var teil := 0
var modus := PARK
var meter := 0.0
var tempo := 0.0
var dauer := 0.0
var sicht := 0
var selbst := false
var busplatz
var motor: AudioStreamPlayer
var pfiff: AudioStreamPlayer
var abfahrt := false
var gaeste: Array[Node3D]=[]
var begleiter: Node3D
var vorgemerkt:=false
const PLAETZE := [Vector3(0.08,0.63,-1.7),Vector3(2.28,0.56,-2.93),Vector3(3.38,0.56,-1.68),Vector3(4.48,0.63,-2.93)]
var warteorte: Array[Vector3]=[]
var richtung := Vector3.LEFT
var vorn := Vector3.ZERO
var zustieg: int=0

static func achse(s: float) -> float:
	var f := smoothstep(500.0,1020.0,s)*(1.0-smoothstep(3850.0,4400.0,s))
	return -1200.0+f*(72.0*sin(s*0.0038)+19.0*sin(s*0.008))

func _p(x: float,z: float) -> void:
	weg.add_point(Vector3(x,0,z))

func _marke() -> void:
	marken.append(weg.get_baked_length())

func _ecke(x: float,z: float,r: float,von: float,bis: float) -> void:
	var start:=weg.get_baked_length()
	for i in range(1,33):
		var a:=lerpf(von,bis,i/32.0)
		_p(x+r*cos(a),z+r*sin(a))
	boegen.append(Vector2(start,weg.get_baked_length()))

func _land(s: float,spur: float) -> void:
	_p(achse(s)+spur,-6.14-s)

func baue(platz: Node3D) -> void:
	busplatz=platz
	# Beim Blick auf die rechte Fahrzeugseite bleibt die Beschriftung lesbar.
	for schild in busplatz.bus.find_children("*","Label3D",true,false):
		schild.scale.x=-schild.scale.x
	weg.bake_interval=0.45
	_p(0,-9.98)
	_marke()
	_p(-10,-9.98)
	_p(-38,-8.89)
	for x: float in [-555,-1135]:
		_p(x+36,-8.89)
		_p(x+9,-9.98)
		_p(x,-9.98)
		_marke()
		_p(x-8,-9.98)
		_p(x-33,-8.89)
	_p(-1183,-8.89)
	_ecke(-1183,-23.14,14.25,PI/2,PI)
	_land(275,2.75)
	_land(309,3.65)
	_land(323,3.65)
	_marke()
	_land(336,3.65)
	_land(367,2.75)
	for i in range(400,4961,4):
		_land(i,2.75+0.9*(1.0-smoothstep(10,44,absf(i-2130))))
		if i==2128: _marke()
	_land(4985,3.65)
	_land(5000,3.65)
	_marke()
	_land(5012,3.65)
	_land(5055,2.75)
	_land(5108,2.75)
	_land(5145,17)
	_land(5150,17)
	_ecke(-1200,-5156.14,17,0,-PI)
	_land(5145,-17)
	_land(5108,-2.75)
	for i in range(5100,399,-4):
		_land(i,-2.75-0.9*(1.0-smoothstep(10,44,absf(i-2130))))
		if i==2128: _marke()
	_land(367,-2.75)
	_land(336,-3.65)
	_land(323,-3.65)
	_marke()
	_land(309,-3.65)
	_land(275,-2.75)
	_p(-1202.75,-23.14)
	_ecke(-1183,-23.14,19.75,PI,PI/2)
	for x: float in [-1135,-555,0]:
		_p(x-36,-3.39)
		_p(x-9,-2.30)
		_p(x,-2.30)
		_marke()
		_p(x+8,-2.30)
		_p(x+33,-3.39)
	_klang()
	_stellen()
	_ort()

func _klang() -> void:
	# Viertaktbrummen und pneumatische Tür, jeweils aus eigenen Wellenformen.
	for i in 2:
		var hz:=22050
		var ton:=AudioStreamWAV.new()
		var daten:=PackedByteArray()
		daten.resize(hz*2)
		var rng:=RandomNumberGenerator.new()
		rng.seed=26
		var luft:=0.0
		for j in hz:
			var t:=float(j)/hz
			luft=lerpf(luft,rng.randf_range(-1,1),0.38)
			var m:=0.62*sin(TAU*48*t+0.12*sin(TAU*6*t))+0.25*sin(TAU*96*t)+0.11*sin(TAU*142*t)
			if i==1: m=luft*sin(t*PI)*exp(-t*1.35)+0.22*sin(TAU*171*t)*exp(-t*47)
			daten.encode_s16(2*j,int(m*11000))
		ton.format=AudioStreamWAV.FORMAT_16_BITS
		ton.mix_rate=hz
		ton.data=daten
		var a:=AudioStreamPlayer.new()
		add_child(a)
		a.stream=ton
		if i==0:
			ton.loop_mode=AudioStreamWAV.LOOP_FORWARD
			ton.loop_end=hz
			motor=a
			motor.volume_db=-18
		else:
			pfiff=a
			a.volume_db=-6

func _stellen() -> void:
	var bau:=preload("res://auftakt/formen.gd").new()
	add_child(bau)
	for i in range(ENDE+1):
		var p:=weg.sample_baked(marken[i])
		var r:=(weg.sample_baked(marken[i]+2)-p).normalized()
		var seite:=r.cross(Vector3.UP)
		warteorte.append(p+r*2.35+seite*3.18)
		if i==0 or i==ENDE: continue
		var punkt:=Node3D.new()
		add_child(punkt)
		punkt.position=p-r*1.46+seite*5.13
		punkt.rotation.y=atan2(-seite.x,-seite.z)
		for x: float in [-2.4,2.4]:
			bau._box(punkt,Vector3(x,1.44,0),Vector3(0.1,2.88,0.12),"155356")
			bau._box(punkt,Vector3(x,1.49,0.7),Vector3(0.08,2.98,0.09),"29696a")
		bau._box(punkt,Vector3(0,2.96,0.5),Vector3(5.2,0.15,2.1),"1f6c64")
		bau._box(punkt,Vector3(0,2.6,1.41),Vector3(5.1,0.55,0.18),"143b42")
		bau._text(punkt,Vector3(0,2.61,1.51),HALTE[i].to_upper(),0.246,"ffdd97")
		bau._box(punkt,Vector3(0,0.48,0.46),Vector3(3.43,0.10,0.5),"a86434")
		for x: float in [-1.4,1.4]:
			bau._box(punkt,Vector3(x,0.22,0.45),Vector3(0.1,0.44,0.3),"174345")
		bau._box(punkt,Vector3(1.81,1.56,0),Vector3(0.69,1.07,0.10),"fff2d6")
		bau._text(punkt,Vector3(1.81,1.56,0.06),"26\nWERK\n06:18\n07:40",0.125,"1b3d42")
		var schild:=bau._rund(punkt,Vector3(-2.39,2.36,1.15),0.43,0.09,"ffdb56")
		schild.rotation.x=PI/2
		bau._text(punkt,Vector3(-2.39,2.35,1.21),"H",0.63,"1a6049")
	var k:=Node3D.new()
	add_child(k)
	k.position=TOR
	k.rotation.y=-PI/2
	bau._box(k,Vector3(0,0.86,0),Vector3(0.72,1.72,0.42),"225150")
	bau._box(k,Vector3(0,1.66,0),Vector3(1.68,0.38,0.55),"ecab31")
	bau._text(k,Vector3(0,1.68,0.29),"ZEITUHR   /   26",0.16,"142e34")
	bau._box(k,Vector3(0,1.19,0.236),Vector3(0.45,0.24,0.07),"99ecbf")
	bau._text(k,Vector3(0,1.19,0.28),"12 €",0.176,"193a34")
	for i in 4:
		var g:=preload("res://auftakt/tiere.gd").new()
		add_child(g)
		g.baue(["Oda","Susn","Bini","Basti"][i],i+1)
		gaeste.append(g)
		g.visible=false
	begleiter=preload("res://auftakt/tiere.gd").new()
	busplatz.bus.add_child(begleiter)
	begleiter.baue("Tobi")
	begleiter.position=Vector3(1.17,0.58,-2.94)
	begleiter.rotation.y=-PI/2
	begleiter.visible=false

func position_bus() -> Vector3:
	return weg.sample_baked(meter)

func tuer() -> Vector3:
	return busplatz.bus.to_global(Vector3(-2.4,0,-0.23))

func _ort() -> void:
	var mitte:=position_bus()
	richtung=(weg.sample_baked(meter+2.8)-weg.sample_baked(meter-2.8)).normalized()
	var basis:=Basis(Vector3.UP,atan2(richtung.z,-richtung.x))*Basis.from_scale(Vector3(1,1,-1))
	busplatz.bus.transform=Transform3D(basis,mitte-basis*MITTE)
	vorn=mitte+richtung*3.9

func _setze(m: int) -> void:
	modus=m
	dauer=0
	if m==ZU or m==EINLASS or m==AUSSTIEG:
		busplatz.tuer(m!=ZU)
		pfiff.play()
	if m==PAUSE: busplatz.zielwechsel(teil==ANKUNFT)

func starte(rueckfahrt: bool) -> void:
	if not rueckfahrt:
		meter=0
		teil=0
	tempo=0
	vorgemerkt=false
	busplatz.zielwechsel(rueckfahrt)
	motor.play()
	_setze(EINSTIEG)
	_ort()

func pausieren(pause: bool) -> void:
	motor.stream_paused=pause
	pfiff.stream_paused=pause

func neu() -> void:
	teil=0
	meter=0
	tempo=0
	sicht=0
	selbst=false
	zustieg=0
	motor.stop()
	pfiff.stop()
	_setze(PARK)
	_leeren()
	vorgemerkt=false
	busplatz.zielwechsel(false)
	busplatz.tuer(true)
	_ort()

func _zieltempo() -> float:
	var schnell:=meter>1580 and meter<5830 or meter>6950 and meter<11150
	var v:=22.2 if schnell else 13.88
	for b in boegen:
		if meter>b.x-56 and meter<b.y+10: v=minf(v,6.1+maxf(0,b.x-meter)*0.14)
	if selbst: v*=Input.get_action_strength("haus_vor")
	if Input.is_action_pressed("haus_zur"): v=0
	return v

func tick(dt: float,zeit: float,aktion: bool) -> void:
	dauer+=dt
	abfahrt=false
	match modus:
		EINSTIEG:
			if dauer>=1.15: _setze(BEREIT)
		BEREIT:
			if aktion: vorgemerkt=true
			if (teil!=0 or zeit>=1080.0) and vorgemerkt: _setze(ZU)
		ZU:
			if dauer>=0.84:
				teil+=1
				_setze(ROLLT)
				abfahrt=true
		ROLLT:
			var rest:=maxf(marken[teil]-meter,0)
			var wunsch:=minf(_zieltempo(),sqrt(4.08*rest))
			tempo=move_toward(tempo,wunsch,(1.67 if wunsch>tempo else 2.45)*dt)
			var schritt:=minf(rest,tempo*dt)
			meter+=schritt
			busplatz.rollen(schritt)
			_ort()
			if rest<=0.015 or schritt>=rest:
				meter=marken[teil]
				tempo=0
				_ort()
				_setze(HALT)
		HALT:
			if aktion:
				if teil==ANKUNFT or teil==ENDE: _setze(AUSSTIEG)
				else: _setze(EINLASS)
		EINLASS:
			if dauer>=3.0:
				zustieg+=1
				_setze(ZU)
		AUSSTIEG:
			if dauer>=1.83:
				_setze(PAUSE)
				motor.stop()
				_leeren()
	motor.pitch_scale=0.87+tempo*0.025+0.31*fposmod(tempo,5.5)/5.5
	motor.volume_db=-18+tempo*0.26
	_gast(dt)

func _leeren() -> void:
	begleiter.visible=false
	for g in gaeste:
		g.visible=false
		if g.get_parent()!=self: g.reparent(self,false)

func _gast(dt: float) -> void:
	if modus in [PARK,PAUSE]: return
	begleiter.visible=modus not in [EINSTIEG,AUSSTIEG]
	begleiter.belebe(dt,0,false)
	begleiter.sitzen(false)
	var anzahl:=zustieg if teil<5 or (teil==5 and modus not in [BEREIT,EINSTIEG,ZU]) else zustieg-4
	for i in mini(anzahl,4):
		var g:=gaeste[i]
		if g.get_parent()!=busplatz.bus:
			g.reparent(busplatz.bus,false)
			g.position=PLAETZE[i]
			g.rotation.y=-PI/2
		g.visible=true
		g.belebe(dt,0,false)
		g.sitzen(false)
	if teil in [0,5,10] or anzahl>=4 or modus==ZU: return
	var gast:=gaeste[anzahl]
	gast.visible=modus==EINLASS or modus==HALT or (modus==ROLLT and marken[teil]-meter<125)
	if not gast.visible: return
	var t:=smoothstep(0.43,2.65,dauer) if modus==EINLASS else 0.0
	var p:=warteorte[teil]
	gast.position=p.lerp(busplatz.bus.to_global(Vector3(-2.4,0.54,-2.13)),t) if modus==EINLASS else p
	gast.position.y=0.54*smoothstep(0.52,0.95,t)
	gast.rotation.y=atan2(richtung.z,-richtung.x)
	gast.belebe(dt,1.51 if t>0 and t<1 else 0.0,false)
	if t>0.985: gast.visible=false

func kamera() -> Transform3D:
	var p:=position_bus()
	var r:=richtung
	var seite:=r.cross(Vector3.UP)
	var auge:=p-r*15.54+seite*2.85+Vector3.UP*5.9
	var fokus:=p+r*4.1+Vector3.UP*0.18
	if modus in [HALT,EINLASS,AUSSTIEG,EINSTIEG,ZU] or (modus==BEREIT and sicht==0):
		auge=p+seite*4.53+r*7.89+Vector3.UP*2.28
		fokus=p+Vector3.UP*1.34+r*0.68
	elif sicht==1:
		auge=p+r*2.95-seite*0.22+Vector3.UP*2.03
		fokus=auge+r*32-Vector3.UP*1.70
	elif sicht==2:
		# Mitte der hinteren Türscheibe. Der Steg bei 2,40 m bleibt außerhalb des Blickfelds.
		auge=p+seite*1.10+Vector3.UP*2.04+r*2.01
		fokus=auge+r*1.57+seite*4.7-Vector3.UP*0.25
	elif sicht==3:
		auge=p-r*10.66-seite*4.41+Vector3.UP*2.85
		fokus=p+r*0.76+Vector3.UP*1.31
	return Transform3D(Basis.IDENTITY,auge).looking_at(fokus)

func daten() -> Array:
	return [teil,meter,modus,dauer,tempo,sicht,selbst,zustieg,vorgemerkt]

func laden(d: Array) -> void:
	neu()
	if d.size()<8: return
	teil=clampi(int(d[0]),0,ENDE)
	meter=clampf(d[1],0,marken[teil])
	modus=clampi(int(d[2]),PARK,PAUSE)
	dauer=d[3]
	tempo=d[4]
	sicht=int(d[5])%4
	selbst=d[6]
	zustieg=clampi(int(d[7]),0,8)
	vorgemerkt=d.size()>8 and d[8]
	busplatz.zielwechsel(teil>5 or (teil==5 and modus in [EINSTIEG,BEREIT,ZU,PAUSE]))
	_ort()
	if modus!=PARK and modus!=PAUSE: motor.play()
	busplatz.tuer(modus not in [ZU,ROLLT,HALT])
