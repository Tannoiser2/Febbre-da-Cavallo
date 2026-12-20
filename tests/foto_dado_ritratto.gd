extends SceneTree
## Fotografia del dado che vola sul ritratto di chi l'ha tirato (deve stare nell'angolo in alto a destra).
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
	for i in 30:
		await process_frame
	var uid: String = m.giocatori[1]["uid"]
	var verso: Vector2 = main.ui.centro_ritratto(uid)
	await main.ui.mostra_dadi([Dati.DADO[3]], func(): pass, verso)
	for i in 40:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/foto_dado_ritratto.png")
	quit()
