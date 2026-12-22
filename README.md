# Febbre da Cavallo - l'ippodromo di Natale

Versione digitale del gioco di corse e scommesse ispirato al film, pensata per la serata in famiglia:

- **la TV** (un iPad o un computer collegato al televisore) mostra l'ippodromo in 3D: la pista ovale a caselle
  come i pezzi stampati, gli otto cavalli animati con il nome sopra (King, Soldatino, Dartagnan, Apocalisse,
  Can Can, Piripicchio, 'O Sole Mio, Uragano), i token, la tribuna e il **cronista**
  (l'avatar di Stefano) che commenta con il fumetto e con la voce;
- **ogni giocatore** inquadra il QR code con il telefono, scrive il nome, sceglie il suo ritratto tra i 10
  protagonisti del film (Mandrake, Pomata, Felice, Gabriella, Giuliana, Mafalda, l'Avvocato De Marchis, il Giudice,
  Manzotin, Ventresca; quelli già presi non si possono scegliere) ed è dentro come «Nome (Mandrake)»: sceglie la pila di
  talloncini, tira il dado e sceglie cavallo, direzione e casella. Sul telefono si possono toccare **solo
  le scelte valide**.

Si gioca qui: **https://tannoiser2.github.io/Febbre-da-Cavallo/** (sulla TV: *Apri l'ippodromo*).
I telefoni aprono `telefono.html` dal QR code, oppure scrivono il codice di 4 lettere.

## Come si gioca

1. **Sala d'attesa** - la TV mostra il QR code e il codice. Da 2 a 10 giocatori. Le regole della casa:
   lunghezza della pista (2, 4 o 6 rettilinei con le 4 curve), posta a testa (15 euro come nel regolamento,
   oppure 3, 1,50 o per gioco), quando scattano i token sulla pista, corsa al dado sì/no.
2. **Le pile** - da 2 a 10 giocatori. I 40 talloncini (8 cavalli x quote da 1 a 5) vengono divisi **tutti** in
   tante pile quanti sono i giocatori, con lo stesso valore in ogni pila (con 10 giocatori 4 talloncini e 12 quote a
   testa, con 4 giocatori 10 talloncini e 30 quote...). Ognuno sceglie una pila dal telefono e la guarda di
   nascosto. Il montepremi è diviso in 15 quote: su ogni cavallo ci sono 15 quote in mano ai giocatori, quindi chi
   vince si divide sempre tutto il montepremi.
3. **La corsa** - a ogni turno **la sorte estrae chi gioca** (non si va in senso orario), ma una sola volta per
   giro: chi ha già giocato aspetta che abbiano giocato tutti, poi si ricomincia. In basso a destra sulla TV ci sono i
   ritratti dei giocatori: la luce corre su quelli che non hanno ancora giocato e si ferma sullo scelto; chi ha già
   giocato nel giro è grigio, con il timbro GIOCATO. Il giocatore tira il dado dal
   telefono, sceglie un cavallo **Attivo** (testa alta) e, con le facce *+N -N*, se usare +N o -N; poi la casella
   d'arrivo se ce n'è più d'una (le caselle possibili compaiono numerate sulla pista, sulla TV). Il cavallo mosso abbassa la testa (Disattivo); quando tutti
   sono Disattivi si rialzano tutti.
   - nei rettilinei si cambia corsia liberamente, nelle curve no (la corsia interna ha 1 casella per curva,
     quella centrale 2, l'esterna 3, come nei pezzi stampati);
   - non ci si ferma mai su un altro cavallo, ma lo si può scavalcare;
   - il **dado**: +1 col pallino, +1 -1, +2 col pallino, +2, +2 -2, +3 col pallino;
   - con il **pallino verde** si pesca un TOKEN dal sacchetto, oppure si usa quello già presente nella
     **colonna** della casella: un token vale per tutte le caselle affiancate da un bordo all'altro della pista
     (sulla TV la colonna è colorata d'azzurro). Chi lo ha pescato decide cavallo e casella quando serve.
4. **Corsa al dado** - ogni tanto (con almeno 3 giocatori) la TV tira 2 dadi (3 con più di 5 giocatori),
   e **tutti i giocatori** (anche chi ha già giocato nel giro) fanno a gara a prenderli dal telefono, che mostra
   la corsa a tutto schermo: chi non è abbastanza svelto resta senza dado. Si fa a gara a prenderli, e ogni dado preso scende sotto con il nome di chi l'ha preso. Poi tutti giocano il loro dado, **dal più lento al più
   veloce**: chi l'ha preso per primo gioca per ultimo.
5. **Arrivo e premi** - vince il primo cavallo che oltrepassa l'ultima casella. Si svelano le puntate:
   ognuno incassa tante quote quanti sono i punti dei suoi talloncini del cavallo vincente. Sul telefono di
   chi vince compare *HAI VINTO!* con il premio. La TV tiene il saldo della serata; *Un'altra corsa!*
   riparte con gli stessi giocatori.

### I token (20 nel sacchetto)

| Token | Quanti | Effetto |
|---|---|---|
| +1, +2, +3 | 3, 2, 1 | il cavallo avanza ancora |
| Sorpasso | 2 | supera il cavallo davanti |
| Sveglia | 2 | riattiva un cavallo a scelta (non quello appena mosso, se possibile) |
| Volata a tre | 1 | tre cavalli a scelta avanzano di 2 (anche Disattivi) |
| Pennichella | 2 | disattiva un cavallo a scelta |
| Retromarcia | 2 | il cavallo torna dov'era |
| Salta il turno | 1 | il prossimo giocatore estratto salta il turno |
| Azzoppato | 1 | il cavallo esce dalla pista per tutto il turno in corso; al turno dopo (quando i cavalli si rialzano) rientra, ma Disattivo |
| Spazzata (!) | 1 | tornano nel sacchetto lei e tutti i token dietro l'ultimo cavallo |
| Nuovo giro (?) | 2 | tutti i cavalli tornano Attivi, si apre un nuovo giro e a fine turno c'è la corsa al dado per tutti i giocatori; dopo la corsa il ? torna subito nel sacchetto |

I token restano sulla pista: tornano nel sacchetto solo quelli dietro l'ultimo cavallo quando esce la Spazzata (!),
e la Volata a tre e l'Azzoppato quando un cavallo ci capita sopra.
Nella sala d'attesa, **Sacchetto** sceglie quanti token di ogni tipo ci sono (*Come nel gioco* rimette la tabella
qui sopra) e **Effetto multiplo** attiva la versione cattiva: se un token porta un cavallo (avanti o indietro) su un
altro token, scatta anche quello, e così via; ogni token vale una volta sola per catena, così non si gira all'infinito.
Sulla TV i token stanno sul prato, fuori dal bordo esterno, all'altezza della loro colonna (colorata d'azzurro).
I cavalli Disattivi diventano grigi; il cavallo azzoppato si accascia a lato della pista col muso a terra e
rientra Disattivo al turno successivo dei cavalli. Nella sala d'attesa si sceglie anche la velocità: lenta, normale, veloce.

**Scelte fatte dove il regolamento non lo dice** (si cambiano facilmente in `scripts/dati.gd`):
- le quantità dei token sono quelle della tabella qui sopra;

## La versione con le carte

Nella sala d'attesa, **Carte o token**: si parte con le carte (predefinite); i token sono l'opzione. Con le carte (33 carte del film, in `assets/carte`):
- la pista si compone **a ogni corsa** con i pezzi: rettilineo (3 corsie, 3 file), strettoia (la corsia interna è
  siepe: 2 corsie), curve da 45 gradi (caselle 1, 1, 2), 90 (1, 2, 3) e 180 (2, 3, 4); le due testate escono a
  caso (180, 90+90, 90+45+45, 45+90+45, quattro da 45) e c'è una strettoia per lato. Pista corta, media o lunga =
  2, 3 o 4 pezzi dritti per lato;
- col pallino verde, se il cavallo **non è in curva** e nella sua colonna non c'è già una carta, si pesca una carta:
  si esegue l'effetto **di sopra**, poi la carta va sotto la pista e ne spunta solo la parte di sotto;
- quando un cavallo finisce in una colonna con una carta, si esegue l'effetto **di sotto**; se c'è scritto
  *Scarta dopo l'uso* la carta lascia la pista e torna nel mazzo;
- talloncini da 1 a 4 (10 quote per cavallo), posta proposta 10 euro;
- effetti in più rispetto ai token: ultimo cavallo +2/+3, primo cavallo disattivato, supera i due cavalli davanti,
  cavallo -2, cavallo +4, cavallo riattivato, rimescola (le carte sulla pista tornano nel mazzo), **Tutti a casa!**
  (le carte dietro l'ultimo cavallo tornano nel mazzo; sotto: cavallo +1, scarta dopo l'uso), paga un'altra
  quota (chi ha pescato la carta paga un'altra posta, che va nel montepremi; con la puntata libera compra invece
  una quota in più da mettere su un cavallo a scelta);
- **Modifica carte** sceglie quali carte ci sono nel mazzo.

Regole comuni alle due versioni:
- se il punteggio porterebbe un cavallo sulla casella di un altro cavallo, può fermarsi nella casella prima, se è
  libera;
- un cavallo spostato da un effetto esegue la carta (o il token) della casella dove finisce **solo** con l'opzione
  **Effetto multiplo**.

## Zoom e replay

Quando dal telefono si guarda un cavallo da muovere, la TV si avvicina a quel cavallo e alle caselle dove può
andare; guardando un altro cavallo lo zoom si sposta, e scelta la mossa il cavallo corre e la vista torna generale.

A fine corsa parte il **replay** di tutta la corsa, continuo e senza pause tra un turno e l'altro: per ogni turno dei cavalli (da quando sono tutti
attivi a quando si riattivano) tutti i cavalli corrono insieme, nello stesso tempo, ognuno con la strada fatta in quel
turno, quindi chi ha fatto più caselle (o si è mosso due volte perché riattivato) va più veloce. Dalla barra in basso si sceglie la vista: **Dall'alto** oppure in soggettiva da uno degli otto
cavalli; **Fine** lo interrompe. Si può rivedere con **Rivedi la corsa** dalla tabella dei risultati.

## Il commentatore animato

Sulla TV il commentatore è animato come il banditore di Mercante in Fiera: 41 pose hanno un'animazione (video di
Kling scontornati, WebP animati trasparenti in `web/avatar/anim/`, 10 fotogrammi al secondo avanti e indietro), le
varianti quasi uguali (parla_b, attesa_occhi, pensieroso...) usano quella della posa simile; quando non parla aspetta
a braccia conserte. Le 16 di Mercante vengono da lì; le altre 25 sono state fatte partendo da `kling/<posa>_verde.jpg`
(`tools/verde_kling.py`, la posa su sfondo verde nella stessa posizione) con Kling 2.5 a 720p, 5 secondi, e scontornate
con `tools/scontorna_kling.py video.mp4 web/avatar/anim/<posa>.webp`. Le
animazioni si scaricano in sottofondo dopo l'avvio: finché non sono pronte si vede la posa ferma. È un'immagine
della pagina sopra il gioco, messa dove Godot tiene il posto del commentatore.

