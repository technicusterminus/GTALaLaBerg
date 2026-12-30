extends "res://auftakt/formen.gd"

# Drei gerade Läufe mit gemeinsamen Podesten. Der Weg ist ein skalarer
# Abstand in Metern, damit auch beim Wechsel der Figur keine Stufe klemmt.
const LAUF := 6.0
const HOEHE := 3.18

func ort(meter: float) -> Vector3:
	var etage := mini(floori(meter/LAUF),2)
	var fort := meter-etage*LAUF
	var y := etage*HOEHE+smoothstep_kante(fort)*HOEHE
	return Vector3(meter-3.0,y,0.22)

func smoothstep_kante(x: float) -> float:
	return clampf((x-0.6)/4.8,0,1)

func errichte() -> void:
	_box(self,Vector3(6,5.9,-1.03),Vector3(30,18.0,0.24),"dcc5a4")
	for f in 4:
		var y := f*HOEHE
		var x := f*LAUF-3
		_box(self,Vector3(x,y-0.12,0.17),Vector3(1.38,0.24,1.96),"8c5433")
		_box(self,Vector3(x,y+1.18,-0.83),Vector3(1.46,2.4,0.15),"664130")
		_box(self,Vector3(x,y+1.15,-0.73),Vector3(1.29,2.3,0.08),"37564e")
		for i in 2:
			_box(self,Vector3(x,y+0.58+1.07*i,-0.68),Vector3(1.12,0.93,0.06),"54766a")
			_box(self,Vector3(x,y+0.58+1.07*i,-0.64),Vector3(1.0,0.8,0.03),"426055")
		_box(self,Vector3(x-0.42,y+1.08,-0.54),Vector3(0.24,0.047,0.095),"cc984e")
		_text(self,Vector3(x,y+1.87,-0.609),["KÜCHE","1 · KERN","2 · PFAND","3 · KRUG"][f],0.133,"fff5d5")
		_box(self,Vector3(x,y+2.42,-0.78),Vector3(1.74,0.10,0.37),"9d6239")
		_box(self,Vector3(x,y+2.54,-0.72),Vector3(0.56,0.16,0.19),"ffd599")
		if f==3: break
		var mitte:=f*LAUF
		for i in 18:
			var p := Vector3(-2.4+(i+0.5)*4.8/18.0+mitte,y+(i+0.5)*HOEHE/18.0-0.112,0.18)
			_box(self,p,Vector3(0.28,0.22,1.87),"78492d")
			_box(self,p+Vector3.UP*0.106,Vector3(0.295,0.034,1.9),"d3a26b")
			_box(self,p+Vector3.UP*0.129,Vector3(0.277,0.012,0.87),"943d29")
			if i%2==0:
				_rund(self,p+Vector3(0,0.54,0.97),0.022,0.9,"394a42")
		var winkel := atan2(HOEHE,4.8)
		_box(self,Vector3(mitte,y+HOEHE/2+0.93,1.15),Vector3(5.89,0.085,0.085),"98643e").rotation.z=winkel
		_box(self,Vector3(mitte,y+HOEHE/2-0.17,1.1),Vector3(5.85,0.14,0.095),"554333").rotation.z=winkel
		for i in 4:
			var p := Vector3(-1.64+i*1.10+mitte,y+2.06+0.72*i,-0.76)
			_box(self,p,Vector3(0.77,0.86,0.087),"805337")
			_box(self,p+Vector3.BACK*0.05,Vector3(0.67,0.75,0.036),"e1c595")
			_box(self,p+Vector3.BACK*0.085,Vector3(0.55,0.61,0.022),["468377","b55432","364c70","839d91"][i])
			_text(self,p+Vector3.BACK*0.102,[["LAA","1924","102","SEE"],["HOF","1936","KINO","FEST"],["LIFT","1967","BUS","HEIM"]][f][i],0.143,"fff3ce")
