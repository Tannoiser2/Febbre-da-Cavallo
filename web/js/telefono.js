// Il telefono del giocatore: entra nella stanza, sceglie la pila, tira il dado, sceglie cavalli e caselle.
// Sono attivi solo i pulsanti delle scelte valide (li decide la TV).
import { creaRete, RADICE } from './rete.js';
import { sbloccaAudio, suona } from './suoni.js';

const q = new URLSearchParams(location.search);
const app = document.getElementById('app');
let rete = null;
let codice = (q.get('s') || '').toUpperCase().replace(/[^A-Z]/g, '');
let uid = '';
let nome = localStorage.getItem('fdc_nome') || '';
let S = null;          // stato pubblico mandato dalla TV
let mio = null;        // i miei talloncini
let inviato = -1;      // id della domanda a cui ho già risposto
let mostraTal = false;
let ultimaDomanda = -1;
let festeggiato = -1;
let pieno = false;   // schermata unica della corsa, alta quanto il telefono
let puntate = [0, 0, 0, 0, 0, 0, 0, 0];
let puntatePer = -1;
let puntateInviate = '';
let corsaPuntate = null;   // se la TV ripete la domanda (altri stanno ancora puntando) le si rimanda da sole
// 8 caratteri, uno per cavallo (A = 10): le regole di Firebase accettano risposte di al massimo 12 caratteri
const codicePuntate = (q) => q.map((x) => (x >= 10 ? 'A' : String(x))).join('');

function esc(s) { return String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])); }
function euro(x) {
  if (!x || x <= 0) return '0 euro';
  const c = Math.round(x * 100);
  return c % 100 === 0 ? `${c / 100} euro` : `${Math.floor(c / 100)},${String(c % 100).padStart(2, '0')} euro`;
}
// In alto a sinistra il ritratto (o il selfie) accanto al titolo; sotto il nome, che arriva già dalla TV
// come "Nome (Personaggio)"
function testata() {
  const io = S?.giocatori?.find((g) => g.uid === uid);
  const rit = io?.ritratto || ritratto || '';
  const src = foto || (rit ? `img/ritratti/${esc(rit)}.webp` : '');
  // dalla TV il nome arriva già come "Nome (Personaggio)"; se manca il personaggio lo aggiungo
  const base = io ? String(io.nome).split(' (')[0] : nome;
  const pers = (io && String(io.nome).includes(' (')) ? String(io.nome).split(' (')[1].replace(/\)$/, '') : (RITRATTI.find((x) => x[0] === rit)?.[1] || '');
  const chi = base;
  return `<div class="testata"><div class="riga1">${src && (io || foto) ? `<img class="mio-ritratto" src="${src}" alt="">` : ''}
    <img class="titolo" src="img/titolo.webp" alt="Febbre da Cavallo"></div>
    ${chi && io ? `<div class="io"><span class="nome">${esc(chi)}${pers ? ` <small>(${esc(pers)})</small>` : ''}</span>${codice ? `<span class="stanza">${esc(codice)}</span>` : ''}</div>` : ''}</div>`;
}

// ------------------------------------------------------------------ selfie al posto del personaggio
let foto = localStorage.getItem('fdc_foto') || '';
function scattaSelfie(fatto) {
  const inp = document.createElement('input');
  inp.type = 'file';
  inp.accept = 'image/*';
  inp.setAttribute('capture', 'user');
  inp.onchange = () => {
    const f = inp.files && inp.files[0];
    if (!f) return;
    const img = new Image();
    img.onload = () => {
      // quadrato centrato, 192 pixel, JPEG leggero (passa da Firebase)
      const L = 192, c = document.createElement('canvas');
      c.width = L; c.height = L;
      const lato = Math.min(img.width, img.height);
      c.getContext('2d').drawImage(img, (img.width - lato) / 2, (img.height - lato) / 2, lato, lato, 0, 0, L, L);
      foto = c.toDataURL('image/jpeg', 0.72);
      try { localStorage.setItem('fdc_foto', foto); } catch (e) { /* ok */ }
      URL.revokeObjectURL(img.src);
      fatto();
    };
    img.src = URL.createObjectURL(f);
  };
  inp.click();
}
function togliSelfie() { foto = ''; try { localStorage.removeItem('fdc_foto'); } catch (e) { /* ok */ } }
async function mandaFoto() {
  try { await rete.set(`${RADICE}/${codice}/giocatori/${uid}/foto`, foto || ''); } catch (e) { avviso('Non sono riuscito a mandare la foto'); }
}
function tastiSelfie() {
  return `<div class="selfie">${foto ? `<img src="${foto}" alt="">` : ''}
    <button class="tasto-tal" id="selfie">${foto ? 'Rifai il selfie' : 'Fai un selfie al posto del personaggio'}</button>
    ${foto ? '<button class="tasto-tal grigio" id="noselfie">Usa il personaggio</button>' : ''}</div>`;
}

