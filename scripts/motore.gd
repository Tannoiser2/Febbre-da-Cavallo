class_name Motore
extends RefCounted
## Regole di Febbre da Cavallo. Il motore non disegna e non parla con la rete:
## - "v" (la vista) anima e commenta: ogni metodo può essere atteso con await;
## - "io" fa le domande ai giocatori: io.chiedi(domanda) restituisce {"uid", "k"}.
## Così lo stesso motore gira sulla TV e nei test automatici senza grafica.

signal cambiato   # lo stato pubblico è cambiato (da mandare ai telefoni)

const MAX_GIOCATORI := 10

var pista: Pista
var v = null
var io = null

# impostazioni della casa
var cfg := {
	"rettilinei": 4,        # 2 = corta, 4 = media, 6 = lunga
	"posta": 10.0,          # euro a testa per corsa (15 con i token)
	"token_sempre": false,  # (non più nel menu) true: i token sulla pista scattano anche senza pallino verde
	"corsa_dado": true,     # a volte più dadi e corsa a prenderli
	"quiz": false,
	"siepi": "poche",
	"corsia_extra": false,
	"curve": "sorpresa",     # tipo delle curve: sorpresa, C180, C90, miste, C45  # una corsia interna in più (nelle curve una casella sola)       # strettoie sui rettilinei: nessuna, poche, normali, molte
	"sorpasso": "primo",    # "Cavallo davanti": supera solo il primo cavallo davanti, oppure tutta la fila sulla sua corsia          # al posto della corsa al dado una domanda sul film: chi risponde giusto per primo sceglie un effetto
	"cattiva": false,       # effetto multiplo: se un token porta il cavallo su un altro token, scatta anche quello
	"sacchetto": {},        # quanti token di ogni tipo (vuoto = quelli del gioco)
	"versione": "carte",    # "carte" (predefinita) oppure "token"
	"libera": false,        # puntata libera: ognuno distribuisce 10 quote sui cavalli invece di prendere una pila
}

# stato
var fase := "attesa"        # attesa, pile, corsa, svela, fine
var giocatori := []         # {uid, nome, bot, pila, turni, saldo, vinto}
var cavalli := []           # {id, cella, attivo, zoppo, cella_zoppo}
var token := {}             # cella -> tipo
var sacchetto := []
var pile := []              # una pila per giocatore: tutti i 40 talloncini {c: cavallo, q: quota}
var vincitore := -1
var n_corsa := 0
var n_turno := 0
var salta_prossimo := false
var in_corsa_dado := false
var quiz_attuale := {}       # la domanda in corso (per la TV e i telefoni)
var quiz_usati := []
var _quiz_giusta := -1         # id delle domande già uscite: non si ripetono finché non sono uscite tutte
var dadi_corsa := []        # corsa al dado: i dadi in palio e chi li ha presi (per i telefoni)
var corsa_per_tutti := false   # il "?" chiede la corsa al dado per tutti i giocatori, alla fine del turno
var cella_interrogativo := -1
var _quasi := {}             # cavalli già annunciati vicino al traguardo  # dove sta il "?" che ha chiesto la corsa (torna nel sacchetto dopo la corsa)
var giro := []              # chi ha già giocato in questo giro (si ricomincia quando hanno giocato tutti)
var ultimo_uid := ""
var di_turno := ""          # uid di chi sta giocando ora
var dado_attuale := []      # facce in mostra
var domanda := {}           # domanda in corso (per i telefoni)
var risultati := []         # alla fine: {uid, nome, quote, premio, talloncini}
var _pid := 0
var registro := []          # ultime cose successe (per i test)
var mazzo := []             # versione carte: indici di Dati.CARTE ancora da pescare
var extra_montepremi := 0.0 # quote pagate in più con "paga un'altra quota"
var cella_scelta := -99      # dal telefono: cavallo e casella scelti insieme toccando la pista
var in_mano := 0            # token pescato non ancora rimesso a posto (per i controlli dei test)

func _init() -> void:
	pista = nuova_pista()
	for i in 8:
		cavalli.append({"id": i, "cella": Pista.PARTENZA, "attivo": true, "zoppo": false, "cella_zoppo": -1})

# ------------------------------------------------------------------ giocatori
func trova(uid: String) -> Dictionary:
	for g in giocatori:
		if g["uid"] == uid:
			return g
	return {}

func nome_g(uid: String) -> String:
	var g := trova(uid)
	return g.get("nome", "?")

## Un ritratto libero: quello chiesto se nessun altro l'ha preso, altrimenti il primo libero
func ritratto_libero(chiesto: String, uid := "") -> String:
	var presi := {}
	for g in giocatori:
		if g["uid"] != uid:
			presi[g.get("ritratto", "")] = true
	if chiesto != "" and Dati.nome_ritratto(chiesto) != "" and not presi.has(chiesto):
		return chiesto
	for r in Dati.RITRATTI:
		if not presi.has(r["id"]):
			return r["id"]
	return ""

func _nome_completo(base: String, ritratto: String) -> String:
	var r := Dati.nome_ritratto(ritratto)
	return base if r == "" or r == base else "%s (%s)" % [base, r]

func aggiungi_giocatore(uid: String, nome: String, bot := false, ritratto := "") -> bool:
	var g := trova(uid)
	if not g.is_empty():
		if fase == "attesa":
			g["ritratto"] = ritratto_libero(ritratto if ritratto != "" else g.get("ritratto", ""), uid)
		g["base"] = nome
		g["nome"] = _nome_completo(nome, g.get("ritratto", ""))
		cambiato.emit()
		return false
	if giocatori.size() >= MAX_GIOCATORI or fase != "attesa":
		return false
	var rt := ritratto_libero(ritratto, uid)
	giocatori.append({"uid": uid, "nome": _nome_completo(nome, rt), "base": nome, "ritratto": rt, "bot": bot,
		"pila": -1, "turni": 0, "saldo": 0.0, "vinto": 0.0})
	cambiato.emit()
	return true

func togli_giocatore(uid: String) -> void:
	if fase != "attesa":
		return
	for i in giocatori.size():
		if giocatori[i]["uid"] == uid:
			giocatori.remove_at(i)
			cambiato.emit()
			return

# ------------------------------------------------------------------ preparazione
## Con i token l'ovale classico; con le carte una pista composta con i pezzi (rettilinei, strettoie e curve
## da 45, 90 e 180 gradi), diversa a ogni corsa
func nuova_pista() -> Pista:
	Pista.imposta_corsie(4 if cfg.get("corsia_extra", false) else 3)
	if carte():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var dritti: int = {2: 2, 4: 3, 6: 4}.get(int(cfg["rettilinei"]), 3)
		return Pista.a_sorpresa(dritti, rng, str(cfg.get("siepi", "poche")), str(cfg.get("curve", "sorpresa")))
	return Pista.new(int(cfg["rettilinei"]), 4)

func prepara_corsa() -> void:
	pista = nuova_pista()
	cavalli = []
	for i in 8:
		cavalli.append({"id": i, "cella": Pista.PARTENZA, "attivo": true, "zoppo": false, "cella_zoppo": -1})
	token = {}
	sacchetto = sacchetto_iniziale()
	sacchetto.shuffle()
	mazzo = range(Dati.CARTE.size()).filter(func(x): return not cfg.get("carte_escluse", []).has(x))
	mazzo.shuffle()
	extra_montepremi = 0.0
	vincitore = -1
	n_turno = 0
	salta_prossimo = false
	ultimo_uid = ""
	giro = []
	_quasi = {}
	corsa_per_tutti = false
	di_turno = ""
	dado_attuale = []
	risultati = []
	for g in giocatori:
		g["pila"] = -1
		g["turni"] = 0
	pile = distribuisci_talloncini(max(2, giocatori.size()))

## Tutti i 40 talloncini (8 cavalli x quote da 1 a 5) divisi in tante pile quanti sono i giocatori,
## con lo stesso valore totale in ogni pila (più o meno uno). Così su ogni cavallo ci sono sempre 15 quote
## in mano ai giocatori e chi vince si divide tutto il montepremi, qualunque sia il cavallo vincente.
func distribuisci_talloncini(n: int) -> Array:
	var tal := []
	for c in 8:
		for q in valori_talloncini():
			tal.append({"c": c, "q": q})
	tal.shuffle()
	tal.sort_custom(func(a, b): return a["q"] > b["q"])
	var ps := []
	var somme := []
	for p in n:
		ps.append([])
		somme.append(0)
	for t in tal:
		var migliore := -1
		var punti := 1.0e9
		for p in n:
			var ha := false
			for x in ps[p]:
				if x["c"] == t["c"]:
					ha = true
			var v: float = somme[p] * 100.0 + (50.0 if ha else 0.0) + ps[p].size() + randf() * 0.5
			if v < punti:
				punti = v
				migliore = p
		ps[migliore].append(t)
		somme[migliore] += t["q"]
	for p in ps:
		p.sort_custom(func(a, b): return a["q"] > b["q"])
	ps.shuffle()
	return ps

