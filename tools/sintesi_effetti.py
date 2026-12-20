import numpy as np, subprocess, sys
from scipy.signal import butter, sosfilt, fftconvolve
SR = 32000
rng = np.random.default_rng(7)
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo, hi], 'band', fs=SR, output='sos'), x)
def lp(x, f, o=2): return sosfilt(butter(o, f, 'low', fs=SR, output='sos'), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, 'high', fs=SR, output='sos'), x)
def env(n, a, r):
    e = np.ones(n); a = int(a*SR); r = int(r*SR)
    if a: e[:a] = np.linspace(0, 1, a)
    if r: e[-r:] *= np.linspace(1, 0, r)
    return e
def riverbero(x, t=0.8, mix=0.25):
    n = int(t*SR); ir = rng.standard_normal(n) * np.exp(-np.linspace(0, 7, n)); ir = lp(ir, 5000)
    w = fftconvolve(x, ir)[:len(x)]; w /= np.abs(w).max() + 1e-9
    return x*(1-mix) + w*mix*np.abs(x).max()
def armonico(f, n, nh=14, tilt=1.0):
    ph = 2*np.pi*np.cumsum(f)/SR; y = np.zeros(n)
    for k in range(1, nh+1):
        y += np.sin(k*ph) / k**tilt * (np.sin(k*ph*0) + 1) * (k*f < SR/2.2)
    return y
def formanti(x, fs):
    return sum(bp(x, f*0.8, f*1.2) * g for f, g in fs)
def salva(nome, y, dur=None):
    y = y / (np.abs(y).max() + 1e-9) * 0.9
    raw = (y*32767).astype(np.int16).tobytes()
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(SR), '-ac', '1', '-i', '-',
                    '-codec:a', 'libmp3lame', '-b:a', '96k', nome], input=raw, check=True)

def nitrito(dur=1.5, f0=1.0, triste=False):
    n = int(dur*SR); t = np.arange(n)/SR
    # contorno: sale in fretta, poi scende "a scatti" col tremolo tipico
    if triste:
        cont = np.interp(t, [0, 0.12, dur*0.6, dur], [500, 760, 420, 260])
    else:
        cont = np.interp(t, [0, 0.1, 0.35, dur*0.75, dur], [620, 1250, 1050, 640, 420])
    rate = np.interp(t, [0, dur], [11, 15])
    trem = np.sin(2*np.pi*np.cumsum(rate)/SR)
    f = cont * f0 * (1 + 0.09*trem) * (1 + 0.004*rng.standard_normal(n).cumsum()/np.sqrt(np.arange(1, n+1)))
    voce = armonico(f, n, 18, 1.1)
    voce = formanti(voce, [(900, 1.0), (1900, 0.7), (3200, 0.35)]) + 0.25*voce
    am = 0.55 + 0.45*(0.5 + 0.5*trem)**1.5
    soffio = bp(rng.standard_normal(n), 1500, 6000) * 0.12
    y = (voce*am + soffio) * env(n, 0.03, dur*0.35)
    # sbuffo finale
    m = int(0.35*SR); s = lp(rng.standard_normal(m), 900) * np.exp(-np.linspace(0, 5, m)) * 1.4
    s = s * (1 + 0.6*np.sin(2*np.pi*28*np.arange(m)/SR))
    y = np.concatenate([y, np.zeros(int(0.05*SR)), s])
    return riverbero(y, 0.6, 0.18)

def zoccolo(n0, y, vol, terra=True):
    m = int(0.07*SR); tt = np.arange(m)/SR
    colpo = (np.sin(2*np.pi*(140 - 600*tt)*tt) * np.exp(-tt*55) * 1.0 +
             bp(rng.standard_normal(m), 300, 2500) * np.exp(-tt*80) * 0.8)
    n0 = max(0, n0)
    if n0 + m < len(y): y[n0:n0+m] += colpo*vol

def galoppo(dur=2.88, passo=0.36):
    n = int(dur*SR); y = np.zeros(n)
    t = 0.0
    while t < dur - 0.1:
        for dt, v in [(0, 0.8), (0.07, 0.6), (0.14, 0.75), (0.19, 1.0)]:
            zoccolo(int((t+dt+rng.uniform(-0.004, 0.004))*SR), y, v*rng.uniform(0.85, 1.05))
        t += passo
    y += lp(rng.standard_normal(n), 400)*0.02
    return lp(y, 3500)

def folla(dur=3.5, forte=1.0):
    n = int(dur*SR); t = np.arange(n)/SR; y = np.zeros(n)
    for v in range(70):
        f0 = rng.uniform(130, 330) * (1.4 if v % 3 == 0 else 1)
        start = rng.uniform(0, 0.5); lun = rng.uniform(0.6, dur - start)
        a = (t >= start) & (t < start + lun)
        k = np.zeros(n); seg = t[a] - start
        k[a] = np.sin(np.pi*np.clip(seg/lun, 0, 1))**0.6
        glide = 1 + 0.35*np.clip((t-start)/0.4, 0, 1) - 0.2*np.clip((t-start-lun*0.6)/0.6, 0, 1)
        f = f0*glide*(1 + 0.03*np.sin(2*np.pi*rng.uniform(4, 7)*t + rng.uniform(0, 6)))
        s = armonico(f, n, 10, 1.3)
        vocale = [(rng.uniform(650, 850), 1), (rng.uniform(1100, 1500), .6), (2600, .25)]
        y += formanti(s, vocale) * k * rng.uniform(0.4, 1)
    rum = bp(rng.standard_normal(n), 300, 3500) * 1.2 * env(n, 0.3, 1.0)
    # applausi
    ap = np.zeros(n)
    for _ in range(int(dur*90)):
        i = int(rng.uniform(0.1, dur-0.05)*SR); m = int(0.012*SR)
        ap[i:i+m] += hp(rng.standard_normal(m), 900) * np.exp(-np.linspace(0, 6, m)) * rng.uniform(0.3, 1)
    y = y/np.abs(y).max() + rum/np.abs(rum).max()*0.35 + ap/np.abs(ap).max()*0.3*forte
    y = hp(y, 140, 4) * env(n, 0.25, 1.2)
    return riverbero(y, 1.2, 0.3)

def azzoppato():
    # tonfo + nitrito lamentoso
    m = int(0.4*SR); tt = np.arange(m)/SR
    tonfo = np.sin(2*np.pi*(70 - 40*tt)*tt)*np.exp(-tt*12) + lp(rng.standard_normal(m), 500)*np.exp(-tt*18)*0.8
    return np.concatenate([tonfo, np.zeros(int(0.08*SR)), nitrito(1.3, 0.8, True)])

out = sys.argv[1]
salva(out + '/nitrito.mp3', nitrito())
salva(out + '/nitrito2.mp3', nitrito(1.2, 1.15))
salva(out + '/galoppo.mp3', galoppo())
salva(out + '/folla.mp3', folla())
salva(out + '/folla_arrivo.mp3', folla(5.0, 1.4))
salva(out + '/azzoppato.mp3', azzoppato())
