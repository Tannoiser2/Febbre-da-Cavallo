extends SceneTree
## Simulazione: tante corse con giocatori automatici, controlla che le regole non si rompano.
## godot --headless --path . -s tests/sim.gd -- 200

func _init() -> void:
	var n := 100
	var args := OS.get_cmdline_user_args()
	if args.size():
		n = int(args[0])
	# controlli sulla pista
	var rng := RandomNumberGenerator.new()
	for i in 30:
		var ps := Pista.a_sorpresa(2 + i % 3, rng)
		var a: Vector2 = ps.punto(0.0, Pista.R0)
		var b: Vector2 = ps.punto(ps.lunghezza - 0.001, Pista.R0)
		if a.distance_to(b) > 0.05:
			_err += 1
			print("pista non chiusa ", ps.pezzi)
		# ogni casella deve poter andare avanti
		for c in ps.celle:
			if ps.passi_avanti(c["id"]).is_empty():
				_err += 1
				print("vicolo cieco ", c, ps.pezzi)
	print("piste a sorpresa: ok, es. ", Pista.a_sorpresa(3, rng).pezzi)
	for r in [2, 4, 6]:
		var p := Pista.new(r)
		var tot := []
		for l in 3:
			tot.append(p.corsie[l].size())
		print("pista %d rettilinei: caselle per corsia %s, lunghezza %.1f" % [r, str(tot), p.lunghezza])
		for c in p.celle:
			assert(p.adiacenti[c["id"]].size() >= 2, "casella isolata")
	# un giocatore per giro: in ogni blocco di 4 estrazioni escono tutti e 4
	var mg := Motore.new()
	for g in 4:
		mg.aggiungi_giocatore("p%d" % g, "P%d" % g)
	for blocco in 30:
		var visti := {}
		for k in 4:
			var u := mg.estrai_giocatore()
			mg.giro.append(u)
			mg.ultimo_uid = u
			assert(not visti.has(u), "giocatore ripetuto nel giro")
			if visti.has(u):
				_err += 1
			visti[u] = true
	print("giri senza ripetizioni: ok")
	var turni := []
	var vinc := {}
	var errori := 0
	for i in n:
		var m := Motore.new()
		m.cfg["rettilinei"] = [2, 4, 6][i % 3]
		m.cfg["token_sempre"] = i % 2 == 0
		m.cfg["cattiva"] = i % 4 < 2
		m.cfg["versione"] = "carte" if i % 3 == 1 else "token"
		m.cfg["libera"] = i % 5 == 2
		m.cfg["quiz"] = i % 2 == 1
		m.cfg["siepi"] = ["nessuna", "poche", "normali", "molte"][i % 4]
		m.cfg["sorpasso"] = "corsia" if i % 3 == 0 else "primo"
		m.cfg["corsia_extra"] = i % 4 == 1
		m.cfg["curve"] = ["sorpresa", "C180", "C90", "miste", "C45"][i % 5]
		m.cfg["posta"] = 10.0
		if i % 5 == 0:
			m.cfg["sacchetto"] = {"piu3": 4, "indietro": 4, "tre": 3, "azzoppato": 3, "allarme": 0}
		m.v = VistaVuota.new()
		var io := IOBot.new()
		io.motore = m
		m.io = io
		var ng := 2 + i % 9
		for g in ng:
			m.aggiungi_giocatore("g%d" % g, "Gioc%d" % g, true)
		m.cambiato.connect(func(): _controlla(m))
		await m.gioca_corsa()
		_quiz += m.quiz_usati.size()
		if m.vincitore < 0:
			errori += 1
			print("corsa %d senza vincitore" % i)
		turni.append([m.cfg["rettilinei"], m.n_turno])
		vinc[m.vincitore] = vinc.get(m.vincitore, 0) + 1
		var tot_q := 0
		for r in m.risultati:
			tot_q += r["quote"]
		if m.libera():
			var premi := 0.0
			for r in m.risultati:
				premi += r["premio"]
			if tot_q > 0 and absf(premi - m.montepremi()) > 0.01:
				_err += 1
				print("puntata libera: premi %.2f invece di %.2f" % [premi, m.montepremi()])
			for pl in m.pile:
				var t := 0
				for x in pl:
					t += x["q"]
				if t < 10:
					_err += 1
					print("puntata libera: %d quote" % t)
			continue
		if tot_q != m.quote_totali():
			_err += 1
			print("quote vincenti %d invece di %d" % [tot_q, m.quote_totali()])
		var somme := []
		for pl in m.pile:
			var t := 0
			for x in pl:
				t += x["q"]
			somme.append(t)
		if somme.max() - somme.min() > 1:
			_err += 1
			print("pile sbilanciate ", somme)
	for r in [2, 4, 6]:
		var l := turni.filter(func(x): return x[0] == r).map(func(x): return x[1])
		if l.size():
			var s := 0
			for x in l:
				s += x
			print("rettilinei %d: turni medi %.1f (min %d, max %d)" % [r, float(s) / l.size(), l.min(), l.max()])
	print("vittorie per cavallo: ", vinc)
	print("carte giocate: ", _carte)
	print("domande del quiz uscite: %d" % _quiz)
	print("ERRORI: %d" % (errori + _err))
	quit(1 if errori + _err else 0)

var _quiz := 0
var _err := 0
var _carte := 0
func _controlla(m: Motore) -> void:
	if m.fase != "corsa":
		return
	if m.carte():
		var tot: int = m.mazzo.size() + m.token.size()
		_carte = max(_carte, Dati.CARTE.size() - m.mazzo.size())
		if tot != Dati.CARTE.size():
			_err += 1
			print("carte: %d invece di %d " % [tot, Dati.CARTE.size()], m.registro.slice(-4))
			m.mazzo = range(Dati.CARTE.size()).filter(func(x): return not m.token.values().has(x))
	var occ := {}
	for c in m.cavalli:
		if c["cella"] >= 0 and not c["zoppo"]:
			if occ.has(c["cella"]):
				_err += 1
				print("due cavalli sulla casella ", c["cella"], " ", m.registro.slice(-6))
			occ[c["cella"]] = true
	var n: int = m.sacchetto.size() + m.token.size() + m.in_mano
	if not m.carte() and n != m.sacchetto_iniziale().size():
		_err += 1
		print("token: %d invece di %d " % [n, m.sacchetto_iniziale().size()], m.registro.slice(-4))
