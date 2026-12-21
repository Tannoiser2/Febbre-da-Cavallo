// Cavallo animato senza scheletro: le zampe, la testa e la coda si piegano nel vertex shader.
// Il modello (assets/modelli/cavallo.glb) è lungo 5 unità, testa verso -Z, zoccoli a y = 0.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 colore : source_color = vec4(0.6, 0.35, 0.2, 1.0);
uniform float galoppo = 0.0;   // 0 fermo, 1 galoppo pieno
uniform float fase = 0.0;      // sfasamento tra un cavallo e l'altro
uniform float testa = 0.0;     // 0 testa alta (Attivo), 1 testa bassa (Disattivo)
uniform float spento = 0.0;    // 0 colori pieni, 1 un po' smorti
uniform float evidenzia = 0.0; // bagliore quando il cavallo si può scegliere
uniform float seduto = 0.0;    // 1 = azzoppato: a pancia in su con le zampe all'aria

vec3 ruota_x(vec3 p, float y0, float z0, float a) {
	float dy = p.y - y0;
	float dz = p.z - z0;
	float c = cos(a);
	float s = sin(a);
	return vec3(p.x, y0 + dy * c - dz * s, z0 + dy * s + dz * c);
}

// Una zampa: prima si piega il ginocchio (o il garretto), poi tutta la zampa ruota attorno alla spalla (o all'anca)
vec3 zampa(vec3 p, float m, float y_spalla, float z_spalla, float y_gin, float a, float flex) {
	if (m <= 0.0) {
		return p;
	}
	float sotto = smoothstep(y_gin + 0.12, y_gin - 0.12, p.y);
	vec3 q = ruota_x(p, y_gin, z_spalla, flex * sotto);
	q = ruota_x(q, y_spalla, z_spalla, a);
	return mix(p, q, m);
}

void vertex() {
	vec3 p = VERTEX;
	float g = galoppo;
	// galoppo vero a quattro tempi: posteriore sinistra, posteriore destra, anteriore sinistra, anteriore destra,
	// poi la fase di sospensione con tutte le zampe raccolte
	float t = TIME * 9.5 + fase;
	bool destra = p.x <= 0.0;
	float off_post = destra ? 0.75 : 0.0;
	float off_ant = destra ? 2.85 : 2.25;
	float scalcia = seduto * 0.3 * sin(TIME * 5.0 + (destra ? 2.0 : 0.0) + fase);
	// zampe anteriori (spalla a y 1.75, z -0.78; ginocchio a y 0.95): in volo l'avambraccio si piega all'indietro
	float m_ant = (1.0 - smoothstep(0.35, 0.6, abs(p.z + 0.78))) * clamp((1.85 - p.y) / 0.7, 0.0, 1.0);
	float ph_a = t - off_ant;
	float a_ant = g * (0.62 * sin(ph_a) + 0.1) + scalcia;
	float f_ant = -g * 1.15 * max(0.0, sin(ph_a + 1.3));
	p = zampa(p, m_ant, 1.75, -0.78, 0.95, a_ant, f_ant);
	// zampe posteriori (anca a y 2.0, z 1.6; garretto a y 1.05): in volo il garretto si piega in avanti
	float m_post = (1.0 - smoothstep(0.4, 0.65, abs(p.z - 1.6))) * clamp((2.05 - p.y) / 0.8, 0.0, 1.0);
	float ph_p = t - off_post;
	float a_post = g * (0.58 * sin(ph_p) - 0.05) - scalcia;
	float f_post = g * 0.8 * max(0.0, sin(ph_p + 1.1));
	p = zampa(p, m_post, 2.0, 1.6, 1.05, a_post, f_post);
	// testa e collo (attaccatura a y 2.35, z -1.05): il collo pompa in avanti e in giù a ogni battuta
	float m_testa = smoothstep(-0.95, -1.35, p.z) * smoothstep(1.4, 2.0, p.y);
	float a_testa = -(testa * 0.95) * (1.0 - seduto) + seduto * 0.5 + g * (0.16 * sin(t - 2.4) - 0.08);
	p = mix(p, ruota_x(p, 2.35, -1.05, a_testa * m_testa), step(0.001, m_testa));
	// coda: ondeggia e col galoppo si alza al vento
	float m_coda = smoothstep(2.0, 2.45, p.z) * smoothstep(1.9, 2.3, p.y);
	p.x += m_coda * (0.18 * sin(TIME * 2.0 + fase) + g * 0.2 * sin(t * 0.5));
	p = mix(p, ruota_x(p, 2.2, 2.2, -g * (0.55 + 0.12 * sin(t))), m_coda);
	// il corpo: un'onda per ogni falcata, si alza nella sospensione e beccheggia (prima il posteriore, poi l'anteriore)
	p.y += g * (0.12 + 0.16 * sin(t - 1.6));
	p = ruota_x(p, 1.8, 0.0, g * 0.075 * sin(t - 0.4));
	// azzoppato: si ribalta sulla schiena (rotazione attorno all'asse lungo) con le zampe in alto
	float ar = seduto * 3.14159;
	float yp = 1.2;
	float cr = cos(ar);
	float sr = sin(ar);
	p = vec3(p.x * cr - (p.y - yp) * sr, yp + p.x * sr + (p.y - yp) * cr, p.z);
	p.y = max(p.y, 0.03 * seduto);
	VERTEX = p;
	NORMAL = vec3(NORMAL.x * cr - NORMAL.y * sr, NORMAL.x * sr + NORMAL.y * cr, NORMAL.z);
}

void fragment() {
	vec3 c = colore.rgb;
	float grigio = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(0.5 + grigio * 0.15), spento * 0.92);
	ALBEDO = c;
	ROUGHNESS = 0.5;
	SPECULAR = 0.4;
	EMISSION = c * evidenzia * (0.35 + 0.25 * sin(TIME * 6.0));
}