// ------------------------------------------------------------------ ingresso
function schermataCodice(msg = '') {
  app.innerHTML = `${testata()}<div class="box"><h2>Entra all'ippodromo</h2>
    <p>Scrivi il codice di 4 lettere che vedi sulla TV.</p>
    <input id="cod" maxlength="4" placeholder="CODICE" autocapitalize="characters" autocomplete="off">
    <button class="verde" id="vai">ENTRA</button>${msg ? `<p class="piccolo">${esc(msg)}</p>` : ''}</div>
    <div class="box"><h2>Sei la TV?</h2><p>Apri l'ippodromo sull'iPad o sul computer collegato al televisore.</p>
    <a class="bottone" href="./${q.get('rete') ? '?rete=' + esc(q.get('rete')) : ''}">APRI LA TV</a></div>`;
  const i = app.querySelector('#cod');
  const vai = () => {
    const c = i.value.toUpperCase().replace(/[^A-Z]/g, '');
    if (c.length === 4) location.search = '?s=' + c + (q.get('rete') ? '&rete=' + q.get('rete') : '');
  };
  app.querySelector('#vai').onclick = vai;
  i.onkeydown = (e) => { if (e.key === 'Enter') vai(); };
}

const RITRATTI = [['mandrake', 'Mandrake'], ['pomata', 'Pomata'], ['felice', 'Felice'], ['gabriella', 'Gabriella'],
  ['giuliana', 'Giuliana'], ['mafalda', 'Mafalda'], ['avvocato', 'Avvocato De Marchis'], ['giudice', 'Giudice'],
  ['manzotin', 'Manzotin'], ['ventresca', 'Ventresca']];
let ritratto = localStorage.getItem('fdc_ritratto') || '';
let presiRitratti = {};

function schermataNome() {
  app.innerHTML = `${testata()}<div class="box"><h2>Come ti chiami?</h2>
    <p>Il nome comparirà sulla TV.</p>
    <input id="nome" maxlength="14" placeholder="Il tuo nome" value="${esc(nome)}" autocomplete="off">
    <h2>Chi sei nel film?</h2><div class="ritratti" id="ritratti"></div>
    <div id="zselfie">${tastiSelfie()}</div>
    <button class="verde grande" id="entra">ENTRA</button></div>`;
  const zs = app.querySelector('#zselfie');
  const legaSelfie = () => {
    zs.innerHTML = tastiSelfie();
    zs.querySelector('#selfie').onclick = () => scattaSelfie(legaSelfie);
    const no = zs.querySelector('#noselfie');
    if (no) no.onclick = () => { togliSelfie(); legaSelfie(); };
  };
  legaSelfie();
  const i = app.querySelector('#nome');
  const griglia = app.querySelector('#ritratti');
  const disegnaRitratti = () => {
    if (!ritratto || presiRitratti[ritratto]) ritratto = (RITRATTI.find(([id]) => !presiRitratti[id]) || [''])[0];
    griglia.innerHTML = RITRATTI.map(([id, n]) => `<button class="ritratto ${id === ritratto ? 'scelto' : ''}" data-r="${id}" ${presiRitratti[id] ? 'disabled' : ''}>
      <img src="img/ritratti/${id}.webp" alt=""><span>${esc(n)}</span></button>`).join('');
    griglia.querySelectorAll('[data-r]').forEach((b) => { b.onclick = () => { ritratto = b.dataset.r; disegnaRitratti(); }; });
  };
  disegnaRitratti();
  const stacca = rete.on(`${RADICE}/${codice}/stato`, (v) => {
    let st = null;
    try { st = v ? JSON.parse(v) : null; } catch (e) { st = null; }
    presiRitratti = {};
    for (const g of st?.giocatori || []) if (g.uid !== uid && g.ritratto) presiRitratti[g.ritratto] = true;
    disegnaRitratti();
  });
  const entra = async () => {
    const n = i.value.trim().slice(0, 14);
    if (!n) { i.focus(); return; }
    sbloccaAudio();
    nome = n;
    localStorage.setItem('fdc_nome', n);
    localStorage.setItem('fdc_ritratto', ritratto);
    try { stacca?.(); } catch (e) { /* ok */ }
    await rete.set(`${RADICE}/${codice}/giocatori/${uid}`, { nome: n, ritratto, foto: foto || '', t: Date.now() });
    localStorage.setItem('fdc_stanza_' + codice, '1');
    ascolta();
  };
  app.querySelector('#entra').onclick = entra;
  i.onkeydown = (e) => { if (e.key === 'Enter') entra(); };
}

let inAscolto = false;
function ascolta() {
  if (inAscolto) return;
  inAscolto = true;
  try { navigator.wakeLock?.request('screen'); } catch (e) { /* ok */ }
  rete.on(`${RADICE}/${codice}/stato`, (v) => {
    try { S = v ? JSON.parse(v) : null; } catch (e) { S = null; }
    disegna();
  });
  rete.on(`${RADICE}/${codice}/segreti/${uid}`, (v) => {
    try { mio = v ? JSON.parse(v) : null; } catch (e) { mio = null; }
    disegna();
  });
  disegna();
}

