// Prova della schermata finale del telefono: una finta TV scrive lo stato di fine corsa.
// node tests/telefono_fine.mjs build/web /tmp/prova_tel
import { createRequire } from 'module';
import http from 'http';
import fs from 'fs';
import path from 'path';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PW || 'playwright');
const dir = path.resolve(process.argv[2] || 'build/web');
const out = path.resolve(process.argv[3] || '/tmp/prova_tel');
fs.mkdirSync(out, { recursive: true });
const tipi = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.ttf': 'font/ttf', '.woff2': 'font/woff2', '.webp': 'image/webp', '.png': 'image/png' };
const srv = http.createServer((req, res) => {
  const p = decodeURIComponent(req.url.split('?')[0]);
  const f = path.join(dir, p);
  if (!fs.existsSync(f) || fs.statSync(f).isDirectory()) { res.writeHead(200, { 'Content-Type': 'text/html' }); res.end('<html><body></body></html>'); return; }
  res.writeHead(200, { 'Content-Type': tipi[path.extname(f)] || 'application/octet-stream' });
  fs.createReadStream(f).pipe(res);
}).listen(8767);

const browser = await chromium.launch();
const ctx = await browser.newContext({ viewport: { width: 390, height: 844 } });
const tv = await ctx.newPage();
await tv.goto('http://localhost:8767/vuota.html?rete=locale');
await tv.addScriptTag({ type: 'module', content: `
  import { creaRete, RADICE } from '/js/rete.js';
  const r = creaRete(); await r.init(); await r.set(RADICE + '/PROV/host', r.uid);
  window.RADICE = RADICE; window.R = r;` });
await tv.waitForFunction(() => window.R, null, { timeout: 20000 });
const tel = [];
for (const n of ['Stefano']) {
  const p = await ctx.newPage();
  await p.goto('http://localhost:8767/telefono.html?s=PROV&rete=locale');
  // un finto selfie (cerchi colorati) già scattato
  await p.evaluate(() => { const c = document.createElement('canvas'); c.width = c.height = 192; const x = c.getContext('2d');
    x.fillStyle = '#3a6ea5'; x.fillRect(0, 0, 192, 192); x.fillStyle = '#f2c9a0'; x.beginPath(); x.arc(96, 90, 55, 0, 7); x.fill();
    localStorage.setItem('fdc_foto', c.toDataURL('image/jpeg', 0.7)); });
  await p.reload();
  await p.waitForSelector('#nome', { timeout: 20000 });
  await p.fill('#nome', n);
  await p.click('#entra');
  tel.push(p);
  await p.waitForTimeout(800);
}
await tv.waitForTimeout(1000);

