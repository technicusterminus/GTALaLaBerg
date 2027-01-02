extends RefCounted
## Zwei erdüberdeckte Magazine und drei offene Werkstattstände am westlichen
## Fahrweg. Alle Maße sind lokal. Die befahrbare Platte gehört zum Flugplatz.
const BASIS := 0.90
const BETON := Color("a6a394")
const SOCKEL := Color("716f64")
const KIES := Color("bdb7a5")
const MOOS := Color("63723d")
const TANNEN := Color("354d42")
const LACK := Color("48645d")
const EISEN := Color("303c40")
const GUSS := Color("22292b")
const ZINK := Color("87928f")
const HOLZ := Color("a88055")
const DUNKEL := Color("75593d")
const KALK := Color("eee3cb")
const GELB := Color("eab248")
const ROT := Color("ad4932")
const LICHT := Color("fff1cb")


static func baue(hof) -> void:
	_magazin(hof, Vector3(-124,BASIS,116), 28.0, 7.2, 5.85, true)
	_magazin(hof, Vector3(-120,BASIS,151.5), 24.0, 6.6, 5.02, false)
	_werkhof(hof)


static func _schild(hof, wort: String, ort: Vector3, mass: float, ton := KALK) -> void:
	var text := Label3D.new()
	text.text = wort
	text.font_size = 100
	text.pixel_size = mass
	text.outline_size = 0
	text.modulate = ton
	text.double_sided = false
	text.transform = Transform3D(Basis(Vector3.UP,-PI*0.5),ort)
	text.visibility_range_end = 118.0
	hof.add_child(text)


static func _strebe(hof, a: Vector3, b: Vector3, d: float, farbe: Color) -> void:
	var u := a.direction_to(b)
	var v := u.cross(Vector3.RIGHT if absf(u.x)<0.8 else Vector3.UP).normalized()
	hof._teil((a+b)*0.5,Vector3(a.distance_to(b),d,d),farbe,hof.NAH,Basis(u,v.cross(u),v))


## Gleiche Dreiecke für die begehbare Außenhaut und für die Bodenkollision.
static func _dreieck(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, blick: Vector3,
		farbe: Color, fest: PackedVector3Array) -> void:
	var n := (c-a).cross(b-a)
	if n.length_squared()<0.0000001:
		return
	var drehen := n.dot(blick)<0.0
	st.set_color(farbe)
	st.set_normal((-n if drehen else n).normalized())
	st.add_vertex(a)
	st.add_vertex(c if drehen else b)
	st.add_vertex(b if drehen else c)
	fest.append(a)
	fest.append(c if drehen else b)
	fest.append(b if drehen else c)


static func _bogen(z: float, b: float, h: float, rund: bool) -> float:
	var t := minf(1.0,absf(z)/b)
	return h - (1.67*t*t if rund else 1.22*maxf(0.0, (t-0.60)/0.40))


static func _kuppe(p: Vector3, x: float, z: float, l: float, b: float, h: float, rund: bool) -> Vector3:
	var hang := Vector2(maxf(0.0,x-l-0.4),maxf(0.0,absf(z)-b-0.45)).length()
	var decke := _bogen(z,b,h,rund)+0.87
	var wellen := 0.09*sin(0.83*x+0.6*z) + 0.055*cos(1.53*z-0.23*x)
	return p + Vector3(x,maxf(-0.02,decke+wellen-0.64*hang),z)


static func _halme(st: SurfaceTool, ort: Vector3, zufall: RandomNumberGenerator, hoch: bool) -> void:
	var h := zufall.randf_range(0.24,0.64) if hoch else zufall.randf_range(0.10,0.29)
	for i in 5:
		var winkel := zufall.randf_range(0.0,TAU)
		var quer := Vector3(cos(winkel),0,sin(winkel))
		var breite := quer*h*0.084
		var seitlich := quer.cross(Vector3.UP)*h*zufall.randf_range(0.15,0.73)
		var oben := ort+seitlich+Vector3.UP*h*zufall.randf_range(0.65,1.08)
		var ton := Color("8a8b48") if i%2 == 0 else Color("506133")
		for s: float in [-1,1]:
			st.set_normal((Vector3.UP+quer.cross(Vector3.UP)*0.35*s).normalized())
			st.set_color(ton.darkened(0.28))
			st.add_vertex(ort-breite*s)
			st.add_vertex(ort+breite*s)
			st.set_color(ton.lightened(0.16))
			st.add_vertex(oben)


