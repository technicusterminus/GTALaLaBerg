shader_type spatial;
render_mode cull_disabled;

// Derselbe Lech und dieselben Reflexionsdaten wie bei den Stadtoberflächen.
#define STADTWASSER
#include "res://shader/stadtoberflaeche.gdshaderinc"