// ------------------------------------------------------------------ disegno
function cronista(fisso = false) {
  if (fisso) return `<div class="cronista fisso"><img src="img/avatar/saluta.webp" alt=""><div class="fumetto">${esc(S?.frase || '')}</div></div>`;
  if (!S?.frase) return '';
  return `<div class="cronista"><img src="img/avatar/saluta.webp" alt=""><div class="fumetto">${esc(S.frase)}</div></div>`;
}

function mieQuote() {
  const val = {};
  if (mio?.talloncini) for (const t of mio.talloncini) val[t.c] = (val[t.c] || 0) + t.q;
  return val;
}

// I talloncini stanno in un box chiuso: si apre e si chiude toccandolo
function talloncini(vincitore = -1) {
  if (!mio || mio.pila < 0) return '';
  const gruppi = {};
  for (const x of mio.talloncini) {
    if (!gruppi[x.c]) gruppi[x.c] = { c: x.c, nome: x.nome, col: x.col, q: [] };
    gruppi[x.c].q.push(x.q);
  }
  const ord = Object.values(gruppi).sort((a, b) => b.q.reduce((s, v) => s + v, 0) - a.q.reduce((s, v) => s + v, 0));
  const t = ord.map((g) => `<div class="tal ${g.c === vincitore ? 'vince' : ''}" style="background:${esc(g.col)}">
    <b>${g.q.reduce((s, v) => s + v, 0)}</b>${esc(g.nome)}${g.q.length > 1 ? `<small>${g.q.join(' + ')}</small>` : ''}</div>`).join('');
  return `<div class="box tallbox"><h2>${S?.cfg?.libera ? 'Le tue quote' : `I tuoi talloncini (pila ${esc(mio.lettera)})`}</h2>
    <div class="talloncini">${t}</div></div>`;
}

// I cavalli sono sempre visibili: si possono toccare solo quando si deve scegliere un cavallo.
// Per muovere: il primo tocco mostra dove può andare (e la TV lo inquadra), poi si conferma con MUOVI
let anteprima = -1;
let anteprimaPer = -1;
function guarda(k) {
  anteprima = k;
  const d = S?.domanda;
  if (d) rete.push(`${RADICE}/${codice}/azioni`, { da: uid, p: d.id, k: String(k), g: 1, t: Date.now() }).catch(() => {});
}
function cavalli(d) {
  if (!S?.cavalli) return '';
  const val = mieQuote();
  const haQuote = mio && mio.pila >= 0;
  const attiva = d && d.tipo === 'cavallo' && inviato !== d.id;
  const scelta = attiva ? Object.fromEntries(d.opzioni.map((o) => [o.k, o.ok])) : null;
  const conAnteprima = attiva && d.anteprime;
  if (!attiva || anteprimaPer !== d.id) {
    anteprima = -1;
    anteprimaPer = attiva ? d.id : -1;
    // si parte già guardando il primo cavallo che si può muovere
    if (conAnteprima) { const primo = d.opzioni.find((o) => o.ok); if (primo) guarda(Number(primo.k)); }
  }
  // in basso sempre gli otto cavalli, due file da quattro: quando bisogna sceglierne uno,
  // quelli che non si possono muovere diventano grigi
  const bottone = (c) => {
    const ok = scelta ? !!scelta[c.id] : false;
    const k = conAnteprima ? `data-a="${c.id}"` : `data-k="${c.id}"`;
    const cls = ['cavallo', 'otto', c.attivo ? '' : 'riposa', scelta ? (ok ? 'valido' : 'spento') : '', anteprima === c.id ? 'scelto' : ''].join(' ');
    return `<button class="${cls}" ${ok ? k : 'disabled'} style="border-color:${esc(c.col)};--col:${esc(c.col)}">
      <span class="col" style="background:${esc(c.col)}"></span><span class="nc">${esc(c.nome)}</span>
      <small>${c.zoppo ? 'azzoppato' : (c.attivo ? '' : 'disattivo')}</small>
      ${(mostraTal || scelta) && val[c.id] ? `<span class="quote">${val[c.id]}</span>` : ''}</button>`;
  };
  const tasto = haQuote ? `<button class="tasto-tal ${mostraTal ? 'acceso' : ''}" id="mostra">${mostraTal ? 'Nascondi le tue quote' : (S.cfg?.libera ? 'Le tue quote' : 'I tuoi talloncini')}</button>`
    : '<div class="tasto-tal vuoto"></div>';
  return `<div class="cavalli otto">${S.cavalli.map(bottone).join('')}</div>${tasto}`;
}