func quanti_token(t: String) -> int:
	return int(cfg["sacchetto"].get(t, Dati.TOKEN[t]["n"]))

func sacchetto_iniziale() -> Array:
	var l := []
	for t in Dati.TOKEN:
		for i in quanti_token(t):
			l.append(t)
	return l

## Una corsa intera: pile, partenza, turni fino al traguardo, svelamento.
func gioca_corsa() -> void:
	n_corsa += 1
	prepara_corsa()
	fase = "pile"
	if carte():
		_log("versione carte")
	cambiato.emit()
	await v.aggiorna()
	if libera():
		await v.dici("Puntate libere! Ognuno distribuisce le sue 10 quote sui cavalli che preferisce.", "busta")
		await _scegli_puntate()
	else:
		await v.dici(Dati.frase("pile"), "busta")
		await _scegli_pile()
	for g in giocatori:
		g["saldo"] -= cfg["posta"]
	fase = "corsa"
	cambiato.emit()
	await v.partenza()
	await v.dici(Dati.frase("partenza"), "conta3")
	while vincitore < 0:
		await gioca_turno()
		if n_turno > 600:
			break   # sicurezza: non dovrebbe mai succedere
	await _fine_corsa()

func _scegli_pile() -> void:
	var liberi := []
	for g in giocatori:
		liberi.append(g["uid"])
	var prese := {}
	while liberi.size():
		var op := []
		for p in pile.size():
			op.append({"k": p, "t": "Pila " + Dati.LETTERE_PILE[p], "ok": not prese.has(p)})
		var r: Dictionary = await _chiedi(liberi, "pila", "Scegli la tua pila di talloncini", op,
			{"sotto": "Costa %s. Dentro ci sono %d talloncini: guardali di nascosto!" % [euro(cfg["posta"]), pile[0].size()], "scopo": "pila"})
		var g := trova(r["uid"])
		g["pila"] = int(r["k"])
		prese[int(r["k"])] = true
		liberi.erase(r["uid"])
		cambiato.emit()
		await v.pila_scelta(r["uid"], int(r["k"]))

## Puntata libera: ogni giocatore distribuisce 10 quote sugli 8 cavalli (anche tutte su uno).
## La risposta del telefono è "q0,q1,...,q7".
func _scegli_puntate() -> void:
	pile = []
	var liberi := []
	for g in giocatori:
		liberi.append(g["uid"])
		g["pila"] = -1
	var op := []
	for c in 8:
		op.append({"k": c, "t": Dati.nome(c), "c": Dati.CAVALLI[c]["colore"], "ok": true})
	while liberi.size():
		var r: Dictionary = await _chiedi(liberi, "puntate", "Distribuisci le tue 10 quote", op,
			{"sotto": "Costa %s. Puoi mettere anche tutte le quote su un cavallo solo." % euro(cfg["posta"]), "scopo": "puntate", "quote": QUOTE_LIBERE})
		var g := trova(r["uid"])
		var q: Array = puntate_da_testo(str(r["k"]))
		var pl := []
		for c in 8:
			if q[c] > 0:
				pl.append({"c": c, "q": q[c]})
		pile.append(pl)
		g["pila"] = pile.size() - 1
		liberi.erase(r["uid"])
		cambiato.emit()
		await v.pila_scelta(r["uid"], giocatori.find(g))

const QUOTE_LIBERE := 10

func libera() -> bool:
	return bool(cfg.get("libera", false))

## "q0,...,q7" oppure 8 caratteri (0-9, A = 10: le regole di Firebase vogliono risposte di al massimo 12 caratteri)
## -> 8 numeri (vuoto se non sono 8 numeri da 0 a 10 che fanno 10)
static func puntate_da_testo(t: String) -> Array:
	var pz := t.split(",")
	if pz.size() == 1 and t.length() == 8:
		pz = []
		for ch in t:
			pz.append("10" if ch == "A" else ch)
	if pz.size() != 8:
		return []
	var q := []
	var tot := 0
	for x in pz:
		if not x.is_valid_int():
			return []
		var n := int(x)
		if n < 0 or n > QUOTE_LIBERE:
			return []
		q.append(n)
		tot += n
	return q if tot == QUOTE_LIBERE else []

func quote_su(cid: int) -> int:
	var t := 0
	for g in giocatori:
		if g["pila"] >= 0 and g["pila"] < pile.size():
			for x in pile[g["pila"]]:
				if x["c"] == cid:
					t += x["q"]
	return t

# ------------------------------------------------------------------ turno
func occupate(tranne := -99) -> Dictionary:
	var o := {}
	for c in cavalli:
		if c["cella"] >= 0 and c["id"] != tranne and not c["zoppo"]:
			o[c["cella"]] = c["id"]
	return o

func in_pista(c: Dictionary) -> bool:
	return not c["zoppo"]

func gioca_turno() -> void:
	n_turno += 1
	if _corsa_al_dado_ora():
		if cfg.get("quiz", false):
			await quiz()
		else:
			await corsa_al_dado()
	else:
		var uid := estrai_giocatore()
		giro.append(uid)
		di_turno = uid
		trova(uid)["turni"] += 1
		ultimo_uid = uid
		cambiato.emit()
		await v.estrazione(uid)
		if salta_prossimo:
			salta_prossimo = false
			await v.dici(Dati.frase("salta", {"g": nome_g(uid)}), "triste")
			_log("salta " + uid)
			return
		v.commenta(Dati.frase("turno", {"g": nome_g(uid)}), "indica")
		await _chiedi([uid], "tira", "Tira il dado!", [{"k": "tira", "t": "TIRA IL DADO", "ok": true}], {"scopo": "tira"})
		var faccia: Dictionary = Dati.DADO[randi() % Dati.DADO.size()]
		dado_attuale = [faccia]
		cambiato.emit()
		await v.dado([faccia])
		if faccia["v"]:
			v.commenta(Dati.frase("verde"), "sorpreso")
		await esegui_mossa(uid, faccia)
	while corsa_per_tutti and vincitore < 0:
		corsa_per_tutti = false
		if cfg.get("quiz", false):
			await quiz()
		else:
			await corsa_al_dado(true)
		# risolta la corsa al dado, il "?" torna subito nel sacchetto
		if cella_interrogativo >= 0 and token.get(cella_interrogativo, "") == "sorpresa":
			token.erase(cella_interrogativo)
			sacchetto.append("sorpresa")
			sacchetto.shuffle()
			await v.token_via([cella_interrogativo])
			await v.dici("Il punto interrogativo torna nel sacchetto.", "parla")
		cella_interrogativo = -1
		cambiato.emit()
	di_turno = ""
	dado_attuale = []
	cambiato.emit()

## Il giocatore di turno lo estrae la sorte, ma una sola volta per giro: chi ha giocato aspetta
## che abbiano giocato tutti. Nella corsa al dado (tutti = true) possono uscire anche loro.
func estrai_giocatore(escludi := [], tutti := false) -> String:
	var cand := []
	for g in giocatori:
		if not escludi.has(g["uid"]) and (tutti or not giro.has(g["uid"])):
			cand.append(g["uid"])
	if cand.is_empty() and not tutti:
		giro = []
		for g in giocatori:
			if not escludi.has(g["uid"]) and (g["uid"] != ultimo_uid or giocatori.size() == 1):
				cand.append(g["uid"])
	if cand.is_empty():
		for g in giocatori:
			if not escludi.has(g["uid"]):
				cand.append(g["uid"])
	if cand.is_empty():
		return giocatori[0]["uid"]
	return cand[randi() % cand.size()]

func _corsa_al_dado_ora() -> bool:
	return cfg["corsa_dado"] and giocatori.size() >= 3 and n_turno >= 3 and not salta_prossimo and randf() < 0.22

