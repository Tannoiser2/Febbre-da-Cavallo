# Illustrazioni dei pulsanti della pagina iniziale (assets/ui/menu/*.png, 240x180, sfondo trasparente).
#   python3 tools/illustrazioni_menu.py [cartella con cav_0.png, cav_2.png, cav_3.png, cav_5.png]
# Le sagome dei cavalli vengono dal modello 3D del gioco, fotografato di profilo su sfondo trasparente.
import math, sys, pathlib, io
import cairocffi as cairo
from PIL import Image

RADICE = pathlib.Path(__file__).resolve().parent.parent
OUT = RADICE / 'assets' / 'ui' / 'menu'
OUT.mkdir(parents=True, exist_ok=True)
CAV = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else '/tmp/ill')
W, H = 240, 180
MARRONE = (0.42, 0.29, 0.16)
ROSSO = (0.75, 0.11, 0.12)
VERDE = (0.12, 0.42, 0.17)
SABBIA = (0.96, 0.84, 0.48)
PRATO = (0.20, 0.52, 0.24)


def nuova():
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    return s, cairo.Context(s)


def salva(s, nome):
    s.write_to_png(str(OUT / f'{nome}.png'))


def immagine(c, percorso, x, y, w, h, ang=0.0, ritaglia=True):
    im = Image.open(percorso).convert('RGBA')
    if ritaglia and im.getbbox():
        im = im.crop(im.getbbox())
    sc = min(w / im.width, h / im.height)
    im = im.resize((max(1, int(im.width * sc)), max(1, int(im.height * sc))), Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, 'PNG')
    buf.seek(0)
    sf = cairo.ImageSurface.create_from_png(buf)
    c.save()
    c.translate(x, y)
    c.rotate(ang)
    c.set_source_surface(sf, -im.width / 2, -im.height / 2)
    c.paint()
    c.restore()


def cavallo(c, col, x, y, h, specchio=False):
    p = CAV / f'cav_{col}.png'
    c.save()
    if specchio:
        c.translate(x, 0)
        c.scale(-1, 1)
        c.translate(-x, 0)
    immagine(c, p, x, y, h * 1.6, h)
    c.restore()


def anello(c, cx, cy, r_in, larg, corsie, ang0, ang1, celle=None, pezzi=None):
    """Pezzo di curva: corsie di sabbia con le divisioni delle caselle e dei pezzi"""
    for l in range(corsie):
        r0, r1 = r_in + l * larg, r_in + (l + 1) * larg
        c.new_sub_path()
        c.arc(cx, cy, r1, ang0, ang1)
        c.arc_negative(cx, cy, r0, ang1, ang0)
        c.close_path()
        c.set_source_rgb(*SABBIA)
        c.fill_preserve()
        c.set_source_rgb(*VERDE)
        c.set_line_width(1.6)
        c.stroke()
        # caselle della corsia, pezzo per pezzo
        if pezzi:
            a = ang0
            for pz in pezzi:
                da = (ang1 - ang0) * pz['frazione']
                n = pz['celle'][l]
                for k in range(1, n):
                    t = a + da * k / n
                    c.move_to(cx + r0 * math.cos(t), cy + r0 * math.sin(t))
                    c.line_to(cx + r1 * math.cos(t), cy + r1 * math.sin(t))
                c.set_line_width(1.4)
                c.stroke()
                a += da
    # confini dei pezzi, più marcati
    if pezzi:
        a = ang0
        for pz in pezzi[:-1]:
            a += (ang1 - ang0) * pz['frazione']
            c.move_to(cx + r_in * math.cos(a), cy + r_in * math.sin(a))
            c.line_to(cx + (r_in + corsie * larg) * math.cos(a), cy + (r_in + corsie * larg) * math.sin(a))
            c.set_source_rgb(*ROSSO)
            c.set_line_width(3)
            c.stroke()


def rettilineo(c, x0, y0, x1, corsie, larg, file=6, siepi=()):
    for l in range(corsie):
        y = y0 + l * larg
        c.rectangle(x0, y, x1 - x0, larg)
        c.set_source_rgb(*SABBIA)
        c.fill_preserve()
        c.set_source_rgb(*VERDE)
        c.set_line_width(1.6)
        c.stroke()
        for k in range(1, file):
            x = x0 + (x1 - x0) * k / file
            c.move_to(x, y)
            c.line_to(x, y + larg)
            c.stroke()
    for (l, f0, f1) in siepi:
        y = y0 + l * larg + larg / 2
        xa = x0 + (x1 - x0) * f0 / file + 4
        xb = x0 + (x1 - x0) * f1 / file - 4
        c.set_source_rgb(0.12, 0.37, 0.16)
        x = xa
        while x <= xb:
            c.arc(x, y, larg * 0.36, 0, 2 * math.pi)
            c.fill()
            x += larg * 0.45