// Pezzo di pista in verticale (si va verso l'alto, corsia interna a sinistra), con i cavalli,
// le caselle dove si può arrivare (numerate) e accanto i token o le carte della colonna
function mappa(m, tocca = true, cav = null) {
  const chiave = (k) => (cav == null ? String(k) : `${cav}:${k}`);
  if (!m) return '';
  // in orizzontale la pista gira: si corre da sinistra a destra, corsia interna in alto
  const oriz = orizzontale();
  // corsie: 3, oppure 4 con la corsia interna in più (più strette, così la pista occupa lo stesso spazio)
  const NL = m.nl || 3;
  const LANE = Math.round(228 / NL), PAD = 10, SIDE = oriz ? 130 : 200, W = PAD * 2 + LANE * NL + SIDE;
  // testi e immagini in orizzontale vanno raddrizzati (il disegno è ruotato di 90 gradi)
  const dritto = (cx, cy) => (oriz ? ` transform="rotate(-90 ${cx} ${cy})"` : '');
  const span = Math.max(1, m.hi - m.lo);
  const sc = Math.min(30, Math.max(14, 560 / span));
  const H = Math.round(span * sc + 2 * PAD);
  const Y = (v) => PAD + (m.hi - v) * sc;
  const HT = H + (m.arrivo ? 40 : 0);
  let svg = `<svg class="mappa ${oriz ? 'oriz' : ''}" viewBox="0 0 ${oriz ? HT : W} ${oriz ? W : HT}" xmlns="http://www.w3.org/2000/svg">
    ${oriz ? `<g transform="translate(${HT},0) rotate(90)">` : '<g>'}
    <rect x="0" y="0" width="${W}" height="${H + (m.arrivo ? 40 : 0)}" rx="12" fill="#2f8f3f"/>
    <rect x="${PAD - 5}" y="0" width="${LANE * NL + 10}" height="${H + (m.arrivo ? 40 : 0)}" fill="#1d7a4a"/>`;
  if (m.arrivo) svg += `<rect x="${PAD}" y="4" width="${LANE * NL}" height="30" fill="#fff" stroke="#ff2d55" stroke-width="4" ${tocca ? `data-k="${chiave(-2)}"` : ''}/><text x="${PAD + LANE * NL / 2}" y="28" text-anchor="middle" font-family="Bangers" font-size="26" fill="#b8202a" pointer-events="none">ARRIVO</text>`;
  const off = m.arrivo ? 40 : 0;
  const toks = {};
  let sopra = '';
  const curve = [];
  for (const c of m.celle) {
    const x = PAD + c.l * LANE, y = Y(c.b) + off, h = (c.b - c.a) * sc;
    const scelta = c.n != null;
    svg += `<rect x="${x + 2}" y="${y + 2}" width="${LANE - 4}" height="${Math.max(2, h - 4)}" rx="5"
      fill="${scelta ? '#ffe36b' : (c.c ? '#f6d978' : '#ebc248')}" stroke="${scelta ? '#ff2d55' : '#1d7a4a'}" stroke-width="${scelta ? 5 : 1.5}"
      ${scelta && tocca ? `data-k="${chiave(c.k)}"` : ''}/>`;
    if (c.tok != null && c.tok !== false) toks[Math.round((c.a + c.b) * 5)] = { tok: c.tok, y: y + h / 2 };
    if (c.c) curve.push([c.a, c.b]);
    if (c.cav) sopra += `<circle cx="${x + LANE / 2}" cy="${y + h / 2}" r="17" fill="${c.cav}" stroke="${c.io ? '#fff' : '#000'}" stroke-width="${c.io ? 5 : 2}" pointer-events="none"/>`;
    if (scelta) sopra += `<text x="${x + LANE / 2}" y="${y + h / 2}" text-anchor="middle" dominant-baseline="central" font-family="Bangers" font-size="34" fill="#b0002a" pointer-events="none"${dritto(x + LANE / 2, y + h / 2)}>${c.n}</text>`;
  }
  svg += sopra;
  // un token o una carta per colonna, sul prato a destra della pista
  const visti = [];
  for (const t of Object.values(toks)) {
    if (visti.some((v) => Math.abs(v - t.y) < (oriz ? 160 : 70))) continue;
    visti.push(t.y);
    const xs = PAD * 2 + LANE * NL + 4;
    const cx = PAD * 2 + LANE * NL + SIDE / 2;
    if (typeof t.tok === 'number') {
      // della carta si vede la parte di sotto, come sulla pista
      const wi = oriz ? 154 : SIDE - 8, hi = wi * 0.48;
      svg += `<image href="img/carte/s${String(t.tok + 1).padStart(2, '0')}.webp" x="${cx - wi / 2}" y="${oriz ? t.y - hi / 2 : t.y - 34}" width="${wi}" height="${hi}" preserveAspectRatio="xMidYMid meet" pointer-events="none"${dritto(cx, t.y)}/>`;
    } else {
      const li = oriz ? 96 : 100;
      svg += `<image href="img/token/${esc(t.tok)}.webp" x="${cx - li / 2}" y="${oriz ? t.y - li / 2 : t.y - 50}" width="${li}" height="${li}" pointer-events="none"${dritto(cx, t.y)}/>`;
    }
  }
  // la curva: un riquadro centrato con la scritta CURVA in verticale lungo tutte le sue caselle
  curve.sort((p, q) => p[0] - q[0]);
  const tratti = [];
  for (const [a, b] of curve) {
    const u = tratti[tratti.length - 1];
    if (u && a <= u[1] + 0.01) u[1] = Math.max(u[1], b); else tratti.push([a, b]);
  }
  for (const [a, b] of tratti) {
    const y1 = Y(b) + off, y2 = Y(a) + off, hh = y2 - y1;
    if (hh < 40) continue;
    // fuori dalla pista, nella colonna delle carte (in curva le carte non ci sono)
    const cx = PAD * 2 + LANE * NL + SIDE / 2, cy = (y1 + y2) / 2, bw = 40, bh = hh - 10;
    const fs = Math.min(30, bh / 4.2);
    svg += `<rect x="${cx - bw / 2}" y="${cy - bh / 2}" width="${bw}" height="${bh}" rx="8" fill="#fffdf6" stroke="#6b4a2a" stroke-width="2" pointer-events="none"/>
      <text x="${cx}" y="${cy}" transform="rotate(-90 ${cx} ${cy})" text-anchor="middle" dominant-baseline="central" font-family="Bangers" font-size="${fs}" letter-spacing="${fs * 0.35}" fill="#6b4a2a" pointer-events="none">CURVA</text>`;
  }
  svg += `</g></svg>`;
  return svg;
}