static func _erdwall(hof, p: Vector3, l: float, b: float, h: float, rund: bool) -> void:
	var boden := PackedVector3Array()
	var st: SurfaceTool = hof._teile[hof.BAU]
	var zufall := RandomNumberGenerator.new()
	zufall.seed = 413 if rund else 551
	for i in int(l)+12:
		for j in range(-16,16):
			var a := _kuppe(p,i+0.48,j,l,b,h,rund)
			var c := _kuppe(p,i+1.48,j,l,b,h,rund)
			var e := _kuppe(p,i+1.48,j+1,l,b,h,rund)
			var f := _kuppe(p,i+0.48,j+1,l,b,h,rund)
			if maxf(maxf(a.y,c.y),maxf(e.y,f.y))<BASIS:
				continue
			var t := 0.5+0.19*sin(i*0.42+j*0.5)+0.24*sin(j*0.81-i*0.32)
			var farbe := Color("465932").lerp(Color("909758"),t)
			_dreieck(st,a,c,e,Vector3.UP,farbe,boden)
			_dreieck(st,a,e,f,Vector3.UP,farbe,boden)
			if i==0:
				# Böschungsanschnitt oberhalb und neben dem Betonportal.
				var a0 := a
				var f0 := f
				a0.y = BASIS+(_bogen(j,b,h,rund)-0.25 if absf(j)<b-0.5 else -0.02)
				f0.y = BASIS+(_bogen(j+1,b,h,rund)-0.25 if absf(j+1)<b-0.5 else -0.02)
				_dreieck(st,a,f,f0,Vector3.LEFT,farbe.darkened(0.25),boden)
				_dreieck(st,a,f0,a0,Vector3.LEFT,farbe.darkened(0.25),boden)
			if zufall.randf()<0.18+0.34*t:
				var wurzel := a.lerp(c.lerp(e,zufall.randf()),zufall.randf())
				_halme(hof._teile[hof.NAH],wurzel-Vector3.UP*0.033,zufall,(j+i)%7==0)
	var form := ConcavePolygonShape3D.new()
	form.set_faces(boden)
	form.backface_collision = true
	var koerper := CollisionShape3D.new()
	koerper.shape = form
	hof._fest.add_child(koerper)


static func _magazin(hof, p: Vector3, l: float, b: float, h: float, rund: bool) -> void:
	_erdwall(hof,p,l,b,h,rund)
	var grund := _bogen(b,b,h,rund)
	var tor := 3.65 if rund else 2.85
	var durchfahrt := 3.85 if rund else 3.37
	for s: float in [-1,1]:
		var wand := p+Vector3(0.50*l,grund*0.5,s*b)
		hof._wand(wand,Vector3(l,grund,0.70),BETON)
		hof._teil(p+Vector3(0.50*l,0.62,s*b),Vector3(l,1.24,0.735),LACK)
		hof._teil(p+Vector3(0.50*l,1.29,s*b),Vector3(l,0.064,0.75),GELB)
		hof._wand(p+Vector3(0.35,durchfahrt*0.5,s*(b+tor)*0.5),Vector3(0.9,durchfahrt,b-tor),BETON)
		for i in 5:
			var x := 2.9+i*(l-5.0)*0.25
			hof._teil(p+Vector3(x,grund*0.50,s*(b-0.40)),Vector3(0.26,grund,0.22),SOCKEL)
			hof._teil(p+Vector3(x,grund-0.32,s*(b-0.59)),Vector3(1.22,0.18,0.19),LICHT,hof.LICHTER)
		hof._teil(p+Vector3(l*0.5,grund-0.18,s*(b-0.53)),Vector3(l,0.10,0.11),EISEN,hof.NAH)
		hof._teil(p+Vector3((l-6.0)*0.5-2.0,0.012,1.9*s),Vector3(l+10.0,0.018,0.085),GELB)
	# Die Schalung folgt der Gewölbedecke. Der zweite Bau hat statt des
	# Bogens eine waagerechte Mitte und zwei abgeschrägte Schultern.
	hof._wand(p+Vector3(l-0.25,grund*0.5,0),Vector3(0.6,grund,b*2),SOCKEL)
	for i in 20:
		var a := b*(i/10.0-1.0)
		var c := a+b*0.1
		var y := _bogen(a,b,h,rund)
		var v := _bogen(c,b,h,rund)
		var basis := Basis(Vector3.RIGHT,-atan2(v-y,c-a))
		var ort := p+Vector3(0.50*l,0.5*(y+v),0.5*(a+c))
		var m := Vector3(l+0.55,0.42,Vector2(v-y,c-a).length()+0.09)
		hof._teil(ort,m,BETON,hof.BAU,basis)
		hof._box(ort,m,false,basis)
		for k in 4:
			hof._teil(ort+Vector3.RIGHT*((k-1.5)*(l-4.0)/3.0)-basis.y*0.25,
					Vector3(0.22,0.17,m.z),KIES,hof.BAU,basis)
		var breite := c-a+0.004
		var oberkante := 0.5*(y+v)+0.12
		for x: float in [0.35,l-0.25]:
			var start := durchfahrt if x<1.0 else grund
			var mitte := p+Vector3(x,(start+oberkante)*0.5,(a+c)*0.5)
			var mass := Vector3(0.9 if x<1 else 0.6,oberkante-start,breite)
			hof._teil(mitte,mass,BETON)
			hof._box(mitte,mass,false)
	_portal(hof,p,b,tor,durchfahrt,rund)
	_lager(hof,p,l,b,rund)
	Wetter.regenschutz(hof,p+Vector3(l*0.5,h+0.32,0),Vector3(l,0.42,b*2.0))


