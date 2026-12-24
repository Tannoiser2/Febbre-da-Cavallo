extends Node
## La TV dell'ippodromo: crea la stanza, accoglie i telefoni, fa girare le corse.
## Parametri dell'indirizzo (per le prove): ?bot=3 giocatori finti, ?auto=1 parte e continua da solo,
## ?veloce=4 animazioni più rapide, ?rete=locale telefoni nello stesso browser (senza Firebase).

var m: Motore
var ip: Ippodromo
var ui: Interfaccia
var rete: Rete
var vista: Vista
var veloce := 1.0
var params := {}
var auto := false
var _domanda := {}
var _risposta := {}
var _forza := false
var _sporco := false
var _t_invio := 0.0
var _scelta_fine := ""
var _in_gioco := false
var _n_bot := 0
var _frase := ""
var _salvata := ""
var musica_attiva := true
var effetti_attivi := true

func _ready() -> void:
	randomize()
	ip = Ippodromo.new()
	add_child(ip)
	var cl := CanvasLayer.new()
	add_child(cl)
	ui = Interfaccia.new()
	cl.add_child(ui)
	rete = Rete.new()
	add_child(rete)
	m = Motore.new()
	vista = Vista.new(self)
	m.v = vista
	m.io = self
	m.cambiato.connect(func(): _sporco = true)
	rete.evento.connect(_evento)
	ui.comando.connect(_comando)
	ip.spostamento_ui = Vector2(0.1, 0.12)
	await get_tree().process_frame
	params = rete.parametri()
	veloce = maxf(0.5, float(params.get("veloce", "1")))
	ui.velocita = veloce
	auto = params.get("auto", "") != ""
	if params.has("pista"):
		m.cfg["rettilinei"] = int(params["pista"])
		ui.imposta_opzione("pista", int(params["pista"]))
	ui.mostra_sala(true)
	ui.aggiorna_sala(m)
	ui.aggiorna_classifica(m)
	ui.aggiorna_sacchetto(m)
	ui.aggiorna_mazzo(m)
	m.pista = m.nuova_pista()
	ip.costruisci(m.pista)
	ui.anteprima_pista(m.pista)
	if OS.has_feature("web") and rete.fr:
		ui.usa_avatar_web(rete)
	ui.mostra_opzioni_versione(m.cfg["versione"])
	musica_attiva = rete.carica("fdc_musica") != "no"
	ui.bt_musica.text = "Musica: " + ("sì" if musica_attiva else "no")
	effetti_attivi = rete.carica("fdc_effetti") != "no"
	ui.bt_effetti.text = "Effetti: " + ("sì" if effetti_attivi else "no")
	rete.effetti(effetti_attivi)
	imposta_disposizione("sotto" if rete.carica("fdc_disposizione") == "sotto" else "destra")
	var qu = JSON.parse_string(rete.carica("fdc_quiz")) if rete.carica("fdc_quiz") != "" else null
	if qu is Array:
		m.quiz_usati = qu.map(func(x): return int(x))
	if rete.web:
		# ogni volta che si apre la TV la stanza è nuova (codice nuovo): i telefoni della serata
		# precedente restano fuori. Solo "Riprendi" torna alla stanza della corsa interrotta.
		_salvata = rete.carica("fdc_partita")
		if _salvata != "":
			var s = JSON.parse_string(_salvata)
			if not (s is Dictionary and s.get("fase", "") == "corsa"):
				_salvata = ""
		rete.avvia("")
		if _salvata != "":
			ui.sala_riprendi.visible = true
			ui.sala_riprendi.text = "RIPRENDI LA CORSA\nINTERROTTA"
	else:
		ui.imposta_qr("", 0, "PROVA", "Versione di prova sul computer: aggiungi i giocatori finti")
	for i in int(params.get("bot", "0")):
		_aggiungi_bot()
	vista.dici(Dati.frase("benvenuto"), "saluta")