function orizzontale() {
  return matchMedia('(orientation: landscape) and (max-height: 600px)').matches;
}
let _eraOriz = null;
addEventListener('resize', () => {
  const o = orizzontale();
  if (o !== _eraOriz) { _eraOriz = o; if (S) disegna(); }
});

// Corsa al dado: a tutto schermo, finché non sono stati presi tutti i dadi
function corsaDado(d) {
  const dc = S?.dadi_corsa || [];
  if (!S?.in_corsa_dado || !dc.length || dc.every((x) => x.chi)) return '';
  const mia = d && d.tipo === 'prendi' && inviato !== d.id;
  const preso = dc.find((x) => x.chi === S.giocatori.find((g) => g.uid === uid)?.nome);
  return `<div class="corsadado">${pieno ? '' : '<h1>CORSA AL DADO!</h1>'}<p>${mia ? 'Tocca un dado, presto!' : (preso ? 'Hai preso il tuo dado!' : 'Aspetta...')}</p>
    <div class="dadi">${dc.map((x, i) => {
      const libero = !x.chi && mia;
      return `<div class="dadobox"><button class="dado ${x.e ? 'doppio' : ''}" ${libero ? `data-k="${i}"` : 'disabled'}>${x.e ? `+${x.n}<br>-${x.n}` : '+' + esc(x.n)}${x.v ? '<span class="pv"></span>' : ''}</button>
        <div class="chi">${esc(x.chi || '')}</div></div>`;
    }).join('')}</div></div>`;
}

function domanda() {
  const d = S?.domanda;
  if (!d || !d.per || !d.per.includes(uid)) return '';
  if (d.tipo === 'prendi') return '';
  // una corsa nuova: puntate da rifare
  if (d.tipo === 'puntate' && corsaPuntate !== S.corsa) { corsaPuntate = S.corsa; puntateInviate = ''; puntatePer = -1; }
  if (d.tipo === 'puntate' && puntateInviate && inviato !== d.id) setTimeout(() => rispondi(puntateInviate), 0);
  if (inviato === d.id) return `<div class="box"><div class="inviato">Fatto! Guarda la TV...</div></div>`;
  return `<div class="box domanda"><h2>${esc(d.titolo)}</h2>${d.sotto ? `<p>${esc(d.sotto)}</p>` : ''}${corpoDomanda(d)}</div>`;
}

