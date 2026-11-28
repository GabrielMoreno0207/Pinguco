"""Lista os textos do jogo que ainda não têm tradução em i18n/en.po.

    python tools/i18n/check_po.py            (da raiz do projeto)

Varre as strings dos scripts (scripts/**/*.gd, menos os testes) e os `text = "..."` das
cenas, e mostra as que parecem texto de tela e não estão no .po. Nomes de nó, caminhos e
mensagens de depuração também aparecem às vezes: é só ignorar. Apelidos dos fregueses e
nomes próprios (Bar do Pinguço, Vila Esperança...) ficam iguais de propósito.
"""
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BS = chr(92)


def strings(src):
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if c == "#":
            while i < n and src[i] != "\n":
                i += 1
            continue
        if c == '"':
            prefix = src[i - 1] if i > 0 else ""
            j, buf = i + 1, ""
            while j < n and src[j] != '"':
                if src[j] == BS:
                    buf += src[j:j + 2]
                    j += 2
                    continue
                buf += src[j]
                j += 1
            if prefix not in "&^$":
                yield buf
            i = j + 1
            continue
        i += 1


def po_ids(path):
    ids = set()
    for line in open(path, encoding="utf-8"):
        m = re.match(r'^msgid "(.*)"$', line.rstrip("\n"))
        if m:
            ids.add(m.group(1))
    return ids


def looks_like_text(s):
    if not re.search(r"[A-Za-zÀ-ú]{2}", s):
        return False
    if re.fullmatch(r"[a-z0-9_./:%-]+", s) or re.fullmatch(r"[A-Z][A-Za-z0-9]*(_%s)?", s):
        return False
    return not s.startswith(("res://", "user://", "--", "shader_type"))


def main():
    have = po_ids(os.path.join(ROOT, "i18n", "en.po"))
    missing = {}
    for d, _, files in os.walk(os.path.join(ROOT, "scripts")):
        if "tests" in d:
            continue
        for f in files:
            if f.endswith(".gd"):
                p = os.path.join(d, f)
                for s in strings(open(p, encoding="utf-8").read()):
                    key = s.replace("\n", BS + "n")
                    if looks_like_text(s) and key not in have:
                        missing.setdefault(key, os.path.relpath(p, ROOT))
    for d, _, files in os.walk(os.path.join(ROOT, "scenes")):
        for f in files:
            if f.endswith(".tscn"):
                p = os.path.join(d, f)
                for line in open(p, encoding="utf-8"):
                    m = re.match(r'^text = "(.*)"$', line.rstrip("\n"))
                    if m and looks_like_text(m.group(1)) and m.group(1) not in have:
                        missing.setdefault(m.group(1), os.path.relpath(p, ROOT))
    for k, where in sorted(missing.items(), key=lambda kv: kv[1]):
        print(f"{where}: {k}")
    print(f"\n{len(missing)} textos sem tradução (confira se são de tela)", file=sys.stderr)


if __name__ == "__main__":
    main()
