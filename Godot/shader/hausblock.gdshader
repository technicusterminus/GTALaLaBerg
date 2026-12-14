shader_type spatial;
render_mode cull_disabled;

// Keine Ausschnitte im Tiefenpass außerhalb der beiden Torsektoren.
#define HAUSBLOCK
#include "res://shader/stadtoberflaeche.gdshaderinc"