func corsa_al_dado(tutti := false) -> void:
	var k := (2 if giocatori.size() <= 5 else 3) if not tutti else giocatori.size()
	var facce := []
	for i in k:
		facce.append(Dati.DADO[randi() % Dati.DADO.size()])
	# partecipano tutti i giocatori, anche chi ha già giocato nel giro: vince chi è più svelto
	var scelti := []
	for g in giocatori:
		scelti.append(g["uid"])
	dado_attuale = facce
	in_corsa_dado = true
	dadi_corsa = []
	for f in facce:
		dadi_corsa.append({"t": Dati.testo_faccia(f), "n": f["n"], "v": f["v"], "e": f.get("e", false), "chi": ""})
	cambiato.emit()
	await v.dici("Corsa al dado per tutti! Veloci col dito!" if tutti else Dati.frase("corsa_dado"), "suspense")
	await v.dado(facce)
	await v.estrazione_multipla(scelti)
	var liberi := scelti.duplicate()
	var presi := {}
	var ordine := []
	while presi.size() < facce.size() and liberi.size() > 0 and not (liberi.size() == 1 and presi.size() == facce.size() - 1 and facce.size() >= giocatori.size()):
		var op := []
		for i in facce.size():
			op.append({"k": i, "t": Dati.testo_faccia(facce[i]), "n": facce[i]["n"], "v": facce[i]["v"], "e": facce[i].get("e", false), "ok": not presi.has(i)})
		var r: Dictionary = await _chiedi(liberi, "prendi", "Prendi un dado, presto!", op,
			{"sotto": "Il più veloce sceglie per primo", "scopo": "prendi", "corsa": true})
		presi[int(r["k"])] = r["uid"]
		dadi_corsa[int(r["k"])]["chi"] = nome_g(r["uid"])
		liberi.erase(r["uid"])
		cambiato.emit()
		ordine.append([r["uid"], facce[int(r["k"])]])
		if ordine.size() == 1:
			await v.dici(Dati.frase("preso", {"g": nome_g(r["uid"])}), "ride")
		await v.dado_preso(int(r["k"]), r["uid"])
	for i in facce.size():
		if not presi.has(i) and liberi.size():
			ordine.append([liberi[0], facce[i]])
			dadi_corsa[i]["chi"] = nome_g(liberi[0])
			await v.dado_preso(i, liberi[0])
			break
	cambiato.emit()
	# si gioca dal più lento al più veloce: chi ha preso per primo gioca per ultimo
	ordine.reverse()
	await v.dici("Ora tutti giocano il loro dado: dal più lento al più veloce!", "parla")
	for p in ordine:
		if vincitore >= 0:
			break
		var uid: String = p[0]
		di_turno = uid
		trova(uid)["turni"] += 1
		dado_attuale = [p[1]]
		cambiato.emit()
		await v.dado_corsa_turno(uid)
		await v.dici("Tocca a %s con il suo %s!" % [nome_g(uid), Dati.testo_faccia(p[1])], "indica")
		await esegui_mossa(uid, p[1])
	in_corsa_dado = false
	dadi_corsa = []

# ------------------------------------------------------------------ quiz sul film
static var _domande: Array = []

static func domande_quiz() -> Array:
	if _domande.is_empty():
		var f := FileAccess.open("res://data/quiz.json", FileAccess.READ)
		if f:
			var j = JSON.parse_string(f.get_as_text())
			if j is Array:
				_domande = j
	return _domande

## Una domanda non ancora uscita (finite tutte si ricomincia). Le risposte vengono mescolate.
func pesca_domanda() -> Dictionary:
	var tutte := domande_quiz()
	if tutte.is_empty():
		return {}
	var nuove := tutte.filter(func(q): return not quiz_usati.has(int(q["id"])))
	if nuove.is_empty():
		quiz_usati = []
		nuove = tutte
	var q: Dictionary = nuove[randi() % nuove.size()]
	quiz_usati.append(int(q["id"]))
	var ordine := [0, 1, 2, 3]
	ordine.shuffle()
	var r := []
	for i in ordine:
		r.append(q["r"][i])
	return {"id": int(q["id"]), "d": q["d"], "r": r, "giusta": ordine.find(0), "l": int(q["l"]), "c": q["c"]}

const LIVELLI_QUIZ := ["", "facile", "media", "difficile"]

## Al posto della corsa al dado: una domanda per tutti. Chi risponde giusto per primo sceglie un effetto;
## chi sbaglia non può più rispondere a quella domanda.
func quiz() -> void:
	var q := pesca_domanda()
	if q.is_empty():
		await corsa_al_dado()
		return
	quiz_attuale = {"d": q["d"], "r": q["r"], "l": q["l"], "sbagliati": [], "sbagliati_uid": [], "giusta": -1, "vince": ""}
	_quiz_giusta = q["giusta"]   # resta qui: lo stato che va ai telefoni non deve contenere la risposta
	in_corsa_dado = false
	cambiato.emit()
	await v.dici("Domanda %s! Chi risponde giusto per primo può muovere un cavallo di %d." % [LIVELLI_QUIZ[q["l"]], q["l"]], "suspense")
	await v.quiz_mostra(quiz_attuale)
	var liberi := []
	for g in giocatori:
		liberi.append(g["uid"])
	var op := []
	for i in 4:
		op.append({"k": i, "t": q["r"][i], "ok": true})
	var vince := ""
	while liberi.size() and vincitore < 0:
		var r: Dictionary = await _chiedi(liberi, "quiz", q["d"], op,
			{"sotto": "Rispondi prima degli altri!", "scopo": "quiz", "corsa": true, "quiz": true, "liv": q["l"]})
		if str(r.get("uid", "")) == "":
			break      # tempo scaduto
		if int(r["k"]) == q["giusta"]:
			vince = r["uid"]
			break
		liberi.erase(r["uid"])
		quiz_attuale["sbagliati"].append(nome_g(r["uid"]))
		quiz_attuale["sbagliati_uid"].append(r["uid"])
		cambiato.emit()
		await v.quiz_sbagliato(r["uid"], int(r["k"]))
	quiz_attuale["giusta"] = q["giusta"]
	quiz_attuale["vince"] = nome_g(vince) if vince != "" else ""
	cambiato.emit()
	await v.quiz_soluzione(quiz_attuale, vince)
	if vince != "":
		di_turno = vince
		cambiato.emit()
		await _premio_quiz(vince, q["l"])
	quiz_attuale = {}
	di_turno = ""
	cambiato.emit()

## Chi ha indovinato sceglie: muovere un cavallo attivo di N (N = difficoltà), far superare a un cavallo attivo
## quello davanti, risvegliare un cavallo disattivo o mandarne a riposare uno attivo. Il cavallo mosso
## o fatto superare poi si disattiva, come in una mossa normale.
func _premio_quiz(uid: String, liv: int) -> void:
	var attivi := []
	var dormono := []
	for c in cavalli:
		if c["zoppo"]:
			continue
		if c["attivo"]:
			attivi.append(c["id"])
		else:
			dormono.append(c["id"])
	var mobili := []
	for k in attivi:
		if mosse(k, liv, false).size():
			mobili.append(k)
	var op := [
		{"k": "muovi", "t": "Muovi un cavallo di %d" % liv, "ok": mobili.size() > 0},
		{"k": "supera", "t": "Fai superare un cavallo", "ok": attivi.size() > 0},
		{"k": "attiva", "t": "Risveglia un cavallo", "ok": dormono.size() > 0},
		{"k": "disattiva", "t": "Manda a riposare un cavallo", "ok": attivi.size() > 0},
	]
	if not op.any(func(o): return o["ok"]):
		await v.dici("Bravo %s, ma non c'è niente da fare con i cavalli!" % nome_g(uid), "pensa")
		return
	var r: Dictionary = await _chiedi([uid], "scelta", "Hai indovinato! Che cosa fai?", op, {"scopo": "premio_quiz"})
	match str(r["k"]):
		"muovi":
			await esegui_mossa(uid, {"n": liv, "v": false})
		"supera":
			var k: int = attivi[0]
			if attivi.size() > 1:
				k = await chiedi_cavallo(uid, "Quale cavallo fai superare?", attivi, "supera")
			await _supera(uid, k)
			cavalli[k]["attivo"] = false
			await v.aggiorna()
			await _controlla_ripristino()
		"attiva":
			var k2: int = dormono[0]
			if dormono.size() > 1:
				k2 = await chiedi_cavallo(uid, "Quale cavallo risvegli?", dormono, "attiva")
			cavalli[k2]["attivo"] = true
			await v.aggiorna()
			await v.dici(Dati.nome(k2) + " si risveglia!", "festeggia")
		"disattiva":
			var k3: int = await chiedi_cavallo(uid, "Quale cavallo mandi a riposare?", attivi, "disattiva")
			cavalli[k3]["attivo"] = false
			await v.aggiorna()
			await v.dici(Dati.nome(k3) + " si fa una pennichella.", "ride")
			await _controlla_ripristino()

## Le mosse possibili per un cavallo con n passi: {"avanti": dest, "indietro": dest}.
## Indietro solo se la faccia del dado è "+N -N".
func mosse(cid: int, n: int, indietro := true) -> Dictionary:
	var c: Dictionary = cavalli[cid]
	var occ := occupate(cid)
	var res := {}
	var a := pista.destinazioni(c["cella"], n, true, occ)
	if a["celle"].size() or a["traguardo"]:
		res["avanti"] = a
	if indietro:
		var d := pista.destinazioni(c["cella"], n, false, occ)
		if d["celle"].size():
			res["indietro"] = d
	return res

