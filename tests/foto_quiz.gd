extends SceneTree
## Fotografia del pannello del quiz sulla TV.
func _init() -> void:
	await process_frame
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	for i in 4:
		main._aggiungi_bot()
	var m: Motore = main.m
	m.prepara_corsa()
	m.fase = "corsa"
	main.ui.mostra_sala(false)
	main.ui.aggiorna_giro(m)
	var q := m.pesca_domanda()
	# la domanda più lunga, per vedere che non si rompe niente
	for x in Motore.domande_quiz():
		if str(x["d"]).length() > str(q["d"]).length():
			q = {"d": x["d"], "r": x["r"], "giusta": 0, "l": x["l"]}
	main.ui.mostra_quiz(q)
	for i in 30:
		await process_frame
	main.ui.quiz_sbagliato(2, ["Nonno Ugo (Mandrake)"])
	main.ui.quiz_soluzione(0, "Zia Rosa (Gabriella)")
	for i in 30:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/foto_quiz.png")
	quit()
