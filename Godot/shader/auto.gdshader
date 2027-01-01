// Autolack, Raeder, Innenraum mit glatten Vertex-Normalen. Der Lack kommt aus vier
// Ansichten (Fototexturen von OpenRouter) mit Masken fuer Lack, Glas und Lampen, Relief aus
// einer Hoehenkarte und Spiegelungen einer Strassenumgebung. Scheiben: auto_glas.gdshader.
shader_type spatial;

// Geschlossene Flächen können auch im Tiefen- und Schattenpass ohne Ausschnitt gezeichnet werden.
#include "res://shader/auto_oberflaeche.gdshaderinc"