static func _portal(hof, p: Vector3, b: float, tor: float, h: float, rund: bool) -> void:
	var lack := TANNEN if rund else Color("505e65")
	var tafel := "04   ·   MATERIAL" if rund else "05   ·   GERÄTE"
	# Die geöffneten Schiebetore sitzen vor der Wand. Die Führungsschiene
	# und zwei Anschlagpuffer bleiben oberhalb der begehbaren Durchfahrt.
	hof._teil(p+Vector3(-0.45,h+0.25,0),Vector3(0.91,0.5,b*2+0.85),KIES)
	hof._box(p+Vector3(-0.45,h+0.25,0),Vector3(0.91,0.5,b*2+0.85),false)
	hof._teil(p+Vector3(-0.92,h+0.04,0),Vector3(0.11,0.18,b*2),EISEN)
	hof._teil(p+Vector3(-0.17,h+0.89,0),Vector3(0.22,0.72,5.90),lack)
	_schild(hof,tafel,p+Vector3(-0.30,h+0.89,0),0.0052)
	for s: float in [-1,1]:
		var rand := p+Vector3(-0.44,h*0.50,s*(tor+0.16))
		var breite := b-tor-0.18
		var m := p+Vector3(-0.28,h*0.5,s*(tor+0.07+breite*0.5))
		hof._wand(m,Vector3(0.32,h,breite),lack)
		for j in 12:
			var z := (j-5.50)*breite/12.0
			hof._teil(m+Vector3(-0.18,0,z),Vector3(0.045,h-0.12,0.098),lack.lightened(0.10),hof.NAH)
		for y: float in [0.18,1.08,h-0.21]:
			hof._teil(m+Vector3(-0.216,y-h*0.50,0),Vector3(0.10,0.115,breite),EISEN)
		hof._teil(rand,Vector3(0.28,h,0.22),EISEN)
		for j in 6:
			hof._teil(p+Vector3(-0.59,0.24+0.32*j,s*(tor+0.16)),Vector3(0.026,0.14,0.24),
					GELB,hof.NAH,Basis(Vector3.RIGHT,s*0.44))
		hof._teil(p+Vector3(-0.98,h+0.29,s*(tor-0.9)),Vector3(0.19,0.14,0.51),LICHT,hof.LICHTER)
		var pfeiler := p+Vector3(-0.25,h*0.50,s*b)
		hof._wand(pfeiler,Vector3(1.0,h,0.64),SOCKEL)
		for j in 5:
			hof._teil(pfeiler+Vector3(-0.53,(j-2.0)*h/5.0,0),Vector3(0.11,h/5.0-0.026,0.73),
					BETON if j>0 else KIES,hof.NAH)
		var prell := p+Vector3(-1.55,0.57,s*(tor+0.34))
		hof._wand(prell,Vector3(0.22,1.14,0.22),GELB)
		for j in 2:
			hof._teil(prell+Vector3.UP*(0.39-j*0.34),Vector3(0.23,0.14,0.23),GUSS)
		# Ausgestellte Stützmauern fassen die Böschungsfüße am Portal ein.
		for j in 4:
			var hoch := (4-j)*0.71
			var block := p+Vector3(-0.8-1.6*j,hoch*0.50,s*(b+0.85+1.05*j))
			var dreh := Basis(Vector3.UP,s*0.58)
			var mass := Vector3(1.92,hoch,0.45)
			hof._teil(block,mass,BETON,hof.BAU,dreh)
			hof._box(block,mass,true,dreh)
			hof._teil(block+Vector3.UP*hoch*0.50,Vector3(1.94,0.1,0.54),SOCKEL,hof.BAU,dreh)
	# Die Entwässerung überragt die Fahrbahn um wenige Millimeter.
	hof._teil(p+Vector3(-2.44,0.012,0),Vector3(0.26,0.021,2.0*tor),GUSS,hof.NAH)
	for i in 42:
		hof._teil(p+Vector3(-2.44,0.023,tor*(i-20.5)/21.0),Vector3(0.235,0.012,0.049),ZINK,hof.NAH)
	for s: float in [-1,1]:
		var kamin := p+Vector3(4.0 if s<0 else 0.76*(28.0 if rund else 24.0),h+0.99,s*1.6)
		hof._teil(kamin,Vector3(0.72,1.26,0.78),SOCKEL)
		hof._teil(kamin+Vector3.UP*0.57,Vector3(0.73,0.46,0.79),GUSS)
		for i in 4:
			hof._teil(kamin+Vector3.UP*(0.39+i*0.13),Vector3(0.93,0.065,0.96),ZINK,hof.NAH)
		hof._teil(kamin+Vector3.UP*0.91,Vector3(1.02,0.17,1.07),EISEN)
		hof._box(kamin+Vector3.UP*0.18,Vector3(0.82,1.59,0.89),false)


