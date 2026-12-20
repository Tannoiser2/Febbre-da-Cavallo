extends SceneTree
## Fotografie delle novità: puntata libera, cavallo azzoppato a pancia in su, nome grigio, carte sulla pista.
func _init() -> void:
	var dir := "/tmp/fn"
	DirAccess.make_dir_recursive_absolute(dir)
	await process_frame
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.veloce = 6.0
	main.auto = true
	main.m.cfg["libera"] = true
	for i in 5:
		main._aggiungi_bot()
	await create_timer(1.0).timeout
	root.get_viewport().get_texture().get_image().save_png(dir + "/0_sala.png")
	main._comando("parti", null)
	var t0 := Time.get_ticks_msec()
	var fatto_p := false
	while (Time.get_ticks_msec() - t0) < 40000:
		await process_frame
		if not fatto_p and main.m.domanda.get("tipo", "") == "puntate":
			await create_timer(0.6).timeout
			root.get_viewport().get_texture().get_image().save_png(dir + "/1_puntate.png")
			fatto_p = true
		if main.m.n_turno >= 8:
			break
	var ip = main.ip
	main.m.cavalli[3]["attivo"] = false
	ip.cavalli[3].imposta(false, false)
	main.m.cavalli[2]["attivo"] = false
	ip.cavalli[2].imposta(false, true)
	main.set_process(false)
	ip._segui = null
	ip._inquadra_tutto() if ip.has_method("_inquadra_tutto") else null
	await create_timer(1.5).timeout
	root.get_viewport().get_texture().get_image().save_png(dir + "/2_corsa.png")
	print("pile ", main.m.pile)
	quit()