const scena = async (S, nome, prima) => {
  await tv.evaluate(async (S) => {
    const R = window.R, RAD = window.RADICE;
    const g = await R.get(RAD + '/PROV/giocatori');
    const uids = Object.keys(g);
    const nomiC = ['King', 'Soldatino', 'Dartagnan', 'Apocalisse', 'Can Can', 'Piripicchio', "'O Sole Mio", 'Uragano'];
    const colori = ['#d62828', '#f2c200', '#1f5fd6', '#2a9d3f', '#8e44ad', '#f77f00', '#ff5fa2', '#2b2b2b'];
    S.cavalli = nomiC.map((n, i) => ({ id: i, nome: n, col: colori[i], attivo: i !== 3, zoppo: false, stato: i === 3 ? 'disattivo' : 'attivo' }));
    S.giocatori = uids.map((u) => ({ uid: u, nome: g[u].nome, ritratto: 'mandrake', saldo: -10 }));
    S.corsa = 1; S.cfg = Object.assign({ posta: 10 }, S.cfg || {});
    if (S.domanda && S.domanda.per === 'io') S.domanda.per = [uids[0]];
    const tal = [{ c: 2, nome: 'Dartagnan', col: colori[2], q: 3 }, { c: 5, nome: 'Piripicchio', col: colori[5], q: 2 }, { c: 0, nome: 'King', col: colori[0], q: 4 }, { c: 7, nome: 'Uragano', col: colori[7], q: 1 }];
    for (const u of uids) await R.set(RAD + '/PROV/segreti/' + u, JSON.stringify({ pila: 0, lettera: 'A', talloncini: tal }));
    await R.set(RAD + '/PROV/stato', JSON.stringify(S));
  }, S);
  await tv.waitForTimeout(1500);
  if (prima) { await prima(tel[0]); await tv.waitForTimeout(500); }
  await tel[0].screenshot({ path: `${out}/${nome}.png` });
};
await scena({ fase: 'corsa', di_turno: 'x', nome_turno: 'Nonna Lina', frase: 'Che corsa!', domanda: {} }, '1_corsa');
const y1 = await tel[0].evaluate(() => document.querySelector('.cavalli.otto').getBoundingClientRect().top);
await scena({ fase: 'corsa', di_turno: 'x', nome_turno: 'Nonna Lina', frase: "Signore e signori, che spettacolo! Dartagnan scatta all'esterno, King risponde, e la folla impazzisce sulle tribune dell'ippodromo di Tor di Valle!", domanda: {} }, '1b_frase_lunga');
const y2 = await tel[0].evaluate(() => document.querySelector('.cavalli.otto').getBoundingClientRect().top);
console.log('cavalli fermi:', y1, y2, y1 === y2 ? 'OK' : 'SI SPOSTANO');
await scena({ fase: 'corsa', di_turno: 'io', frase: 'Tocca a te, coraggio!', domanda: { id: 4, per: 'io', tipo: 'tira', titolo: 'Tira il dado!', opzioni: [] } }, '1c_tira');
const y3 = await tel[0].evaluate(() => document.querySelector('.cavalli.otto').getBoundingClientRect().top);
console.log('cavalli fermi col dado:', y3, y3 === y1 ? 'OK' : 'SI SPOSTANO');
await scena({ fase: 'corsa', di_turno: 'x', nome_turno: 'Nonna Lina', frase: 'Che corsa!', domanda: {} }, '2_quote', (p) => p.click('#mostra'));
await scena({ fase: 'corsa', in_corsa_dado: true, frase: 'Corsa al dado per tutti!', dadi_corsa: [{ n: 1, v: true }, { n: 2, e: true, chi: 'Nonna Lina' }, { n: 3, v: true }, { n: 2 }], domanda: { id: 9, per: 'io', tipo: 'prendi', titolo: 'Prendi un dado', opzioni: [] } }, '5_corsadado');
const y4 = await tel[0].evaluate(() => document.querySelector('.cavalli.otto').getBoundingClientRect().top);
console.log('cavalli fermi con la corsa al dado:', y4, y4 === y1 ? 'OK' : 'SI SPOSTANO');
const op = ['King', 'Soldatino', 'Dartagnan', 'Apocalisse', 'Can Can', 'Piripicchio', "'O Sole Mio", 'Uragano'].map((t, k) => ({ k, t, c: ['#d62828', '#f2c200', '#1f5fd6', '#2a9d3f', '#8e44ad', '#f77f00', '#ff5fa2', '#2b2b2b'][k], ok: true }));
await scena({ fase: 'pile', cfg: { libera: true }, domanda: { id: 5, per: 'io', tipo: 'puntate', titolo: 'Distribuisci le tue 10 quote', sotto: 'Costa 10 euro.', opzioni: op, quote: 10 } }, '3_puntate',
  async (p) => { for (let i = 0; i < 4; i++) await p.click('[data-p="2:1"]'); await p.click('[data-p="5:1"]'); });
