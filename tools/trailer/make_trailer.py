"""Monta o trailer da página da Steam a partir dos filmes brutos do diretor
(scripts/tests/trailer.gd): corta as cenas anotadas, junta na ordem e põe a música.

    python tools/trailer/make_trailer.py <pasta dos .avi> <pasta user://trailer> <saida.mp4>

Precisa do ffmpeg: no PATH, na variável FFMPEG, ou o pacote imageio-ffmpeg instalado.
Cada .avi (boteco.avi, praia_full.avi...) tem o seu cuts_<nome>.txt, gravado pelo jogo,
com "CUT cena quadro_inicial quadro_final" (60 quadros por segundo).
"""
import os
import shutil
import subprocess
import sys

FPS = 60.0
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MUSIC = os.path.join(ROOT, "assets", "audio", "music.mp3")

# (filme, cena, opções): speed acelera a cena; skip/keep cortam o começo/limitam a duração
# (em segundos, antes de acelerar).
EDIT = [
    ("boteco", "logo", {}),
    ("boteco", "bar", {}),
    ("boteco", "pedido", {}),
    ("boteco", "preparo", {"speed": 1.3}),
    ("boteco", "entrega", {}),
    ("boteco", "bebados", {}),
    ("boteco", "capotou", {"skip": 0.5}),
    ("boteco", "garrafas", {"keep": 3.2}),
    ("boteco", "absinto", {"speed": 1.2}),
    ("boteco", "caderninho", {}),
    ("boteco_full", "balcao_boteco", {}),
    ("praia_full", "balcao_praia", {}),
    ("praia_full", "atendendo_praia", {}),
    ("rooftop_full", "balcao_rooftop", {}),
    ("rooftop_full", "balada", {}),
    ("boteco", "final", {}),
]


def ffmpeg_exe():
    exe = os.environ.get("FFMPEG") or shutil.which("ffmpeg")
    if exe:
        return exe
    import imageio_ffmpeg
    return imageio_ffmpeg.get_ffmpeg_exe()


def read_cuts(path):
    cuts = {}
    for line in open(path, encoding="utf-8"):
        parts = line.split()
        if len(parts) == 4 and parts[0] == "CUT":
            cuts[parts[1]] = (int(parts[2]), int(parts[3]))
    return cuts


def main():
    raw_dir, cuts_dir, out = sys.argv[1], sys.argv[2], sys.argv[3]
    ff = ffmpeg_exe()
    work = os.path.join(raw_dir, "_segments")
    os.makedirs(work, exist_ok=True)
    cuts = {}
    segments = []
    total = 0.0
    for i, (movie, scene, opt) in enumerate(EDIT):
        if movie not in cuts:
            cuts[movie] = read_cuts(os.path.join(cuts_dir, "cuts_%s.txt" % movie))
        a, b = cuts[movie][scene]
        start = a / FPS + opt.get("skip", 0.0)
        length = (b - a + 1) / FPS - opt.get("skip", 0.0)
        length = min(length, opt.get("keep", length))
        speed = opt.get("speed", 1.0)
        # o MJPEG do Godot vem em faixa cheia (0-255); o mp4 sai na faixa de vídeo, que é a que
        # os players e a Steam esperam (senão o preto fica lavado ou estourado)
        vf = ["setpts=PTS/%g" % speed, "fps=%d" % FPS, "scale=in_range=full:out_range=tv", "format=yuv420p"]
        af = ["atempo=%g" % speed, "aresample=48000"]
        shown = length / speed
        if i == 0:
            vf.append("fade=t=in:st=0:d=0.5")
        if i == len(EDIT) - 1:
            vf.append("fade=t=out:st=%.3f:d=0.8" % (shown - 0.8))
        seg = os.path.join(work, "%02d_%s.mp4" % (i, scene))
        subprocess.run([ff, "-y", "-loglevel", "error", "-ss", "%.4f" % start, "-t", "%.4f" % length,
                        "-i", os.path.join(raw_dir, movie + ".avi"), "-vf", ",".join(vf), "-af", ",".join(af),
                        "-c:v", "libx264", "-preset", "slow", "-crf", "16", "-profile:v", "high", "-color_range", "tv",
                        "-c:a", "aac", "-b:a", "192k", "-ac", "2", seg], check=True)
        segments.append(seg)
        total += shown
        print("%-22s %5.2fs" % (scene, shown))
    listing = os.path.join(work, "list.txt")
    with open(listing, "w", encoding="utf-8") as f:
        for seg in segments:
            f.write("file '%s'\n" % seg.replace("\\", "/"))
    joined = os.path.join(work, "joined.mp4")
    subprocess.run([ff, "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", listing, "-c", "copy", joined], check=True)
    # a música vai inteira por baixo dos efeitos, com fade no fim
    mix = ("[1:a]volume=0.5,afade=t=in:st=0:d=0.6,afade=t=out:st=%.3f:d=2.5[m];"
           "[0:a]volume=1.15[s];[s][m]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.95[a]") % (total - 2.6)
    subprocess.run([ff, "-y", "-loglevel", "error", "-i", joined, "-stream_loop", "-1", "-i", MUSIC,
                    "-filter_complex", mix, "-map", "0:v", "-map", "[a]", "-c:v", "copy", "-c:a", "aac", "-b:a", "256k",
                    "-t", "%.3f" % total, "-movflags", "+faststart", out], check=True)
    print("trailer: %s (%.1f s)" % (out, total))


if __name__ == "__main__":
    main()
