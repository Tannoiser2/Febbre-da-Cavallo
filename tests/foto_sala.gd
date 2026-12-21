extends SceneTree
## Fotografia della pagina iniziale (con N giocatori finti, N dalla riga di comando)
func _init() -> void:
	var n := 4
	for a in OS.get_cmdline_user_args():
		n = int(a)
	await process_frame
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in n:
		main._aggiungi_bot()
	main._comando("opzione", ["siepi", "molte"])
	for i in 40:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/sala_%d_%d.png" % [DisplayServer.window_get_size().x, n])
	quit()
