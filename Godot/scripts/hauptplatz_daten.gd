class_name HauptplatzDaten
extends RefCounted
## Fassadenachsen zum Platz hin, in Godot-Metern. Vorne liegt links der Achse.
## Name, Endpunkte, Traufe, Putz, Rahmen, Obergeschosse, Fensterachsen, Ladenart, Schild.

const FRONTEN := [
	["Hauptplatz 150", -40.816, -4.312, -40.614, -15.216, 19.95, "#c9936c", "#f1e5d2", 3, 4, "Bank", "COMMERZBANK"],
	["Hauptplatz 149", -41.594, 3.432, -40.816, -4.312, 19.97, "#e1b49a", "#eeeada", 3, 3, "Textil", "Am Hauptplatz"],
	["Hauptplatz 148 Nord", -42.13, 14.043, -41.734, 3.434, 20.17, "#bcbc9f", "#e8e4d1", 3, 4, "Cafe", "Café am Platz"],
	["Hauptplatz 148 Süd", -42.394, 21.349, -42.13, 14.043, 20.17, "#c9c9b1", "#ece7d6", 3, 3, "Wohnung", ""],
	["Mohren", -43.259, 33.375, -42.635, 21.333, 18.67, "#c7a880", "#ead8ba", 2, 5, "Hotel", "Zum Mohren"],
	["Westzeile 06", -44.111, 44.798, -43.617, 38.931, 17.06, "#dcba87", "#eee2c9", 2, 2, "Baeckerei", "Backstube"],
	["Westzeile 07", -44.379, 51.094, -44.178, 46.319, 20.56, "#b1baba", "#e7e9da", 3, 2, "Wohnung", ""],
	["Westzeile 08", -44.56, 56.417, -44.379, 51.094, 16.47, "#c79d88", "#ded1bf", 2, 2, "Buch", "Papier & Buch"],
	["Hauptplatz 153", -40.587, -33.358, -40.116, -40.746, 20.79, "#d0a193", "#ead9be", 3, 3, "Eis", "GELATO"],
	["Hauptplatz 154", -40.116, -40.746, -39.797, -45.633, 20.79, "#d0a193", "#ead9be", 3, 2, "Textil", "MÜLLER"],
	["Hauptplatz 155", -39.797, -45.633, -38.308, -59.85, 20.61, "#b4c2aa", "#ececdf", 3, 6, "Cafe", "Kaffee am Hauptplatz"],
	["Nordwest Ecke", -26.76, -57.725, -20.463, -56.175, 16.47, "#dfc890", "#eee6cf", 2, 3, "Buch", "Altstadt Bücher"],
	["Cafézeile Nord", -20.425, -56.285, -5.178, -50.245, 21.13, "#dfc9a6", "#b28167", 2, 7, "Konditorei", "Café · Konditorei"],
	["Nordzeile Giebel", -3.035, -48.967, 2.205, -46.368, 22.45, "#b3bbcb", "#e4e4de", 3, 2, "Wohnung", ""],
	["Nordzeile Gelb", 2.207, -46.363, 6.066, -45.049, 22.65, "#ccaf61", "#eee4ca", 3, 2, "Konditorei", "CHOCOLATERIE"],
	["Hauptplatz 178", 6.066, -45.049, 9.818, -43.572, 18.72, "#d2aa92", "#eee0c7", 2, 2, "Optik", "SEHFORM"],
	["Nordzeile Grün", 16.973, -40.596, 25.218, -37.043, 22.30, "#b1bca4", "#e9e4d3", 2, 4, "Baeckerei", "Hofpfisterei"],
	["Hauptplatz 181", 27.616, -35.984, 35.989, -32.239, 26.19, "#d6b76e", "#ede4ce", 3, 5, "Textil", "brand & nill"],
	["Nordzeile Rost", 36.704, -31.981, 44.136, -29.439, 25.06, "#c98a73", "#f0dfca", 3, 3, "Bank", "Bank am Hauptplatz"],
	["Haus am Schmalzturm", 45.136, -29.245, 47.19, -23.403, 24.58, "#e3d2ad", "#f0e7d5", 3, 2, "Wohnung", ""],
	["Südzeile Turmecke", 45.048, -14.499, 45.937, -11.151, 27.25, "#c8ceb0", "#e9e3cc", 3, 2, "Wohnung", ""],
	["Südzeile Torwinkel", 44.004, -10.633, 40.658, -9.744, 27.18, "#c8ceb0", "#e9e3cc", 3, 2, "Tor", ""],
	["Südzeile Torhaus", 40.658, -9.744, 31.826, -6.535, 27.18, "#cbd0b2", "#eae3cc", 3, 4, "Tor", ""],
	["Südzeile Rosa", 28.708, -5.091, 22.981, -2.168, 24.52, "#d4aea2", "#dfd4b9", 3, 2, "Wohnung", ""],
	["Südzeile Café", 23.042, -2.108, 16.097, 2.464, 24.35, "#cda795", "#e6d8bd", 3, 4, "Cafe", "Café am Brunnen"],
	["Südzeile Grün", 16.097, 2.464, 12.141, 5.604, 24.35, "#b0b99e", "#eae2c9", 3, 2, "Apotheke", "APOTHEKE"],
	["Südzeile Ziegel", 12.141, 5.604, 6.517, 11.637, 23.63, "#cfab8b", "#eadcc1", 3, 4, "Eis", "Eis & Espresso"],
	["Südzeile Blau", 3.118, 15.247, -1.449, 19.664, 23.45, "#b0b7ba", "#e5e1d3", 3, 3, "Optik", "Brillen am Platz"],
	["Südzeile Giebel", -1.951, 20.221, -8.166, 28.95, 22.88, "#c6ab81", "#e5d7be", 3, 4, "Buch", "Bücher & Karten"],
	["Südzeile Erker", -8.341, 29.253, -11.098, 35.045, 21.68, "#d5b69d", "#eee4ce", 3, 3, "Textil", "Atelier am Platz"],
	["Südzeile Niedrig", -11.098, 35.045, -14.317, 42.054, 17.86, "#b3bdad", "#e4e1ce", 2, 3, "Wohnung", ""],
	["Südzeile Gasse", -14.468, 41.976, -16.866, 48.392, 18.28, "#d4bf8e", "#eee4ce", 2, 3, "Baeckerei", "Brot & Semmeln"],
	["Südzeile Laden", -16.864, 48.39, -19.354, 53.662, 18.07, "#c6a29c", "#e9dbcc", 2, 3, "Metzgerei", "Metzgerei"],
	["Südzeile Ausgang", -19.672, 53.515, -21.044, 58.186, 18.13, "#b5bfb1", "#e8e5d4", 2, 2, "Wohnung", ""],
]