// Il contenuto della domanda (pulsanti, scelte, pista) senza il titolo
function corpoDomanda(d) {
  let corpo = '';
  const op = d.opzioni || [];
  if (d.tipo === 'quiz') {
    corpo = quizCentro(S.quiz && S.quiz.d ? S.quiz : { d: d.titolo, r: op.map((o) => o.t), giusta: -1 }, true);
  } else if (d.tipo === 'tira') {
    corpo = `<button class="verde grande" data-k="tira">TIRA IL DADO!</button>`;
  } else if (d.tipo === 'cavallo') {
    corpo = '';
  } else if (d.tipo === 'casella') {
    corpo = d.mappa ? mappa(d.mappa) : `<div class="scelte">${op.map((o) => `<button class="casella" data-k="${esc(o.k)}">
      <span class="num">${esc(o.t)}</span><small>${esc(o.s || '')}</small></button>`).join('')}</div>`;
  } else if (d.tipo === 'prendi') {
    corpo = `<div class="dadi">${op.map((o) => `<button class="dado ${o.e ? 'doppio' : ''}" data-k="${esc(o.k)}" ${o.ok ? '' : 'disabled'}>${o.e ? `+${o.n}<br>-${o.n}` : '+' + esc(o.n)}${o.v ? '<span class="pv"></span>' : ''}</button>`).join('')}</div>
      <p class="piccolo">Il pallino verde fa pescare un token; con +N -N puoi anche tornare indietro.</p>`;
  } else if (d.tipo === 'puntate') {
    if (puntatePer < 0) { puntatePer = d.id; puntate = [0, 0, 0, 0, 0, 0, 0, 0]; }
    const tot = puntate.reduce((a, b) => a + b, 0);
    const resto = (d.quote || 10) - tot;
    corpo = `<div class="puntate">${op.map((o) => `<div class="riga-p" style="border-color:${esc(o.c)}">
      <div class="n"><span class="col" style="background:${esc(o.c)}"></span>${esc(o.t)}</div>
      <div class="pq"><button class="pm" data-p="${o.k}:-1" ${puntate[o.k] > 0 ? '' : 'disabled'}><span class="meno"></span></button>
      <span class="q">${puntate[o.k]}</span>
      <button class="pm" data-p="${o.k}:1" ${resto > 0 ? '' : 'disabled'}><span class="meno"></span><span class="meno su"></span></button></div></div>`).join('')}</div>
      <button class="verde grande" data-k="${codicePuntate(puntate)}" ${resto === 0 ? '' : 'disabled'}>${resto === 0 ? 'PUNTA!' : `Ancora ${resto} ${resto === 1 ? 'quota' : 'quote'}`}</button>`;
  } else if (d.tipo === 'pila') {
    corpo = `<div class="scelte quattro">${op.map((o) => `<button data-k="${esc(o.k)}" ${o.ok ? '' : 'disabled'}>${esc(o.t.replace('Pila ', ''))}</button>`).join('')}</div>`;
  } else {
    corpo = `<div class="scelte ${op.length === 2 ? 'due' : ''}">${op.map((o) => `<button data-k="${esc(o.k)}" ${o.ok ? '' : 'disabled'}>${esc(o.t)}</button>`).join('')}</div>`;
  }
  return corpo;
}

function risultato() {
  if (!S || (S.fase !== 'svela' && S.fase !== 'fine') || !S.risultati?.length) return '';
  const r = S.risultati.find((x) => x.uid === uid);
  const vinc = S.cavalli?.[S.vincitore];
  const titolo = vinc ? `<p>Ha vinto <b style="color:${esc(vinc.col)}">${esc(vinc.nome)}</b></p>` : '';
  if (!r) return '';
  const g = S.giocatori.find((x) => x.uid === uid);
  const saldo = g ? g.saldo : 0;
  const saldoTxt = S.cfg?.posta > 0 ? `<p class="piccolo">Saldo della serata: ${saldo >= 0 ? '+' : '-'}${euro(Math.abs(saldo))}</p>` : '';
  if (r.quote > 0) {
    if (festeggiato !== S.corsa) { festeggiato = S.corsa; suona('vittoria'); try { navigator.vibrate?.([200, 100, 200, 100, 400]); } catch (e) { /* ok */ } coriandoli(); }
    return `<div class="box vittoria"><img src="img/avatar/festeggia.webp" alt=""><h1>HAI VINTO!</h1>${titolo}
      <div class="premio">${S.cfg?.posta > 0 ? euro(r.premio) : r.quote + ' quote'}</div>
      <p>${r.quote} ${r.quote === 1 ? 'quota' : 'quote'} sul cavallo vincente</p>${saldoTxt}</div>`;
  }
  return `<div class="box peccato"><img src="img/avatar/triste.webp" alt=""><h1>Peccato...</h1>${titolo}
    <p>Nessun talloncino sul cavallo vincente. Sarà per la prossima!</p>${saldoTxt}</div>`;
}

// Schermata della corsa a blocchi di altezza fissa (i cavalli non si spostano mai):
// commentatore, riquadro giallo con cosa succede o cosa fare, cavalli, le tue quote, zona del dado.
// Quando si sceglie la mossa: niente commentatore, solo il riquadro giallo, la pista e i cavalli.
function gialla(titolo, sotto = '') {
  return `<div class="gialla"><div class="g1">${esc(titolo)}</div>${sotto ? `<div class="g2">${esc(sotto)}</div>` : ''}</div>`;
}
// Quiz: la domanda e le quattro risposte (si toccano solo quando si può rispondere)
const LIVELLI = ['', 'facile', 'media', 'difficile'];
function quizCentro(qz, attivo) {
  return `<div class="quiz"><div class="qd">${esc(qz.d)}</div><div class="qr">${(qz.r || []).map((t, i) => {
    const cls = qz.giusta >= 0 ? (i === qz.giusta ? 'giusta' : 'no') : '';
    return `<button class="${cls}" ${attivo && qz.giusta < 0 ? `data-k="${i}"` : 'disabled'}>${esc(t)}</button>`;
  }).join('')}</div></div>`;
}