def ovale(c, lunghezza):
    """Pista vista dall'alto: lunghezza dei rettilinei 0..1"""
    r_out, r_in = 42, 22
    lr = 40 + lunghezza * 110
    cx0, cx1, cy = W / 2 - lr / 2, W / 2 + lr / 2, H / 2
    c.new_sub_path()
    c.arc(cx1, cy, r_out, -math.pi / 2, math.pi / 2)
    c.arc(cx0, cy, r_out, math.pi / 2, 3 * math.pi / 2)
    c.close_path()
    c.new_sub_path()
    c.arc_negative(cx0, cy, r_in, 3 * math.pi / 2, math.pi / 2)
    c.arc_negative(cx1, cy, r_in, math.pi / 2, -math.pi / 2)
    c.close_path()
    c.set_fill_rule(cairo.FILL_RULE_EVEN_ODD)
    c.set_source_rgb(*SABBIA)
    c.fill_preserve()
    c.set_source_rgb(*VERDE)
    c.set_line_width(2.5)
    c.stroke()
    c.set_fill_rule(cairo.FILL_RULE_WINDING)
    # partenza
    c.move_to(cx0, cy + r_in)
    c.line_to(cx0, cy + r_out)
    c.set_source_rgb(*ROSSO)
    c.set_line_width(4)
    c.stroke()


