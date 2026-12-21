extends SceneTree
## Foto dello zoom sul cavallo guardato e del replay (dall'alto e in soggettiva), con mosse finte.
func _init() -> void:
	var dir := "/tmp/fr"
	DirAccess.make_dir_recursive_absolute(dir)
	await process_frame
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	for i in 3:
		main._aggiungi_bot()
	var m: Motore = main.m
	m.prepara_corsa()
	m.fase = "corsa"
	main.ui.mostra_sala(false)
	main.ui.aggiorna_giro(m)
	# mosse finte: sei giri, ogni cavallo avanza di 1-3 caselle
	var reg := []
	seed(3)
	for giro in 6:
		for cid in 8:
			var mo := m.mosse(cid, 1 + randi() % 3, false)
			if not mo.has("avanti") or mo["avanti"]["celle"].is_empty():
				continue
			var a: Dictionary = mo["avanti"]
			var da: int = m.cavalli[cid]["cella"]
			var dest: int = a["celle"][randi() % a["celle"].size()]
			reg.append({"t": "m", "cid": cid, "perc": m.pista.percorso(da, dest, a), "da": da, "g": giro})
			m.cavalli[cid]["cella"] = dest
			# Dartagnan riattivato: nel secondo turno si muove due volte
			if giro == 1 and cid == 2:
				var mo3 := m.mosse(cid, 2, false)
				if mo3.has("avanti") and mo3["avanti"]["celle"].size():
					var d2: int = mo3["avanti"]["celle"][0]
					reg.append({"t": "m", "cid": cid, "perc": m.pista.percorso(dest, d2, mo3["avanti"]), "da": dest, "g": giro})
					m.cavalli[cid]["cella"] = d2
	main.ip.sincronizza(m)
	main.ui.mostra_banner("")
	await create_timer(1.0).timeout
	# zoom su un cavallo con le sue possibili caselle
	var mo2 := m.mosse(4, 3, false)
	main.ip.zoom_su(4, mo2["avanti"]["celle"])
	var marc := []
	for c in mo2["avanti"]["celle"]:
		marc.append({"t": "1", "cella": c})
	main.ip.mostra_marcatori(marc)
	await create_timer(2.5).timeout
	root.get_viewport().get_texture().get_image().save_png(dir + "/1_zoom.png")
	main.ip.zoom_su(-1, [])
	main.ip.togli_marcatori()
	main.vista.registro = reg
	main.vista.replay()
	await create_timer(3.0).timeout
	root.get_viewport().get_texture().get_image().save_png(dir + "/2_replay_alto.png")
	await create_timer(1.0).timeout
	root.get_viewport().get_texture().get_image().save_png(dir + "/2b_replay_alto.png")
	main._comando("replay_vista", 2)
	await create_timer(2.5).timeout
	root.get_viewport().get_texture().get_image().save_png(dir + "/3_replay_soggettiva.png")
	var t0 := Time.get_ticks_msec()
	while main.ip.in_replay and Time.get_ticks_msec() - t0 < 50000:
		await process_frame
	print("ancora in moto: ", main.ip._in_moto.keys())
	print("replay finito da solo: ", not main.ip.in_replay, " in ", (Time.get_ticks_msec() - t0) / 1000.0, " s, mosse ", reg.size())
	quit()
