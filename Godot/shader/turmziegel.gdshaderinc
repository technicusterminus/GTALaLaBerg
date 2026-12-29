// Mauerwerk des Schmalzturms: grau-beiger Kalktuff mit Backsteinpartien. Gemeinsam fuer den
// Schaft in den Stadtdaten und die Aufstockung in schmalzturm.gd, damit keine Naht entsteht.
// Braucht hash21() und rauschen().
vec3 turmziegel(float u, float y, out float tiefe) {
	vec2 raster = vec2(u / 0.28, y / 0.085);
	vec2 aa = max(fwidth(raster) * 0.5, vec2(0.009));
	float lage = floor(raster.y);
	raster.x += 0.5 * mod(lage, 2.0);
	vec2 rand = min(fract(raster), 1.0 - fract(raster));
	float binder = smoothstep(0.033 - aa.x, 0.033 + aa.x, rand.x);
	float lager = smoothstep(0.062 - aa.y, 0.062 + aa.y, rand.y);
	float detail = 1.0 - smoothstep(0.15, 0.46, max(aa.x, aa.y));
	float patina = rauschen(vec2(u, y) * 0.43);
	// Nach Fotos: am Fuss Kalktuff mit Ziegelflicken, darueber blasser, ausgewaschener Backstein.
	float ziegelanteil = smoothstep(0.50,0.74,rauschen(vec2(u*0.55,y*0.38)+3.0)+0.005*(y-21.0));
	vec3 tuff = vec3(0.315,0.262,0.192)*(0.80+0.34*rauschen(vec2(u,y)*1.9));
	vec3 grundton = mix(tuff,vec3(0.268,0.186,0.128),ziegelanteil) * (0.81 + 0.24 * patina);
	vec3 ziegel = grundton * (0.80 + 0.40 * hash21(vec2(floor(raster.x), lage)));
	vec3 verband = mix(vec3(0.34, 0.28, 0.21), ziegel, binder * lager);
	tiefe = 0.007*binder*lager*detail + 0.004*patina;
	return mix(grundton * 1.05, verband, detail);
}
