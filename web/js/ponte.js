// Ponte tra la TV (Godot, versione web) e il resto: stanza su Firebase, telefoni, voce, suoni, QR code.
// Godot lo usa con JavaScriptBridge.get_interface("FR"). Tutto passa come testo JSON.
import { creaRete, nuovoCodice, RADICE } from './rete.js';
import { parla, setVoce, suona, impostaVoce, setEffetti, caricaEffetti, sbloccaAudio } from './suoni.js?v=3';

// l'audio si sblocca al primo tocco (iPad), sempre su questa copia del modulo dei suoni
for (const ev of ['pointerdown', 'touchend', 'keydown']) addEventListener(ev, () => { sbloccaAudio(); caricaEffetti(); }, { passive: true });

const coda = [];
const q = new URLSearchParams(location.search);
const parlati = {};
let pid = 0;
let rete = null;
let codice = '';
let stacca = [];
let sigla = null;   // per smettere di ascoltare la stanza precedente

function base() {
  return location.href.split('?')[0].split('#')[0].replace(/index\.html$/, '');
}

window.FR = {
  codice() { return codice; },
  parametri() { return JSON.stringify(Object.fromEntries(q)); },
  preleva() {
    if (!coda.length) return '[]';
    const s = JSON.stringify(coda);
    coda.length = 0;
    return s;
  },
  async avvia(riprendi) {
    try {
      if (!rete) { rete = creaRete(); await rete.init(); }
      for (const f of stacca) { try { f(); } catch (e) { /* ok */ } }
      stacca = [];
      let c = '';
      if (riprendi) {
        const h = await rete.get(`${RADICE}/${riprendi}/host`);
        if (h === rete.uid) c = riprendi;
      }
      if (!c) {
        for (let i = 0; i < 30 && !c; i++) {
          const k = nuovoCodice();
          const h = await rete.get(`${RADICE}/${k}/host`);
          if (!h) c = k;
        }
        await rete.set(`${RADICE}/${c}/host`, rete.uid);
        await rete.set(`${RADICE}/${c}/created`, Date.now());
      }
      codice = c;
      const url = base() + 'telefono.html?s=' + c + (q.get('rete') === 'locale' ? '&rete=locale' : '');
      coda.push({ e: 'stanza', codice: c, url });
      stacca.push(rete.onFigli(`${RADICE}/${c}/giocatori`, {
        aggiunto: (k, v) => coda.push({ e: 'entra', uid: k, nome: v?.nome || '', ritratto: v?.ritratto || '', foto: v?.foto || '' }),
        cambiato: (k, v) => coda.push({ e: 'entra', uid: k, nome: v?.nome || '', ritratto: v?.ritratto || '', foto: v?.foto || '' }),
        tolto: (k) => coda.push({ e: 'esce', uid: k }),
      }));
      stacca.push(rete.onFigli(`${RADICE}/${c}/azioni`, {
        aggiunto: (k, v) => {
          if (v && v.da) coda.push({ e: v.g ? 'guarda' : 'azione', uid: v.da, p: v.p, k: v.k });
          if (c === codice) rete.remove(`${RADICE}/${c}/azioni/${k}`);
        },
      }));
    } catch (e) {
      console.error(e);
      coda.push({ e: 'errore', msg: String(e?.message || e) });
    }
  },
  stato(j) { if (rete && codice) rete.set(`${RADICE}/${codice}/stato`, j).catch((e) => console.warn(e)); },
  segreto(uid, j) { if (rete && codice) rete.set(`${RADICE}/${codice}/segreti/${uid}`, j).catch((e) => console.warn(e)); },
  parla(t) {
    const id = ++pid;
    parlati[id] = false;
    if (sigla) sigla.volume = 0.12;
    parla(t, { interrompi: true }).then(() => { parlati[id] = true; if (sigla && Object.values(parlati).every((x) => x)) sigla.volume = 0.35; });
    return id;
  },
  parlato(id) { return !!parlati[id]; },
  suono(n) { suona(n); },
  voce(v) { setVoce(!!v); },
  sblocca() { sbloccaAudio(); caricaEffetti(); },
  effetti(v) { setEffetti(!!v); if (v) caricaEffetti(); },
  // il commentatore animato: posa, rettangolo in pixel della finestra di Godot, visibile, piccolo salto quando parla
  avatar(posa, x, y, w, h, vis, salta) { mostraAvatar(posa, x, y, w, h, vis, salta); },
  // colonna sonora in loop (si abbassa quando parla il cronista)
  musica(v) {
    try {
      if (!sigla) { sigla = new Audio('audio/sigla.mp3'); sigla.loop = true; sigla.volume = 0.35; }
      if (v) sigla.play().catch(() => {}); else sigla.pause();
    } catch (e) { /* ok */ }
  },
  velocitaVoce(x) { impostaVoce({ vel: Number(x) || 1 }); },
  schermoIntero() {
    const d = document.documentElement;
    try {
      if (document.fullscreenElement || document.webkitFullscreenElement) (document.exitFullscreen || document.webkitExitFullscreen).call(document);
      else (d.requestFullscreen || d.webkitRequestFullscreen).call(d);
    } catch (e) { /* ok */ }
  },
  qr(testo) {
    /* global qrcode */
    try {
      const qq = qrcode(0, 'M');
      qq.addData(testo);
      qq.make();
      const n = qq.getModuleCount();
      let s = '';
      for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) s += qq.isDark(y, x) ? '1' : '0';
      return s;
    } catch (e) { return ''; }
  },
  salva(k, v) { try { if (v) localStorage.setItem(k, v); else localStorage.removeItem(k); } catch (e) { /* ok */ } },
  carica(k) { try { return localStorage.getItem(k) || ''; } catch (e) { return ''; } },
};


