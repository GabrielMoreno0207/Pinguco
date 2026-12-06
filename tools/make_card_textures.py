"""Baralho do pôquer (assets/textures/cards/cards.png): atlas de 14 colunas x 4 linhas.

Coluna = valor (0 = 2, ..., 8 = 10, 9 = J, 10 = Q, 11 = K, 12 = A); a coluna 13 é o verso.
Linha = naipe (0 espadas, 1 copas, 2 ouros, 3 paus). Mesma ordem do PokerGame.
Os naipes são desenhados com formas (não dependem de a fonte ter os símbolos).
Rodar:  py tools/make_card_textures.py
"""
import math
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "textures", "cards")
FONT = os.path.join(ROOT, "assets", "fonts", "LilitaOne-Regular.ttf")
CW, CH = 250, 350          # uma carta no atlas
SS = 3                      # supersampling
RANKS = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
PAPER = (252, 248, 236)
INK = (30, 24, 22)
RED = (205, 30, 36)
BACK = (24, 92, 62)
GOLD = (236, 190, 70)


def suit_shape(d, suit, cx, cy, s, color):
    """Naipe centrado em (cx, cy), com ~s de altura."""
    r = s * 0.27
    if suit == 1:  # copas: dois círculos e a ponta para baixo
        d.ellipse([cx - 2 * r, cy - 1.5 * r, cx, cy + 0.5 * r], fill=color)
        d.ellipse([cx, cy - 1.5 * r, cx + 2 * r, cy + 0.5 * r], fill=color)
        d.polygon([(cx - 1.93 * r, cy - 0.2 * r), (cx + 1.93 * r, cy - 0.2 * r), (cx, cy + 1.9 * r)], fill=color)
    elif suit == 2:  # ouros: losango de lados curvos
        pts = []
        for k in range(64):
            t = k / 64 * math.tau
            x, y = math.sin(t), math.cos(t)
            # superelipse com expoente < 1 (pontas finas)
            px = math.copysign(abs(x) ** 1.5, x) * 1.45 * r
            py = math.copysign(abs(y) ** 1.5, y) * 2.0 * r
            pts.append((cx + px, cy + py))
        d.polygon(pts, fill=color)
    elif suit == 0:  # espadas: coração de ponta-cabeça e o pezinho
        d.ellipse([cx - 2 * r, cy - 0.5 * r, cx, cy + 1.5 * r], fill=color)
        d.ellipse([cx, cy - 0.5 * r, cx + 2 * r, cy + 1.5 * r], fill=color)
        d.polygon([(cx - 1.93 * r, cy + 0.2 * r), (cx + 1.93 * r, cy + 0.2 * r), (cx, cy - 1.9 * r)], fill=color)
        d.polygon([(cx, cy + 0.6 * r), (cx - 0.9 * r, cy + 2.0 * r), (cx + 0.9 * r, cy + 2.0 * r)], fill=color)
    else:  # paus: três bolas e o pezinho
        b = 0.95 * r
        for ox, oy in ((0, -1.0), (-1.05, 0.55), (1.05, 0.55)):
            d.ellipse([cx + ox * r - b, cy + oy * r - b, cx + ox * r + b, cy + oy * r + b], fill=color)
        d.polygon([(cx, cy), (cx - 0.9 * r, cy + 2.0 * r), (cx + 0.9 * r, cy + 2.0 * r)], fill=color)


def rounded(d, w, h, fill, outline=None, width=0):
    d.rounded_rectangle([SS * 3, SS * 3, w - SS * 3, h - SS * 3], radius=SS * 22, fill=fill, outline=outline, width=width)


def face(rank, suit):
    w, h = CW * SS, CH * SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rounded(d, w, h, PAPER, (190, 180, 160), SS * 3)
    color = RED if suit in (1, 2) else INK
    text = RANKS[rank]
    font = ImageFont.truetype(FONT, SS * (50 if text == "10" else 62))
    # canto de cima (valor + naipe pequeno) e o de baixo, de ponta-cabeça
    corner = Image.new("RGBA", (SS * 70, SS * 120), (0, 0, 0, 0))
    cd = ImageDraw.Draw(corner)
    cd.text((SS * 35, SS * 34), text, font=font, fill=color, anchor="mm")
    suit_shape(cd, suit, SS * 35, SS * 90, SS * 40, color)
    img.alpha_composite(corner, (SS * 10, SS * 12))
    img.alpha_composite(corner.rotate(180), (w - SS * 80, h - SS * 132))
    # meio: naipe grande; nas figuras, a letra grande dentro de uma moldura
    if rank >= 9:
        d.rounded_rectangle([SS * 82, SS * 60, w - SS * 82, h - SS * 60], radius=SS * 10, outline=color, width=SS * 4)
        big = ImageFont.truetype(FONT, SS * 96)
        d.text((w / 2, h / 2 - SS * 30), text, font=big, fill=color, anchor="mm")
        suit_shape(d, suit, w / 2, h / 2 + SS * 62, SS * 52, color)
    else:
        suit_shape(d, suit, w / 2, h / 2, SS * 120, color)
    return img.resize((CW, CH), Image.LANCZOS)


def back():
    w, h = CW * SS, CH * SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rounded(d, w, h, PAPER, (190, 180, 160), SS * 3)
    d.rounded_rectangle([SS * 16, SS * 16, w - SS * 16, h - SS * 16], radius=SS * 14, fill=BACK)
    # losangos dourados
    step = SS * 30
    for y in range(SS * 22, h - SS * 22 - step + 1, step):
        for x in range(SS * 22, w - SS * 22 - step + 1, step):
            c = (x + step / 2, y + step / 2)
            d.polygon([(c[0], c[1] - step * 0.3), (c[0] + step * 0.3, c[1]), (c[0], c[1] + step * 0.3), (c[0] - step * 0.3, c[1])],
                      fill=(34, 112, 78))
    d.rounded_rectangle([SS * 16, SS * 16, w - SS * 16, h - SS * 16], radius=SS * 14, outline=GOLD, width=SS * 5)
    font = ImageFont.truetype(FONT, SS * 64)
    d.ellipse([w / 2 - SS * 60, h / 2 - SS * 60, w / 2 + SS * 60, h / 2 + SS * 60], fill=BACK, outline=GOLD, width=SS * 5)
    d.text((w / 2, h / 2), "P", font=font, fill=GOLD, anchor="mm")
    return img.resize((CW, CH), Image.LANCZOS)


def main():
    os.makedirs(OUT, exist_ok=True)
    atlas = Image.new("RGBA", (CW * 14, CH * 4), (0, 0, 0, 0))
    b = back()
    for s in range(4):
        for r in range(13):
            atlas.alpha_composite(face(r, s), (r * CW, s * CH))
        atlas.alpha_composite(b, (13 * CW, s * CH))
    path = os.path.join(OUT, "cards.png")
    atlas.save(path)
    print(path)


if __name__ == "__main__":
    main()