func esegui_mossa(uid: String, faccia: Dictionary) -> void:
	var n: int = faccia["n"]
	var e: bool = faccia.get("e", false)
	var validi := []
	for c in cavalli:
		if c["attivo"] and not c["zoppo"] and mosse(c["id"], n, e).size():
			validi.append(c["id"])
	if validi.is_empty():
		await v.dici(Dati.frase("nessuna"), "pensa")
		_log("nessuna mossa")
		await _controlla_ripristino()
		return
	var tit := ("Quale cavallo muovi di %d (avanti o indietro)?" % n) if e else ("Quale cavallo fai avanzare di %d?" % n)
	# anteprima per il telefono: per ogni cavallo il pezzo di pista dove può andare, con token e carte
	var ant := {}
	for k in validi:
		var mm := mosse(k, n, e)
		var dest := []
		for vv in mm.values():
			for x in vv["celle"]:
				if not dest.has(x):
					dest.append(x)
		ant[str(k)] = mappa_caselle(dest, cavalli[k]["cella"], k, mm.has("avanti") and mm["avanti"]["traguardo"])
	_pianifica_bot(uid, n, e, validi)
	var cid: int = await chiedi_cavallo(uid, tit, validi, "muovi", {"anteprime": ant})
	var m := mosse(cid, n, e)
	var verso := "avanti"
	var pre := cella_scelta
	cella_scelta = -99
	if pre != -99:
		# dal telefono è arrivata anche la casella: niente altre domande
		var vp := ""
		if pre == Pista.TRAGUARDO and m.has("avanti") and m["avanti"]["traguardo"]:
			vp = "avanti"
		elif m.has("avanti") and m["avanti"]["celle"].has(pre):
			vp = "avanti"
		elif m.has("indietro") and m["indietro"]["celle"].has(pre):
			vp = "indietro"
		if vp != "":
			var dd: Dictionary = m[vp]
			var da0: int = cavalli[cid]["cella"]
			await muovi(cid, da0, pre, dd, vp == "avanti")
			cavalli[cid]["attivo"] = false
			cambiato.emit()
			await v.aggiorna()
			if vincitore >= 0:
				return
			if vp == "avanti":
				await risolvi_casella(uid, cid, faccia["v"], da0, 0)
			if vincitore >= 0:
				return
			await _controlla_ripristino()
			return
	if m.size() > 1:
		var op := [
			{"k": "avanti", "t": "+%d  avanti" % n, "ok": true},
			{"k": "indietro", "t": "-%d  indietro" % n, "ok": true},
		]
		var r: Dictionary = await _chiedi([uid], "verso", Dati.nome(cid) + ": quale risultato usi?", op, {"scopo": "verso", "cavallo": cid})
		verso = r["k"]
	else:
		verso = m.keys()[0]
	var d: Dictionary = m[verso]
	var da: int = cavalli[cid]["cella"]
	var dest: int = await chiedi_destinazione(uid, cid, d, "Dove si ferma " + Dati.nome(cid) + "?")
	await muovi(cid, da, dest, d, verso == "avanti")
	cavalli[cid]["attivo"] = false
	cambiato.emit()
	await v.aggiorna()
	if vincitore >= 0:
		return
	if verso == "avanti":
		await risolvi_casella(uid, cid, faccia["v"], da, 0)
	if vincitore >= 0:
		return
	await _controlla_ripristino()

func _controlla_ripristino() -> void:
	for c in cavalli:
		if c["attivo"] and not c["zoppo"]:
			return
	await nuovo_turno_cavalli()
	await v.dici(Dati.frase("ripristino"), "festeggia")

## Nuovo turno dei cavalli (tutti Disattivi, oppure il "?"): tutti tornano Attivi, tranne
## l'azzoppato, che rientra in pista ma Disattivato.
var turno_cavalli := 0     # quante volte si sono riattivati tutti i cavalli (serve al replay)

func nuovo_turno_cavalli() -> void:
	turno_cavalli += 1
	var zoppi := []
	for c in cavalli:
		if c["zoppo"]:
			zoppi.append(c["id"])
		else:
			c["attivo"] = true
	await _rientro_zoppi()
	for z in zoppi:
		cavalli[z]["attivo"] = false
	cambiato.emit()
	await v.aggiorna()

## Sposta un cavallo (animazione compresa). dest può essere Pista.TRAGUARDO.
func muovi(cid: int, da: int, dest: int, d: Dictionary, avanti: bool) -> void:
	var perc := pista.percorso(da, dest, d)
	var prima := _primo()
	cavalli[cid]["cella"] = dest
	if dest == Pista.TRAGUARDO:
		vincitore = cid
	_log("muove %d da %d a %d" % [cid, da, dest])
	await v.muovi(cid, perc, da)
	if dest == Pista.TRAGUARDO:
		return
	if avanti:
		var ora := _primo()
		if ora == cid and prima != cid and pista.progresso(dest) > 0:
			v.commenta(Dati.frase("testa", {"c": Dati.nome(cid)}), "occhiolino")
		elif pista.progresso(dest) > pista.lunghezza * 0.8 and not _quasi.has(cid):
			_quasi[cid] = true
			v.commenta(Dati.frase("quasi", {"c": Dati.nome(cid)}), "sorpreso")
		else:
			v.commenta(Dati.frase("avanti", {"c": Dati.nome(cid)}), "parla")
	else:
		v.commenta(Dati.frase("indietro", {"c": Dati.nome(cid)}), "sorpreso")

func _primo() -> int:
	var best := -1
	var bp := -2.0
	for c in cavalli:
		if c["zoppo"]:
			continue
		var p := pista.progresso(c["cella"])
		if p > bp:
			bp = p
			best = c["id"]
	return best

func chiedi_cavallo(uid: String, titolo: String, validi: Array, scopo: String, extra := {}) -> int:
	if validi.size() == 0:
		return -1
	var op := []
	for c in cavalli:
		op.append({"k": c["id"], "t": Dati.nome(c["id"]), "c": Dati.CAVALLI[c["id"]]["colore"],
			"ok": validi.has(c["id"]), "s": _stato_cavallo(c)})
	var e := {"scopo": scopo}
	e.merge(extra)
	var r: Dictionary = await _chiedi([uid], "cavallo", titolo, op, e)
	cella_scelta = int(r.get("cella", -99))
	return int(r["k"])

func _stato_cavallo(c: Dictionary) -> String:
	if c["zoppo"]:
		return "azzoppato"
	if c["cella"] == Pista.PARTENZA:
		return "in partenza" + ("" if c["attivo"] else ", riposa")
	return ("pronto" if c["attivo"] else "riposa")

## Se c'è più di una casella possibile chiede dove fermarsi (le caselle si vedono numerate sulla TV).
func chiedi_destinazione(uid: String, cid: int, d: Dictionary, titolo: String) -> int:
	var scelte: Array = d["celle"].duplicate()
	if d.get("traguardo", false):
		return Pista.TRAGUARDO
	if scelte.size() == 1:
		return scelte[0]
	return await chiedi_casella(uid, titolo, scelte, cavalli[cid]["cella"], {"cavallo": cid, "scopo": "casella"})

func chiedi_casella(uid: String, titolo: String, scelte: Array, rispetto: int, extra := {}) -> int:
	scelte = scelte.duplicate()
	scelte.sort_custom(func(a, b): return pista.celle[a]["s"] < pista.celle[b]["s"] or (pista.celle[a]["s"] == pista.celle[b]["s"] and pista.celle[a]["corsia"] < pista.celle[b]["corsia"]))
	var op := []
	for i in scelte.size():
		var c: int = scelte[i]
		var s: String = pista.nome_corsia(pista.celle[c]["corsia"])
		if rispetto >= 0 and pista.adiacenti[rispetto].has(c):
			s = pista.descrivi_vicina(rispetto, c)
		if extra.get("scopo", "") == "sposta_token":
			var ds: float = pista.progresso(c) - pista.progresso(rispetto)
			if ds > pista.lunghezza / 2.0:
				ds -= pista.lunghezza
			elif ds < -pista.lunghezza / 2.0:
				ds += pista.lunghezza
			s = "una colonna avanti" if ds > 0 else "una colonna indietro"
		op.append({"k": c, "t": str(i + 1), "s": s, "ok": true, "cella": c})
	extra["mappa"] = mappa_caselle(scelte, rispetto, extra.get("cavallo", -1))
	var r: Dictionary = await _chiedi([uid], "casella", titolo, op, extra)
	return int(r["k"])