func _aggiungi_bot() -> void:
	_n_bot += 1
	# gli stessi nomi, nello stesso ordine, dei Giochi di Natale (js/finti.js)
	var nomi := ["Nonno Ugo", "Nonna Letizia", "Nonna Nanda", "Nonno Giacinto", "Zio Mimmo", "Zia Carletta", "Cugino Leo",
		"Marta", "Zio Gino", "Zia Rosa", "Tonino", "Lucia", "Nonna Pina", "Nonno Beppe", "Ciro", "Ada"]
	var usati := {}
	for g in m.giocatori:
		usati[g.get("base", g["nome"])] = true
	var liberi := nomi.filter(func(n): return not usati.has(n))
	if liberi.is_empty():
		liberi = nomi
	m.aggiungi_giocatore("bot%d" % _n_bot, liberi[0], true)
	ui.aggiorna_sala(m)
	ui.aggiorna_giro(m)

# ------------------------------------------------------------------ eventi dalla pagina
func _evento(e: Dictionary) -> void:
	match e.get("e", ""):
		"stanza":
			var bits := rete.qr(e["url"])
			var n := int(sqrt(bits.length()))
			ui.imposta_qr(bits, n, e["codice"], e["url"])
			_sporco = true
		"entra":
			var uid: String = e["uid"]
			var nome: String = str(e.get("nome", "")).strip_edges().substr(0, 16)
			if nome == "":
				return
			var nuovo := m.aggiungi_giocatore(uid, nome, false, str(e.get("ritratto", "")))
			if m.trova(uid).size():
				ui.imposta_foto(uid, str(e.get("foto", "")))
			ui.aggiorna_sala(m)
			ui.aggiorna_giro(m)
			if nuovo:
				rete.suono("ding")
				vista.dici(Dati.frase("arriva", {"g": m.nome_g(uid)}), "saluta")
			invia_segreto(uid)
			_sporco = true
		"esce":
			m.togli_giocatore(e["uid"])
			ui.aggiorna_sala(m)
		"azione":
			_azione(e["uid"], e)
		"guarda":
			# il giocatore sta guardando un cavallo sul telefono: la TV lo inquadra da vicino
			if not _domanda.is_empty() and _domanda["per"].has(e["uid"]) and int(e.get("p", -1)) == int(_domanda["id"]):
				vista.guarda(int(e.get("k", -1)), _domanda)
		"errore":
			ui.imposta_qr("", 0, "OPS", "Non riesco a collegarmi: " + str(e.get("msg", "")))

func _azione(uid: String, e: Dictionary) -> void:
	if _domanda.is_empty() or not _risposta.is_empty():
		return
	if int(e.get("p", -1)) != int(_domanda["id"]):
		return
	if not _domanda["per"].has(uid):
		return
	var ks := str(e.get("k"))
	if _domanda.get("tipo", "") == "puntate":
		if Motore.puntate_da_testo(ks).size() == 8:
			_risposta = {"uid": uid, "k": ks}
		return
	if ks.contains(":") and _domanda.has("anteprime"):
		# cavallo e casella insieme ("cavallo:casella", -2 = traguardo)
		var pz := ks.split(":")
		var mp: Dictionary = _domanda["anteprime"].get(pz[0], {})
		var cella := int(pz[1])
		var ok: bool = cella == Pista.TRAGUARDO and bool(mp.get("arrivo", false))
		for c in mp.get("celle", []):
			if c.has("n") and int(c["k"]) == cella:
				ok = true
		if ok:
			_risposta = {"uid": uid, "k": int(pz[0]), "cella": cella}
		return
	for o in _domanda["opzioni"]:
		if str(o["k"]) == str(e.get("k")) and o["ok"]:
			_risposta = {"uid": uid, "k": o["k"]}
			return

