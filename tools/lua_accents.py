#!/usr/bin/env python3
"""Rend les accents lisibles par le jeu dans les fichiers Lua du mod.

Pourquoi : le lecteur Lua de Project Zomboid (Kahlua) range chaque caractere
du fichier dans un octet, puis relit le tout en UTF-8. Une lettre comme "e accent
aigu" ecrite telle quelle devient alors un caractere illisible en jeu.
La forme "\\195\\169" (les octets UTF-8 de la lettre) passe, elle, sans souci.

Ce script remplace chaque lettre accentuee situee DANS une chaine de texte
("..." ou '...') par cette forme. Les commentaires (-- ...) restent intacts
pour rester lisibles. Il remplace aussi quelques signes que les polices du jeu
n'ont pas (points de suspension, tiret long, oe lie).

Usage : python3 tools/lua_accents.py [dossier]   (par defaut : LastSignal)
         python3 tools/lua_accents.py --check     (signale sans modifier)
"""
import os
import sys

# Signes absents des polices du jeu : remplaces par un equivalent simple.
REPLACE = {
    "…": "...",  # points de suspension
    "—": "-",    # tiret long
    "–": "-",    # tiret moyen
    "œ": "oe",   # oe lie
    "Œ": "OE",
    "’": "'",    # apostrophe courbe
    "‘": "'",
    "“": '"',
    "”": '"',
}


def encode_char(ch):
    ch = REPLACE.get(ch, ch)
    out = []
    for c in ch:
        if ord(c) < 128:
            out.append(c)
        else:
            out.extend("\\%d" % b for b in c.encode("utf-8"))
    return "".join(out)


def long_bracket(text, i):
    """Si text[i] ouvre un crochet long ([[ ou [==[), renvoie son niveau, sinon -1."""
    if text[i] != "[":
        return -1
    j = i + 1
    while j < len(text) and text[j] == "=":
        j += 1
    if j < len(text) and text[j] == "[":
        return j - i - 1
    return -1


def convert(text, path):
    out = []
    problems = []
    i, n = 0, len(text)
    line = 1
    while i < n:
        c = text[i]
        if c == "\n":
            line += 1
        # commentaires
        if text.startswith("--", i):
            lvl = long_bracket(text, i + 2) if i + 2 < n else -1
            if lvl >= 0:
                close = "]" + "=" * lvl + "]"
                end = text.find(close, i)
                end = n if end < 0 else end + len(close)
            else:
                end = text.find("\n", i)
                end = n if end < 0 else end
            chunk = text[i:end]
            line += chunk.count("\n")
            out.append(chunk)
            i = end
            continue
        # chaines longues [[ ... ]] : les echappements n'y marchent pas
        lvl = long_bracket(text, i)
        if lvl >= 0:
            close = "]" + "=" * lvl + "]"
            end = text.find(close, i)
            end = n if end < 0 else end + len(close)
            chunk = text[i:end]
            if any(ord(ch) > 127 for ch in chunk):
                problems.append("%s:%d chaine longue [[...]] avec accents" % (path, line))
            line += chunk.count("\n")
            out.append(chunk)
            i = end
            continue
        # chaines courtes
        if c in "\"'":
            q = c
            out.append(c)
            i += 1
            while i < n and text[i] != q:
                ch = text[i]
                if ch == "\\" and i + 1 < n:
                    out.append(text[i:i + 2])
                    i += 2
                    continue
                if ch == "\n":
                    problems.append("%s:%d chaine non fermee" % (path, line))
                    break
                out.append(encode_char(ch) if ord(ch) > 127 else ch)
                i += 1
            if i < n and text[i] == q:
                out.append(q)
                i += 1
            continue
        if ord(c) > 127:
            problems.append("%s:%d caractere non ASCII hors chaine : %r" % (path, line, c))
        out.append(c)
        i += 1
    return "".join(out), problems


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    check = "--check" in sys.argv
    root = args[0] if args else os.path.join(os.path.dirname(__file__), "..", "LastSignal")
    changed, problems = [], []
    for base, _, files in os.walk(root):
        for f in sorted(files):
            if not f.endswith(".lua"):
                continue
            p = os.path.join(base, f)
            with open(p, encoding="utf-8") as fh:
                src = fh.read()
            new, probs = convert(src, p)
            problems += probs
            if new != src:
                changed.append(p)
                if not check:
                    with open(p, "w", encoding="utf-8", newline="") as fh:
                        fh.write(new)
    for p in problems:
        print("ATTENTION", p)
    print(("A corriger : " if check else "Corriges : ") + str(len(changed)) + " fichier(s)")
    for p in changed:
        print("  " + os.path.relpath(p, root))
    sys.exit(1 if (check and changed) or problems else 0)


if __name__ == "__main__":
    main()