## Pezzo di pista "srotolato" attorno alle caselle da scegliere, per disegnarlo sul telefono:
## x lungo la pista (0 = casella di partenza del cavallo), l = corsia (0 interna), n = numero della scelta
func mappa_caselle(scelte: Array, rispetto: int, cid: int, traguardo := false) -> Dictionary:
	var ref := pista.progresso(rispetto) if rispetto >= 0 else 0.0
	var rel := func(s: float) -> float:
		var d := s - ref
		if d > pista.lunghezza / 2.0:
			d -= pista.lunghezza
		elif d < -pista.lunghezza / 2.0:
			d += pista.lunghezza
		return d
	var lo := -Pista.LUNG_FILA * 0.5 if rispetto >= 0 else -2.0
	var hi := Pista.LUNG_FILA * 0.5
	for c in scelte:
		lo = minf(lo, rel.call(pista.celle[c]["s0"]))
		hi = maxf(hi, rel.call(pista.celle[c]["s1"]))
	lo -= Pista.LUNG_FILA * 0.6
	hi += Pista.LUNG_FILA * 0.6
	var occ := {}
	for x in cavalli:
		if x["cella"] >= 0 and not x["zoppo"]:
			occ[x["cella"]] = x["id"]
	var celle_m := []
	for cc in pista.celle:
		var a: float = rel.call(cc["s0"])
		var b: float = a + (cc["s1"] - cc["s0"])
		if b < lo or a > hi:
			continue
		var e := {"a": snappedf(a, 0.01), "b": snappedf(b, 0.01), "l": cc["corsia"], "c": cc["tipo"] == "c"}
		if occ.has(cc["id"]):
			e["cav"] = Dati.CAVALLI[occ[cc["id"]]]["colore"]
			e["io"] = occ[cc["id"]] == cid
		var i := scelte.find(cc["id"])
		if i >= 0:
			e["n"] = i + 1
			e["k"] = cc["id"]
		if token.has(cc["id"]):
			e["tok"] = token[cc["id"]]
		celle_m.append(e)
	return {"lo": snappedf(lo, 0.01), "hi": snappedf(hi, 0.01), "celle": celle_m, "arrivo": traguardo, "nl": Pista.CORSIE,
		"col": Dati.CAVALLI[cid]["colore"] if cid >= 0 else ""}

# ------------------------------------------------------------------ token
## Il token vale per tutta la "colonna": le caselle affiancate da un bordo all'altro della pista.
func token_nella_colonna(cella: int, ignora := -99) -> int:
	for c in pista.colonna[cella]:
		if c != ignora and token.has(c):
			return c
	return -1

## Un cavallo arriva in una colonna: se c'è un token (o col pallino verde se ne pesca uno) scatta l'effetto.
## I token restano sulla pista; tornano nel sacchetto solo la Volata a tre e l'Azzoppato quando un cavallo
## ci capita sopra, e quelli dietro l'ultimo cavallo con la Spazzata.
## "visti": i token già scattati in questa catena (opzione cattiva), così ognuno vale una volta sola.
func risolvi_casella(uid: String, cid: int, verde: bool, origine: int, prof: int, visti := {}) -> void:
	if carte():
		await risolvi_carta(uid, cid, verde, origine, prof, visti)
		return
	var cella: int = cavalli[cid]["cella"]
	if cella < 0 or prof > 12 or cavalli[cid]["zoppo"]:
		return
	var tipo := ""
	var esistente := false
	var tc := token_nella_colonna(cella)
	if tc >= 0:
		if visti.has(tc):
			return
		if verde or cfg["token_sempre"] or prof > 0:
			tipo = token[tc]
			esistente = true
	elif verde and prof == 0:
		if sacchetto.is_empty():
			return
		tipo = sacchetto.pop_back()
		tc = cella
	if tipo == "":
		return
	visti[tc] = true
	_log("token %s %s su %d" % [tipo, "esistente" if esistente else "pescato", tc])
	await v.token_rivela(tipo, tc, esistente)
	await v.dici(Dati.frase_token(tipo) + " " + Dati.TOKEN[tipo]["nome"] + ": " + Dati.TOKEN[tipo]["testo"], "sussurra")
	var efficace := tipo
	if not esistente and tipo != "allarme":
		token[tc] = tipo
	elif not esistente:
		in_mano = 1   # la Spazzata pescata è in mano finché non torna nel sacchetto
	elif esistente and tipo in ["tre", "azzoppato"]:
		token.erase(tc)
		sacchetto.append(tipo)
		sacchetto.shuffle()
		await v.token_via([tc])
	cambiato.emit()
	await applica(uid, cid, efficace, origine, prof, tc, visti)
	cambiato.emit()
	await v.aggiorna()

## Opzione cattiva: dopo uno spostamento dovuto a un token, se il cavallo è finito su un altro token scatta anche quello
## Versione carte. Col pallino verde, fuori dalle curve e se nella colonna non c'è già una carta, se ne pesca una:
## si esegue l'effetto di sopra e la carta va sotto la pista. Se il cavallo finisce in una colonna con una carta
## si esegue l'effetto di sotto (e la carta torna nel mazzo se c'è scritto "scarta dopo l'uso").
func risolvi_carta(uid: String, cid: int, verde: bool, origine: int, prof: int, visti := {}) -> void:
	var cella: int = cavalli[cid]["cella"]
	if cella < 0 or prof > 12 or cavalli[cid]["zoppo"]:
		return
	var tc := token_nella_colonna(cella)
	if tc >= 0:
		if visti.has(tc):
			return
		visti[tc] = true
		var k: int = int(token[tc])
		var cd: Dictionary = Dati.CARTE[k]
		_log("carta %d sotto su %d" % [k, tc])
		await v.carta_mostra(k, true)
		await v.dici(cd["titolo"] + "! " + Dati.EFFETTI[cd["giu"]], "busta")
		if cd["scarta"]:
			token.erase(tc)
			mazzo.append(k)
			mazzo.shuffle()
			await v.token_via([tc])
		cambiato.emit()
		await applica(uid, cid, cd["giu"], origine, prof, tc, visti)
		cambiato.emit()
		await v.aggiorna()
		return
	if not verde or prof > 0 or pista.celle[cella]["tipo"] == "c" or mazzo.is_empty():
		return
	var k2: int = mazzo.pop_back()
	var cd2: Dictionary = Dati.CARTE[k2]
	visti[cella] = true
	_log("carta %d pescata su %d" % [k2, cella])
	await v.carta_mostra(k2, false)
	await v.dici(cd2["titolo"] + "! " + Dati.EFFETTI[cd2["su"]], "busta")
	token[cella] = k2
	cambiato.emit()
	await v.aggiorna()
	await applica(uid, cid, cd2["su"], origine, prof, cella, visti)
	cambiato.emit()
	await v.aggiorna()

func _catena(uid: String, cid: int, origine: int, prof: int, visti: Dictionary) -> void:
	if not cfg["cattiva"] or vincitore >= 0:
		return
	var c: Dictionary = cavalli[cid]
	if c["zoppo"] or c["cella"] < 0:
		return
	var tc := token_nella_colonna(c["cella"])
	if tc < 0 or visti.has(tc):
		return
	await v.dici("Effetto multiplo! Un altro %s..." % ("carta" if carte() else "token"), "sorpreso")
	await risolvi_casella(uid, cid, false, origine, prof + 1, visti)