# ------------------------------------------------------------------ comandi della TV
func _comando(nome: String, valore) -> void:
	match nome:
		"parti":
			if m.giocatori.size() >= 2 and not _in_gioco:
				_salvata = ""
				ui.sala_riprendi.visible = false
				rete.salva("fdc_partita", "")
				_gioca()
		"riprendi":
			if _salvata != "" and not _in_gioco:
				_riprendi()
		"togli_bot":
			if m.fase == "attesa":
				for g in m.giocatori.duplicate():
					if g["bot"]:
						m.togli_giocatore(g["uid"])
				_n_bot = 0
				ui.aggiorna_sala(m)
				ui.aggiorna_giro(m)
		"carta":
			var escl: Array = m.cfg.get("carte_escluse", []).duplicate()
			var k := int(valore)
			if k < 0:
				escl = []
			elif escl.has(k):
				escl.erase(k)
			elif escl.size() < Dati.CARTE.size() - 4:
				escl.append(k)
			m.cfg["carte_escluse"] = escl
			ui.aggiorna_mazzo(m)
		"bot":
			if m.fase == "attesa":
				_aggiungi_bot()
		"opzione":
			var k: String = valore[0]
			var v = valore[1]
			match k:
				"pista":
					m.cfg["rettilinei"] = int(v)
					m.pista = m.nuova_pista()
					ip.costruisci(m.pista)
					ui.anteprima_pista(m.pista)
				"posta":
					m.cfg["posta"] = float(v)
					ui.imposta_opzione("posta", float(v))
				"curve":
					m.cfg["curve"] = str(v)
					m.pista = m.nuova_pista()
					ip.costruisci(m.pista)
					ui.anteprima_pista(m.pista)
				"corsia_extra":
					m.cfg["corsia_extra"] = bool(v)
					m.pista = m.nuova_pista()
					ip.costruisci(m.pista)
					ui.anteprima_pista(m.pista)
				"token":
					m.cfg["token_sempre"] = bool(v)
				"corsa_dado":
					m.cfg["corsa_dado"] = bool(v)
				"sfida":
					# corsa al dado, oppure al suo posto il quiz sul film, oppure niente
					m.cfg["corsa_dado"] = str(v) != "no"
					m.cfg["quiz"] = str(v) == "quiz"
				"velocita":
					imposta_velocita(float(v))
				"cattiva":
					m.cfg["cattiva"] = bool(v)
				"libera":
					m.cfg["libera"] = bool(v)
				"siepi":
					m.cfg["siepi"] = str(v)
					m.pista = m.nuova_pista()
					ip.costruisci(m.pista)
					ui.anteprima_pista(m.pista)
				"sorpasso":
					m.cfg["sorpasso"] = str(v)
				"versione":
					m.cfg["versione"] = str(v)
					ui.imposta_opzione("versione", str(v))
					m.pista = m.nuova_pista()
					ip.costruisci(m.pista)
					ui.anteprima_pista(m.pista)
					if str(v) == "carte" and m.cfg["posta"] == 15.0:
						m.cfg["posta"] = 10.0
					elif str(v) == "token" and m.cfg["posta"] == 10.0:
						m.cfg["posta"] = 15.0
					ui.imposta_opzione("posta", m.cfg["posta"])
					ui.mostra_opzioni_versione(str(v))
			_sporco = true
			ui.aggiorna_classifica(m)
		"sacchetto":
			var t: String = valore[0]
			if t == "":
				m.cfg["sacchetto"] = {}
			else:
				m.cfg["sacchetto"][t] = clampi(m.quanti_token(t) + int(valore[1]), 0, 6)
			ui.aggiorna_sacchetto(m)
		"voce":
			vista.voce_attiva = not vista.voce_attiva
			rete.voce(vista.voce_attiva)
			ui.bt_voce.text = "Voce: " + ("sì" if vista.voce_attiva else "no")
		"menu":
			ui.chiedi_menu()
		"menu_si":
			# la corsa è già salvata all'ultimo turno: si riapre la TV, che mostra il menu con RIPRENDI
			if rete.web:
				JavaScriptBridge.eval("location.reload()")
			else:
				get_tree().reload_current_scene()
		"effetti":
			effetti_attivi = not effetti_attivi
			rete.effetti(effetti_attivi)
			rete.salva("fdc_effetti", "" if effetti_attivi else "no")
			ui.bt_effetti.text = "Effetti: " + ("sì" if effetti_attivi else "no")
		"musica":
			musica_attiva = not musica_attiva
			rete.musica(musica_attiva)
			rete.salva("fdc_musica", "" if musica_attiva else "no")
			ui.bt_musica.text = "Musica: " + ("sì" if musica_attiva else "no")
		"disposizione":
			imposta_disposizione("sotto" if ui.disposizione == "destra" else "destra")
			rete.salva("fdc_disposizione", ui.disposizione)
		"schermo":
			rete.schermo_intero()
		"decidi":
			_forza = true
		"rivedi":
			vista.replay()
		"replay_vista":
			ip.imposta_pov(int(valore))
			ui.evidenzia_replay(int(valore))
		"replay_stop":
			ip.replay_stop = true
		"altra_pista":
			m.pista = m.nuova_pista()
			ip.costruisci(m.pista)
			ui.anteprima_pista(m.pista)
		"altra":
			_scelta_fine = "altra"
		"sala":
			_scelta_fine = "sala"