static func _palette(hof, ort: Vector3, stufen: int, ton: Color) -> void:
	# Eine gemeinsame Kollisionsform umschließt Palette und gestapelte Kisten.
	var h := 0.15+stufen*0.83
	hof._box(ort+Vector3.UP*h*0.5,Vector3(1.26,h,1.75))
	for i in 3:
		hof._teil(ort+Vector3(0,0.065,(i-1)*0.74),Vector3(1.26,0.13,0.16),DUNKEL,hof.NAH)
	hof._teil(ort+Vector3.UP*0.134,Vector3(1.28,0.056,1.78),HOLZ)
	for i in stufen:
		var k := ort+Vector3(0,0.56+0.83*i,0)
		hof._teil(k,Vector3(1.19,0.79,1.69),ton)
		for s: float in [-1,1]:
			hof._teil(k+Vector3(0,0.0,s*0.56),Vector3(1.242,0.828,0.066),EISEN,hof.NAH)
			for y: float in [-0.31,0.31]:
				hof._teil(k+Vector3(0.60*s,y,0),Vector3(0.065,0.086,1.72),DUNKEL,hof.NAH)
		hof._teil(k+Vector3(-0.603,0.035,-0.23),Vector3(0.018,0.22,0.36),KALK,hof.NAH)
		for j in 3:
			hof._teil(k+Vector3(-0.616,0.086-0.047*j,-0.23),Vector3(0.009,0.019,0.27-j*0.05),GUSS,hof.NAH)


static func _lager(hof, p: Vector3, l: float, b: float, rund: bool) -> void:
	for s: float in [-1,1]:
		for i in (6 if rund else 4):
			var x := 4.7+3.0*i
			var ort := p+Vector3(x,0,s*(b-1.84))
			_palette(hof,ort,1+posmod(i+(1 if s>0 else 0),3),HOLZ if rund else LACK)
			if i in [1,3]:
				_palette(hof,ort+Vector3.RIGHT*1.36,2,TANNEN if rund else HOLZ)
		for i in 3:
			hof._teil(p+Vector3(l-0.96,0.53+0.93*i,s*2.7),Vector3(0.85,0.085,3.8),ZINK)
		for j in 3:
			var staender := p+Vector3(l-1.30,1.48,s*(0.91+j*1.80))
			hof._teil(staender,Vector3(0.085,2.96,0.085),ROT)
			for i in 2:
				hof._teil(staender+Vector3(0.31,0.28+i*0.90,-s*0.44),Vector3(0.48,0.52,0.69),
						HOLZ if j%2==0 else LACK)
		hof._box(p+Vector3(l-1.01,1.46,s*2.7),Vector3(0.87,2.92,3.87))
	if not rund:
		var lauf := p+Vector3(10,4.21,0)
		hof._teil(lauf,Vector3(16,0.27,0.25),GELB)
		hof._teil(lauf-Vector3.UP*0.21,Vector3(0.82,0.18,0.41),EISEN)
		hof._teil(lauf-Vector3.UP*0.43,Vector3(0.32,0.29,0.28),ROT)
		hof._teil(lauf-Vector3.UP*0.96,Vector3(0.038,0.82,0.038),GUSS)