func applica(uid: String, cid: int, tipo: String, origine: int, prof: int, cella_token: int, visti := {}) -> void:
	var c: Dictionary = cavalli[cid]
	match tipo:
		"meno2":
			var d := pista.destinazioni(c["cella"], 2, false, occupate(cid))
			if d["celle"].is_empty():
				await v.dici("Non c'è posto dietro: " + Dati.nome(cid) + " resta fermo.", "pensa")
				return
			var da: int = c["cella"]
			var dest := await chiedi_destinazione(uid, cid, d, "Dove arretra " + Dati.nome(cid) + "?")
			await muovi(cid, da, dest, d, false)
		"ultimo2", "ultimo3":
			var n := int(tipo.substr(6))
			var minp := 1.0e9
			for x in cavalli:
				if not x["zoppo"]:
					minp = minf(minp, pista.progresso(x["cella"]))
			var ultimi := []
			for x in cavalli:
				if not x["zoppo"] and pista.progresso(x["cella"]) == minp:
					var d := pista.destinazioni(x["cella"], n, true, occupate(x["id"]))
					if d["celle"].size() or d["traguardo"]:
						ultimi.append(x["id"])
			if ultimi.is_empty():
				await v.dici("L'ultimo cavallo non ha spazio per avanzare.", "pensa")
				return
			var k: int = ultimi[0]
			if ultimi.size() > 1:
				k = await chiedi_cavallo(uid, "Quale degli ultimi avanza di %d?" % n, ultimi, "ultimo")
			var d2 := pista.destinazioni(cavalli[k]["cella"], n, true, occupate(k))
			var da2: int = cavalli[k]["cella"]
			var dest2 := await chiedi_destinazione(uid, k, d2, "Dove si ferma " + Dati.nome(k) + "?")
			await v.dici("L'ultimo, " + Dati.nome(k) + ", recupera terreno!", "sorpreso")
			await muovi(k, da2, dest2, d2, true)
			await _catena(uid, k, da2, prof, visti)
		"primo_dis":
			var p := _primo()
			if p >= 0:
				cavalli[p]["attivo"] = false
				await v.aggiorna()
				await v.dici(Dati.nome(p) + ", il primo, viene disattivato!", "ride")
		"riattivato":
			c["attivo"] = true
			await v.aggiorna()
			await v.dici(Dati.nome(cid) + " resta attivo!", "festeggia")
		"rimescola":
			var via := token.keys()
			for t in via:
				mazzo.append(int(token[t]))
				token.erase(t)
			mazzo.shuffle()
			await v.token_via(via)
			await v.dici("Rimescola! Tutte le carte sulla pista tornano nel mazzo.", "disperato")
		"paga":
			var g := trova(uid)
			if libera() and not g.is_empty() and g["pila"] >= 0:
				# con la puntata libera si compra una quota in più, su un cavallo a scelta
				var k: int = await chiedi_cavallo(uid, "Su quale cavallo metti la quota in più?", range(8), "paga_quota")
				var costo: float = cfg["posta"] / float(QUOTE_LIBERE)
				var messa := false
				for x in pile[g["pila"]]:
					if x["c"] == k:
						x["q"] += 1
						messa = true
				if not messa:
					pile[g["pila"]].append({"c": k, "q": 1})
				g["saldo"] -= costo
				extra_montepremi += costo
				cambiato.emit()
				v.segreto_cambiato(uid)
				await v.dici("%s compra un'altra quota%s!" % [nome_g(uid), (" (" + euro(costo) + " nel montepremi)") if costo > 0 else ""], "soldi")
			elif not g.is_empty() and cfg["posta"] > 0:
				g["saldo"] -= cfg["posta"]
				extra_montepremi += cfg["posta"]
				await v.dici("%s paga un'altra quota: %s in più nel montepremi!" % [nome_g(uid), euro(cfg["posta"])], "soldi")
			else:
				await v.dici("%s dovrebbe pagare un'altra quota... ma si gioca per la gloria!" % nome_g(uid), "ride")
		"spazza":
			# le carte dietro l'ultimo cavallo non servono più: tornano nel mazzo
			var minp := 99999.0
			for x in cavalli:
				var cc: int = x["cella_zoppo"] if x["zoppo"] else x["cella"]
				minp = min(minp, pista.progresso(cc))
			var via := []
			for t in token.keys():
				if t != cella_token and pista.celle[t]["s1"] < minp:
					via.append(t)
			for t in via:
				if carte():
					mazzo.append(int(token[t]))
				else:
					sacchetto.append(token[t])
				token.erase(t)
			mazzo.shuffle()
			await v.token_via(via)
			await v.dici("Pulizia! %d carte dietro l'ultimo cavallo tornano nel mazzo." % via.size(), "ride")
		"supera2":
			var da3: int = c["cella"]
			await _supera(uid, cid, 2)
			if c["cella"] != da3:
				await _catena(uid, cid, da3, prof, visti)
		"piu1", "piu2", "piu3", "piu4":
			var n := int(tipo.substr(3))
			var d := pista.destinazioni(c["cella"], n, true, occupate(cid))
			if d["celle"].is_empty() and not d["traguardo"]:
				await v.dici("Non c'è posto: " + Dati.nome(cid) + " resta fermo.", "pensa")
				return
			var da: int = c["cella"]
			var dest := await chiedi_destinazione(uid, cid, d, "Dove si ferma " + Dati.nome(cid) + "?")
			await muovi(cid, da, dest, d, true)
			await _catena(uid, cid, da, prof, visti)
		"supera":
			var da: int = c["cella"]
			await _supera(uid, cid)
			if c["cella"] != da:
				await _catena(uid, cid, da, prof, visti)
		"attiva":
			var scelte := []
			for x in cavalli:
				if not x["attivo"] and not x["zoppo"] and x["id"] != cid:
					scelte.append(x["id"])
			if scelte.is_empty() and not c["attivo"]:
				scelte = [cid]
			if scelte.is_empty():
				return
			var k: int = scelte[0]
			if scelte.size() > 1:
				k = await chiedi_cavallo(uid, "Quale cavallo risvegli?", scelte, "attiva")
			cavalli[k]["attivo"] = true
			await v.aggiorna()
			await v.dici(Dati.nome(k) + " si risveglia!", "festeggia")
		"disattiva":
			var scelte := []
			for x in cavalli:
				if x["attivo"] and not x["zoppo"]:
					scelte.append(x["id"])
			if scelte.is_empty():
				for x in cavalli:
					if not x["zoppo"]:
						x["attivo"] = true
						scelte.append(x["id"])
				await v.aggiorna()
			var k: int = await chiedi_cavallo(uid, "Quale cavallo mandi a riposare?", scelte, "disattiva")
			cavalli[k]["attivo"] = false
			await v.aggiorna()
			await v.dici(Dati.nome(k) + " si fa una pennichella.", "ride")
		"tre":
			var fatti := []
			for i in 3:
				var scelte := []
				for x in cavalli:
					if not x["zoppo"] and not fatti.has(x["id"]):
						var d := pista.destinazioni(x["cella"], 2, true, occupate(x["id"]))
						if d["celle"].size() or d["traguardo"]:
							scelte.append(x["id"])
				if scelte.is_empty():
					break
				var k: int = await chiedi_cavallo(uid, "Volata a tre: scegli il cavallo %d di 3" % (i + 1), scelte, "tre")
				fatti.append(k)
				var d2 := pista.destinazioni(cavalli[k]["cella"], 2, true, occupate(k))
				var da: int = cavalli[k]["cella"]
				var dest := await chiedi_destinazione(uid, k, d2, "Dove si ferma " + Dati.nome(k) + "?")
				await muovi(k, da, dest, d2, true)
				if vincitore >= 0:
					return
				await _catena(uid, k, da, prof, visti)
				if vincitore >= 0:
					return
		"indietro":
			if origine == c["cella"]:
				return
			if origine >= 0 and occupate(cid).has(origine):
				await v.dici("La casella di prima è occupata: " + Dati.nome(cid) + " resta qui.", "pensa")
				return
			var da: int = c["cella"]
			c["cella"] = origine
			await v.muovi(cid, [da, origine], da)
			await v.dici(Dati.nome(cid) + " torna da dove era partito!", "sorpreso")
			# di regola il token della casella di partenza non conta; con l'effetto multiplo sì
			await _catena(uid, cid, da, prof, visti)
		"sorpresa":
			# il punto interrogativo: nuovo giro, tutti i cavalli Attivi e corsa al dado per tutti
			await nuovo_turno_cavalli()
			giro = []
			corsa_per_tutti = true
			cella_interrogativo = cella_token
			cambiato.emit()
			await v.aggiorna()
			await v.dici("Nuovo giro! Tutti i cavalli rialzano la testa e alla fine del turno corsa al dado per tutti!", "festeggia")
		"salta":
			salta_prossimo = true
			await v.dici("Il prossimo giocatore estratto salterà il turno!", "occhiolino")
		"azzoppato":
			c["zoppo"] = true
			c["cella_zoppo"] = c["cella"]
			c["attivo"] = false
			await v.zoppo(cid, true)
			await v.dici(Dati.frase("azzoppato", {"c": Dati.nome(cid)}), "triste")
		"allarme":
			if token.get(cella_token, "") == "allarme":
				token.erase(cella_token)
			var minp := 99999.0
			for x in cavalli:
				var cc: int = x["cella_zoppo"] if x["zoppo"] else x["cella"]
				minp = min(minp, pista.progresso(cc))
			var via := []
			for t in token.keys():
				if pista.progresso(t) < minp:
					via.append(t)
			for t in via:
				sacchetto.append(token[t])
				token.erase(t)
			sacchetto.append("allarme")
			in_mano = 0
			sacchetto.shuffle()
			await v.token_via(via)
			await v.dici("Spazzata! %d token tornano nel sacchetto." % (via.size() + 1), "ride")

