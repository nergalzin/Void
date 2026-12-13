#!/usr/bin/env python3
"""Offline translation for the Void sidebar Translator.

Models are Argos Translate packages (CTranslate2 + SentencePiece) stored in
~/.local/share/void/translate/models. The only command that touches the network is
`install`, which downloads language packages once. `translate` and `list` block
every socket, so no text can leave the machine even by accident.

  translate.py install pb es        # downloads en<->pb (Brazilian Portuguese) and en<->es
  translate.py list                 # installed languages, one "code<TAB>name" per line
  translate.py translate --from auto --to pt < text
  translate.py screen --image shot.png --crop x,y,w,h --out crop.png --to pt   # OCR + translate, JSON
"""
import sys as _sys, argparse, json, os, re, shutil, socket, sys, tempfile, zipfile
from pathlib import Path

_sys.path.insert(0, str(Path(__file__).resolve().parent))

DATA = Path(os.environ.get("VOID_TRANSLATE_DIR", Path.home() / ".local/share/void/translate"))
MODELS = DATA / "models"
INDEX_URL = "https://raw.githubusercontent.com/argosopentech/argospm-index/main/index.json"


def block_network():
    def refuse(*_a, **_k):
        raise OSError("network is disabled while translating")
    socket.socket.connect = refuse
    socket.socket.connect_ex = refuse
    socket.create_connection = refuse
    socket.getaddrinfo = refuse


def installed():
    """{(from, to): path} of every installed package."""
    found = {}
    for meta in MODELS.glob("*/metadata.json"):
        try:
            m = json.loads(meta.read_text())
            found[(m["from_code"], m["to_code"])] = (meta.parent, m)
        except Exception:
            continue
    return found


def pick_source(guess, have):
    """Maps a langdetect code to an installed Argos code (Brazilian Portuguese is 'pb' in Argos)."""
    installed_codes = {c for pair in have for c in pair}
    if guess in installed_codes:
        return guess
    if guess == "pt" and "pb" in installed_codes:
        return "pb"
    return "en"


def cmd_install(codes):
    import urllib.request
    MODELS.mkdir(parents=True, exist_ok=True)
    def fetch(url, dest=None):
        # the model host rejects the default Python user agent
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (Void translator setup)"})
        with urllib.request.urlopen(req, timeout=60) as r:
            if dest is None:
                return r.read()
            with open(dest, "wb") as out:
                shutil.copyfileobj(r, out)

    index = json.loads(fetch(INDEX_URL))
    have = installed()
    wanted = []
    for code in codes:
        if code == "en":
            continue
        wanted += [("en", code), (code, "en")]
    for pair in wanted:
        if pair in have:
            print(f"already installed: {pair[0]} -> {pair[1]}")
            continue
        pkg = next((p for p in index if (p["from_code"], p["to_code"]) == pair), None)
        if not pkg:
            print(f"not available: {pair[0]} -> {pair[1]}")
            continue
        print(f"downloading {pair[0]} -> {pair[1]} ...", flush=True)
        with tempfile.TemporaryDirectory() as tmp:
            archive = Path(tmp) / "pkg.zip"
            fetch(pkg["links"][0], archive)
            with zipfile.ZipFile(archive) as z:
                z.extractall(tmp)
            root = next(p for p in Path(tmp).iterdir() if p.is_dir() and (p / "metadata.json").exists())
            if not (root / "sentencepiece.model").exists():
                print(f"skipped {pair[0]} -> {pair[1]}: old package format (subword BPE), not supported")
                continue
            dest = MODELS / f"{pair[0]}_{pair[1]}"
            shutil.rmtree(dest, ignore_errors=True)
            shutil.move(str(root), dest)
        print(f"installed {pair[0]} -> {pair[1]}")


def cmd_list():
    names = {}
    for (src, dst), (_, m) in installed().items():
        names[src] = m.get("from_name", src)
        names[dst] = m.get("to_name", dst)
    for code in sorted(names, key=lambda c: names[c]):
        print(f"{code}\t{names[code]}")