function schermataCorsa(dd) {
  const fatto = dd && inviato === dd.id;
  const cd = corsaDado(dd);
  const qz = S.quiz && S.quiz.d && !(dd && dd.tipo !== 'quiz') ? S.quiz : null;
  // cavalli() va chiamato per primo: sceglie il cavallo da guardare sulla pista
  const sotto = cavalli(dd);
  let g, centro = '';
  if (qz && !cd) {
    const mio = dd && dd.tipo === 'quiz' && !fatto;
    const sbagliato = (qz.sbagliati_uid || []).includes(uid);
    const sotto = qz.giusta >= 0 ? (qz.vince ? `Ha indovinato ${qz.vince}!` : 'Nessuno ha indovinato.')
      : (mio ? 'Rispondi prima degli altri!' : (sbagliato ? 'Hai sbagliato: aspetta gli altri...' : 'Aspetta...'));
    g = gialla(`Quiz: domanda ${LIVELLI[qz.l] || ''} (+${qz.l})`, sotto);
    centro = quizCentro(qz, mio);
  } else if (cd) {
    g = gialla('Corsa al dado!', 'Il pallino verde fa pescare; con +N -N puoi anche tornare indietro. Chi prende per primo gioca per ultimo.');
    centro = cd;
  } else if (fatto) {
    g = gialla('Fatto!', 'Guarda la TV...');
  } else if (dd && dd.tipo === 'cavallo' && dd.anteprime) {
    g = gialla(dd.titolo, 'Scegli il cavallo qui sotto, poi tocca sulla pista la casella dove va.');
    if (anteprima >= 0) centro = `<div class="pistina">${mappa(dd.anteprime[String(anteprima)], true, anteprima)}</div>`;
  } else if (dd) {
    g = gialla(dd.titolo, dd.sotto || (dd.tipo === 'cavallo' ? 'Tocca uno dei cavalli illuminati qui sotto.' : (dd.tipo === 'casella' ? "Si va verso l'alto; a sinistra la corsia interna." : '')));
    centro = corpoDomanda(dd);
  } else if (S.di_turno === uid) g = gialla('Tocca a te!');
  else if (S.di_turno) g = gialla('Tocca a ' + (S.nome_turno || ''));
  else g = gialla(S.fase === 'svela' ? 'Arrivo!' : 'Si corre!');
  return `<div class="unica">${cronista(true)}${g}<div class="centro">${centro}</div>${sotto}</div>`;
}

function disegna() {
  if (!S) {
    app.innerHTML = `${testata()}<div class="box"><h2>Collegamento...</h2><p>Aspetto la TV dell'ippodromo.</p></div>`;
    return;
  }
  const io = S.giocatori?.find((g) => g.uid === uid);
  pieno = false;
  let h = testata();
  if (!io && S.fase === 'attesa') {
    h += `<div class="box"><h2>Un attimo...</h2><p>Sto entrando nella stanza ${esc(codice)}.</p></div>`;
  } else if (!io) {
    h += `<div class="box"><h2>Corsa già partita</h2><p>Questa corsa è già cominciata: potrai entrare alla prossima.</p></div>${cronista()}${cavalli(null)}`;
  } else if (S.fase === 'attesa') {
    h += `<div class="box"><h2>Sei dentro, ${esc(nome)}!</h2><p>Siete in ${S.giocatori.length}. Quando ci sono tutti, si parte dalla TV.</p>
      <p class="piccolo">Tieni il telefono acceso e il volume alto: quando tocca a te suona e lampeggia (e vibra, sui telefoni Android).</p>
      ${tastiSelfie()}</div>${cronista()}`;
  } else {
    const dd = S.domanda && S.domanda.per && S.domanda.per.includes(uid) ? S.domanda : null;
    const d = domanda();
    const ris = risultato();
    const cd = corsaDado(dd);
    const inCorsa = (S.fase === 'corsa' || S.fase === 'svela') && !ris;
    pieno = inCorsa;
    if (cd && !inCorsa) {
      h += cd;
    } else {
      if (inCorsa) {
        h += schermataCorsa(dd);
      } else {
      if (S.di_turno && S.di_turno !== uid && !d) h += `<div class="tocca">Tocca a ${esc(S.nome_turno)}</div>`;
      if (S.di_turno === uid && !d) h += `<div class="tocca">Tocca a te!</div>`;
      h += ris;
      const tira = dd && dd.tipo === 'tira';
      const conCavalli = (S.fase === 'corsa' || S.fase === 'svela') && !ris;
      if (!tira) h += d;
      h += cronista();
      if (S.fase === 'pile' && !d) h += `<div class="box"><p>${S.cfg?.libera ? 'Fatto! Gli altri stanno ancora puntando...' : 'Gli altri stanno scegliendo la pila...'}</p></div>`;
      if (conCavalli) h += cavalli(dd);
      if (tira) h += d;
      if (ris) h += talloncini(S.vincitore);
      }
    }
    if (dd && S.domanda.id !== ultimaDomanda) {
      ultimaDomanda = S.domanda.id;
      richiamo(S.domanda.tipo);
    }
  }
  app.classList.toggle('pieno', !!S && pieno);
  app.innerHTML = h;
  app.querySelectorAll('[data-k]').forEach((b) => {
    b.onclick = () => rispondi(b.getAttribute('data-k'));
  });
  app.querySelectorAll('[data-p]').forEach((b) => {
    b.onclick = () => {
      const [k, dlt] = b.getAttribute('data-p').split(':').map(Number);
      puntate[k] = Math.max(0, puntate[k] + dlt);
      suona('click');
      disegna();
    };
  });
  app.querySelectorAll('[data-a]').forEach((b) => {
    b.onclick = () => { guarda(Number(b.getAttribute('data-a'))); suona('click'); disegna(); };
  });
  // i titoli stanno su una riga: se non ci stanno si rimpiccioliscono
  app.querySelectorAll('.cronista.fisso .fumetto, .gialla .g2').forEach((el) => {
    let fs = parseFloat(getComputedStyle(el).fontSize);
    while (el.scrollHeight > el.clientHeight + 1 && fs > 11) { fs -= 1; el.style.fontSize = fs + 'px'; }
  });
  app.querySelectorAll('.domanda h2, .tocca, .gialla .g1, .cavallo.otto .nc').forEach((el) => {
    el.style.whiteSpace = 'nowrap';
    let fs = parseFloat(getComputedStyle(el).fontSize);
    const min = el.classList.contains("nc") ? 10 : 15;
    while (el.scrollWidth > el.clientWidth + 1 && fs > min) { fs -= 1; el.style.fontSize = fs + "px"; }
  });
  const bs = app.querySelector('#selfie');
  if (bs) bs.onclick = () => scattaSelfie(() => { mandaFoto(); disegna(); });
  const bn = app.querySelector('#noselfie');
  if (bn) bn.onclick = () => { togliSelfie(); mandaFoto(); disegna(); };
  const m = app.querySelector('#mostra');
  if (m) m.onclick = () => { mostraTal = !mostraTal; disegna(); };
}

