extends SceneTree

## Godot --headless --path Godot -s res://pruefung/westachse.gd
## Feste Referenzlinie aus dem Straßennetz. Die Höhe dient nur als Suchfenster
## für den Strahl. Gemessen wird die echte Kollision alle höchstens 25 cm.
const PUNKTE := [
	Vector3(-388.7,8.83,352.9), Vector3(-395.2,9.02,360.5), Vector3(-398.8,9.14,365.4),
	Vector3(-405.8,9.42,377.4), Vector3(-409.9,9.56,385.1), Vector3(-429.9,10.28,431.3),
	Vector3(-433.8,10.4,440.8), Vector3(-446.2,10.72,470.5), Vector3(-447.2,10.73,472.6),
	Vector3(-459.3,10.85,496.2), Vector3(-463.1,10.87,502.2), Vector3(-469.3,10.88,511),
	Vector3(-473.4,10.88,516.4), Vector3(-474.6,10.88,518.1), Vector3(-478.4,10.88,523.1),
	Vector3(-481.2,10.88,526.6), Vector3(-483.7,10.88,529.7), Vector3(-497.4,10.91,546.6),
	Vector3(-509.6,10.96,560.8), Vector3(-525,11.06,578.3), Vector3(-530.5,11.13,583.8),
	Vector3(-549.2,11.45,602.5), Vector3(-564.2,11.92,615.6), Vector3(-583.6,12.8,632.1),
	Vector3(-586.2,12.93,634.3), Vector3(-590,13.15,637.8), Vector3(-598.8,13.65,645.7),
	Vector3(-611.7,14.47,657.8), Vector3(-623.5,15.39,670.7), Vector3(-631.7,16.15,680.6),
	Vector3(-644.1,17.34,695.7), Vector3(-648.3,17.77,700.9), Vector3(-654.3,18.29,707.2),
	Vector3(-661,18.84,713.8), Vector3(-667.5,19.3,718.9), Vector3(-677,19.88,724.4),
	Vector3(-689.7,20.6,730.9), Vector3(-711.6,21.86,742.2), Vector3(-722.3,22.43,747.6),
	Vector3(-731.4,22.89,752.1), Vector3(-747.7,23.71,759.4), Vector3(-752.8,23.93,761.4),
	Vector3(-758.1,24.16,763.5), Vector3(-763.5,24.39,765.7), Vector3(-789.5,25.3,775.5),
	Vector3(-806.6,25.68,781.6), Vector3(-828.8,25.79,788.9), Vector3(-844.3,25.71,793.9),
	Vector3(-846.5,25.68,794.6), Vector3(-860.3,25.51,799), Vector3(-869.5,25.39,801.6),
	Vector3(-880.8,25.22,805.1), Vector3(-886.1,25.15,806.7), Vector3(-914.7,24.85,815.9),
	Vector3(-925.7,24.75,818.7), Vector3(-932.1,24.73,819.5), Vector3(-944.7,24.67,819.6),
	Vector3(-956.7,24.72,818.1), Vector3(-969.5,24.79,815), Vector3(-972.5,24.82,814.3),
	Vector3(-980.9,24.91,811.2), Vector3(-993.2,25.03,806), Vector3(-996.2,25.05,804.6),
	Vector3(-999.6,25.08,802.3), Vector3(-1007.8,25.14,795.9), Vector3(-1014.7,25.14,788.6),
	Vector3(-1018.4,25.14,784), Vector3(-1026.4,25.12,771.5), Vector3(-1037,25.03,753.3),
	Vector3(-1039.4,25,748.8), Vector3(-1044.2,24.95,739.9), Vector3(-1061.4,24.67,709.2),
	Vector3(-1079.3,24.36,676.7), Vector3(-1090.3,24.18,657.2), Vector3(-1113.6,23.67,616.2),
	Vector3(-1118.7,23.53,606.7), Vector3(-1129,23.29,589.1), Vector3(-1142.3,23.07,564.7),
	Vector3(-1155.1,23.02,541.1), Vector3(-1184.3,23.35,488.3), Vector3(-1224.1,23.26,416.5),
	Vector3(-1231.7,23.1,402.9), Vector3(-1236.5,22.97,393.9), Vector3(-1241.5,22.81,384.8),
	Vector3(-1243.9,22.74,380.6), Vector3(-1265.1,22.51,343.5), Vector3(-1297.8,23.35,286.5),
	Vector3(-1320.6,23.42,246.6), Vector3(-1340.8,23.28,210.7), Vector3(-1415.2,22.42,75.4),
	Vector3(-1420.2,22.28,66.2), Vector3(-1423.5,22.19,60.3), Vector3(-1439.1,22.12,31.9),
	Vector3(-1452.4,22.35,7.8), Vector3(-1456.3,22.39,0.8), Vector3(-1460.4,22.13,-6.1),
	Vector3(-1464.7,21.81,-13.6), Vector3(-1468.8,21.7,-19.8), Vector3(-1471.9,21.73,-24.2),
	Vector3(-1484.5,21.82,-40.2), Vector3(-1489.2,21.87,-45.1), Vector3(-1494.5,21.91,-50.2),
	Vector3(-1500.1,21.93,-54.7), Vector3(-1507.3,22.04,-60), Vector3(-1520.9,22.05,-67.9),
	Vector3(-1528.8,22.07,-71.6), Vector3(-1543.5,22.47,-77.2), Vector3(-1552.1,22.92,-80),
	Vector3(-1560.8,23.38,-82.4), Vector3(-1575.7,24.27,-85), Vector3(-1592.9,25.32,-86.2),
	Vector3(-1608.8,26.23,-84.9), Vector3(-1625.4,26.96,-82.7), Vector3(-1641.4,27.27,-79.5),
	Vector3(-1658.9,26.67,-75.5), Vector3(-1748.8,27.38,-54.5), Vector3(-1738.9,27.45,-8.9),
	Vector3(-1731.9,27.71,16.2), Vector3(-1727.8,27.87,28.5), Vector3(-1716.5,28.13,62.3),
	Vector3(-1711.1,28.24,77.1), Vector3(-1700.1,28.46,106.8), Vector3(-1697.4,28.5,113.7),
	Vector3(-1694.8,28.55,120.5), Vector3(-1667.9,28.8,111.4), Vector3(-1652.3,28.82,106),
	Vector3(-1667.9,28.8,111.4), Vector3(-1694.8,28.55,120.5), Vector3(-1697.4,28.5,113.7),
	Vector3(-1700.1,28.46,106.8), Vector3(-1711.1,28.24,77.1), Vector3(-1716.5,28.13,62.3),
	Vector3(-1727.8,27.87,28.5), Vector3(-1731.9,27.71,16.2), Vector3(-1738.9,27.45,-8.9),
	Vector3(-1748.8,27.38,-54.5), Vector3(-1658.9,26.67,-75.5), Vector3(-1641.4,27.27,-79.5),
	Vector3(-1625.4,26.96,-82.7), Vector3(-1608.8,26.23,-84.9), Vector3(-1592.9,25.32,-86.2),
	Vector3(-1575.7,24.27,-85), Vector3(-1560.8,23.38,-82.4), Vector3(-1552.1,22.92,-80),
	Vector3(-1543.5,22.47,-77.2), Vector3(-1528.8,22.07,-71.6), Vector3(-1520.9,22.05,-67.9),
	Vector3(-1517.6,22.04,-73.6), Vector3(-1514,21.62,-81.8), Vector3(-1512.4,21.56,-84.8),
	Vector3(-1508.1,21.42,-91.8), Vector3(-1499.7,21.29,-101.4), Vector3(-1489.6,21.35,-102.6),
	Vector3(-1478,21.44,-103.3), Vector3(-1452.1,21.59,-105.7), Vector3(-1422.5,21.63,-109),
	Vector3(-1407.9,21.6,-110.3), Vector3(-1396.4,21.57,-111.5), Vector3(-1334.9,21.5,-118.4),
	Vector3(-1267.7,21.36,-125.7), Vector3(-1244.1,21.31,-128.4), Vector3(-1220.9,21.36,-131.1),
	Vector3(-1200.9,21.52,-133.3), Vector3(-1185.6,21.75,-135), Vector3(-1158.8,22.32,-137.8),
	Vector3(-1040.8,20.48,-148.9), Vector3(-1030.7,20.04,-148.1), Vector3(-1026.3,19.86,-147.3),
	Vector3(-1022.1,19.74,-145.8), Vector3(-1015.4,19.6,-142.1), Vector3(-1011.9,19.53,-140),
	Vector3(-993.8,19.27,-124.2), Vector3(-990.4,19.1,-127.8), Vector3(-979.7,18.62,-137.3),
	Vector3(-967.8,18.14,-147.3), Vector3(-954.6,17.71,-156.3), Vector3(-942.7,17.43,-161.2),
	Vector3(-933.4,17.24,-164.3), Vector3(-890.2,16.71,-180), Vector3(-855.2,16.33,-195.2),
	Vector3(-847.1,16.27,-199.8), Vector3(-841.1,16.2,-204.4), Vector3(-836,16.17,-210),
	Vector3(-829.5,16.2,-218.1), Vector3(-819.7,16.18,-231.2), Vector3(-789,16.37,-273.1),
	Vector3(-777.4,16.42,-287.2), Vector3(-762.7,16.42,-302.6), Vector3(-753.1,16.28,-311.3),
	Vector3(-738.4,16.06,-322.6), Vector3(-714.1,15.68,-338.2), Vector3(-694.3,15.45,-350),
	Vector3(-679.8,15.31,-357.8), Vector3(-665.2,15.18,-367), Vector3(-640.5,14.89,-386.1),
	Vector3(-630.8,14.71,-395), Vector3(-620.6,14.57,-406.4),
]