def testo(c, t, x, y, size, col=MARRONE, font='Bangers'):
    c.select_font_face(font, cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    c.set_font_size(size)
    xb, yb, w, h, _, _ = c.text_extents(t)
    c.move_to(x - w / 2 - xb, y - h / 2 - yb)
    c.set_source_rgb(*col)
    c.show_text(t)


def moneta(c, x, y, r=13):
    c.arc(x, y, r, 0, 2 * math.pi)
    c.set_source_rgb(0.85, 0.66, 0.18)
    c.fill_preserve()
    c.set_source_rgb(0.55, 0.38, 0.08)
    c.set_line_width(2)
    c.stroke()
    c.arc(x, y, r * 0.62, 0, 2 * math.pi)
    c.stroke()


def pila_monete(c, x, base, n):
    for i in range(n):
        c.save()
        c.translate(x, base - i * 11)
        c.scale(1, 0.45)
        moneta(c, 0, 0, 30)
        c.restore()


def dado(c, x, y, lato, punti, ang=0.0, col=(1, 1, 1)):
    c.save()
    c.translate(x, y)
    c.rotate(ang)
    r = lato * 0.18
    h = lato / 2
    c.new_sub_path()
    c.arc(h - r, -h + r, r, -math.pi / 2, 0)
    c.arc(h - r, h - r, r, 0, math.pi / 2)
    c.arc(-h + r, h - r, r, math.pi / 2, math.pi)
    c.arc(-h + r, -h + r, r, math.pi, 3 * math.pi / 2)
    c.close_path()
    c.set_source_rgb(*col)
    c.fill_preserve()
    c.set_source_rgb(*MARRONE)
    c.set_line_width(2.5)
    c.stroke()
    pos = {1: [(0, 0)], 2: [(-1, -1), (1, 1)], 3: [(-1, -1), (0, 0), (1, 1)], 5: [(-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)],
           6: [(-1, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (1, 1)], 4: [(-1, -1), (1, -1), (-1, 1), (1, 1)]}[punti]
    for (a, b) in pos:
        c.arc(a * lato * 0.26, b * lato * 0.26, lato * 0.08, 0, 2 * math.pi)
        c.set_source_rgb(0.1, 0.1, 0.1)
        c.fill()
    c.restore()


def croce(c):
    c.set_source_rgba(*ROSSO, 0.85)
    c.set_line_width(10)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.move_to(50, 30); c.line_to(190, 150)
    c.move_to(190, 30); c.line_to(50, 150)
    c.stroke()


def biglietto(c, x, y, ang, col, t):
    c.save()
    c.translate(x, y)
    c.rotate(ang)
    c.rectangle(-26, -17, 52, 34)
    c.set_source_rgb(1, 0.98, 0.92)
    c.fill_preserve()
    c.set_source_rgb(*MARRONE)
    c.set_line_width(2)
    c.stroke()
    c.rectangle(-26, -17, 10, 34)
    c.set_source_rgb(*col)
    c.fill()
    testo(c, t, 6, 0, 20)
    c.restore()


COLORI = [(0.84, 0.16, 0.16), (0.95, 0.76, 0.0), (0.12, 0.37, 0.84), (0.16, 0.62, 0.25), (0.56, 0.27, 0.68),
          (0.97, 0.5, 0.0), (1.0, 0.37, 0.64), (0.17, 0.17, 0.17)]

# ---------------------------------------------------------------- versione
s, c = nuova()
immagine(c, RADICE / 'assets/carte/c05.webp', 95, 92, 110, 150, -0.18)
immagine(c, RADICE / 'assets/carte/c12.webp', 150, 88, 110, 150, 0.15)
salva(s, 'versione_carte')
s, c = nuova()
for i, (t, x, y) in enumerate([('attiva', 75, 70), ('azzoppato', 160, 75), ('indietro', 115, 125)]):
    immagine(c, RADICE / f'assets/token/{t}.png', x, y, 82, 82)
salva(s, 'versione_token')

# ---------------------------------------------------------------- lunghezza
for v, f in [(2, 0.0), (4, 0.5), (6, 1.0)]:
    s, c = nuova()
    ovale(c, f)
    salva(s, f'pista_{v}')

# ---------------------------------------------------------------- curve
CELLE = {'C45': [1, 1, 2], 'C90': [1, 2, 3], 'C180': [2, 3, 4]}
FRAZ = {'C45': 0.25, 'C90': 0.5, 'C180': 1.0}
for nome, pezzi in [('C180', ['C180']), ('C90', ['C90', 'C90']), ('miste', ['C90', 'C45', 'C45']), ('C45', ['C45'] * 4), ('sorpresa', None)]:
    s, c = nuova()
    pz = [{'frazione': FRAZ[p], 'celle': CELLE[p]} for p in (pezzi or ['C90', 'C45', 'C45'])]
    # mezzo ovale: due pezzi di rettilineo a sinistra e la curva (con i suoi pezzi) a destra
    cx, cy, r_in, larg = 118, 90, 22, 20
    rettilineo(c, 8, cy - r_in - 3 * larg, cx, 3, larg, 3)
    c.save()
    c.translate(0, 2 * cy)
    c.scale(1, -1)
    rettilineo(c, 8, cy - r_in - 3 * larg, cx, 3, larg, 3)
    c.restore()
    anello(c, cx, cy, r_in, larg, 3, -math.pi / 2, math.pi / 2, None, pz)
    if pezzi is None:
        c.arc(cx + 50, cy, 34, 0, 2 * math.pi)
        c.set_source_rgba(1, 0.98, 0.9, 0.92)
        c.fill()
        testo(c, '?', cx + 50, cy + 2, 56, ROSSO)
    salva(s, f'curve_{nome}')

# ---------------------------------------------------------------- siepi
for nome, siepi in [('nessuna', []), ('poche', [(2, 2, 4)]), ('normali', [(2, 1, 3), (0, 4, 6)]), ('molte', [(2, 0, 2), (0, 2, 4), (1, 4, 6)])]:
    s, c = nuova()
    rettilineo(c, 14, 45, 226, 3, 30, 6, siepi)
    salva(s, f'siepi_{nome}')

# ---------------------------------------------------------------- corsie
for n in (3, 4):
    s, c = nuova()
    cx, cy, larg = 118, 90, 20 if n == 3 else 17
    r_in = 82 - n * larg
    rettilineo(c, 8, cy - r_in - n * larg, cx, n, larg, 3)
    c.save(); c.translate(0, 2 * cy); c.scale(1, -1)
    rettilineo(c, 8, cy - r_in - n * larg, cx, n, larg, 3)
    c.restore()
    celle = [2, 3, 4] if n == 3 else [1, 2, 3, 4]
    anello(c, cx, cy, r_in, larg, n, -math.pi / 2, math.pi / 2, None, [{'frazione': 1.0, 'celle': celle}])
    salva(s, f'corsie_{n}')

# ---------------------------------------------------------------- posta
for nome, pile in [('15', [6, 5, 4]), ('10', [5, 4]), ('3', [3]), ('1.5', [1]), ('0', [])]:
    s, c = nuova()
    if pile:
        x0 = W / 2 - (len(pile) - 1) * 36
        for i, n in enumerate(pile):
            pila_monete(c, x0 + i * 72, 150, n)
    else:
        # per gioco: una coppa
        c.move_to(90, 50); c.line_to(150, 50); c.curve_to(150, 105, 132, 118, 120, 118); c.curve_to(108, 118, 90, 105, 90, 50)
        c.set_source_rgb(0.85, 0.66, 0.18); c.fill_preserve(); c.set_source_rgb(0.55, 0.38, 0.08); c.set_line_width(3); c.stroke()
        c.rectangle(114, 118, 12, 18); c.fill()
        c.rectangle(98, 136, 44, 10); c.fill()
    salva(s, 'posta_' + nome.replace('.', '_'))

# ---------------------------------------------------------------- corsa al dado / quiz
s, c = nuova()
dado(c, 80, 85, 62, 5, -0.2); dado(c, 150, 100, 62, 3, 0.25); dado(c, 118, 55, 50, 6, 0.05)
salva(s, 'sfida_dadi')
s, c = nuova()
for i, (x, a) in enumerate([(95, -0.15), (145, 0.12)]):
    c.save(); c.translate(x, 90); c.rotate(a)
    c.rectangle(-38, -55, 76, 110); c.set_source_rgb(1, 0.98, 0.92); c.fill_preserve()
    c.set_source_rgb(*ROSSO); c.set_line_width(4); c.stroke()
    c.restore()
    testo(c, '?', x, 92, 72, ROSSO)
salva(s, 'sfida_quiz')
s, c = nuova()
dado(c, 95, 90, 66, 2, -0.15); dado(c, 150, 92, 60, 4, 0.2); croce(c)
salva(s, 'sfida_no')

# ---------------------------------------------------------------- puntate
s, c = nuova()
for i in range(5):
    biglietto(c, 120 + i * 2, 120 - i * 14, -0.05 + i * 0.03, COLORI[i * 2 % 8], str(i + 1))
salva(s, 'puntate_pile')
s, c = nuova()
pos = [(55, 55), (120, 45), (185, 55), (70, 115), (130, 125), (190, 118)]
for i, (x, y) in enumerate(pos):
    biglietto(c, x, y, (i % 3 - 1) * 0.15, COLORI[i], str([4, 1, 2, 1, 1, 1][i]))
salva(s, 'puntate_libere')

# ---------------------------------------------------------------- effetto multiplo
def carta(c, x, y, a, col=ROSSO):
    c.save(); c.translate(x, y); c.rotate(a)
    c.rectangle(-26, -38, 52, 76); c.set_source_rgb(1, 0.98, 0.92); c.fill_preserve()
    c.set_source_rgb(*col); c.set_line_width(3.5); c.stroke()
    c.rectangle(-18, -28, 36, 30); c.set_source_rgb(*SABBIA); c.fill()
    c.restore()

def freccia(c, x0, y0, x1, y1):
    c.move_to(x0, y0); c.line_to(x1, y1); c.set_source_rgb(*MARRONE); c.set_line_width(4); c.stroke()
    a = math.atan2(y1 - y0, x1 - x0)
    c.move_to(x1, y1); c.line_to(x1 - 12 * math.cos(a - 0.5), y1 - 12 * math.sin(a - 0.5))
    c.line_to(x1 - 12 * math.cos(a + 0.5), y1 - 12 * math.sin(a + 0.5)); c.close_path(); c.fill()

s, c = nuova()
carta(c, 120, 90, 0)
salva(s, 'cattiva_no')
s, c = nuova()
carta(c, 45, 95, -0.1); freccia(c, 75, 95, 98, 95); carta(c, 128, 95, 0.05); freccia(c, 158, 95, 181, 95); carta(c, 208, 95, 0.12)
salva(s, 'cattiva_si')

# ---------------------------------------------------------------- cavallo davanti
s, c = nuova()
c.set_source_rgb(*SABBIA); c.rectangle(0, 120, W, 26); c.fill()
cavallo(c, 3, 70, 108, 60)
cavallo(c, 0, 165, 90, 66)
freccia(c, 120, 52, 215, 52)
salva(s, 'sorpasso_primo')
s, c = nuova()
c.set_source_rgb(*SABBIA); c.rectangle(0, 120, W, 26); c.fill()
for i, col in enumerate([3, 5, 2]):
    cavallo(c, col, 50 + i * 55, 110, 48)
cavallo(c, 0, 200, 70, 50)
freccia(c, 30, 34, 228, 34)
salva(s, 'sorpasso_corsia')

# ---------------------------------------------------------------- velocità
for nome, linee in [('lenta', 0), ('normale', 2), ('veloce', 5)]:
    s, c = nuova()
    cavallo(c, 5, 140, 92, 90)
    c.set_source_rgb(*MARRONE); c.set_line_width(4); c.set_line_cap(cairo.LINE_CAP_ROUND)
    for k in range(linee):
        y = 60 + k * 14
        c.move_to(20 + (k % 2) * 12, y); c.line_to(70 + (k % 2) * 10, y); c.stroke()
    if nome == 'lenta':
        testo(c, 'zzz', 75, 50, 30)
    salva(s, f'velocita_{nome}')
print('fatto', len(list(OUT.glob('*.png'))))
