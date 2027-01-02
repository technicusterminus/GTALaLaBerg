// Höhen entlang der vermessenen Kiesbank (Lechsaum.WEST). Nur an den
// Gefällewechseln teilen, damit Stein und Kies denselben Wasserstand sehen.
float westpegel(float z) {
	if (z < 102.0) { return mix(1.494, -0.279, (z-93.0)/9.0); }
	if (z < 103.0) { return mix(-0.279, -0.468, z-102.0); }
	if (z < 111.0) { return mix(-0.468, 0.061, (z-103.0)/8.0); }
	if (z < 118.0) { return mix(0.061, 0.751, (z-111.0)/7.0); }
	if (z < 120.0) { return mix(0.751, 0.873, (z-118.0)/2.0); }
	if (z < 127.0) { return mix(0.873, 1.039, (z-120.0)/7.0); }
	if (z < 130.0) { return mix(1.039, 0.129, (z-127.0)/3.0); }
	if (z < 133.0) { return mix(0.129, -0.740, (z-130.0)/3.0); }
	return mix(-0.740, -2.789, (z-133.0)/9.0);
}

float spritzwasser(float hoehe, float struktur) {
	return 1.0 - smoothstep(0.015, 0.23, hoehe + (struktur-0.5)*0.084);
}