func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	var stadt := Stadt.new()
	root.add_child(stadt)
	var boden := StaticBody3D.new()
	root.add_child(boden)
	var geladen := {}
	var meter := 0.0
	for p: Vector3 in PUNKTE:
		var e := stadt.eintrag_fuer(p)
		if geladen.has(e.id):
			continue
		geladen[e.id] = true
		var formen := []
		if stadt._bodenbestand.has(e.id) and not "--roh" in OS.get_cmdline_user_args():
			var paket := load(Stadt.BODENORDNER.path_join(e.id+".res"))
			formen.assign(paket.get_meta("formen"))
		else:
			stadt._lese(e,false)
			var d: Dictionary = stadt._fertig.pop_back()
			var form := ConcavePolygonShape3D.new()
			form.set_faces(d.flaechen)
			formen.append(form)
		for form in formen:
			var cs := CollisionShape3D.new()
			cs.shape = form
			boden.add_child(cs)
		print("PAKET ",e.id," ",formen.size())
	await physics_frame
	await physics_frame
	var raum := boden.get_world_3d().direct_space_state
	var fehler := 0
	var spruenge := 0
	var maximum := 0.0
	var zahl := 0
	var vorher := NAN
	for j in range(1,PUNKTE.size()):
		var start: Vector3 = PUNKTE[j-1]
		var ziel: Vector3 = PUNKTE[j]
		var l := start.distance_to(ziel)
		meter += l
		var schritte := ceili(l*4.0)
		for i in schritte:
			var p := start.lerp(ziel,float(i)/schritte)
			var hit := raum.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.2,p-Vector3.UP*1.5,1))
			zahl += 1
			if hit.is_empty():
				fehler += 1
				if fehler<=3:
					print("FEHLT ",p)
				continue
			var y: float = hit.position.y
			if is_finite(vorher):
				var sprung := absf(vorher-y)
				maximum = maxf(maximum,sprung)
				if sprung>0.10:
					spruenge += 1
					if spruenge<=12:
						print("SPRUNG ",p," ",sprung)
			vorher = y
	print("WEG ",meter," PROBEN ",zahl," LUECKEN ",fehler," SPRUENGE>10cm ",spruenge," MAX ",maximum)
	var platz_frei := _platz_pruefen(raum)
	# Knick des äußeren Gehwegs vor den Wintergärten, quer und längs beprobt.
	var abweichung := 0.0
	for i in range(1,10):
		for j in range(1,10):
			var start := Vector3(-1020.78,25.04,895.69).lerp(Vector3(-1019.24,25.02,896.62),0.1*i)
			var ende := Vector3(-1020.53,25.03,895.01).lerp(Vector3(-1018.75,25.01,895.31),0.1*i)
			var p := start.lerp(ende,0.1*j)
			var hit := raum.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP,p-Vector3.UP,1))
			abweichung = maxf(abweichung,INF if hit.is_empty() else absf(hit.position.y-p.y))
	print("GEHWEG Wintergärten 81 Proben, maximale Höhenabweichung ",abweichung)
	platz_frei = platz_frei and abweichung < 0.008
	# Durchgehend befahrbare Vorfläche ohne die alten Gehweginseln.
	var hof_max := 0.0
	var hof_proben := 0
	for i in range(1,106):
		for j in range(7,77):
			var q := Vector2(i,j)*0.25
			var ort := Stadt.HOF_ECKE+q.rotated(-Stadt.HOF_WINKEL)
			var p := Vector3(ort.x,20.642+q.x*0.0064+q.y*0.0218,ort.y)
			var hit := raum.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP,p-Vector3.UP,1))
			hof_max = maxf(hof_max,INF if hit.is_empty() else absf(hit.position.y-p.y))
			hof_proben += 1
	print("WERKSTATTHOF ",hof_proben," Proben, maximale Höhenabweichung ",hof_max)
	platz_frei = platz_frei and hof_max<0.014
	boden.free()
	stadt.free()
	quit(0 if fehler==0 and spruenge==0 and platz_frei else 1)


