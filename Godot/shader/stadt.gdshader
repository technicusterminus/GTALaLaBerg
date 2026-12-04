// Die Stadt mit Oberflaechen statt Einheitsfarben, nach Fotos der Landsberger
// Innenstadt (Wikimedia Commons, Hauptplatz 2007-2015). Die Daten haben weder
// Normalen noch Texturkoordinaten - alles hier entsteht aus der Weltposition:
// Fenster und Putz an den Waenden, Ziegel auf den Daechern, Pflaster auf Plaetzen
// und Gassen. Keine Textur, kein zusaetzliches Dreieck; die Stadt soll auch auf
// einer integrierten Grafik laufen.
//
// Was die Fotos zeigen und dieser Shader deshalb tut:
// - Am Hauptplatz gibt es keine Fensterlaeden. Weisse Rahmen, weisse Faschen,
//   schlanke zweifluegelige Fenster mit Oberlicht. Laeden nur in der Vorstadt.
// - Klare Pastellputze, nicht ausgebleicht; leuchtend orangerote Biberschwanz-
//   daecher; der Schmalzturm ist rotbraun mit Uhr; die Gassen sind gepflastert,
//   der Platz im Segmentbogen.
shader_type spatial;
render_mode cull_disabled;

#include "res://shader/stadtoberflaeche.gdshaderinc"
