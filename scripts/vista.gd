class_name Vista
extends RefCounted
## Quello che il motore mostra: anima la pista 3D, aggiorna l'interfaccia, fa parlare il cronista.

var main
var ip: Ippodromo
var ui: Interfaccia
var rete: Rete
var m: Motore
var ultima_frase := ""
var voce_attiva := true

func _init(mn) -> void:
	main = mn
	ip = mn.ip
	ui = mn.ui
	rete = mn.rete
	m = mn.m

func _attendi(sec: float) -> void:
	await main.get_tree().create_timer(sec / float(main.veloce)).timeout

func aggiorna() -> void:
	if ip.pista != m.pista:
		ip.costruisci(m.pista)
	ip.sincronizza(m)
	ui.aggiorna_classifica(m)

## Commento che non ferma il gioco: compare il fumetto e parte la voce, ma si va avanti subito
func commenta(t: String, posa := "parla") -> void:
	dici(t, posa)

func dici(t: String, posa := "parla") -> void:
	var varianti: Array = Dati.VARIANTI_POSA.get(posa, [posa]).filter(func(x): return Dati.TUTTE_POSE.has(x))
	if varianti.size():
		posa = varianti[randi() % varianti.size()]
	ultima_frase = t
	main.frase_per_telefoni(t)
	ui.parla(t, posa)
	var id := -1
	if voce_attiva and main.veloce <= 2.0:
		id = rete.parla(t)
	var stima: float = (0.9 + t.length() * 0.055) / main.veloce
	var t0 := Time.get_ticks_msec()
	while true:
		await main.get_tree().process_frame
		var passato := (Time.get_ticks_msec() - t0) / 1000.0
		if id >= 0:
			if rete.parlato(id) and passato > 0.4:
				break
			if passato > stima + 6.0:
				break
		elif passato > stima:
			break

## Tutte le mosse della corsa, per il replay finale
var registro: Array = []

func partenza() -> void:
	registro = []
	ui.nascondi_pile()
	ip.vista_generale()
	aggiorna()
	rete.suono("tromba")
	for n in ["3", "2", "1"]:
		ui.parla(n + "...", "conta" + n)
		await ui.mostra_banner(n)
		rete.suono("tick")
		await _attendi(0.7)
	rete.suono("nitrito")
	rete.suono("folla")
	await ui.mostra_banner("VIA!")
	rete.suono("sparo")
	await _attendi(0.6)
	ui.mostra_banner("")

func pila_scelta(uid: String, p: int) -> void:
	if m.libera():
		ui.mostra_puntate(m)
	else:
		ui.pila_presa(p, m.nome_g(uid))
	rete.suono("moneta")
	main.invia_segreto(uid)
	await _attendi(0.3)

func estrazione(uid: String) -> void:
	ip.vista_generale()
	ui.togli_dadi()
	ui.mostra_banner("")
	await ui.roulette_ritratti(m, uid, func(): rete.suono("tick"))
	rete.suono("ding")

func estrazione_multipla(uids: Array) -> void:
	var nomi := []
	for u in uids:
		nomi.append(m.nome_g(u))
	ui.accendi_molti(uids)
	await ui.mostra_banner("CORSA AL DADO!", " - ".join(nomi))
	rete.suono("ding")
	await _attendi(0.6)

func dado(facce: Array) -> void:
	ui.togli_dadi()
	var zona := ui.zona_dadi(ip.rettangolo_pista())
	var nodi: Array = await ip.lancia_dadi(facce, func(): rete.suono("dado"), main.veloce, zona)
	await _attendi(0.3)
	var verso := ui.centro_ritratto(m.di_turno) if facce.size() == 1 and m.di_turno != "" else Vector2(-1, -1)
	await ui.mostra_dadi(facce, func(): pass, verso, zona)
	ip.togli_dadi_3d(nodi)
	if facce.size() == 1 and facce[0].get("v", false):
		rete.suono("verde")
	await _attendi(0.4)

func dado_corsa_turno(uid: String) -> void:
	ip.vista_generale()
	ui.evidenzia_preso(m.nome_g(uid))
	await _attendi(0.3)

func dado_preso(i: int, uid: String) -> void:
	await ui.dado_preso(i, m.nome_g(uid))
	rete.suono("preso")
	await _attendi(0.2)

func _primo() -> int:
	var best := -1
	var bp := -INF
	for c in m.cavalli:
		var cel: int = c["cella_zoppo"] if c["zoppo"] else c["cella"]
		var pr: float = m.pista.progresso(cel)
		if pr > bp:
			bp = pr
			best = c["id"]
	return best

func muovi(cid: int, perc: Array, da: int) -> void:
	var primo_prima := _primo()
	registro.append({"t": "m", "cid": cid, "perc": perc.duplicate(), "da": da, "g": m.turno_cavalli})
	rete.suono("galoppo_via")
	await ip.anima_mossa(cid, perc, da, main.veloce)
	rete.suono("galoppo_stop")
	# la folla esulta quando un cavallo passa in testa o fa tre o più caselle; ogni tanto un nitrito
	var caselle := perc.size() - 1 if perc.size() and perc[0] == da else perc.size()
	if (_primo() == cid and primo_prima != cid) or caselle >= 3:
		rete.suono("folla")
		if randf() < 0.35:
			rete.suono("nitrito")
	elif randf() < 0.18:
		rete.suono("nitrito")
	ui.aggiorna_classifica(m)

func token_rivela(tipo: String, cella: int, esistente: bool) -> void:
	rete.suono("token")
	await ip.anima_token_rivela(tipo, cella, esistente)

func segreto_cambiato(uid: String) -> void:
	main.invia_segreto(uid)