// completa a 10 e manda: la risposta deve stare nei 12 caratteri delle regole di Firebase
for (let i = 0; i < 5; i++) await tel[0].click('[data-p="7:1"]');
await tel[0].click('button.verde.grande');
await tv.waitForTimeout(1200);
const az = await tv.evaluate(async () => window.R.get(window.RADICE + '/PROV/azioni'));
const ks = Object.values(az || {}).map((x) => x.k);
console.log('risposte puntate:', ks, ks.every((k) => k.length <= 12) ? 'OK' : 'TROPPO LUNGHE');
await tel[0].screenshot({ path: `${out}/3b_inviato.png` });
const celle = [];
for (let r = 0; r < 12; r++) for (let l = 0; l < 3; l++) celle.push({ l, a: r, b: r + 1, k: r * 3 + l, c: r >= 8 || r <= 1, tok: (l === 0 && (r === 3 || r === 6)) ? r : null, n: (r >= 7 && r <= 9 && l !== 1) ? r - 4 : null, cav: (r === 4 && l === 1) ? '#1f5fd6' : (r === 8 && l === 1 ? '#d62828' : null), io: r === 4 && l === 1 });
const ant = { lo: 0, hi: 12, celle, arrivo: false };
await scena({ fase: 'corsa', di_turno: 'io', frase: 'Muovi il tuo cavallo!', domanda: { id: 6, per: 'io', tipo: 'cavallo', titolo: 'Quale cavallo muovi di 4?', opzioni: [0,1,2,3,4,5,6,7].map((k) => ({ k: String(k), ok: [0, 2, 5].includes(k) })), anteprime: { 0: ant, 2: ant, 5: ant } } }, '4_muovi');
const y5 = await tel[0].evaluate(() => document.querySelector('.cavalli.otto').getBoundingClientRect().top);
console.log('cavalli fermi con la pista:', y5, y5 === y1 ? 'OK' : 'SI SPOSTANO');
const sc = await tel[0].evaluate(() => [document.documentElement.scrollHeight, innerHeight]);
console.log('altezza pagina / finestra:', sc, sc[0] <= sc[1] ? 'OK, niente scorrimento' : 'SCORRE');
const qz = { d: 'Quale cavallo citato nel film ha il nome di una famosa canzone napoletana?', r: ["'O Sole Mio", 'Uragano', 'King', 'Soldatino'], l: 2, sbagliati: [], sbagliati_uid: [], giusta: -1, vince: '' };
await scena({ fase: 'corsa', frase: qz.d, quiz: qz, domanda: { id: 11, per: 'io', tipo: 'quiz', titolo: qz.d, opzioni: qz.r.map((t, k) => ({ k, t, ok: true })) } }, '8_quiz');
const y6 = await tel[0].evaluate(() => document.querySelector('.cavalli.otto').getBoundingClientRect().top);
console.log('cavalli fermi col quiz:', y6, y6 === y1 ? 'OK' : 'SI SPOSTANO');
await scena({ fase: 'corsa', frase: 'Risposta giusta!', quiz: Object.assign({}, qz, { giusta: 0, vince: 'Zia Rosa (Gabriella)' }), domanda: {} }, '9_quiz_soluzione');
// in orizzontale
await tel[0].setViewportSize({ width: 844, height: 390 });
await scena({ fase: 'corsa', di_turno: 'io', frase: 'Muovi il tuo cavallo!', domanda: { id: 7, per: 'io', tipo: 'cavallo', titolo: 'Quale cavallo muovi di 4?', opzioni: [0,1,2,3,4,5,6,7].map((k) => ({ k: String(k), ok: [0, 2, 5].includes(k) })), anteprime: { 0: ant, 2: ant, 5: ant } } }, '6_orizzontale');
await scena({ fase: 'corsa', di_turno: 'x', nome_turno: 'Nonna Lina', frase: "Che spettacolo, Dartagnan scatta all'esterno e la folla impazzisce!", domanda: {} }, '7_orizzontale_attesa');
const so = await tel[0].evaluate(() => [document.documentElement.scrollHeight, innerHeight]);
console.log('orizzontale altezza pagina / finestra:', so, so[0] <= so[1] ? 'OK' : 'SCORRE');
console.log('ok');
await browser.close();
srv.close();