## La pagina iniziale

All'apertura la TV mostra una pagina a tutto schermo: a sinistra QR, codice e giocatori; a destra due fasce
orizzontali, **la pista** (versione, lunghezza, corsie, tipo di curve, siepi, con l'**anteprima** vista dall'alto,
**Un'altra pista** e le carte del mazzo) e **le regole della casa** (posta, corsa al dado o quiz, puntate, effetto
multiplo, cavallo davanti, velocità, e i tasti schermo intero, voce, musica, effetti e ritratti) con a destra,
uno sopra l'altro, **RIPRENDI LA CORSA** (se ce n'è una interrotta) e **NUOVA CORSA!**. Il titolo e la colonna dei
tasti a sinistra compaiono solo durante la partita. Ogni scelta è un'illustrazione da toccare (disegnate da
`tools/illustrazioni_menu.py`). Le **curve** si scelgono: a sorpresa, una da 180, due da 90, miste (90 e due da 45)
o quattro da 45. La **posta** si sceglie tra i valori pronti oppure scrivendo la cifra (o con + e -).

## Siepi, sorpasso e giocatori finti

- **Siepi sulla pista** (versione a carte): nessuna, poche (una strettoia su un lato), normali (una per lato) o molte
  (due per lato). Ogni siepe chiude una corsia a caso (interna, centrale o esterna) per un tratto di rettilineo, ma
  mai l'ultima fila prima di una curva: l'ingresso delle curve resta sempre libero.