// ------------------------------------------------------------------ commentatore animato
// Come il banditore di Mercante in Fiera: le pose con un'animazione (video di Kling scontornati, WebP animati
// trasparenti in avatar/anim/) si muovono; le altre usano l'animazione di una posa simile o restano ferme.
// in ordine di caricamento: prima le pose che si vedono più spesso
const ANIMATE = ['parla', 'attesa', 'indica', 'saluta', 'sorpreso', 'ride', 'festeggia', 'triste', 'pensa', 'occhiolino', 'sussurra',
  'soldi', 'busta', 'carta', 'tensione', 'rullo', 'campanella', 'megafono', 'wow', 'applaude', 'mercato', 'abbraccio', 'occhiolino_b',
  'disperato', 'lacrima', 'lente', 'orecchio', 'affare', 'trofeo', 'brindisi', 'soldi_pioggia', 'busta_premio', 'pergamena',
  'sacco_aperto', 'inchino', 'stretta', 'orologio', 'sbadiglio', 'pausa', 'conta1', 'martello'];
const ANIM_SIMILE = { conta2: 'conta1', conta3: 'conta1', triste_b: 'triste', carta_b: 'carta', indica_b: 'indica',
  parla_b: 'parla', parla_c: 'parla', attesa_b: 'attesa', attesa_occhi: 'attesa', pensieroso: 'pensa' };
const animPronte = {};
let avBox = null, avFisso = null, avAnim = null, avPosa = '', avAttesa = null, avCiglia = null;