func carta_mostra(k: int, sotto: bool) -> void:
	rete.suono("gira")
	await ui.mostra_carta(k, sotto)

func token_via(celle: Array) -> void:
	await ip.anima_token_via(celle)

func token_sposta(da: int, a: int, tipo: String) -> void:
	await ip.anima_token_sposta(da, a, tipo)

func zoppo(cid: int, fuori: bool) -> void:
	registro.append({"t": "z", "cid": cid, "fuori": fuori, "cella": m.cavalli[cid]["cella_zoppo"], "torna": m.cavalli[cid]["cella"], "g": m.turno_cavalli})
	if fuori:
		rete.suono("azzoppato")
	await ip.anima_zoppo(cid, m.cavalli[cid]["cella_zoppo"], fuori)
	aggiorna()

func arrivo(cid: int) -> void:
	ui.togli_dadi()
	ui.mostra_banner("HA VINTO " + Dati.nome(cid).to_upper() + "!")
	rete.suono("vittoria")
	rete.suono("folla_arrivo")
	rete.suono("nitrito")
	ui.coriandoli()
	ip._segui = ip.cavalli[cid]
	await _attendi(2.5)
	ip.vista_generale()

## Replay di tutta la corsa, continuo; dalla barra in basso si sceglie la vista (dall'alto o da un cavallo)
func replay() -> void:
	if registro.is_empty() or ip.in_replay:
		return
	var ris_visibili: bool = ui.finale.visible
	ui.finale.visible = false
	ui.mostra_banner("")
	ui.mostra_replay(true)
	commenta("Rivediamo la corsa!", "indica")
	await ip.replay(registro, main.veloce)
	ui.mostra_replay(false)
	ip.sincronizza(m)
	ip.vista_generale()
	ui.finale.visible = ris_visibili

func svela(ris: Array) -> void:
	ui.mostra_banner("")
	for i in ris.size() + 1:
		ui.mostra_risultati(m, ris, i)
		if i > 0:
			rete.suono("gira" if ris[i - 1]["quote"] == 0 else "moneta")
		await _attendi(0.9)
	main.invia_tutti_i_segreti()

# ------------------------------------------------------------------ quiz
func quiz_mostra(q: Dictionary) -> void:
	ui.mostra_quiz(q)
	rete.suono("ding")
	# il cronista legge la domanda mentre si risponde dal telefono
	commenta(str(q["d"]), "pensa")

func quiz_sbagliato(uid: String, k: int) -> void:
	ui.quiz_sbagliato(k, m.quiz_attuale.get("sbagliati", []))
	rete.suono("ahi")
	commenta(m.nome_g(uid) + " sbaglia!", "ride")

func quiz_soluzione(q: Dictionary, vince: String) -> void:
	ui.quiz_soluzione(int(q["giusta"]), m.nome_g(vince) if vince != "" else "")
	var giusta: String = str(q["r"][int(q["giusta"])])
	if vince != "":
		rete.suono("vittoria")
		await dici("Risposta giusta: %s! Brav%s %s!" % [giusta, "a" if m.nome_g(vince).begins_with("Nonna") or m.nome_g(vince).begins_with("Zia") else "o", m.nome_g(vince)], "festeggia")
	else:
		await dici("Nessuno ci ha preso! La risposta era: %s." % giusta, "triste")
	await _attendi(1.2)
	ui.togli_quiz()

# ------------------------------------------------------------------ domande ai telefoni
func mostra_domanda(d: Dictionary) -> void:
	var chi := []
	for u in d["per"]:
		chi.append(m.nome_g(u))
	ui.bt_decidi.visible = true
	match d["tipo"]:
		"pila":
			ui.mostra_pile(m)
			return
		"puntate":
			ui.mostra_puntate(m)
			ui.sotto_banner("Distribuite le 10 quote dal telefono")
			return
		"prendi":
			ui.sotto_banner("Presto! Prendi un dado dal telefono")
			return
		"quiz":
			ui.sotto_banner("Rispondete dal telefono: vince il più veloce!")
			return
		"tira":
			ui.sotto_banner(chi[0] + ", tira il dado dal telefono!")
			return
	ui.sotto_banner(d["titolo"] + "  (decide " + ", ".join(chi) + ")")
	var celle := []
	for o in d["opzioni"]:
		if o.has("cella"):
			celle.append(o)
	if celle.size():
		ip.mostra_marcatori(celle)
	if d["tipo"] == "cavallo":
		var ok := []
		for o in d["opzioni"]:
			if o["ok"]:
				ok.append(int(o["k"]))
		ip.evidenzia_cavalli(ok)

func guarda(cid: int, d: Dictionary) -> void:
	if cid < 0 or cid > 7:
		return
	# mentre si sceglie la TV resta sulla vista generale: si illumina solo il cavallo guardato
	ip.evidenzia_cavalli([cid])
	var mp: Dictionary = d.get("anteprime", {}).get(str(cid), {})
	var celle := []
	var dove := []
	var n := 1
	for c in mp.get("celle", []):
		if c.has("n"):
			celle.append({"t": str(n), "cella": int(c["k"])})
			dove.append(int(c["k"]))
			n += 1
	if mp.get("arrivo", false):
		dove.append(Pista.TRAGUARDO)
	ip.mostra_marcatori(celle)
	# la TV si avvicina al cavallo guardato e alle caselle dove può andare; scegliendo un altro cavallo lo zoom si sposta
	ip.zoom_su(cid, dove)

func togli_domanda() -> void:
	ui.bt_decidi.visible = false
	ip.zoom_su(-1, [])
	ip.togli_marcatori()
	ip.evidenzia_cavalli([])