static func _werkhof(hof) -> void:
	# Drei westseitig offene Stände, durchgehender Mittelflur vor den
	# Werkbänken. Davor bleibt genug Rangierfläche für lange Fahrzeuge.
	var p := Vector3(-97.5,BASIS,190.0)
	var dach := p+Vector3.UP*5.36
	var mass := Vector3(22.64,0.24,28.38)
	var gefaelle := Basis(Vector3.BACK,-0.047)
	hof._teil(dach,mass,LACK,hof.BAU,gefaelle)
	hof._box(dach,mass,false,gefaelle)
	Wetter.regenschutz(hof,dach,Vector3(22.5,0.41,28.3))
	for i in 41:
		hof._teil(dach+Vector3(0,0.14,(i-20)*0.70),Vector3(22.61,0.056,0.043),ZINK,hof.NAH,gefaelle)
	hof._wand(p+Vector3(10.21,2.38,0),Vector3(0.39,4.76,27.34),TANNEN)
	hof._teil(p+Vector3(10.18,0.62,0),Vector3(0.47,1.24,27.41),BETON)
	hof._teil(p+Vector3(-11.29,5.51,0),Vector3(0.22,0.84,28.52),EISEN)
	hof._teil(p+Vector3(-11.32,5.11,0),Vector3(0.26,0.095,28.58),GELB)
	for i in 4:
		var z := 9.0*(i-1.5)
		for j in 3:
			var x := 9.86*j-10.36
			var h := 5.34-0.047*x
			hof._wand(p+Vector3(x,h*0.50,z),Vector3(0.29,h,0.33),EISEN)
			hof._teil(p+Vector3(x,0.44,z),Vector3(0.45,0.88,0.51),BETON)
			hof._teil(p+Vector3(x,1.33,z),Vector3(0.31,0.47,0.35),GELB)
			if j==2:
				continue
			_strebe(hof,p+Vector3(x,h-1.25,z),p+Vector3(x+1.23,h-0.25,z),0.14,ZINK)
		hof._teil(p+Vector3(0,5.03,z),Vector3(22.17,0.47,0.16),EISEN,hof.BAU,gefaelle)
		hof._teil(p+Vector3(-16.5,0.011,z),Vector3(39.2,0.018,0.104),KALK)
		for j in 3:
			hof._teil(p+Vector3(-31.0+j*3.0,0.013,z+0.32),Vector3(1.69,0.02,0.11),GELB)
	for i in 3:
		var ort := p+Vector3.BACK*((i-1)*9.0)
		var schrift: String = ["01    WARTUNG", "02    TECHNIK", "03    BEREITSCHAFT"][i]
		_schild(hof,schrift,ort+Vector3(-11.42,5.55,0),0.0055)
		for j in 3:
			hof._teil(ort+Vector3(9.96,3.54,(j-1)*2.65),Vector3(0.13,1.35,2.51),EISEN)
			for k in 3:
				hof._teil(ort+Vector3(9.88,3.54,(j-1)*2.65+(k-1)*0.79),Vector3(0.06,1.19,0.74),Color("728c90"),hof.GLASFELD)
		for x: float in [-8.0,-0.5,6.1]:
			var licht := ort+Vector3(x,5.12-x*0.047,0)
			hof._teil(licht,Vector3(0.42,0.26,3.34),EISEN)
			hof._teil(licht-Vector3.UP*0.14,Vector3(0.36,0.04,3.19),LICHT,hof.LICHTER)
		var bank := ort+Vector3(8.82,0,0)
		hof._wand(bank+Vector3.UP*0.47,Vector3(1.09,0.94,4.4),ROT if i!=1 else LACK)
		hof._teil(bank+Vector3.UP*0.98,Vector3(1.21,0.12,4.51),HOLZ)
		for j in 4:
			for k in 3:
				var fach := bank+Vector3(-0.56,0.24+k*0.26,(j-1.5)*1.06)
				hof._teil(fach,Vector3(0.032,0.22,0.99),EISEN,hof.NAH)
				hof._teil(fach-Vector3.RIGHT*0.03,Vector3(0.052,0.04,0.31),ZINK,hof.NAH)
		_palette(hof,ort+Vector3(7.5,0,3.35),i%2+1,TANNEN if i==0 else HOLZ)
		# Aufgemalte Radführungen, keine Schwellen vor der Einfahrt.
		for s: float in [-1,1]:
			hof._teil(ort+Vector3(-7.3,0.012,2.34*s),Vector3(21.54,0.021,0.076),GELB)
			hof._teil(ort+Vector3(-16.5,0.013,1.95*s),Vector3(0.13,0.022,0.8),GELB)
	# Palettenstapel neben der Stirnseite, außerhalb des Wendekreises.
	for i in 5:
		_palette(hof,Vector3(-100.0+1.5*i,BASIS,206.32),1+posmod(i*2,3),HOLZ if i<3 else LACK)