## Ritratti a destra (pista spostata a sinistra) oppure in fila in basso (cronista più in alto, pista più a destra)
func imposta_disposizione(d: String) -> void:
	ui.imposta_disposizione(d, m)
	# a sinistra resta la colonna del cronista con il suo fumetto
	ip.spostamento_ui = Vector2(-0.01, 0.1) if d == "destra" else Vector2(-0.12, 0.17)
	ip.zoom_extra = 1.25 if d == "destra" else 1.14

## lenta 0.7, normale 1, veloce 1.8: animazioni, attese e voce del cronista
func imposta_velocita(x: float) -> void:
	veloce = x
	m.cfg["velocita"] = x
	ui.velocita = x
	rete.velocita_voce(clampf(0.85 + (x - 1.0) * 0.35, 0.8, 1.3))

func _gioca() -> void:
	_in_gioco = true
	_salvata = ""
	ui.mostra_sala(false)
	while true:
		await m.gioca_corsa()
		rete.salva("fdc_partita", "")
		if not await _dopo_corsa():
			break
	_in_gioco = false

func _riprendi() -> void:
	var s = JSON.parse_string(_salvata)
	_salvata = ""
	ui.sala_riprendi.visible = false
	if not (s is Dictionary):
		return
	_in_gioco = true
	var cod: String = s.get("codice", "")
	if cod != "":
		rete.avvia(cod)
		var t0 := Time.get_ticks_msec()
		while rete.codice != cod and Time.get_ticks_msec() - t0 < 8000:
			await get_tree().process_frame
	m.carica(s["motore"])
	if m.cfg.has("velocita"):
		imposta_velocita(float(m.cfg["velocita"]))
		ui.imposta_opzione("velocita", float(m.cfg["velocita"]))
	ip.costruisci(m.pista)
	ui.anteprima_pista(m.pista)
	ui.mostra_sala(false)
	invia_tutti_i_segreti()
	await vista.dici("Si riprende la corsa da dove eravamo rimasti!", "occhiolino")
	await m.riprendi_corsa()
	rete.salva("fdc_partita", "")
	if await _dopo_corsa():
		while true:
			await m.gioca_corsa()
			if not await _dopo_corsa():
				break
	_in_gioco = false

## true = un'altra corsa, false = torna alla sala d'attesa
func _dopo_corsa() -> bool:
	_scelta_fine = ""
	var t0 := Time.get_ticks_msec()
	while _scelta_fine == "":
		await get_tree().process_frame
		if auto and Time.get_ticks_msec() - t0 > 4000:
			_scelta_fine = "altra"
	ui.nascondi_risultati()
	ui.mostra_banner("")
	if _scelta_fine == "sala":
		m.fase = "attesa"
		ui.mostra_sala(true)
		ui.aggiorna_sala(m)
		_sporco = true
		return false
	return true