func _supera(uid: String, cid: int, quanti := 1) -> void:
	var c: Dictionary = cavalli[cid]
	var mio := pista.progresso(c["cella"])
	var davanti_l := []
	for x in cavalli:
		if x["zoppo"] or x["id"] == cid:
			continue
		var p := pista.progresso(x["cella"])
		if p > mio:
			davanti_l.append([p, x["id"]])
	davanti_l.sort_custom(func(a, b): return a[0] < b[0])
	var davanti := -1
	var pd := 99999.0
	if davanti_l.size():
		var i := mini(quanti, davanti_l.size()) - 1
		pd = davanti_l[i][0]
		davanti = davanti_l[i][1]
		# opzione "tutta la fila": se davanti c'è una fila di cavalli attaccati sulla stessa corsia, li supera tutti
		if str(cfg.get("sorpasso", "primo")) == "corsia":
			var ultimo: int = cavalli[davanti]["cella"]
			var corsia: int = pista.celle[ultimo]["corsia"] if ultimo >= 0 else -1
			for j in range(i + 1, davanti_l.size()):
				var cj: int = cavalli[davanti_l[j][1]]["cella"]
				if cj < 0 or corsia < 0 or pista.celle[cj]["corsia"] != corsia or not pista.passi_avanti(ultimo).has(cj):
					break
				ultimo = cj
				pd = davanti_l[j][0]
				davanti = davanti_l[j][1]
	if davanti < 0:
		await v.dici(Dati.nome(cid) + " è già in testa: niente sorpasso.", "occhiolino")
		return
	var occ := occupate(cid)
	for n in range(1, 40):
		var d := pista.destinazioni(c["cella"], n, true, occ)
		var buone := []
		for x in d["celle"]:
			if pista.progresso(x) > pd:
				buone.append(x)
		if buone.size():
			d["celle"] = buone
			var da: int = c["cella"]
			var dest := await chiedi_destinazione(uid, cid, d, "Dove si ferma " + Dati.nome(cid) + "?")
			await muovi(cid, da, dest, d, true)
			await v.dici(Dati.nome(cid) + " supera " + Dati.nome(davanti) + "!", "festeggia")
			return
		if d["traguardo"]:
			await muovi(cid, c["cella"], Pista.TRAGUARDO, d, true)
			return
	await v.dici("Niente spazio per il sorpasso.", "pensa")

func _rientro_zoppi() -> void:
	for c in cavalli:
		if not c["zoppo"]:
			continue
		var occ := occupate()
		var dove: int = c["cella_zoppo"]
		if occ.has(dove):
			var libere := []
			for a in pista.adiacenti[dove]:
				if not occ.has(a):
					libere.append(a)
			libere.sort_custom(func(a, b): return pista.progresso(a) < pista.progresso(b))
			dove = libere[0] if libere.size() else Pista.PARTENZA
		c["zoppo"] = false
		c["cella"] = dove
		c["attivo"] = false
		await v.zoppo(c["id"], false)
		await v.dici(Dati.frase("rientra", {"c": Dati.nome(c["id"])}), "parla")
	cambiato.emit()

# ------------------------------------------------------------------ fine
func carte() -> bool:
	return cfg.get("versione", "token") == "carte"

func valori_talloncini() -> Array:
	return Dati.VALORI_TALLONCINI_CARTE if carte() else Dati.VALORI_TALLONCINI

## quote per cavallo: 15 con i token (1-5), 10 con le carte (1-4)
func quote_totali() -> int:
	var t := 0
	for q in valori_talloncini():
		t += q
	return t

func montepremi() -> float:
	return cfg["posta"] * giocatori.size() + extra_montepremi

func quota_euro() -> float:
	if libera():
		# tutto il montepremi si divide tra le quote puntate sul vincente
		if vincitore < 0:
			return 0.0
		var t := quote_su(vincitore)
		return montepremi() / float(t) if t > 0 else 0.0
	return montepremi() / float(quote_totali())

func euro(x: float) -> String:
	if x <= 0.0:
		return "0 euro"
	var cent := int(round(x * 100.0))
	if cent % 100 == 0:
		return "%d euro" % (cent / 100)
	return ("%d,%02d euro" % [cent / 100, cent % 100])

func _fine_corsa() -> void:
	fase = "svela"
	di_turno = ""
	cambiato.emit()
	await v.arrivo(vincitore)
	await v.dici(Dati.frase("traguardo", {"c": Dati.nome(vincitore)}), "festeggia")
	await v.replay()
	await v.dici(Dati.frase("svela"), "sussurra")
	risultati = []
	var qe := quota_euro()
	for g in giocatori:
		var tal: Array = pile[g["pila"]] if g["pila"] >= 0 else []
		var quote := 0
		for t in tal:
			if t["c"] == vincitore:
				quote += t["q"]
		var premio := quote * qe
		g["saldo"] += premio
		g["vinto"] = premio
		risultati.append({"uid": g["uid"], "nome": g["nome"], "quote": quote, "premio": premio, "talloncini": tal})
	cambiato.emit()
	await v.svela(risultati)
	var qualcuno := false
	var ordinati := risultati.duplicate()
	ordinati.sort_custom(func(a, b): return a["quote"] > b["quote"])
	for r in ordinati:
		if r["quote"] > 0:
			qualcuno = true
			await v.dici(Dati.frase("vince", {"g": r["nome"], "n": (euro(r["premio"]) if cfg["posta"] > 0 else "%d quote" % r["quote"])}), "soldi")
	if not qualcuno:
		await v.dici(Dati.frase("nessuno_vince"), "ride")
	fase = "fine"
	cambiato.emit()

# ------------------------------------------------------------------ domande
func _chiedi(per: Array, tipo: String, titolo: String, opzioni: Array, extra := {}) -> Dictionary:
	_pid += 1
	var d := {"id": _pid, "per": per.duplicate(), "tipo": tipo, "titolo": titolo, "opzioni": opzioni}
	d.merge(extra)
	domanda = d
	cambiato.emit()
	var r: Dictionary = await io.chiedi(d)
	domanda = {}
	cambiato.emit()
	return r

## Scelta automatica (bot, o giocatore che non risponde): un po' di furbizia sui propri talloncini.
# ------------------------------------------------------------------ strategia dei giocatori finti
## Quanto vale per un cavallo l'effetto della carta (o del token visibile) su cui si ferma, in caselle
const VALORE_EFFETTO := {"piu1": 1.0, "piu2": 2.0, "piu3": 3.0, "piu4": 4.0, "meno2": -2.0, "supera": 1.5, "supera2": 3.0,
	"attiva": 0.3, "riattivato": 0.5, "tre": 0.6, "disattiva": -0.4, "indietro": -2.5, "salta": -0.3, "azzoppato": -6.0}
var _piano_bot := {}

## Peso di ogni cavallo per un giocatore: positivo se ci ha puntato più della media, negativo altrimenti.
## Così un finto spinge avanti i suoi cavalli e frena (o azzoppa) quelli degli altri.
func pesi_cavalli(uid: String) -> Dictionary:
	var g := trova(uid)
	var w := {}
	var tot := 0.0
	for i in 8:
		w[i] = 0.0
	if not g.is_empty() and g.get("pila", -1) >= 0 and g["pila"] < pile.size():
		for t in pile[g["pila"]]:
			w[t["c"]] += float(t["q"])
			tot += float(t["q"])
	for i in 8:
		w[i] -= tot / 8.0
	return w

func _effetto_in(cella: int) -> float:
	if cella < 0:
		return 0.0
	var tc := token_nella_colonna(cella)
	if tc < 0:
		return 0.0
	var ef := ""
	if carte():
		ef = Dati.CARTE[int(token[tc])]["giu"]
	else:
		ef = str(token[tc])
	return float(VALORE_EFFETTO.get(ef, 0.0))

## Valore di una casella d'arrivo per un cavallo (in caselle guadagnate, effetto compreso)
func _guadagno(cid: int, da: int, dest: int, avanti: bool) -> float:
	if dest == Pista.TRAGUARDO:
		return 100.0
	var g := (pista.progresso(dest) - pista.progresso(da)) / Pista.LUNG_FILA
	if avanti:
		g += _effetto_in(dest)
	return g

## Sceglie in anticipo la mossa migliore (cavallo, verso, casella) per chi deve muovere: la usa solo se a muovere
## è un finto (o se il tempo scade). Ai cavalli su cui ha puntato fa fare più strada possibile; quelli degli altri
## li manda indietro se può, li fa finire su carte cattive (azzoppato!) o li fa avanzare il meno possibile.
func _pianifica_bot(uid: String, n: int, e: bool, validi: Array) -> void:
	var w := pesi_cavalli(uid)
	var meglio := -INF
	var piano := {}
	for cid in validi:
		var da: int = cavalli[cid]["cella"]
		var mm := mosse(cid, n, e)
		for verso in mm:
			var dd: Dictionary = mm[verso]
			var dests: Array = dd["celle"].duplicate()
			if dd.get("traguardo", false):
				dests.append(Pista.TRAGUARDO)
			for dest in dests:
				var gu := _guadagno(cid, da, dest, verso == "avanti")
				# un peso piccolo anche per i cavalli "neutri": meglio non regalare strada a nessuno
				var peso: float = w[cid] if absf(w[cid]) > 0.01 else -0.2
				var punti := peso * gu + randf() * 0.3
				if punti > meglio:
					meglio = punti
					piano = {"cid": cid, "verso": verso, "dest": dest}
	_piano_bot[uid] = piano