_cache = {}


def load(pair):
    if pair not in _cache:
        import ctranslate2, sentencepiece
        folder, _ = installed()[pair]
        sp = sentencepiece.SentencePieceProcessor(model_file=str(folder / "sentencepiece.model"))
        tr = ctranslate2.Translator(str(folder / "model"), device="cpu", inter_threads=1,
                                    intra_threads=max(1, (os.cpu_count() or 2) // 2))
        _cache[pair] = (sp, tr)
    return _cache[pair]


def translate_chunks(chunks, pair):
    sp, tr = load(pair)
    out = tr.translate_batch([sp.encode(c, out_type=str) for c in chunks], beam_size=4, max_batch_size=16)
    return ["".join(o.hypotheses[0]).replace("\u2581", " ").strip() for o in out]


def split_sentences(line):
    return [s for s in re.split(r"(?<=[.!?。！？])\s+", line.strip()) if s]


def cmd_translate(src, dst, text):
    have = installed()
    if not text.strip():
        return
    if src == "auto":
        from langdetect import detect, DetectorFactory
        DetectorFactory.seed = 0
        if not text.strip():
            return
        try:
            guess = detect(text).split("-")[0]
        except Exception:
            guess = "en"
        src = pick_source(guess, have)
    if src == dst:
        print(text, end="")
        return
    if (src, dst) in have:
        route = [(src, dst)]
    elif (src, "en") in have and ("en", dst) in have:
        route = [(src, "en"), ("en", dst)]
    else:
        sys.exit(f"no installed model for {src} -> {dst}")
    lines = text.split("\n")
    pieces = [(i, s) for i, line in enumerate(lines) for s in split_sentences(line)]
    chunks = [s for _, s in pieces]
    for pair in route:
        chunks = translate_chunks(chunks, pair) if chunks else []
    result = [[] for _ in lines]
    for (i, _), t in zip(pieces, chunks):
        result[i].append(t)
    print("\n".join(" ".join(r) for r in result), end="")


def translate_many(texts, src, dst):
    """Translate a list of independent texts. Returns (translations, detected source)."""
    have = installed()
    joined = " ".join(texts)
    if src == "auto":
        try:
            from langdetect import detect, DetectorFactory
            DetectorFactory.seed = 0
            guess = detect(joined).split("-")[0]
        except Exception:
            guess = "en"
        src = pick_source(guess, have)
    if src == dst:
        return list(texts), src
    if (src, dst) in have:
        route = [(src, dst)]
    elif (src, "en") in have and ("en", dst) in have:
        route = [(src, "en"), ("en", dst)]
    else:
        sys.exit(f"no installed model for {src} -> {dst}")
    chunks = list(texts)
    for pair in route:
        chunks = translate_chunks(chunks, pair)
    return chunks, src


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    i = sub.add_parser("install"); i.add_argument("codes", nargs="+")
    sub.add_parser("list")
    sc = sub.add_parser("screen")
    sc.add_argument("--image", required=True); sc.add_argument("--out", required=True)
    sc.add_argument("--crop", help="x,y,w,h in image pixels"); sc.add_argument("--ocr-langs", default="por+eng")
    sc.add_argument("--from", dest="src", default="auto"); sc.add_argument("--to", dest="dst", required=True)
    t = sub.add_parser("translate"); t.add_argument("--from", dest="src", default="auto"); t.add_argument("--to", dest="dst", required=True)
    a = ap.parse_args()
    if a.cmd == "install":
        cmd_install(a.codes)
    else:
        block_network()
        if a.cmd == "list":
            cmd_list()
        elif a.cmd == "screen":
            import screen
            crop = tuple(int(v) for v in a.crop.split(",")) if a.crop else None
            screen.screen(a.image, crop, a.out, a.ocr_langs, a.src, a.dst, translate_many)
        else:
            cmd_translate(a.src, a.dst, sys.stdin.read())


if __name__ == "__main__":
    main()
