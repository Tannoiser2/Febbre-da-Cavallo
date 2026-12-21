class_name AnteprimaPista
extends Control
## Anteprima della pista vista dall'alto, per la pagina iniziale: corsie, caselle, siepi, partenza e arrivo.

var pista: Pista

func imposta(p: Pista) -> void:
	pista = p
	queue_redraw()

func _draw() -> void:
	if pista == null or pista.celle.is_empty():
		return
	var r_in := Pista.R0 - Pista.BORDO
	var r_out := Pista.R0 + Pista.CORSIE * Pista.LARG_CORSIA + Pista.BORDO
	# ingombro della pista sul piano, per adattarla al riquadro
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var s := 0.0
	while s < pista.lunghezza:
		for r in [r_in, r_out]:
			var q := pista.punto(s, r)
			lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
			hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
		s += 0.5
	var dim := hi - lo
	var sc := minf((size.x - 20.0) / dim.x, (size.y - 20.0) / dim.y)
	var off := (size - dim * sc) / 2.0
	var a_schermo := func(q: Vector2) -> Vector2: return off + (q - lo) * sc
	# prato
	draw_rect(Rect2(Vector2.ZERO, size), Color("#2f7d3a"), true)
	# caselle: un quadrilatero per ognuna
	for c in pista.celle:
		var r0: float = Pista.R0 + c["corsia"] * Pista.LARG_CORSIA
		var r1: float = r0 + Pista.LARG_CORSIA
		var pts := PackedVector2Array()
		var n := 6
		for k in n + 1:
			pts.append(a_schermo.call(pista.punto(lerpf(c["s0"], c["s1"], float(k) / n), r0)))
		for k in n + 1:
			pts.append(a_schermo.call(pista.punto(lerpf(c["s1"], c["s0"], float(k) / n), r1)))
		var col := Color("#f4d77a") if c["tipo"] == "r" else Color("#e9c45a")
		draw_colored_polygon(pts, col)
		pts.append(pts[0])
		draw_polyline(pts, Color("#1d7a4a"), 1.5)
	# siepi: dove manca una casella nelle strettoie
	for si in pista.segmenti.size():
		var sg: Dictionary = pista.segmenti[si]
		var ch := Pista.corsia_siepe(sg["pezzo"])
		if ch < 0:
			continue
		var fine: float = sg["s1"]
		if pista.segmenti[(si + 1) % pista.segmenti.size()]["tipo"] == "c":
			fine -= Pista.LUNG_FILA
		var r: float = Pista.R0 + (ch + 0.5) * Pista.LARG_CORSIA
		var ss: float = sg["s0"] + 0.5
		while ss < fine - 0.4:
			draw_circle(a_schermo.call(pista.punto(ss, r)), Pista.LARG_CORSIA * sc * 0.42, Color("#1f5e2a"))
			ss += 0.8
	# bordi
	for r in [r_in, r_out]:
		var line := PackedVector2Array()
		s = 0.0
		while s <= pista.lunghezza + 0.01:
			line.append(a_schermo.call(pista.punto(minf(s, pista.lunghezza), r)))
			s += 0.6
		draw_polyline(line, Color.WHITE, 3.0)
	# linea di partenza e arrivo
	draw_line(a_schermo.call(pista.punto(0.0, r_in)), a_schermo.call(pista.punto(0.0, r_out)), Color("#d62828"), 5.0)