func scelta_automatica(d: Dictionary, uid: String):
	var ok := []
	for o in d["opzioni"]:
		if o["ok"]:
			ok.append(o)
	if ok.is_empty():
		return null
	var g := trova(uid)
	var valore := {}
	for i in 8:
		valore[i] = 0
	if not g.is_empty() and g.get("pila", -1) >= 0:
		for t in pile[g["pila"]]:
			valore[t["c"]] += t["q"]
	match d.get("scopo", ""):
		"quiz":
			# i finti rispondono giusto un po' più della metà delle volte
			return _quiz_giusta if randf() < 0.55 else (_quiz_giusta + 1 + randi() % 3) % 4
		"premio_quiz":
			# se ha un suo cavallo da spingere lo muove; altrimenti manda a riposare un cavallo degli altri
			var w4 := pesi_cavalli(uid)
			var suoi := cavalli.filter(func(c): return c["attivo"] and not c["zoppo"] and w4[c["id"]] > 0)
			var prefs := ["muovi", "supera", "disattiva", "attiva"] if suoi.size() else ["disattiva", "attiva", "muovi", "supera"]
			for pref in prefs:
				for o in ok:
					if o["k"] == pref:
						return pref
		"puntate":
			var q := [0, 0, 0, 0, 0, 0, 0, 0]
			var preferiti := [randi() % 8, randi() % 8, randi() % 8]
			for i in QUOTE_LIBERE:
				q[preferiti[randi() % 3] if randf() < 0.8 else randi() % 8] += 1
			return ",".join(q.map(func(x): return str(x)))
		"muovi":
			var pb: Dictionary = _piano_bot.get(uid, {})
			for o in ok:
				if pb.size() and int(o["k"]) == pb["cid"]:
					return o["k"]
			var w0 := pesi_cavalli(uid)
			ok.sort_custom(func(a, b): return w0[int(a["k"])] > w0[int(b["k"])])
			return ok[0]["k"]
		"attiva", "tre", "supera", "paga_quota":
			var w1 := pesi_cavalli(uid)
			ok.sort_custom(func(a, b): return w1[int(a["k"])] > w1[int(b["k"])])
			return ok[0]["k"]
		"disattiva":
			# a riposo il cavallo degli altri più avanti
			var w2 := pesi_cavalli(uid)
			ok.sort_custom(func(a, b):
				var ca: Dictionary = cavalli[int(a["k"])]
				var cb: Dictionary = cavalli[int(b["k"])]
				return w2[int(a["k"])] * 10.0 - pista.progresso(ca["cella"]) < w2[int(b["k"])] * 10.0 - pista.progresso(cb["cella"]))
			return ok[0]["k"]
		"verso":
			var cid: int = d.get("cavallo", 0)
			var pv: Dictionary = _piano_bot.get(uid, {})
			if pv.size() and pv["cid"] == cid:
				return pv["verso"]
			return "avanti" if pesi_cavalli(uid)[cid] > 0 else "indietro"
		"casella":
			var cid2: int = d.get("cavallo", -1)
			var pc: Dictionary = _piano_bot.get(uid, {})
			for o in ok:
				if pc.size() and pc["cid"] == cid2 and int(o["k"]) == int(pc["dest"]):
					return o["k"]
			if cid2 >= 0:
				var w3 := pesi_cavalli(uid)
				var da3: int = cavalli[cid2]["cella"]
				var peso3: float = w3[cid2] if absf(w3[cid2]) > 0.01 else -0.2
				ok.sort_custom(func(a, b): return peso3 * _guadagno(cid2, da3, int(a["k"]), true) > peso3 * _guadagno(cid2, da3, int(b["k"]), true))
				return ok[0]["k"]
		"prendi":
			ok.sort_custom(func(a, b): return int(a["n"]) + (0.5 if a.get("v", false) else 0.0) + (0.3 if a.get("e", false) else 0.0) > int(b["n"]) + (0.5 if b.get("v", false) else 0.0) + (0.3 if b.get("e", false) else 0.0))
			return ok[0]["k"]
	return ok[randi() % ok.size()]["k"]

func _log(t: String) -> void:
	registro.append(t)
	if registro.size() > 200:
		registro.pop_front()

# ------------------------------------------------------------------ stato pubblico per i telefoni
func stato_pubblico() -> Dictionary:
	var gs := []
	for g in giocatori:
		gs.append({"uid": g["uid"], "nome": g["nome"], "base": g.get("base", g["nome"]), "ritratto": g.get("ritratto", ""),
			"pila": g["pila"], "saldo": g["saldo"], "vinto": g["vinto"], "turni": g["turni"], "giocato": giro.has(g["uid"])})
	var cs := []
	for c in cavalli:
		cs.append({"id": c["id"], "nome": Dati.nome(c["id"]), "col": Dati.CAVALLI[c["id"]]["colore"], "attivo": c["attivo"],
			"zoppo": c["zoppo"], "p": pista.progresso(c["cella"] if not c["zoppo"] else c["cella_zoppo"]) / pista.lunghezza, "stato": _stato_cavallo(c)})
	return {
		"fase": fase, "corsa": n_corsa, "turno": n_turno, "giocatori": gs, "cavalli": cs,
		"di_turno": di_turno, "nome_turno": nome_g(di_turno) if di_turno != "" else "",
		"dado": dado_attuale, "domanda": domanda, "vincitore": vincitore, "risultati": risultati,
		"cfg": cfg, "quota": quota_euro(), "salta": salta_prossimo, "dadi_corsa": dadi_corsa, "in_corsa_dado": in_corsa_dado, "quiz": quiz_attuale,
	}

## Talloncini segreti di un giocatore
func segreto(uid: String) -> Dictionary:
	var g := trova(uid)
	if g.is_empty() or g["pila"] < 0:
		return {"pila": -1, "talloncini": []}
	var t := []
	for x in pile[g["pila"]]:
		t.append({"c": x["c"], "nome": Dati.nome(x["c"]), "col": Dati.CAVALLI[x["c"]]["colore"], "q": x["q"]})
	return {"pila": g["pila"], "lettera": Dati.LETTERE_PILE[g["pila"]], "talloncini": t}

# ------------------------------------------------------------------ salvataggio (per riprendere)
func salva() -> Dictionary:
	return {"cfg": cfg, "fase": fase, "giocatori": giocatori, "cavalli": cavalli, "token": token, "sacchetto": sacchetto,
		"pile": pile, "n_corsa": n_corsa, "n_turno": n_turno, "salta": salta_prossimo, "ultimo": ultimo_uid, "giro": giro,
		"mazzo": mazzo, "extra": extra_montepremi, "pezzi": pista.pezzi, "quiz_usati": quiz_usati}

func carica(s: Dictionary) -> void:
	cfg.merge(s["cfg"], true)
	quiz_usati = s.get("quiz_usati", [])
	Pista.imposta_corsie(4 if cfg.get("corsia_extra", false) else 3)
	if s.has("pezzi") and carte():
		pista = Pista.new(0, 3, s["pezzi"])
	else:
		pista = nuova_pista()
	fase = s["fase"]
	giocatori = s["giocatori"]
	cavalli = []
	for c in s["cavalli"]:
		cavalli.append({"id": int(c["id"]), "cella": int(c["cella"]), "attivo": c["attivo"], "zoppo": c["zoppo"], "cella_zoppo": int(c["cella_zoppo"])})
	token = {}
	for k in s["token"]:
		var t = s["token"][k]
		token[int(k)] = int(t) if (t is float or t is int) else t
	mazzo = []
	for x in s.get("mazzo", []):
		mazzo.append(int(x))
	extra_montepremi = float(s.get("extra", 0.0))
	sacchetto = s["sacchetto"]
	pile = []
	for p in s["pile"]:
		var l := []
		for t in p:
			l.append({"c": int(t["c"]), "q": int(t["q"])})
		pile.append(l)
	for g in giocatori:
		g["pila"] = int(g["pila"])
		g["turni"] = int(g["turni"])
	n_corsa = int(s["n_corsa"])
	n_turno = int(s["n_turno"])
	salta_prossimo = s["salta"]
	ultimo_uid = s["ultimo"]
	giro = s.get("giro", [])
	vincitore = -1

## Riprende una corsa salvata dall'inizio del turno.
func riprendi_corsa() -> void:
	fase = "corsa"
	cambiato.emit()
	await v.aggiorna()
	while vincitore < 0:
		await gioca_turno()
		if n_turno > 600:
			break
	await _fine_corsa()
