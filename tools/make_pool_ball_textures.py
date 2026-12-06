"""Texturas das bolas de sinuca (assets/textures/pool_balls/ball_<n>.png).

Cada imagem é equirretangular no mapeamento UV do SphereMesh do Godot:
    u -> ângulo em volta do eixo y, v -> de cima (0) para baixo (1)
    direção = (sin(2πu)·sin(πv), cos(πv), cos(2πu)·sin(πv))
Assim o círculo branco e o número saem redondos na esfera (sem esticar nos polos).

Bolas 1-8 lisas, 9-15 listradas (faixa branca nos polos), 0 = branca com pinta vermelha.
Rodar:  py tools/make_pool_ball_textures.py
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "textures", "pool_balls")
FONT = os.path.join(ROOT, "assets", "fonts", "LilitaOne-Regular.ttf")
W, H = 1024, 512
SS = 2  # supersampling

IVORY = np.array([0.97, 0.95, 0.88])
INK = np.array([0.07, 0.06, 0.06])
COLORS = {
    1: (1.0, 0.76, 0.05), 2: (0.1, 0.25, 0.82), 3: (0.86, 0.1, 0.08), 4: (0.42, 0.12, 0.62),
    5: (1.0, 0.45, 0.05), 6: (0.05, 0.5, 0.24), 7: (0.48, 0.08, 0.1), 8: (0.05, 0.05, 0.05),
}
for k in range(9, 16):
    COLORS[k] = COLORS[k - 8]

# metade do ângulo do círculo do número e da faixa (a partir do equador)
CIRCLE = np.radians(24)
STRIPE = np.radians(34)


def number_glyph(n, px=512):
    """Número preto centrado numa imagem quadrada (canal de cobertura 0..1)."""
    img = Image.new("L", (px, px), 0)
    d = ImageDraw.Draw(img)
    text = str(n)
    size = int(px * (0.8 if n < 10 else 0.62))
    font = ImageFont.truetype(FONT, size)
    box = d.textbbox((0, 0), text, font=font, anchor="mm")
    d.text((px / 2, px / 2), text, font=font, fill=255, anchor="mm")
    if n in (6, 9):  # o sublinhado que separa o 6 do 9
        w = (box[2] - box[0]) * 0.55
        y = px / 2 + (box[3] - box[1]) / 2 + px * 0.04
        d.rectangle([px / 2 - w / 2, y, px / 2 + w / 2, y + px * 0.045], fill=255)
    return np.asarray(img, dtype=np.float32) / 255.0


def directions(w, h):
    u = (np.arange(w) + 0.5) / w
    v = (np.arange(h) + 0.5) / h
    uu, vv = np.meshgrid(u, v)
    s = np.sin(np.pi * vv)
    return np.stack([np.sin(2 * np.pi * uu) * s, np.cos(np.pi * vv), np.cos(2 * np.pi * uu) * s], axis=-1)


def stamp(img, dirs, center, glyph, half_angle):
    """Círculo branco com o número em volta de `center` (projeção no plano tangente)."""
    c = np.array(center, dtype=np.float64)
    c /= np.linalg.norm(c)
    cosang = dirs @ c
    ang = np.arccos(np.clip(cosang, -1, 1))
    edge = np.clip((half_angle - ang) / 0.012, 0, 1)[..., None]
    img[:] = img * (1 - edge) + IVORY * edge
    if glyph is None:
        return
    # base do plano tangente: "para cima" é o y do mundo (o número fica em pé no equador)
    up = np.array([0.0, 1.0, 0.0])
    right = np.cross(up, c)
    right /= np.linalg.norm(right)
    up = np.cross(c, right)
    front = cosang > 0.2
    t = np.tan(np.clip(ang, 0, 1.2))
    proj = dirs - cosang[..., None] * c
    norm = np.linalg.norm(proj, axis=-1, keepdims=True) + 1e-9
    proj = proj / norm * t[..., None]
    span = np.tan(half_angle) * 1.0  # meia largura do quadro do número: cabe no círculo
    x = (proj @ right) / span * 0.5 + 0.5
    y = 0.5 - (proj @ up) / span * 0.5
    gh, gw = glyph.shape
    xi = np.clip((x * gw).astype(int), 0, gw - 1)
    yi = np.clip((y * gh).astype(int), 0, gh - 1)
    inside = front & (x >= 0) & (x <= 1) & (y >= 0) & (y <= 1)
    a = np.where(inside, glyph[yi, xi], 0.0)[..., None]
    img[:] = img * (1 - a) + INK * a


def ball(n):
    w, h = W * SS, H * SS
    dirs = directions(w, h)
    img = np.empty((h, w, 3))
    if n == 0:
        img[:] = IVORY
        # pinta vermelha (para ver a bola girar), em dois lados
        for c in [(0, 0, 1), (0, 0, -1)]:
            cc = np.array(c, float)
            ang = np.arccos(np.clip(dirs @ cc, -1, 1))
            a = np.clip((np.radians(7) - ang) / 0.012, 0, 1)[..., None]
            img[:] = img * (1 - a) + np.array([0.85, 0.08, 0.06]) * a
    else:
        color = np.array(COLORS[n])
        img[:] = color
        if n >= 9:
            lat = np.arcsin(np.clip(dirs[..., 1], -1, 1))  # latitude: faixa no equador
            band = np.clip((STRIPE - np.abs(lat)) / 0.012, 0, 1)[..., None]
            img[:] = IVORY * (1 - band) + color * band
        glyph = number_glyph(n)
        stamp(img, dirs, (0, 0, 1), glyph, CIRCLE)
        stamp(img, dirs, (0, 0, -1), glyph, CIRCLE)
    out = Image.fromarray((np.clip(img, 0, 1) ** (1 / 1.0) * 255).astype(np.uint8))
    return out.resize((W, H), Image.LANCZOS)


def main():
    os.makedirs(OUT, exist_ok=True)
    for n in range(16):
        path = os.path.join(OUT, "ball_%d.png" % n)
        ball(n).save(path)
        print(path)


if __name__ == "__main__":
    main()