- **Corsie**: tre, oppure quattro con una corsia interna in più, che nelle curve ha una casella sola per mezza curva.
- **Cavallo davanti** (effetto di sorpasso): supera **solo il primo** cavallo davanti, oppure **tutta la fila** di
  cavalli attaccati sulla sua corsia (cambiare corsia diventa una strategia).
- Sui rettilinei a ogni passo si può cambiare corsia, anche più volte nella stessa mossa; nelle curve no.
- I giocatori finti giocano con una strategia: spingono avanti i cavalli su cui hanno puntato, mandano indietro
  quelli degli altri quando il dado lo permette, li fanno finire sulle carte cattive (azzoppato compreso) o li fanno
  avanzare il meno possibile, e scelgono gli effetti (sorpasso, riattivazione, riposo) a proprio favore.

## Quiz sul film

Opzione **Corsa al dado: quiz sul film** nella sala d'attesa: al posto della corsa al dado (anche quella del "?")
compare una domanda sulla TV e su tutti i telefoni. Chi risponde giusto per primo sceglie: muovere un cavallo attivo
di 1, 2 o 3 caselle (secondo la difficoltà della domanda), far superare a un cavallo attivo quello che ha davanti
(il cavallo mosso o fatto superare poi si disattiva, come in una mossa normale), risvegliare un cavallo disattivo o
mandarne a riposare uno attivo. Chi sbaglia non può più rispondere a quella domanda; dopo 30 secondi (o con
"Decidi tu") non vince nessuno.