## Die Terrassen liegen abseits der beiden durchgehenden Gehlinien.
## Weltposition, Schirmausrichtung, Schirmfarbe, Zahl der Tische.
const TERRASSEN := [
	[Vector2(-36.2, -39.9), -0.15, "#ccba94", 3],
	[Vector2(-34.1, -49.0), 0.20, "#b9b396", 2],
	[Vector2(-11.7, -50.7), 1.04, "#e4dbc3", 3],
	[Vector2(15.6, -33.2), 1.09, "#bdad8c", 2],
	[Vector2(11.7, -3.0), -0.75, "#a2876a", 3],
	[Vector2(-34.3, 6.5), 0.30, "#94a091", 2],
	[Vector2(-36.0, 27.0), 0.15, "#c6ae81", 2],
]

const BAENKE := [
	[Vector2(-6.7, -12.7), 0.36], [Vector2(5.6, -8.9), 1.2],
	[Vector2(-26.3, 9.1), -1.0], [Vector2(-26.0, -30.1), 1.45],
]


static func hat_eigene_front(p: Vector2, achse: Vector2) -> bool:
	if absf(p.x) > 49.0 or absf(p.y) > 61.0:
		return false
	for v: Array in FRONTEN:
		var a := Vector2(v[1],v[2])
		var b := Vector2(v[3],v[4])
		if absf(a.direction_to(b).dot(achse)) > 0.995 and Geometry2D.get_closest_point_to_segment(p,a,b).distance_squared_to(p) < 0.32 ** 2:
			return true
	return false