# ------------------------------------------------------------------ domande (io del motore)
func chiedi(d: Dictionary) -> Dictionary:
	_domanda = d
	_risposta = {}
	_forza = false
	vista.mostra_domanda(d)
	_sporco = true
	var corsa: bool = d.get("corsa", false)
	for uid in d["per"]:
		var g := m.trova(uid)
		if g.get("bot", false):
			var ritardo := randf_range(1.6, 4.0) if corsa else randf_range(0.7, 1.8)
			if d["tipo"] == "quiz":
				ritardo = randf_range(4.0, 12.0)
			get_tree().create_timer(ritardo / veloce).timeout.connect(_risposta_bot.bind(d["id"], uid))
	var t0 := Time.get_ticks_msec()
	var sollecito := false
	var limite := 25.0 if corsa else 90.0
	if d["tipo"] == "quiz":
		limite = 30.0
	while _risposta.is_empty():
		await get_tree().process_frame
		var passato := (Time.get_ticks_msec() - t0) / 1000.0
		if not sollecito and passato > limite * 0.5 and d["tipo"] != "pila":
			sollecito = true
			vista.dici(Dati.frase("aspetta", {"g": m.nome_g(d["per"][0])}), "aspetta")
		if d["tipo"] == "quiz" and (_forza or passato > limite):
			# al quiz nessuno risponde al posto tuo: tempo scaduto (o "Decidi tu") e non vince nessuno
			_risposta = {"uid": "", "k": -1}
			break
		if _forza or passato > limite or (auto and passato > 8.0):
			var uid: String = d["per"][randi() % d["per"].size()]
			_risposta = {"uid": uid, "k": m.scelta_automatica(d, uid)}
			if _forza or passato > limite:
				vista.dici(Dati.frase("ci_penso_io", {"g": m.nome_g(uid)}), "occhiolino")
	var r := _risposta
	_domanda = {}
	_risposta = {}
	vista.togli_domanda()
	rete.suono("click")
	return r

func _risposta_bot(id: int, uid: String) -> void:
	if _domanda.get("anteprime", {}).size() and m.trova(uid).get("bot", false):
		# anche i finti "guardano" un cavallo prima di sceglierlo
		var k = m.scelta_automatica(_domanda, uid)
		vista.guarda(int(k), _domanda)
		await get_tree().create_timer(0.9 / veloce).timeout
		if _domanda.is_empty() or int(_domanda["id"]) != id or not _risposta.is_empty():
			return
		_risposta = {"uid": uid, "k": k}
		return
	if _domanda.is_empty() or int(_domanda["id"]) != id or not _risposta.is_empty():
		return
	if not _domanda["per"].has(uid):
		return
	_risposta = {"uid": uid, "k": m.scelta_automatica(_domanda, uid)}

# ------------------------------------------------------------------ verso i telefoni
func frase_per_telefoni(t: String) -> void:
	_frase = t
	_sporco = true

func invia_segreto(uid: String) -> void:
	rete.segreto(uid, m.segreto(uid))

func invia_tutti_i_segreti() -> void:
	for g in m.giocatori:
		if not g["bot"]:
			invia_segreto(g["uid"])

func _process(delta: float) -> void:
	ip.aree_libere = ui.aree_libere() if not ui.sala.visible else []
	if auto and not _in_gioco and m.fase == "attesa" and _salvata == "" and m.giocatori.size() >= int(params.get("parti", "3")):
		_gioca()
	_t_invio -= delta
	if _sporco and _t_invio <= 0.0:
		_sporco = false
		_t_invio = 0.12
		var s := m.stato_pubblico()
		s["frase"] = _frase
		s["codice"] = rete.codice
		rete.stato(s)
		if m.fase == "corsa" and _domanda.is_empty():
			_salva_punto()
		if m.fase != "attesa" and ui.sala.visible:
			ui.mostra_sala(false)
		ui.aggiorna_giro(m)
		if m.fase == "corsa" and m.di_turno == "" and _domanda.is_empty() and m.n_turno > 0 and not m.in_corsa_dado:
			ui.togli_dadi()
			if ui.banner.visible and not ui.banner_titolo.text.begins_with("CORSA"):
				ui.mostra_banner("")

var _ultimo_turno_salvato := -1
func _salva_punto() -> void:
	if not rete.web or m.n_turno == _ultimo_turno_salvato or m.di_turno != "":
		return
	_ultimo_turno_salvato = m.n_turno
	var s := {"fase": "corsa", "codice": rete.codice, "motore": m.salva()}
	rete.salva("fdc_partita", JSON.stringify(s))
	# le domande del quiz già uscite valgono anche per le serate successive
	rete.salva("fdc_quiz", JSON.stringify(m.quiz_usati))
