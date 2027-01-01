shader_type spatial;
render_mode cull_disabled;

// Nur die Gehwege im Garagenhof-Sektor brauchen die ausgeschnittenen Wangen.
#define HOFKANTE
#include "res://shader/randoberflaeche.gdshaderinc"