// Quando tocca a te: vibrazione (Android), suono e lampo dello schermo (anche su iPhone, dove le pagine web non possono vibrare)
function richiamo(tipo) {
  try { navigator.vibrate?.(tipo === 'prendi' ? [80, 40, 80, 40, 80] : [200, 80, 200]); } catch (e) { /* ok */ }
  suona(tipo === 'prendi' ? 'preso' : 'ding');
  document.body.classList.remove('lampo');
  void document.body.offsetWidth;
  document.body.classList.add('lampo');
}

async function rispondi(k) {
  const d = S?.domanda;
  if (!d || inviato === d.id) return;
  if (d.tipo === 'puntate') puntateInviate = String(k);
  inviato = d.id;
  suona('click');
  disegna();
  try {
    await rete.push(`${RADICE}/${codice}/azioni`, { da: uid, p: d.id, k: String(k), t: Date.now() });
  } catch (e) {
    inviato = -1;
    avviso('Non sono riuscito a mandarlo, riprova');
    disegna();
  }
}

function avviso(t) {
  const a = document.createElement('div');
  a.className = 'avviso';
  a.textContent = t;
  document.body.appendChild(a);
  setTimeout(() => a.remove(), 2500);
}

function coriandoli() {
  const cv = document.createElement('canvas');
  cv.className = 'coriandoli';
  document.body.appendChild(cv);
  const W = (cv.width = innerWidth * devicePixelRatio), H = (cv.height = innerHeight * devicePixelRatio);
  const g = cv.getContext('2d');
  const col = ['#e63946', '#ffd166', '#06d6a0', '#118ab2', '#f15bb5', '#ffffff'];
  const p = Array.from({ length: 140 }, () => ({ x: Math.random() * W, y: -Math.random() * H * 0.6, vx: (Math.random() - 0.5) * 6,
    vy: 3 + Math.random() * 6, r: (4 + Math.random() * 7) * devicePixelRatio, a: Math.random() * 6, c: col[Math.floor(Math.random() * col.length)] }));
  const t0 = performance.now();
  (function passo(t) {
    g.clearRect(0, 0, W, H);
    for (const c of p) {
      c.x += c.vx; c.y += c.vy * devicePixelRatio; c.a += 0.1;
      g.save(); g.translate(c.x, c.y); g.rotate(c.a); g.fillStyle = c.c; g.fillRect(-c.r, -c.r / 2, c.r * 2, c.r); g.restore();
    }
    if (t - t0 < 4500) requestAnimationFrame(passo); else cv.remove();
  })(t0);
}

// ------------------------------------------------------------------ avvio
(async () => {
  if (codice.length !== 4) { schermataCodice(); return; }
  app.innerHTML = `${testata()}<div class="box"><h2>Collegamento...</h2></div>`;
  try {
    rete = creaRete();
    uid = await rete.init();
    const host = await rete.get(`${RADICE}/${codice}/host`);
    if (!host) { schermataCodice('La stanza ' + codice + ' non esiste: controlla il codice sulla TV.'); return; }
    const gia = await rete.get(`${RADICE}/${codice}/giocatori/${uid}`);
    if (gia && gia.nome) { nome = gia.nome; ascolta(); } else schermataNome();
  } catch (e) {
    console.error(e);
    app.innerHTML = `${testata()}<div class="box"><h2>Niente collegamento</h2><p>Controlla la connessione e riprova.</p>
      <p class="piccolo">${esc(e?.message || e)}</p><a class="bottone" href="${esc(location.href)}">RIPROVA</a></div>`;
  }
})();