function creaAvatar() {
  avBox = document.createElement('div');
  avBox.id = 'cronistaWeb';
  avBox.style.cssText = 'position:fixed;pointer-events:none;z-index:4;display:none;transform-origin:50% 100%;';
  // la figura ha le proporzioni delle pose (768 x 960) ed è appoggiata in basso al centro del posto del commentatore
  const fig = document.createElement('div');
  fig.style.cssText = 'position:absolute;left:50%;bottom:0;height:100%;aspect-ratio:768/960;max-width:100%;transform:translateX(-50%);';
  avBox.appendChild(fig);
  for (const cls of ['fisso', 'anim']) {
    const i = document.createElement('img');
    i.alt = '';
    // le animazioni hanno più margine intorno: come in Mercante in Fiera si ingrandiscono e si spostano
    // in modo che il personaggio combaci con la posa ferma (stessa grandezza, stesso posto)
    i.style.cssText = cls === 'fisso'
      ? 'position:absolute;inset:0;width:100%;height:100%;object-fit:contain;filter:drop-shadow(0 10px 14px #0008);'
      : 'position:absolute;left:-17.57%;top:-19.64%;width:135.27%;height:135.16%;max-width:none;display:none;filter:drop-shadow(0 10px 14px #0008);';
    fig.appendChild(i);
    if (cls === 'fisso') avFisso = i; else avAnim = i;
  }
  document.body.appendChild(avBox);
  const st = document.createElement('style');
  st.textContent = '@keyframes cronSalta{30%{transform:translateY(-12px) scale(1.02)}}#cronistaWeb.salta{animation:cronSalta .45s ease-out}';
  document.head.appendChild(st);
  // le animazioni si scaricano in sottofondo, una alla volta, così non rallentano l'avvio
  const coda = [...ANIMATE];
  const prossima = () => {
    const p = coda.shift();
    if (!p) return;
    const i = new Image();
    i.onload = () => { animPronte[p] = true; if (avPosa && (avPosa === p || ANIM_SIMILE[avPosa] === p)) mettiPosa(avPosa, true); setTimeout(prossima, 80); };
    i.onerror = () => setTimeout(prossima, 80);
    i.src = `avatar/anim/${p}.webp`;
  };
  setTimeout(prossima, 2500);
}

function mettiPosa(nome, forza = false) {
  if (nome === avPosa && !forza) return;
  avPosa = nome;
  clearInterval(avCiglia);
  const an = ANIMATE.includes(nome) ? nome : ANIM_SIMILE[nome];
  avFisso.onerror = () => { avFisso.onerror = null; avFisso.src = 'avatar/parla.webp'; };
  avFisso.src = `avatar/${nome}.webp`;
  if (an && animPronte[an]) {
    if (avAnim.dataset.n !== an) { avAnim.src = `avatar/anim/${an}.webp`; avAnim.dataset.n = an; }
    avAnim.style.display = 'block';
    avFisso.style.visibility = 'hidden';
  } else {
    avAnim.style.display = 'none';
    avFisso.style.visibility = 'visible';
  }
}

// quando non parla da un po', aspetta a braccia conserte: ogni tanto sbatte le ciglia o inclina la testa
function attesa() {
  mettiPosa('attesa');
  let t = 0;
  clearInterval(avCiglia);
  avCiglia = setInterval(() => {
    t++;
    if (t % 7 === 3) { avFisso.src = 'avatar/attesa_occhi.webp'; setTimeout(() => { if (avPosa === 'attesa') avFisso.src = 'avatar/attesa.webp'; }, 160); }
    else if (t % 11 === 6) avFisso.src = 'avatar/attesa_b.webp';
    else if (t % 11 === 9) avFisso.src = 'avatar/attesa.webp';
  }, 700);
}

function mostraAvatar(posa, x, y, w, h, vis, salta) {
  if (!avBox) creaAvatar();
  const cv = document.querySelector('canvas');
  if (!cv || !vis || w < 2) { avBox.style.display = 'none'; return; }
  const r = cv.getBoundingClientRect();
  const k = r.width / (cv.width || r.width);
  avBox.style.display = 'block';
  avBox.style.left = r.left + x * k + 'px';
  avBox.style.top = r.top + y * k + 'px';
  avBox.style.width = w * k + 'px';
  avBox.style.height = h * k + 'px';
  if (salta) {
    mettiPosa(posa, avPosa === 'attesa');
    avBox.classList.remove('salta'); void avBox.offsetWidth; avBox.classList.add('salta');
    clearTimeout(avAttesa);
    avAttesa = setTimeout(attesa, 9000);
  } else if (posa !== avPosa && avPosa !== 'attesa') {
    mettiPosa(posa);
  }
}