# Quer und längs über die alte Verkehrsinsel, einschließlich der Sektorgrenze.
# Eine Prüfung nur auf der Mittellinie verfehlt die schmalen Gehwegkeile.
func _platz_pruefen(raum: PhysicsDirectSpaceState3D) -> bool:
	var fehler := 0
	var zahl := 0
	var maximum := 0.0
	var stelle := Vector3.ZERO
	var furt := 0.0
	for quer in [false,true]:
		for i in range(-36,78):
			var vorher := NAN
			for j in range(-36,78):
				var ort := Vector2(i,j) if quer else Vector2(j,i)
				ort = Vector2(-1001.5,808.5)+ort*0.2
				if ort.x > -994.3 or ort.y > 823.9 or not Stadt.auf_danziger_platz(ort):
					vorher = NAN
					continue
				var p := Vector3(ort.x,25.0,ort.y)
				var hit := raum.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP,p-Vector3.UP,1))
				zahl += 1
				if hit.is_empty():
					fehler += 1
					continue
				var y: float = hit.position.y
				if is_finite(vorher) and ort.y>=813.0 and ort.y<821.0 and ort.x>=-1008.5 and ort.x<=-998.6:
					furt = maxf(furt,absf(y-vorher))
				if is_finite(vorher) and absf(y-vorher)>maximum:
					maximum = absf(y-vorher)
					stelle = p
				vorher = y
	print("DANZIGER PLATZ Proben ",zahl," Lücken ",fehler," größter Sprung ",maximum," bei ",stelle)
	print("FURT größter Sprung ",furt)
	return zahl>12000 and fehler==0 and maximum<0.055 and furt<0.012