Le domande sono in `data/quiz.json` (269: 89 sul film, le altre su ippica, cavalli, cinema italiano, Roma, anni
Settanta e Natale), generate da `tools/domande_quiz.py`, dove si possono correggere o aggiungere. Non si ripetono
finché non sono uscite tutte, anche da una serata all'altra.

## Puntate libere

Opzione **Puntate** nella sala d'attesa: al posto delle pile di talloncini ogni giocatore distribuisce dal telefono
le sue **10 quote** sui cavalli che vuole (anche tutte su uno). A fine corsa tutto il montepremi si divide per il
numero di quote puntate sul cavallo vincente, e ognuno prende in proporzione alle sue quote.

## Il telefono

- In alto a sinistra il ritratto (o il selfie) accanto al titolo, sotto "Nome (Personaggio)".
- Entrando (e nella sala d'attesa) si può **fare un selfie** che sostituisce il ritratto del personaggio, sul
  telefono e sulla TV; "Usa il personaggio" torna all'immagine del film.
- Durante la corsa c'è un'unica schermata fissa, senza scorrere: sopra commentatore e riquadro giallo (cosa succede
  o cosa fare), in basso sempre gli otto cavalli in due file da quattro con il pulsante delle tue quote; cambia solo
  la parte centrale (tiro del dado, corsa al dado, pista con la scelta delle caselle). Quando bisogna muovere un
  cavallo, quelli che non si possono scegliere diventano grigi.
- Con il telefono in orizzontale i cavalli vanno in due colonne a sinistra, le informazioni restano sopra e il
  contesto sta a destra; anche la pista gira e si corre da sinistra a destra. Nelle curve c'è la scritta CURVA.
- Gli otto cavalli sono sempre visibili (grigi quelli Disattivi); il pulsante **I tuoi talloncini** mostra (e
  nasconde) sui cavalli il cerchio rosso con le tue quote, senza aprire riquadri.
- Sotto i cavalli il pulsante **Tira il dado**. Per muovere si tocca un cavallo: compare il pezzo di pista in
  verticale (si va verso l'alto, corsia interna a sinistra) con le caselle dove può arrivare e, accanto, i token o
  le carte della colonna; la TV intanto inquadra quel cavallo. In alto la pista con le carte accanto, sotto solo i
  cavalli che si possono muovere, con le tue quote: si tocca un cavallo per guardarlo e poi direttamente la casella
  d'arrivo (o ARRIVO) per muoverlo.
- Quando tocca a te il telefono suona e lo schermo lampeggia; sui telefoni Android vibra anche (su iPhone le
  pagine web non possono far vibrare il telefono).

## Comandi sulla TV

In alto a sinistra: **Schermo intero**, **Voce sì/no**, **Musica sì/no** (la sigla del film in loop, che si abbassa
quando parla il cronista), **Torna al menu** (durante la corsa, con conferma: la corsa resta salvata all'ultimo turno e dal menu si riprende con RIPRENDI), **Effetti sì/no** (galoppo, nitriti, folla che esulta quando un cavallo passa in testa
o fa tre o più caselle e all'arrivo, qualche nitrito ogni tanto, tonfo del cavallo azzoppato; sono suoni sintetizzati da `tools/sintesi_effetti.py`), **Ritratti: a destra / in basso** (cambia al volo la disposizione dello schermo), **Decidi tu** (se qualcuno si è addormentato: la TV
sceglie al suo posto; lo fa comunque da sola dopo 90 secondi, 25 nella corsa al dado). Se la TV si ricarica,
nella sala d'attesa compare **Riprendi la corsa interrotta** accanto a **Nuova corsa!**: si riparte dall'ultimo
turno con la stanza e i telefoni di prima, oppure si ricomincia da capo. Ogni volta che si apre la TV la stanza ha
un **codice nuovo**: i telefoni della volta precedente restano fuori.

## Consigli per la serata

- iPad: Safari, *Condividi*, *Aggiungi alla schermata Home*, poi AirPlay o cavo HDMI sulla TV, volume alto.
  Il tocco su *Apri l'ippodromo* attiva la voce e i suoni.
- Voce del cronista: è quella del dispositivo. Sull'iPad conviene scaricare una voce italiana *Premium* o
  *Avanzata* (Impostazioni, Accessibilità, Contenuti letti ad alta voce, Voci, Italiano).
- Tutti i telefoni devono essere online (Wi-Fi o dati). I soldi sono veri solo alla fine: il saldo della
  serata dice chi deve mettere e chi ritirare.

## Per chi lo sviluppa

- `scripts/` - Godot 4.7 (gl_compatibility): `motore.gd` le regole (senza grafica), `pista.gd` le caselle e i
  collegamenti, `ippodromo.gd` il mondo 3D, `cavallo3d.gd` + `shaders/cavallo.gdshader` il cavallo animato
  (zampe, testa alta o bassa, coda: tutto nel vertex shader, senza scheletro), `interfaccia.gd` l'interfaccia,
  `vista.gd` le animazioni chieste dal motore, `main.gd` la TV, `rete.gd` il ponte con la pagina web.
- `web/` - la pagina della TV (`shell.html`, usata da Godot come modello), il ponte `js/ponte.js`, la pagina
  dei telefoni (`telefono.html`, `js/telefono.js`, `css/telefono.css`), `js/rete.js` (Firebase o rete locale)
  e `js/suoni.js` (suoni sintetizzati e voce).
- `assets/` - il cavallo (dal file `Horse.stl`, alleggerito), le icone dei token ritagliate dalla foto dei
  token, le pose dell'avatar, il titolo, i font Bangers e Barlow Condensed.
- **Firebase**: progetto condiviso della ludoteca, radice `febbre/rooms/<CODICE>`. Le regole sono in
  `firebase/database.rules.json`: il blocco `"febbre"` va aggiunto accanto agli altri giochi nella console
  (Realtime Database, Regole). I talloncini di ogni giocatore stanno in `segreti/<uid>`, leggibili solo da
  lui e dalla TV.
- Prove:
  - `godot --headless --path . -s tests/sim.gd -- 200` - 200 corse automatiche, controlla le regole;
  - `tools/costruisci_web.sh` - esporta in `build/web` (TV + telefoni);
  - `node tests/browser.mjs build/web /tmp/prova 3 600` - TV e 3 telefoni nel browser con la rete locale;
  - parametri della TV: `?bot=3` giocatori finti, `?auto=1` parte e va avanti da sola, `?veloce=4`,
    `?rete=locale` (telefoni nello stesso browser, senza Firebase);
  - `python3 tools/controlla_glifi.py` - nessun carattere fuori dai font.
- **Pubblicazione**: solo su richiesta, con *Actions, Pubblica, Run workflow* oppure con un commit che contiene
  `[pubblica]`. Con i segreti `CLOUDFLARE_API_TOKEN` e `CLOUDFLARE_ACCOUNT_ID` va anche sulla ludoteca privata.
